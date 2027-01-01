// wifikey: keeps the login of one Wi-Fi network without keeping its password.
//   wifikey new KEYFILE|- CONF     stdin: line 1 the network's name in hex, line 2 the password. Writes CONF (for wpa_supplicant, in memory only) and,
//                                  unless "-", KEYFILE on the card
//   wifikey load KEYFILE CONF      writes CONF from KEYFILE
//   wifikey name KEYFILE           prints the network's name in hex (it is not secret: every phone nearby shows it)
// The password itself is never written, printed or passed on a command line. What WPA2 needs is the key made from it (PBKDF2); KEYFILE holds that key,
// locked with AES-256-GCM. The lock's key is made from this box's own serial number and a random salt, so the file is of no use in another box or in a PC
// without that number. It does not protect against somebody who runs programs on this very box. Exit codes: 0 good, 2 input is wrong, 3 this box has no
// serial number, 4 the file is from another box or damaged, 5 cannot write or read
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <unistd.h>
#include <openssl/crypto.h>
#include <openssl/evp.h>
#include <openssl/rand.h>
#ifndef ROOT
#define ROOT ""          // tests put a made-up /proc here when the program is built for them; never settable at run time
#endif
#define ROUNDS 200000
struct file { char magic[8]; uint8_t salt[16], iv[12], tag[16], n, ssid[32], psk[32]; } __attribute__((packed));     // n, ssid: readable, but covered by the tag

