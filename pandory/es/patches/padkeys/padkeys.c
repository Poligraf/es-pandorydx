/* padkeys: USB pads as the cabinet's own buttons, for boxes without a joystick and buttons on the JAMMA connector.
   Started by es.sh next to ES. It does two things:
   1. XInput pads of makers this old kernel does not know (8BitDo and others) are handed to its driver "xpad" (/sys/bus/usb/drivers/xpad/new_id).
      Xbox One and Series pads (USB cable) also get the full wake-up message: this kernel sends one that pads with firmware of 2015 or later ignore.
   2. After SIGUSR1 (a game starts that was chosen with a pad) pad presses are written into the cabinet's own button device (gpio-keys), which every
      port, RetroArch and MAME read: the pad used last is player 1, the next one player 2. The pads are then ours alone, so no game sees a press twice.
      After SIGUSR2 (back in ES) the pads are free again.
      A single pad has no second Start, so it has shortcuts of its own in a game:  the middle button (Xbox, Home) = Start 1 + Start 2, the menu of
      RetroArch, MAME and many ports;  Back + Start together = Start held + button 4, which quits.
   Without the module padhold (padhold/) a held button only counts as a tap on most consoles.
   Build: arm-linux-gnueabihf-gcc -O2 -s -o padkeys padkeys.c      padkeys [PIDFILE]      Test: tests/padkeys_test.sh */
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <linux/usbdevice_fs.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>

#define PADS 4
#define BITS(n) ((n) / (8 * sizeof(long)) + 1)
#define HAS(a, b) ((a)[(b) / (8 * sizeof(long))] >> ((b) % (8 * sizeof(long))) & 1)
enum { UP, DOWN, LEFT, RIGHT, B1, B2, B3, B4, B5, B6, START, SELECT, NKEYS };
/* the cabinet's keys (linux/input.h codes): arrows, A-F, 1, I and for player 2 PageUp PageDown Home End, K-P, 2, 9 */
static const unsigned short keys[2][NKEYS] = {
    { KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_A, KEY_B, KEY_C, KEY_D, KEY_E, KEY_F, KEY_1, KEY_I },
    { KEY_PAGEUP, KEY_PAGEDOWN, KEY_HOME, KEY_END, KEY_K, KEY_L, KEY_M, KEY_N, KEY_O, KEY_P, KEY_2, KEY_9 } };
struct pad {
    int fd, node, player;                       /* player: 0, 1 or -1 = none */
    int first, count;                           /* plain HID pads: code of button 1, how many; XInput pads: first = 0 */
    struct { int lo, hi; } axis[4];             /* ABS_X, ABS_Y, ABS_HAT0X, ABS_HAT0Y: below lo / above hi counts as pressed */
    unsigned stick, hat, dpad, buttons, sent;   /* bits of the enum above */
    int dead;                                   /* after a shortcut: nothing counts until all buttons are let go */
};
static struct pad pads[PADS];
static int target = -1, active, last = -1;
static volatile sig_atomic_t want, quit;
static void on_signal(int s) { if (s == SIGUSR1) want = 1; else if (s == SIGUSR2) want = 0; else quit = 1; }

/* The cabinet's driver lets go of every key whose real contact is open, 100 times a second. With the module padhold (es.sh loads it) a pad can hold a key. */
static int hold(int code, int value)
{
    const char *file = getenv("PADKEYS_HOLD") ? getenv("PADKEYS_HOLD") : "/sys/module/padhold/parameters/key";
    char text[24]; int n = snprintf(text, sizeof text, "%d %d\n", code, value), fd = open(file, O_WRONLY | O_CLOEXEC);
    if (fd < 0) return 0;
    const int ok = write(fd, text, n) == n;
    close(fd);
    return ok;
}
static void key(int code, int value)
{
    if (hold(code, value)) return;
    struct input_event e[2];
    memset(e, 0, sizeof e);
    e[0].type = EV_KEY; e[0].code = code; e[0].value = value;      /* e[1] = SYN_REPORT */
    if (target >= 0 && write(target, e, sizeof e) < 0) fprintf(stderr, "padkeys: cannot write a key: %s\n", strerror(errno));
}
static void send_state(struct pad *p, unsigned now)
{
    if (p->player < 0) return;
    unsigned changed = now ^ p->sent;
    for (int i = 0; i < NKEYS; i++) if (changed >> i & 1) key(keys[p->player][i], now >> i & 1);
    p->sent = now;
}
/* Shortcuts: what is held goes up first, then the keys of the shortcut go down one after the other and up again. The pad's buttons count again once all are let go. */
static void nap(int ms) { struct timespec t = { ms / 1000, ms % 1000 * 1000000L }; while (nanosleep(&t, &t) < 0 && errno == EINTR) {} }
static void shortcut(struct pad *p, int first, int second)
{
    send_state(p, 0);
    nap(60); key(first, 1); nap(180); key(second, 1); nap(120); key(second, 0); nap(60); key(first, 0);
}
static unsigned state_of(const struct pad *p) { return p->stick | p->hat | p->dpad | p->buttons; }

