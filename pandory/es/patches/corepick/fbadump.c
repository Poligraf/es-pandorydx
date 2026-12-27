/* Host tool (ARM, under qemu): prints every game's ROM list of an FB Alpha core, asked from the core's own tables.
 *   fbadump core.so < list      list lines: <hex address of the driver's GetRomInfo> <name> <parent|-> <board zip|-> <flags> */
#include <dlfcn.h>
#include <link.h>
#include <stdio.h>
#include <string.h>
struct ri { char name[100]; unsigned len, crc, type; };
int main(int c, char **v)
{
    struct link_map *m; char l[400], n[64], p[64], b[64]; unsigned a, f;
    void *h = c > 1 ? dlopen(v[1], RTLD_NOW) : NULL;
    if (!h || dlinfo(h, RTLD_DI_LINKMAP, &m)) { fprintf(stderr, "%s\n", dlerror()); return 1; }
    while (fgets(l, sizeof l, stdin)) {
        int (*get)(struct ri *, unsigned); unsigned i;
        if (sscanf(l, "%x %63s %63s %63s %u", &a, n, p, b, &f) != 5) continue;
        get = (int (*)(struct ri *, unsigned))(m->l_addr + a);
        printf("G %s %s %s %u\n", n, p, b, f);
        for (i = 0; i < 0x100; i++) {
            struct ri r; memset(&r, 0, sizeof r);
            if (get(&r, i)) break;
            if (r.len) printf("R %08x %u %x\n", r.crc, r.len, r.type);
        }
    }
    return 0;
}
