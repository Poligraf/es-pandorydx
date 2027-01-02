/* padkeys: USB pads as the cabinet's own buttons, for boxes without a joystick and buttons on the JAMMA connector.
   Started by es.sh next to ES. It does two things:
   1. XInput pads of makers this old kernel does not know (8BitDo and others) are handed to its driver "xpad" (/sys/bus/usb/drivers/xpad/new_id).
      Xbox One and Series pads (USB cable) also get the full wake-up message: this kernel sends one that pads with firmware of 2015 or later ignore.
   2. After SIGUSR1 (a game starts that was chosen with a pad) pad presses are written into the cabinet's own button device (gpio-keys), which every
      port, RetroArch and MAME read: the pad used last is player 1, the next one player 2. The pads are then ours alone, so no game sees a press twice.
      After SIGUSR2 (back in ES) the pads are free again.
      A single pad has no second Start, so it has shortcuts of its own in a game:  the middle button (Xbox, Home), or Back + Start = Start 1 + Start 2,
      the menu of RetroArch, MAME, the other emulators and many ports;  Back + button 4 = the same on the cabinet (Select + button 4) and then
      Start + button 4, one of which quits. A game that knows neither is ended when both are held for a second: it is asked to (SIGTERM), and 3 s later stopped. (Ending any game from a pad: idea and search by ArcadeLaoban, padexit.)
   3. Keyboard encoders (I-PAC and others that send MAME's keys: arrows, Ctrl, Alt, Space, Shift, Z, X, 1, 5; player 2 R F D G, A S Q W I K, 2, 6): only in a
      game that was chosen with Ctrl ($PADKEYS_HOW says "keyboard"). Esc = quit, Tab = menu. Otherwise a keyboard is never touched. (Key table: ArcadeLaoban.)
   4. One board for two players: what ES saved as "a#p2" and so on is player 2.
   Which button is which: first what was set up in ES (CONFIGURE INPUT, es_input.cfg: $PADKEYS_CFG), then the list of known pads (gamecontrollerdb.txt:
   $PADKEYS_DB), else the usual order of USB pads. Both files count buttons the way SDL 2.0.7 does.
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

#define PADS 8      /* 4 pads, and keyboards while a game is played with one */
#define JOYS 4
#define BITS(n) ((n) / (8 * sizeof(long)) + 1)
#define HAS(a, b) ((a)[(b) / (8 * sizeof(long))] >> ((b) % (8 * sizeof(long))) & 1)
enum { UP, DOWN, LEFT, RIGHT, B1, B2, B3, B4, B5, B6, START, SELECT, NKEYS, MENU = NKEYS };
/* the cabinet's keys (linux/input.h codes): arrows, A-F, 1, I and for player 2 PageUp PageDown Home End, K-P, 2, 9 */
static const unsigned short keys[2][NKEYS] = {
    { KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_A, KEY_B, KEY_C, KEY_D, KEY_E, KEY_F, KEY_1, KEY_I },
    { KEY_PAGEUP, KEY_PAGEDOWN, KEY_HOME, KEY_END, KEY_K, KEY_L, KEY_M, KEY_N, KEY_O, KEY_P, KEY_2, KEY_9 } };