static int button_of(const struct pad *p, int code)      /* an enum value, or -1 */
{
    switch (code) { case BTN_DPAD_UP: return UP; case BTN_DPAD_DOWN: return DOWN; case BTN_DPAD_LEFT: return LEFT; case BTN_DPAD_RIGHT: return RIGHT; }
    if (!p->first)
        switch (code) {
        case BTN_A: return B1; case BTN_B: return B2; case BTN_X: return B3; case BTN_Y: return B4; case BTN_TL: return B5; case BTN_TR: return B6;
        case BTN_START: return START; case BTN_SELECT: return SELECT; default: return -1;
        }
    int n = code - p->first;      /* button 1 = 0; as ES reads them: 1-4 the face, 5 and 6 the shoulders, Select and Start 9 and 10 (small pads: 7 and 8) */
    if (n >= 0 && n < 6) return B1 + n;
    if (n == 8 || (n == 6 && p->count < 10)) return SELECT;
    if (n == 9 || (n == 7 && p->count < 10)) return START;
    return -1;
}
static unsigned axis_bits(const struct pad *p, int a, int v, int neg, int pos) { return v < p->axis[a].lo ? 1u << neg : v > p->axis[a].hi ? 1u << pos : 0; }
static void event(struct pad *p, const struct input_event *e)
{
    if (e->type == EV_KEY) {
        if (e->code == BTN_MODE && active && p->player >= 0) { if (e->value == 1) { shortcut(p, KEY_1, KEY_2); p->dead = p->buttons != 0; } return; }
        int b = button_of(p, e->code);
        if (b < 0 || e->value == 2) return;
        unsigned *w = b <= RIGHT ? &p->dpad : &p->buttons;
        *w = e->value ? *w | 1u << b : *w & ~(1u << b);
    } else if (e->type == EV_ABS) {
        switch (e->code) {
        case ABS_X: p->stick = (p->stick & ~(1u << LEFT | 1u << RIGHT)) | axis_bits(p, 0, e->value, LEFT, RIGHT); break;
        case ABS_Y: p->stick = (p->stick & ~(1u << UP | 1u << DOWN)) | axis_bits(p, 1, e->value, UP, DOWN); break;
        case ABS_HAT0X: p->hat = (p->hat & ~(1u << LEFT | 1u << RIGHT)) | axis_bits(p, 2, e->value, LEFT, RIGHT); break;
        case ABS_HAT0Y: p->hat = (p->hat & ~(1u << UP | 1u << DOWN)) | axis_bits(p, 3, e->value, UP, DOWN); break;
        default: return;
        }
    } else return;
    const unsigned both = 1u << START | 1u << SELECT;
    if (active && p->player >= 0 && !p->dead && (p->buttons & both) == both) { p->dead = 1; shortcut(p, KEY_1, KEY_D); return; }
    if (p->dead) { if (p->buttons) return; p->dead = 0; }
    if (!active) { if (state_of(p)) last = p - pads; }      /* in ES: the pad that is being used */
    else if (e->type == EV_KEY || state_of(p) != p->sent) send_state(p, state_of(p));
}

