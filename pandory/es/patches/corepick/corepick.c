/* corepick: which arcade core can run this zip?   corepick [-s] arcade.idx game.zip core [core ...]
 * Compares the checksums inside the zip (and its parent's and BIOS zip beside it) with what each core asks for. Prints the cores, best
 * first, one a line: "<core> <verdict>". The order given is kept between equal cores.
 *   full           every file is there          test       every file is there, but the core's own list says the game does not work in it
 *   other          not an arcade core of the index (no opinion)
 *   missing:N/M    N of M files are not there   unknown    the core has no game of this name
 * -s: the box's own cores ("fbalpha2012.stock" is used for fbalpha2012 when the index has it). Exit 0, or 1 when nothing could be read. */
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
struct core { char name[24]; uint32_t n, off; };
struct game { uint32_t name, roms; uint16_t n, flags; int32_t parent, bios; };
#define MAXCRC 8192
static uint32_t have[MAXCRC]; static int nhave;
static unsigned le(const unsigned char *p, int n) { unsigned v = 0; while (n--) v = v << 8 | p[n]; return v; }
/* adds the zip's checksums; 0 = read, -1 = no such file or not a zip */
static int zip(const char *path)
{
    unsigned char *b; struct stat st; long tail, i; unsigned off, size, n; int fd = open(path, O_RDONLY), r = -1;
    if (fd < 0) return -1;
    if (fstat(fd, &st) || st.st_size < 22) { close(fd); return -1; }
    tail = st.st_size < 65557 ? st.st_size : 65557;
    if ((b = malloc(tail)) && pread(fd, b, tail, st.st_size - tail) == tail)
        for (i = tail - 22; i >= 0; i--) if (!memcmp(b + i, "PK\5\6", 4)) {
            unsigned char *c, *p; n = le(b + i + 10, 2); size = le(b + i + 12, 4); off = le(b + i + 16, 4);
            if ((uint64_t)off + size > (uint64_t)st.st_size || !(c = malloc(size + 1))) break;
            if (pread(fd, c, size, off) == (ssize_t)size)
                for (r = 0, p = c; n-- && p + 46 <= c + size && !memcmp(p, "PK\1\2", 4); p += 46 + le(p + 28, 2) + le(p + 30, 2) + le(p + 32, 2))
                    if (nhave < MAXCRC) have[nhave++] = le(p + 16, 4);
            free(c); break;
        }
    free(b); close(fd); return r;
}
static int cmp(const void *a, const void *b) { uint32_t x = *(const uint32_t *)a, y = *(const uint32_t *)b; return x < y ? -1 : x > y; }
int main(int argc, char **argv)
{
    const unsigned char *m; struct stat st; int fd, i, a = 1, stock = 0, left; char dir[4096], set[256], f[4400], *e; const char *base;
    struct { const char *core; int rank, miss, of; } res[64], t; int nr = 0, j;
    if (argc > 1 && !strcmp(argv[1], "-s")) { stock = 1; a++; }
    if (argc < a + 3) { fprintf(stderr, "usage: corepick [-s] arcade.idx game.zip core ...\n"); return 1; }
    fd = open(argv[a], O_RDONLY);
    if (fd < 0 || fstat(fd, &st) || st.st_size < 16 || (m = mmap(NULL, st.st_size, PROT_READ, MAP_PRIVATE, fd, 0)) == MAP_FAILED || memcmp(m, "ESCO", 4)) return 1;
    base = strrchr(argv[a + 1], '/'); base = base ? base + 1 : argv[a + 1];
    snprintf(dir, sizeof dir, "%.*s", (int)(base - argv[a + 1]), argv[a + 1]);
    snprintf(set, sizeof set, "%s", base); if ((e = strrchr(set, '.'))) *e = 0;
    nhave = 0; int own = zip(argv[a + 1]), ownn = nhave;
    const uint32_t *h = (const uint32_t *)m; const struct core *C = (const struct core *)(m + 16); const uint32_t *R = (const uint32_t *)(m + h[2]); const char *S = (const char *)(m + h[3]);
    for (i = a + 2; i < argc && nr < 64; i++, nr++) {
        const struct core *c = NULL; const struct game *G, *g = NULL; char want[64]; unsigned k; int lo, hi, p, miss = 0;
        res[nr].core = argv[i]; res[nr].rank = 2; res[nr].miss = res[nr].of = 0;
        for (j = stock ? 0 : 1; j < 2 && !c; j++) {
            snprintf(want, sizeof want, j ? "%s" : "%s.stock", argv[i]);
            for (k = 0; k < h[1]; k++) if (!strncmp(C[k].name, want, 24)) c = &C[k];
        }
        if (!c) continue;
        G = (const struct game *)(m + c->off);
        for (lo = 0, hi = (int)c->n - 1; lo <= hi && !g; ) { int mid = (lo + hi) / 2, d = strcmp(S + G[mid].name, set); if (!d) g = &G[mid]; else if (d < 0) lo = mid + 1; else hi = mid - 1; }
        if (!g) { res[nr].rank = 9; continue; }
        if (own) { res[nr].rank = 2; continue; }                      /* known by name, but not a zip that can be read (7z) */
        nhave = ownn;
        for (p = g->parent, left = 4; p >= 0 && left--; p = G[p].parent) { snprintf(f, sizeof f, "%s%s.zip", dir, S + G[p].name); zip(f); }
        if (g->bios >= 0) { snprintf(f, sizeof f, "%s%s.zip", dir, S + G[g->bios].name); if (zip(f)) miss++; }
        { static uint32_t s[MAXCRC]; memcpy(s, have, nhave * 4); qsort(s, nhave, 4, cmp);
          for (k = 0; k < g->n; k++) if (!bsearch(&R[g->roms + k], s, nhave, 4, cmp)) miss++; }
        res[nr].miss = miss; res[nr].of = g->n + (g->bios >= 0);
        res[nr].rank = miss ? 3 : g->flags & 1 ? 0 : 1;
    }
    for (i = 1; i < nr; i++)                                          /* insertion sort: equal ones stay in the order given */
        for (j = i; j > 0 && (res[j].rank < res[j-1].rank || (res[j].rank == 3 && res[j-1].rank == 3 && res[j].miss * (long)res[j-1].of < res[j-1].miss * (long)res[j].of)); j--) { t = res[j]; res[j] = res[j-1]; res[j-1] = t; }
    for (i = 0; i < nr; i++) switch (res[i].rank) {
        case 0: printf("%s full\n", res[i].core); break;
        case 1: printf("%s test\n", res[i].core); break;
        case 2: printf("%s other\n", res[i].core); break;
        case 3: printf("%s missing:%d/%d\n", res[i].core, res[i].miss, res[i].of); break;
        default: printf("%s unknown\n", res[i].core);
    }
    return 0;
}