struct pad {
    int fd, node, player;                       /* player: 0, 1 or -1 = none */
    int first, count;                           /* plain HID pads: code of button 1, how many; XInput pads: first = 0 */
    struct { int lo, hi; } axis[4];             /* ABS_X, ABS_Y, ABS_HAT0X, ABS_HAT0Y: below lo / above hi counts as pressed */
    unsigned stick, hat, dpad, buttons, sent;   /* bits of the enum above */
    struct entry { int type, code, sign, what, lo, hi, player; } map[64];     /* from a file: EV_KEY or EV_ABS, its code, -1 or 1 for an axis, a value of the enum */
    int maps; unsigned long long on;                    /* on: which entries are pressed */
    int keyboard, two; unsigned sent2;          /* two: it has buttons of a second player; sent2: as sent, for that one */
    double since;                               /* Back + button 4 are held since then */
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
static void send_second(struct pad *p, unsigned now)      /* player 2 of the same board */
{
    if (!p->two || p->player != 0) return;
    unsigned changed = now ^ p->sent2;
    for (int i = 0; i < NKEYS; i++) if (changed >> i & 1) key(keys[1][i], now >> i & 1);
    p->sent2 = now;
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
    send_state(p, 0); send_second(p, 0);
    nap(60); key(first, 1); nap(180); key(second, 1); nap(120); key(second, 0); nap(60); key(first, 0);
}
/* Menu: Start 1 + Start 2. A Start the game already has stays down, so that it is not a tap of Start for the game. */
static void menu_keys(struct pad *p)
{
    if (!(p->sent & 1u << START)) { shortcut(p, KEY_1, KEY_2); return; }
    const int other = keys[p->player ? 0 : 1][START];
    send_second(p, 0); send_state(p, 1u << START);
    nap(60); key(other, 1); nap(120); key(other, 0); nap(60); send_state(p, 0);
}
/* Quit: Select + button 4, then, for RetroArch and older programs, Start + button 4 - unless the game is over by then. */
static void quit_keys(struct pad *p)
{
    send_second(p, 0);
    if (!(p->sent & 1u << SELECT) || p->sent & 1u << B4) { send_state(p, 1u << SELECT); nap(60); }
    send_state(p, 1u << SELECT | 1u << B4); nap(120);
    if (want) shortcut(p, KEY_1, KEY_D); else send_state(p, 0);
}
static unsigned mapped_of(const struct pad *p, int player) { unsigned s = 0; for (int i = 0; i < p->maps; i++) if (p->on >> i & 1 && p->map[i].player == player) s |= 1u << p->map[i].what; return s; }
static unsigned state_of(const struct pad *p) { return (p->stick | p->hat | p->dpad | p->buttons | mapped_of(p, 0)) & ~(1u << MENU); }
static unsigned second_of(const struct pad *p) { return mapped_of(p, 1) & ~(1u << MENU); }
/* all of the pad's buttons, without its directions */
static unsigned pressed(const struct pad *p) { return (p->buttons | mapped_of(p, 0)) & ~(1u << UP | 1u << DOWN | 1u << LEFT | 1u << RIGHT); }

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
static int both_held(const struct pad *p, int a, int b)      /* two buttons of one player */
{
    const unsigned both = 1u << a | 1u << b;
    return (pressed(p) & both) == both || (second_of(p) & both) == both;
}
static double now_s(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
static unsigned axis_bits(const struct pad *p, int a, int v, int neg, int pos) { return v < p->axis[a].lo ? 1u << neg : v > p->axis[a].hi ? 1u << pos : 0; }
static void event(struct pad *p, const struct input_event *e)
{
    int mine = 0;
    for (int i = 0; i < p->maps; i++) {
        const struct entry *m = &p->map[i];
        if (m->type != e->type || m->code != e->code) continue;
        mine = 1;
        const int down = m->type == EV_KEY ? e->value != 0 : m->sign < 0 ? e->value < m->lo : e->value > m->hi, was = p->on >> i & 1;
        p->on = down ? p->on | 1ull << i : p->on & ~(1ull << i);
        if (m->what == MENU && down && !was && active && p->player >= 0) { menu_keys(p); p->dead = 1; return; }
    }
    if (mine) {}
    else if (e->type == EV_KEY) {
        if (p->maps && e->code != BTN_MODE && !(e->code >= BTN_DPAD_UP && e->code <= BTN_DPAD_RIGHT)) return;      /* a button the file does not name does nothing */
        if (e->code == BTN_MODE && active && p->player >= 0) { if (e->value == 1) { menu_keys(p); p->dead = pressed(p) != 0; } return; }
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
    if (active && p->player >= 0 && !p->dead && both_held(p, SELECT, B4)) { p->dead = 1; p->since = now_s(); quit_keys(p); return; }
    if (active && p->player >= 0 && !p->dead && both_held(p, SELECT, START)) { p->dead = 1; menu_keys(p); return; }
    if (!both_held(p, SELECT, B4)) p->since = 0;
    if (p->dead) { if (pressed(p) || second_of(p)) return; p->dead = 0; }
    if (!active) { if (state_of(p)) last = p - pads; }      /* in ES: the pad that is being used */
    else { if (e->type == EV_KEY || state_of(p) != p->sent) send_state(p, state_of(p)); send_second(p, second_of(p)); }
}

static unsigned char seen[256];      /* nodes looked at; forgotten when they are gone */
static void drop(struct pad *p)
{
    seen[p->node & 255] = 0;      /* another pad that is plugged in at once gets the same number */
    send_state(p, 0); send_second(p, 0);
    close(p->fd); p->fd = -1;
    if (last == p - pads) last = -1;
    fprintf(stderr, "padkeys: event%d is gone\n", p->node);
}
static int free_player(void)
{
    int used = 0;
    for (int i = 0; i < PADS; i++) if (pads[i].fd >= 0 && pads[i].player >= 0) used |= pads[i].two && !pads[i].keyboard && !pads[i].player ? 3 : 1 << pads[i].player;
    return !(used & 1) ? 0 : !(used & 2) ? 1 : -1;
}
static void take(struct pad *p)      /* the pad becomes a player's buttons */
{
    p->player = p->keyboard ? 0 : free_player();      /* a keyboard has both players; beside it a pad can still be player 2 */
    if (p->player < 0) return;
    if (ioctl(p->fd, EVIOCGRAB, 1) < 0) fprintf(stderr, "padkeys: event%d cannot be had alone: %s\n", p->node, strerror(errno));
    p->sent = p->sent2 = 0;
    /* the press that chose the game does not reach it; only Start, held for GAME OPTIONS, does */
    if (pressed(p) >> START & 1) { key(keys[p->player][START], 1); p->sent = 1u << START; }
    fprintf(stderr, "padkeys: event%d is player %s\n", p->node, p->two && !p->player ? "1 and 2" : p->player ? "2" : "1");
}
/* ---- the files ---- */
static int axis_range(int fd, int code, int *lo, int *hi)
{
    struct input_absinfo in = { 0 };
    *lo = -(1 << 30); *hi = 1 << 30;
    if (ioctl(fd, EVIOCGABS(code), &in) < 0 || in.maximum <= in.minimum) return 0;
    const int range = in.maximum - in.minimum;
    *lo = in.minimum + (range + 3) / 4; *hi = in.maximum - (range + 3) / 4;      /* a cross is -1, 0, 1 */
    return 1;
}
/* the same pad? Newer SDLs put a checksum of the name into the bytes 2 and 3 */
static int same_guid(const char *a, const char *b) { return !strncasecmp(a, b, 4) && strlen(a) >= 32 && !strncasecmp(a + 8, b + 8, 24); }
struct device { unsigned long k[BITS(KEY_MAX)], a[BITS(ABS_MAX)]; char guid[33]; };
/* SDL's numbers -> the kernel's codes, or -1. SDL counts the buttons from BTN_JOYSTICK on and then all below it, and the axes without the hats. */
static int sdl_button(const struct device *d, int n)
{
    for (int c = BTN_JOYSTICK; c < KEY_MAX; c++) if (HAS(d->k, c) && n-- == 0) return c;
    for (int c = 0; c < BTN_JOYSTICK; c++) if (HAS(d->k, c) && n-- == 0) return c;
    return -1;
}
static int sdl_axis(const struct device *d, int n)
{
    for (int c = 0; c < ABS_MAX; c++) { if (c == ABS_HAT0X) { c = ABS_HAT3Y; continue; } if (HAS(d->a, c) && n-- == 0) return c; }
    return -1;
}
static int sdl_hat(const struct device *d, int n)
{
    for (int c = ABS_HAT0X; c <= ABS_HAT3Y; c += 2) if ((HAS(d->a, c) || HAS(d->a, c + 1)) && n-- == 0) return c;
    return -1;
}
static int adding;      /* for player 2 of the same board */
static void add(struct pad *p, int type, int code, int sign, int what)
{
    if (code < 0 || p->maps == (int)(sizeof p->map / sizeof *p->map)) return;
    struct entry *m = &p->map[p->maps];
    m->type = type; m->code = code; m->sign = sign; m->what = what; m->lo = m->hi = 0; m->player = adding;
    if (type == EV_ABS && !axis_range(p->fd, code, &m->lo, &m->hi)) return;
    p->maps++; if (adding) p->two = 1;
}
/* kind b, a, h; n = its number; v = the direction of an axis or the value of a hat (1 up, 2 right, 4 down, 8 left) */
static void add_sdl(struct pad *p, const struct device *d, int kind, int n, int v, int what)
{
    if (kind == 'b') add(p, EV_KEY, sdl_button(d, n), 1, what);
    else if (kind == 'a') add(p, EV_ABS, sdl_axis(d, n), v < 0 ? -1 : 1, what);
    else if (kind == 'h') { const int c = sdl_hat(d, n); if (c >= 0) add(p, EV_ABS, v == 1 || v == 4 ? c + 1 : c, v == 1 || v == 8 ? -1 : 1, what); }
}
static int attribute(const char *line, const char *name, char *out, size_t size)
{
    char find[32]; snprintf(find, sizeof find, " %s=\"", name);
    const char *s = strstr(line, find), *e;
    if (!s || !(e = strchr(s += strlen(find), '"')) || (size_t)(e - s) >= size) return 0;
    memcpy(out, s, e - s); out[e - s] = 0;
    return 1;
}
static void from_es(struct pad *p, const struct device *d)      /* es_input.cfg: one element a line */
{
    static const struct { const char *name; int what; } names[] = { { "up", UP }, { "down", DOWN }, { "left", LEFT }, { "right", RIGHT }, { "start", START }, { "select", SELECT },
        { "a", B1 }, { "b", B2 }, { "x", B3 }, { "y", B4 }, { "leftshoulder", B5 }, { "rightshoulder", B6 }, { "pageup", B5 }, { "pagedown", B6 },
        { "leftanalogup", UP }, { "leftanalogdown", DOWN }, { "leftanalogleft", LEFT }, { "leftanalogright", RIGHT } };
    const char *file = getenv("PADKEYS_CFG"); char line[512], v[64], name[32], type[16], id[16]; int in = 0;
    FILE *f = file ? fopen(file, "r") : NULL;
    while (f && fgets(line, sizeof line, f)) {
        if (strstr(line, "<inputConfig")) in = attribute(line, "deviceGUID", v, sizeof v) && same_guid(v, d->guid);
        else if (strstr(line, "</inputConfig")) in = 0;
        else if (in && strstr(line, "<input ") && attribute(line, "name", name, sizeof name) && attribute(line, "type", type, sizeof type) && attribute(line, "id", id, sizeof id) && attribute(line, "value", v, sizeof v))
            for (size_t i = (adding = strstr(name, "#p2") != NULL, name[strcspn(name, "#")] = 0); i < sizeof names / sizeof *names; i++)      /* a#2 = a of another pad on the same adapter, a#p2 = a of player 2 on the same board */
                if (!strcmp(names[i].name, name)) add_sdl(p, d, !strcmp(type, "button") ? 'b' : !strcmp(type, "axis") ? 'a' : !strcmp(type, "hat") ? 'h' : 0, atoi(id), atoi(v), names[i].what);
    }
    adding = 0;
    if (f) fclose(f);
}
static void from_db(struct pad *p, const struct device *d)      /* GUID,name,a:b0,dpup:h0.1,leftx:a0,...,platform:Linux, */
{
    static const struct { const char *name; int what, other; } names[] = { { "a", B1, -1 }, { "b", B2, -1 }, { "x", B3, -1 }, { "y", B4, -1 }, { "leftshoulder", B5, -1 }, { "rightshoulder", B6, -1 },
        { "start", START, -1 }, { "back", SELECT, -1 }, { "guide", MENU, -1 }, { "dpup", UP, -1 }, { "dpdown", DOWN, -1 }, { "dpleft", LEFT, -1 }, { "dpright", RIGHT, -1 },
        { "leftx", LEFT, RIGHT }, { "lefty", UP, DOWN } };
    const char *file = getenv("PADKEYS_DB"); char line[2048];
    FILE *f = file ? fopen(file, "r") : NULL;
    while (f && !p->maps && fgets(line, sizeof line, f)) {
        if (!same_guid(line, d->guid) || line[32] != ',' || !(strstr(line, "platform:Linux") || !strstr(line, "platform:"))) continue;
        char *save, *t = strtok_r(line, ",\r\n", &save); t = strtok_r(NULL, ",\r\n", &save);
        while ((t = strtok_r(NULL, ",\r\n", &save))) {
            char *v = strchr(t, ':'); int n = 0, h = 0, sign = 0;
            if (!v) continue;
            *v++ = 0;
            if (*v == '+' || *v == '-') sign = *v++ == '-' ? -1 : 1;
            const int kind = *v; if (sscanf(v + 1, "%d.%d", &n, &h) < 1) continue;
            const int flip = strchr(v, '~') ? -1 : 1;
            for (size_t i = 0; i < sizeof names / sizeof *names; i++) {
                if (strcmp(names[i].name, t)) continue;
                if (names[i].other >= 0) { if (kind == 'a' && !sign) { add_sdl(p, d, 'a', n, -flip, names[i].what); add_sdl(p, d, 'a', n, flip, names[i].other); } }
                else add_sdl(p, d, kind, n, kind == 'h' ? h : (sign ? sign : 1) * flip, names[i].what);
            }
        }
    }
    if (f) fclose(f);
}
static void read_maps(struct pad *p, const char *name)
{
    struct device d; struct input_id id; const int had = p->maps; const unsigned long long on = p->on; struct entry old[64]; memcpy(old, p->map, sizeof old); memset(p->map, 0, sizeof p->map);
    memset(&d, 0, sizeof d); memset(&id, 0, sizeof id);
    ioctl(p->fd, EVIOCGBIT(EV_KEY, sizeof d.k), d.k); ioctl(p->fd, EVIOCGBIT(EV_ABS, sizeof d.a), d.a); ioctl(p->fd, EVIOCGID, &id);
    const unsigned short w[8] = { id.bustype, 0, id.vendor, 0, id.product, 0, id.version, 0 };
    if (id.vendor && id.product) for (int i = 0; i < 8; i++) sprintf(d.guid + i * 4, "%02x%02x", w[i] & 255, w[i] >> 8);
    else { unsigned char b[16] = { 0 }; b[0] = id.bustype & 255; b[1] = id.bustype >> 8; strncpy((char *)b + 4, name, 11); for (int i = 0; i < 16; i++) sprintf(d.guid + i * 2, "%02x", b[i]); }
    p->maps = 0; p->on = 0; p->two = 0;
    from_es(p, &d); const int es = p->maps;
    /* XInput pads are known without a list */
    if (!es && p->first) from_db(p, &d);
    if (p->maps == had && !memcmp(old, p->map, sizeof old)) { p->on = on; return; }      /* read again, nothing new: what is held stays held */
    fprintf(stderr, "padkeys: event%d: buttons %s (%s)\n", p->node, es ? "as set up in ES" : p->maps ? "from the list of known pads" : "in the usual order", d.guid);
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
    int joys = 0; for (i = 0; i < PADS; i++) joys += pads[i].fd >= 0 && !pads[i].keyboard;
    for (i = 0; i < PADS && pads[i].fd >= 0; i++) {}
    if (i == PADS || joys >= JOYS) { close(fd); return; }
    struct pad *p = &pads[i];
    memset(p, 0, sizeof *p); p->fd = fd; p->node = node; p->player = -1;
    p->first = gamepad && !HAS(k, BTN_C) ? 0 : gamepad ? BTN_GAMEPAD : BTN_JOYSTICK;
    for (int c = p->first; p->first && c < p->first + 16 && HAS(k, c); c++) p->count++;
    for (i = 0; i < 4; i++) {
        p->axis[i].lo = -(1 << 30); p->axis[i].hi = 1 << 30;
        if (HAS(a, axes[i])) axis_range(fd, axes[i], &p->axis[i].lo, &p->axis[i].hi);
    }
    fprintf(stderr, "padkeys: event%d is a pad: %s (%s)\n", node, name, p->first ? "plain USB" : "XInput");
    read_maps(p, name);
    if (active) take(p);
}
/* MAME's keys, which I-PAC and GP2040-CE boards send. Esc = Select + button 4 = quit */
static const struct { short code, player, button; } arcade[] = {
    { KEY_UP, 0, UP }, { KEY_DOWN, 0, DOWN }, { KEY_LEFT, 0, LEFT }, { KEY_RIGHT, 0, RIGHT }, { KEY_LEFTCTRL, 0, B1 }, { KEY_LEFTALT, 0, B2 }, { KEY_SPACE, 0, B3 },
    { KEY_LEFTSHIFT, 0, B4 }, { KEY_Z, 0, B5 }, { KEY_X, 0, B6 }, { KEY_1, 0, START }, { KEY_ENTER, 0, START }, { KEY_5, 0, SELECT }, { KEY_ESC, 0, SELECT }, { KEY_ESC, 0, B4 }, { KEY_TAB, 0, MENU },
    { KEY_R, 1, UP }, { KEY_F, 1, DOWN }, { KEY_D, 1, LEFT }, { KEY_G, 1, RIGHT }, { KEY_A, 1, B1 }, { KEY_S, 1, B2 }, { KEY_Q, 1, B3 },
    { KEY_W, 1, B4 }, { KEY_I, 1, B5 }, { KEY_K, 1, B6 }, { KEY_2, 1, START }, { KEY_6, 1, SELECT } };
static void open_keyboards(void)
{
    const char *file = getenv("PADKEYS_HOW"); char how[16] = "";
    FILE *f = file ? fopen(file, "r") : NULL;
    if (f) { if (!fgets(how, sizeof how, f)) how[0] = 0; fclose(f); }
    if (strncmp(how, "keyboard", 8)) return;
    for (int n = 0; n < 64; n++) {
        char path[64], name[80] = ""; unsigned long k[BITS(KEY_MAX)] = { 0 }; int i;
        snprintf(path, sizeof path, "/dev/input/event%d", n);
        const int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
        if (fd < 0) continue;
        ioctl(fd, EVIOCGNAME(sizeof name - 1), name); ioctl(fd, EVIOCGBIT(EV_KEY, sizeof k), k);
        for (i = 0; i < PADS && pads[i].fd >= 0; i++) {}
        if (i == PADS || !strcmp(name, "gpio-keys") || HAS(k, BTN_GAMEPAD) || HAS(k, BTN_JOYSTICK) || !(HAS(k, KEY_LEFTCTRL) && HAS(k, KEY_LEFTALT) && HAS(k, KEY_UP) && HAS(k, KEY_1) && HAS(k, KEY_5))) { close(fd); continue; }
        struct pad *p = &pads[i];
        memset(p, 0, sizeof *p); p->fd = fd; p->node = n; p->player = -1; p->keyboard = 1;
        for (size_t j = 0; j < sizeof arcade / sizeof *arcade; j++) { adding = arcade[j].player; add(p, EV_KEY, arcade[j].code, 1, arcade[j].button); }
        adding = 0;
        fprintf(stderr, "padkeys: event%d is a keyboard with arcade keys: %s\n", n, name);
        take(p);
    }
}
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
/* Ends what launch.sh started: every program below it, never a shell. By ArcadeLaoban (padexit.c), shortened. */
static int end_game(int sig)
{
    enum { PROCS = 512 };
    static int pid[PROCS], par[PROCS], in[PROCS]; int n = 0, sent = 0, more = 1; char path[300], b[600];
    DIR *d = opendir("/proc");
    for (struct dirent *e; d && n < PROCS && (e = readdir(d)); ) {
        if (e->d_name[0] < '1' || e->d_name[0] > '9') continue;
        snprintf(path, sizeof path, "/proc/%.20s/stat", e->d_name); FILE *f = fopen(path, "r"); if (!f) continue;
        size_t r = fread(b, 1, sizeof b - 1, f); fclose(f); b[r] = 0;
        char *q = strrchr(b, ')'), st; if (!q || sscanf(q + 1, " %c %d", &st, &par[n]) != 2 || st == 'Z') continue;
        pid[n] = atoi(e->d_name); in[n] = 0;
        snprintf(path, sizeof path, "/proc/%.20s/cmdline", e->d_name);
        if ((f = fopen(path, "r"))) {      /* "sh", ".../launch.sh", ... */
            r = fread(b, 1, sizeof b - 2, f); fclose(f); b[r] = b[r + 1] = 0;
            const char *a = b + strlen(b) + 1; const size_t l = a < b + r ? strlen(a) : 0;
            if (l >= 10 && !strcmp(a + l - 10, "/launch.sh")) in[n] = 1;
        }
        n++;
    }
    if (d) closedir(d);
    while (more) { more = 0; for (int i = 0; i < n; i++) if (!in[i]) for (int j = 0; j < n; j++) if (in[j] && pid[j] == par[i]) { in[i] = 2; more = 1; break; } }
    for (int i = 0; i < n; i++) {
        if (in[i] != 2 || pid[i] == getpid()) continue;
        snprintf(path, sizeof path, "/proc/%d/exe", pid[i]); const ssize_t r = readlink(path, b, sizeof b - 1); if (r <= 0) continue;
        b[r] = 0; const char *s = strrchr(b, '/'); s = s ? s + 1 : b;
        if (!strncmp(s, "busybox", 7) || !strcmp(s, "sh") || !strcmp(s, "bash") || !strcmp(s, "dash")) continue;
        if (!kill(pid[i], sig)) { sent++; fprintf(stderr, "padkeys: Back + button 4 held: %s %s (%d)\n", sig == SIGTERM ? "asked to end:" : "stopped:", s, pid[i]); }
    }
    return sent;
}
static double killat;
static void look_for_quit(void)
{
    const double t = now_s();
    for (int i = 0; active && i < PADS; i++) {
        struct pad *p = &pads[i];
        if (p->fd < 0 || !p->since || t - p->since < 1) continue;
        p->since = 0; if (end_game(SIGTERM)) killat = t + 3;
    }
    if (killat && t >= killat) { killat = 0; end_game(SIGKILL); }
}
/* XInput = vendor class ff, subclass 5d protocol 1 or 81 (360), subclass 47 protocol d0 (One). Without a driver the kernel did not know the maker. */
static void give(int vendor, int product)
{
    char path[400]; const char *base = getenv("PADKEYS_USB") ? getenv("PADKEYS_USB") : "/sys/bus/usb";
    snprintf(path, sizeof path, "%s/drivers/xpad/new_id", base);
    FILE *f = fopen(path, "w");
    int ok = f && fprintf(f, "%04x %04x ff\n", vendor, product) > 0;      /* ff: only its X-input part, not a keyboard or a headset in it */
    if (f && fclose(f) != 0) ok = 0;
    fprintf(stderr, "padkeys: XInput pad %04x:%04x is new to this kernel, %s\n", vendor, product, ok ? "given to its driver" : "the driver did not take it");
}
static int done[32][2], ndone;
static int is_done(int vendor, int product) { for (int i = 0; i < ndone; i++) if (done[i][0] == vendor && done[i][1] == product) return 1; return 0; }
/* An 8BitDo Ultimate 2 that no driver takes within about 1.5 s goes away and comes back as a Nintendo pad, again and again. So it, and the pads seen before
   ($PADKEYS_IDS), are given to the driver before they are there. (Found by ArcadeLaoban.) */
static void known_pads(void)
{
    const char *file = getenv("PADKEYS_IDS"); char l[64]; unsigned v, d;
    give(0x2dc8, 0x310b); done[ndone][0] = 0x2dc8; done[ndone++][1] = 0x310b;
    FILE *f = file ? fopen(file, "r") : NULL;
    while (f && fgets(l, sizeof l, f) && ndone < 24) if (sscanf(l, "%4x:%4x", &v, &d) == 2 && v && d && !is_done(v, d)) { give(v, d); done[ndone][0] = v; done[ndone++][1] = d; }
    if (f) fclose(f);
}
static void adopt(void)
{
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
        if (vendor < 0 || product < 0 || is_done(vendor, product) || ndone == 32) continue;
        done[ndone][0] = vendor; done[ndone++][1] = product;
        give(vendor, product);
        FILE *f = getenv("PADKEYS_IDS") ? fopen(getenv("PADKEYS_IDS"), "a") : NULL;
        if (f) { fprintf(f, "%04x:%04x\n", vendor, product); fclose(f); }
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
    /* it may have been set up in ES since it was plugged in */
    if (active) for (int i = 0; i < PADS; i++) if (pads[i].fd >= 0) { char name[80] = ""; ioctl(pads[i].fd, EVIOCGNAME(sizeof name - 1), name); read_maps(&pads[i], name); }
    if (active) open_keyboards();
    if (active && last >= 0 && pads[last].fd >= 0) take(&pads[last]);
    for (int i = 0; i < PADS; i++) {
        struct pad *p = &pads[i];
        if (p->fd < 0) continue;
        if (active) { if (p->player < 0) take(p); continue; }
        if (p->player < 0) continue;
        send_state(p, 0); send_second(p, 0); p->player = -1; p->since = 0;      /* nothing stays pressed */
        ioctl(p->fd, EVIOCGRAB, 0);
        if (p->keyboard) { close(p->fd); p->fd = -1; }
    }
    if (!active) { killat = 0; fprintf(stderr, "padkeys: pads are free again\n"); }
}
int main(int argc, char **argv)
{
    struct sigaction s; memset(&s, 0, sizeof s); s.sa_handler = on_signal;
    sigaction(SIGUSR1, &s, NULL); sigaction(SIGUSR2, &s, NULL); sigaction(SIGTERM, &s, NULL); sigaction(SIGINT, &s, NULL); sigaction(SIGHUP, &s, NULL);
    setvbuf(stderr, NULL, _IOLBF, 0);
    for (int i = 0; i < PADS; i++) pads[i].fd = -1;
    open_target(); known_pads();
    if (argc > 1) { FILE *f = fopen(argv[1], "w"); if (f) { fprintf(f, "%d\n", (int)getpid()); fclose(f); } }      /* from here on signals are understood */
    for (time_t next = 0; !quit; ) {
        struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t);
        if (t.tv_sec >= next) { adopt(); look_for_pads(); next = t.tv_sec + 1; }
        if (want != active) change();
        look_for_quit();
        struct pollfd f[PADS]; int n = 0, of[PADS];
        for (int i = 0; i < PADS; i++) if (pads[i].fd >= 0) { f[n].fd = pads[i].fd; f[n].events = POLLIN; f[n].revents = 0; of[n++] = i; }
        int wait = killat ? 100 : 500; for (int i = 0; i < PADS; i++) if (pads[i].fd >= 0 && pads[i].since) wait = 100;
        if (poll(f, n, wait) <= 0) continue;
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