static void drop(struct pad *p)
{
    send_state(p, 0);
    close(p->fd); p->fd = -1;
    if (last == p - pads) last = -1;
    fprintf(stderr, "padkeys: event%d is gone\n", p->node);
}
static int free_player(void)
{
    int used = 0;
    for (int i = 0; i < PADS; i++) if (pads[i].fd >= 0 && pads[i].player >= 0) used |= 1 << pads[i].player;
    return !(used & 1) ? 0 : !(used & 2) ? 1 : -1;
}
static void take(struct pad *p)      /* the pad becomes a player's buttons */
{
    p->player = free_player();
    if (p->player < 0) return;
    if (ioctl(p->fd, EVIOCGRAB, 1) < 0) fprintf(stderr, "padkeys: event%d cannot be had alone: %s\n", p->node, strerror(errno));
    p->sent = 0;
    /* the press that chose the game does not reach it; only Start, held for GAME OPTIONS, does */
    if (p->buttons >> START & 1) { key(keys[p->player][START], 1); p->sent = 1u << START; }
    fprintf(stderr, "padkeys: event%d is player %d\n", p->node, p->player + 1);
}
static void open_pad(int node)
{
    char path[64], name[80] = "";
    unsigned long k[BITS(KEY_MAX)] = { 0 }, a[BITS(ABS_MAX)] = { 0 };
    static const int axes[4] = { ABS_X, ABS_Y, ABS_HAT0X, ABS_HAT0Y };
    snprintf(path, sizeof path, "/dev/input/event%d", node);
    for (int j = 0; j < PADS; j++) if (pads[j].fd >= 0 && pads[j].node == node) return;
    int i, fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return;
    ioctl(fd, EVIOCGNAME(sizeof name - 1), name);
    ioctl(fd, EVIOCGBIT(EV_KEY, sizeof k), k); ioctl(fd, EVIOCGBIT(EV_ABS, sizeof a), a);
    const int gamepad = HAS(k, BTN_GAMEPAD), joystick = HAS(k, BTN_JOYSTICK);
    if (!strcmp(name, "gpio-keys") || !(gamepad || joystick) || !(HAS(a, ABS_X) || HAS(a, ABS_HAT0X) || HAS(k, BTN_DPAD_UP))) { close(fd); return; }
    for (i = 0; i < PADS && pads[i].fd >= 0; i++) {}
    if (i == PADS) { close(fd); return; }
    struct pad *p = &pads[i];
    memset(p, 0, sizeof *p); p->fd = fd; p->node = node; p->player = -1;
    p->first = gamepad && !HAS(k, BTN_C) ? 0 : gamepad ? BTN_GAMEPAD : BTN_JOYSTICK;
    for (int c = p->first; p->first && c < p->first + 16 && HAS(k, c); c++) p->count++;
    for (i = 0; i < 4; i++) {
        struct input_absinfo in = { 0 };
        p->axis[i].lo = -(1 << 30); p->axis[i].hi = 1 << 30;
        if (!HAS(a, axes[i]) || ioctl(fd, EVIOCGABS(axes[i]), &in) < 0 || in.maximum <= in.minimum) continue;
        const int range = in.maximum - in.minimum;
        p->axis[i].lo = in.minimum + (range + 3) / 4; p->axis[i].hi = in.maximum - (range + 3) / 4;      /* a cross is -1, 0, 1 */
    }
    fprintf(stderr, "padkeys: event%d is a pad: %s (%s)\n", node, name, p->first ? "plain USB" : "XInput");
    if (active) take(p);
}
static unsigned char seen[256];      /* nodes looked at; forgotten when they are gone */
static void look_for_pads(void)
{
    unsigned char now[256] = { 0 };
    DIR *d = opendir("/dev/input");
    for (struct dirent *e; d && (e = readdir(d)); ) {
        int n;
        if (sscanf(e->d_name, "event%d", &n) != 1 || n < 0 || n > 255) continue;
        now[n] = 1;
        if (!seen[n]) open_pad(n);
    }
    if (d) closedir(d);
    memcpy(seen, now, sizeof seen);
}
static int read_hex(const char *dir, const char *file)
{
    char path[440]; int v = -1; FILE *f;
    snprintf(path, sizeof path, "%s/%s", dir, file);
    if ((f = fopen(path, "r"))) { if (fscanf(f, "%x", &v) != 1) v = -1; fclose(f); }
    return v;
}
/* Xbox One family: the interface is taken from the kernel's driver for a moment, woken up, and given back. Once per plugging in. intf = its folder, dev = the pad's. */
static void wake(const char *intf, const char *dev, int vendor, int product)
{
    static int done[16], n;
    const char *bus = getenv("PADKEYS_BUS") ? getenv("PADKEYS_BUS") : "/dev/bus/usb";
    char path[440]; int ep = -1;
    /* these two files are decimal */
    int busnum = -1, devnum = -1; FILE *f;
    snprintf(path, sizeof path, "%s/busnum", dev); if ((f = fopen(path, "r"))) { if (fscanf(f, "%d", &busnum) != 1) busnum = -1; fclose(f); }
    snprintf(path, sizeof path, "%s/devnum", dev); if ((f = fopen(path, "r"))) { if (fscanf(f, "%d", &devnum) != 1) devnum = -1; fclose(f); }
    if (busnum < 0 || devnum < 0) return;
    const int id = busnum * 1000 + devnum;
    for (int i = 0; i < 16; i++) if (done[i] == id) return;
    DIR *d = opendir(intf);      /* ep_02 = an endpoint to the pad, ep_82 = from it */
    for (struct dirent *e; d && (e = readdir(d)); ) { int x; if (sscanf(e->d_name, "ep_%x", &x) == 1 && x < 0x80) ep = x; }
    if (d) closedir(d);
    int number = read_hex(intf, "bInterfaceNumber");
    if (ep < 0 || number != 0) return;      /* 1 and 2 are its headset */
    done[n++ % 16] = id;
    snprintf(path, sizeof path, "%s/%03d/%03d", bus, busnum, devnum);
    int fd = open(path, O_RDWR | O_CLOEXEC);
    if (fd < 0) { fprintf(stderr, "padkeys: %s: %s\n", path, strerror(errno)); return; }
    struct usbdevfs_ioctl c = { number, USBDEVFS_DISCONNECT, NULL };
    ioctl(fd, USBDEVFS_IOCTL, &c);      /* fails when it had no driver: fine */
    int ok = ioctl(fd, USBDEVFS_CLAIMINTERFACE, &number) >= 0;
    if (ok) {
        unsigned char on[5] = { 0x05, 0x20, 0x00, 0x01, 0x00 }, on_s[5] = { 0x05, 0x20, 0x01, 0x0f, 0x06 };
        struct usbdevfs_bulktransfer t = { ep, 5, 500, on };
        ok = ioctl(fd, USBDEVFS_BULK, &t) == 5;
        if (vendor == 0x045e && (product == 0x02ea || product == 0x0b00)) { t.data = on_s; ioctl(fd, USBDEVFS_BULK, &t); }      /* One S, Elite 2 */
        ioctl(fd, USBDEVFS_RELEASEINTERFACE, &number);
    }
    c.ioctl_code = USBDEVFS_CONNECT; ioctl(fd, USBDEVFS_IOCTL, &c);
    close(fd); memset(seen, 0, sizeof seen);
    fprintf(stderr, "padkeys: Xbox One pad %04x:%04x %s\n", vendor, product, ok ? "woken up" : "could not be woken up");
}
/* XInput = vendor class ff, subclass 5d protocol 1 or 81 (360), subclass 47 protocol d0 (One). Without a driver the kernel did not know the maker. */
static void adopt(void)
{
    static int done[16][2], n;
    const char *base = getenv("PADKEYS_USB") ? getenv("PADKEYS_USB") : "/sys/bus/usb";
    char dir[300], path[400]; snprintf(dir, sizeof dir, "%s/devices", base);
    DIR *d = opendir(dir);
    for (struct dirent *e; d && (e = readdir(d)); ) {
        if (!strchr(e->d_name, ':')) continue;
        snprintf(dir, sizeof dir, "%s/devices/%.60s", base, e->d_name);
        if (read_hex(dir, "bInterfaceClass") != 0xff) continue;
        const int sub = read_hex(dir, "bInterfaceSubClass"), proto = read_hex(dir, "bInterfaceProtocol");
        if (!(sub == 0x5d && (proto == 1 || proto == 0x81)) && !(sub == 0x47 && proto == 0xd0)) continue;
        snprintf(path, sizeof path, "%s/devices/%.*s", base, (int)strcspn(e->d_name, ":"), e->d_name);
        const int vendor = read_hex(path, "idVendor"), product = read_hex(path, "idProduct");
        if (sub == 0x47) wake(dir, path, vendor, product);
        snprintf(path, sizeof path, "%s/driver", dir);
        if (access(path, F_OK) == 0) continue;
        int i; for (i = 0; i < n && !(done[i][0] == vendor && done[i][1] == product); i++) {}
        if (vendor < 0 || product < 0 || i < n || n == 16) continue;
        done[n][0] = vendor; done[n++][1] = product;
        snprintf(path, sizeof path, "%s/drivers/xpad/new_id", base);
        FILE *f = fopen(path, "w");
        int ok = f && fprintf(f, "%04x %04x\n", vendor, product) > 0;
        if (f && fclose(f) != 0) ok = 0;
        fprintf(stderr, "padkeys: XInput pad %04x:%04x is new to this kernel, %s\n", vendor, product, ok ? "given to its driver" : "the driver did not take it");
    }
    if (d) closedir(d);
}
static void open_target(void)
{
    char path[64], name[80];
    for (int n = 0; n < 32 && target < 0; n++) {
        snprintf(path, sizeof path, "/dev/input/event%d", n);
        int fd = open(path, O_WRONLY | O_CLOEXEC);
        if (fd < 0) continue;
        memset(name, 0, sizeof name); ioctl(fd, EVIOCGNAME(sizeof name - 1), name);
        if (!strcmp(name, "gpio-keys")) target = fd; else close(fd);
    }
    if (target < 0) fprintf(stderr, "padkeys: no gpio-keys, pads stay pads\n");
}
static void change(void)
{
    active = want;
    if (active && last >= 0 && pads[last].fd >= 0) take(&pads[last]);
    for (int i = 0; i < PADS; i++) {
        struct pad *p = &pads[i];
        if (p->fd < 0) continue;
        if (active) { if (p->player < 0) take(p); continue; }
        if (p->player < 0) continue;
        send_state(p, 0); p->player = -1;      /* nothing stays pressed */
        ioctl(p->fd, EVIOCGRAB, 0);
    }
    if (!active) fprintf(stderr, "padkeys: pads are free again\n");
}
int main(int argc, char **argv)
{
    struct sigaction s; memset(&s, 0, sizeof s); s.sa_handler = on_signal;
    sigaction(SIGUSR1, &s, NULL); sigaction(SIGUSR2, &s, NULL); sigaction(SIGTERM, &s, NULL); sigaction(SIGINT, &s, NULL); sigaction(SIGHUP, &s, NULL);
    setvbuf(stderr, NULL, _IOLBF, 0);
    for (int i = 0; i < PADS; i++) pads[i].fd = -1;
    open_target();
    if (argc > 1) { FILE *f = fopen(argv[1], "w"); if (f) { fprintf(f, "%d\n", (int)getpid()); fclose(f); } }      /* from here on signals are understood */
    for (time_t next = 0; !quit; ) {
        struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t);
        if (t.tv_sec >= next) { adopt(); look_for_pads(); next = t.tv_sec + 2; }
        if (want != active) change();
        struct pollfd f[PADS]; int n = 0, of[PADS];
        for (int i = 0; i < PADS; i++) if (pads[i].fd >= 0) { f[n].fd = pads[i].fd; f[n].events = POLLIN; f[n].revents = 0; of[n++] = i; }
        if (poll(f, n, 500) <= 0) continue;
        for (int i = 0; i < n; i++) {
            if (!f[i].revents) continue;
            struct input_event e[32]; struct pad *p = &pads[of[i]];
            ssize_t r = read(p->fd, e, sizeof e);
            if (r <= 0) { if (r == 0 || (errno != EAGAIN && errno != EINTR)) drop(p); continue; }
            for (int j = 0; j < (int)(r / sizeof *e); j++) event(p, &e[j]);
        }
    }
    want = 0; if (active) change();
    if (argc > 1) unlink(argv[1]);
    return 0;
}