static int box_secret(char *out, size_t max) {
    size_t n = 0; char b[4096]; int good = 0; FILE *f = fopen(ROOT "/proc/cmdline", "r");
    if (f) { size_t k = fread(b, 1, sizeof b - 1, f); b[k] = 0; fclose(f); char *p = strstr(b, "androidboot.serialno="); if (p) { p += 21; p[strcspn(p, " \n")] = 0; n += snprintf(out + n, max - n, "%s|", p); good |= strlen(p) >= 8 && strspn(p, "0") != strlen(p); } }
    f = fopen(ROOT "/proc/cpuinfo", "r");
    if (f) { while (fgets(b, sizeof b, f)) if (!strncmp(b, "Serial", 6) && strchr(b, ':')) { char *p = strchr(b, ':') + 1; p += strspn(p, " \t"); p[strcspn(p, " \r\n")] = 0; if (n < max) snprintf(out + n, max - n, "%s", p); good |= strlen(p) >= 8 && strspn(p, "0") != strlen(p); } fclose(f); }
    return good;
}
static int lock_key(const uint8_t *salt, uint8_t *key) {
    char s[512] = ""; int r = box_secret(s, sizeof s) && PKCS5_PBKDF2_HMAC(s, strlen(s), salt, 16, ROUNDS, EVP_sha256(), 32, key); OPENSSL_cleanse(s, sizeof s); return r;
}
static int seal(struct file *f, uint8_t *psk, int lock) {      // lock: psk -> f->psk + tag; else f->psk -> psk, 0 when the tag is wrong
    uint8_t key[32]; int n, r = 0; if (!lock_key(f->salt, key)) return -1;
    EVP_CIPHER_CTX *c = EVP_CIPHER_CTX_new();
    if (c && EVP_CipherInit_ex(c, EVP_aes_256_gcm(), NULL, key, f->iv, lock) && EVP_CipherUpdate(c, NULL, &n, (uint8_t *)f->magic, 8) && EVP_CipherUpdate(c, NULL, &n, &f->n, 33)
        && EVP_CipherUpdate(c, lock ? f->psk : psk, &n, lock ? psk : f->psk, 32) && (lock || EVP_CIPHER_CTX_ctrl(c, EVP_CTRL_GCM_SET_TAG, 16, f->tag)) && EVP_CipherFinal_ex(c, key, &n) > 0
        && (!lock || EVP_CIPHER_CTX_ctrl(c, EVP_CTRL_GCM_GET_TAG, 16, f->tag))) r = 1;
    EVP_CIPHER_CTX_free(c); OPENSSL_cleanse(key, sizeof key); return r;
}
static int put(const char *path, const void *d, size_t n) {     // complete or not at all, never through a link, readable by root only
    char t[4096]; if ((size_t)snprintf(t, sizeof t, "%s.new", path) >= sizeof t) return 0;
    unlink(t); int h = open(t, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600); if (h < 0) return 0;
    int r = write(h, d, n) == (ssize_t)n && !fsync(h); if (close(h)) r = 0; if (r && rename(t, path)) r = 0; if (!r) unlink(t); return r;
}
static void hex(char *o, const uint8_t *d, size_t n) { for (size_t i = 0; i < n; i++) sprintf(o + 2 * i, "%02x", d[i]); o[2 * n] = 0; }
static int unhex(uint8_t *o, const char *s, size_t n) { for (size_t i = 0; i < n; i++) { if (strspn(s + 2 * i, "0123456789abcdefABCDEF") < 2) return 0; char b[3] = { s[2 * i], s[2 * i + 1], 0 }; o[i] = strtoul(b, NULL, 16); } return 1; }
static int conf(const char *path, const struct file *f, const uint8_t *psk) {
    char c[1024], s[65], p[65]; hex(s, f->ssid, f->n); hex(p, psk, 32);
    // only WPA2 with AES. bgscan off, no roaming to other names. ieee80211w=1: protected management frames when the router can
    int n = snprintf(c, sizeof c, "ctrl_interface=/tmp/es-wifi/ctrl\nap_scan=1\nfast_reauth=0\nnetwork={\n\tssid=%s\n\tscan_ssid=0\n\tpsk=%s\n\tkey_mgmt=WPA-PSK WPA-PSK-SHA256\n\tproto=RSN\n\tpairwise=CCMP\n\tgroup=CCMP\n\tieee80211w=1\n}\n", s, p);
    int r = put(path, c, n); OPENSSL_cleanse(c, sizeof c); OPENSSL_cleanse(p, sizeof p); return r;
}
static int get(const char *path, struct file *f) {
    int h = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC); if (h < 0) return 5; char more; int good = read(h, f, sizeof *f) == sizeof *f && read(h, &more, 1) == 0; close(h);
    return good && !memcmp(f->magic, "ESWIFI1\n", 8) && f->n >= 1 && f->n <= 32 ? 0 : 4;
}
static int line(char *b, size_t max) {      // byte by byte: nothing of the password stays in a stdio buffer
    size_t n = 0; char c; ssize_t r; while ((r = read(0, &c, 1)) == 1 && c != '\n') { if (n + 1 >= max) return -1; b[n++] = c; } b[n] = 0; return r < 0 ? -1 : (int)n;
}
int main(int ac, char **av) {
    umask(077); struct rlimit none = { 0, 0 }; setrlimit(RLIMIT_CORE, &none); prctl(PR_SET_DUMPABLE, 0); mlockall(MCL_CURRENT | MCL_FUTURE);
    static struct file f; static uint8_t psk[32]; static char name[80], pw[80], h[65]; int r = 2;
    if (ac == 4 && !strcmp(av[1], "new")) {
        int n = line(name, sizeof name), k = line(pw, sizeof pw);
        if (n < 2 || n > 64 || n % 2 || !unhex(f.ssid, name, n / 2)) { fprintf(stderr, "the network's name is wrong\n"); goto end; }
        f.n = n / 2; int plain = k >= 8 && k <= 63; for (int i = 0; i < k; i++) if (pw[i] < 32 || pw[i] > 126) plain = 0;
        if (k == 64 && unhex(psk, pw, 32)) ; else if (!plain) { fprintf(stderr, "a password has 8 to 63 letters, digits and signs\n"); goto end; }
        else if (!PKCS5_PBKDF2_HMAC(pw, k, f.ssid, f.n, 4096, EVP_sha1(), 32, psk)) { r = 5; goto end; }
        if (strcmp(av[2], "-")) {
            memcpy(f.magic, "ESWIFI1\n", 8); if (RAND_bytes(f.salt, 16) != 1 || RAND_bytes(f.iv, 12) != 1) { r = 5; goto end; }
            int c = seal(&f, psk, 1); if (c < 0) { fprintf(stderr, "this box has no serial number: the login cannot be kept\n"); r = 3; goto end; }
            if (!c || !put(av[2], &f, sizeof f)) { fprintf(stderr, "cannot write %s\n", av[2]); r = 5; goto end; }
        }
        r = conf(av[3], &f, psk) ? 0 : 5;
    } else if (ac == 4 && !strcmp(av[1], "load")) {
        if ((r = get(av[2], &f))) goto end; int c = seal(&f, psk, 0);
        if (c < 1) { fprintf(stderr, "the saved login is from another box, or damaged\n"); r = c < 0 ? 3 : 4; goto end; }
        r = conf(av[3], &f, psk) ? 0 : 5;
    } else if (ac == 3 && !strcmp(av[1], "name")) { if (!(r = get(av[2], &f))) { hex(h, f.ssid, f.n); puts(h); } }
    else fprintf(stderr, "wifikey new KEYFILE|- CONF, wifikey load KEYFILE CONF, wifikey name KEYFILE\n");
end:
    OPENSSL_cleanse(pw, sizeof pw); OPENSSL_cleanse(psk, sizeof psk); return r;
}
