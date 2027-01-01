/* screen.h: a few lines of text straight on the screen (DRM), without a library or a file. For unplug.c and padlearn.c. */
#include <drm/drm.h>
#include <drm/drm_mode.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <unistd.h>
/* 5 x 7 letters, one byte for each row, the left dot is 16 */
static const struct { char c; unsigned char r[7]; } font[] = {
    {'A', {14, 17, 17, 31, 17, 17, 17}}, {'B', {30, 17, 17, 30, 17, 17, 30}}, {'C', {14, 17, 16, 16, 16, 17, 14}}, {'D', {30, 17, 17, 17, 17, 17, 30}},
    {'E', {31, 16, 16, 30, 16, 16, 31}}, {'F', {31, 16, 16, 30, 16, 16, 16}}, {'G', {14, 17, 16, 23, 17, 17, 14}}, {'H', {17, 17, 17, 31, 17, 17, 17}},
    {'I', {14, 4, 4, 4, 4, 4, 14}}, {'J', {7, 2, 2, 2, 2, 18, 12}}, {'K', {17, 18, 20, 24, 20, 18, 17}}, {'L', {16, 16, 16, 16, 16, 16, 31}},
    {'M', {17, 27, 21, 21, 17, 17, 17}}, {'N', {17, 25, 21, 19, 17, 17, 17}}, {'O', {14, 17, 17, 17, 17, 17, 14}}, {'P', {30, 17, 17, 30, 16, 16, 16}},
    {'Q', {14, 17, 17, 17, 21, 18, 13}}, {'R', {30, 17, 17, 30, 20, 18, 17}}, {'S', {15, 16, 16, 14, 1, 1, 30}}, {'T', {31, 4, 4, 4, 4, 4, 4}},
    {'U', {17, 17, 17, 17, 17, 17, 14}}, {'V', {17, 17, 17, 17, 17, 10, 4}}, {'W', {17, 17, 17, 21, 21, 27, 17}}, {'X', {17, 17, 10, 4, 10, 17, 17}},
    {'Y', {17, 17, 10, 4, 4, 4, 4}}, {'Z', {31, 1, 2, 4, 8, 16, 31}}, {'0', {14, 17, 19, 21, 25, 17, 14}}, {'1', {4, 12, 4, 4, 4, 4, 14}},
    {'2', {14, 17, 1, 2, 4, 8, 31}}, {'3', {31, 2, 4, 2, 1, 17, 14}}, {'4', {2, 6, 10, 18, 31, 2, 2}}, {'5', {31, 16, 30, 1, 1, 17, 14}},
    {'6', {6, 8, 16, 30, 17, 17, 14}}, {'7', {31, 1, 2, 4, 8, 8, 8}}, {'8', {14, 17, 17, 14, 17, 17, 14}}, {'9', {14, 17, 17, 15, 1, 2, 12}},
    {'=', {0, 0, 31, 0, 31, 0, 0}}, {'.', {0, 0, 0, 0, 0, 12, 12}}, {'-', {0, 0, 0, 31, 0, 0, 0}}, {':', {0, 12, 12, 0, 12, 12, 0}}};
static int dot(const char *s, int x, int y) {
    size_t n = x / 6; if (x % 6 == 5 || n >= strlen(s)) return 0;
    for (size_t i = 0; i < sizeof font / sizeof *font; i++) if (font[i].c == s[n]) return font[i].r[y] >> (4 - x % 6) & 1;
    return 0;
}
static int io(int f, unsigned long q, void *a) { int r, n = 0; do r = ioctl(f, q, a); while (r && n++ < 50 && !usleep(20000)); return r; }   /* the menu may still be letting go */
static unsigned char *pic; static int wide, high, pitch;
/* centred lines of text, each 11 dots high; one is green, the first if nobody says otherwise */
static int green;
static void picture(const char *const *line, int lines) {
    int z = wide / 160, longest = 1; for (int l = 0; l < lines; l++) if ((int)strlen(line[l]) > longest) longest = strlen(line[l]);
    if (z * longest * 6 > wide) z = wide / (longest * 6);
    if (z < 1) z = 1;
    memset(pic, 0, (size_t)pitch * high);
    for (int l = 0; l < lines; l++) { int w = strlen(line[l]) * 6 * z, x0 = (wide - w) / 2, y0 = high / 2 + (l * 11 - (lines * 11 - 3) / 2) * z;
        for (int y = 0; y < 7 * z; y++) for (int x = 0; x < w; x++) if (dot(line[l], x / z, y / z) && x0 + x >= 0 && x0 + x < wide && y0 + y >= 0 && y0 + y < high)
            ((uint32_t *)(pic + (y0 + y) * pitch))[x0 + x] = l != green ? 0xa0a0a0 : 0x40ff40; }
}
static int screen(const char *const *line, int lines) {
    int f = open("/dev/dri/card0", O_RDWR | O_CLOEXEC); if (f < 0) { perror("screen"); return 0; }
    ioctl(f, DRM_IOCTL_SET_MASTER, 0);
    struct drm_mode_card_res r; memset(&r, 0, sizeof r); if (io(f, DRM_IOCTL_MODE_GETRESOURCES, &r)) return 0;
    uint32_t con[16], crt[16], enc[16], fbs[64]; if (r.count_connectors > 16 || r.count_crtcs > 16 || r.count_encoders > 16 || r.count_fbs > 64) return 0;
    r.connector_id_ptr = (uintptr_t)con; r.crtc_id_ptr = (uintptr_t)crt; r.encoder_id_ptr = (uintptr_t)enc; r.fb_id_ptr = (uintptr_t)fbs;
    if (io(f, DRM_IOCTL_MODE_GETRESOURCES, &r) || !r.count_crtcs) return 0;
    /* the built-in output always says connected, so a connected HDMI goes first */
    for (int hdmi = 1; hdmi >= 0; hdmi--) for (unsigned i = 0; i < r.count_connectors; i++) {
        static struct drm_mode_modeinfo m[64]; struct drm_mode_get_connector c; memset(&c, 0, sizeof c); c.connector_id = con[i];
        if (ioctl(f, DRM_IOCTL_MODE_GETCONNECTOR, &c) || c.connection != 1 || !c.count_modes || (c.connector_type == DRM_MODE_CONNECTOR_HDMIA) != hdmi) continue;
        uint32_t nm = c.count_modes > 64 ? 64 : c.count_modes, e = c.encoder_id; memset(&c, 0, sizeof c); c.connector_id = con[i]; c.modes_ptr = (uintptr_t)m; c.count_modes = nm;
        if (ioctl(f, DRM_IOCTL_MODE_GETCONNECTOR, &c)) continue;
        struct drm_mode_modeinfo *use = &m[0]; for (unsigned k = 0; k < nm; k++) if (m[k].type & DRM_MODE_TYPE_PREFERRED) { use = &m[k]; break; }
        uint32_t crtc = crt[0]; struct drm_mode_get_encoder ge = {.encoder_id = e}; struct drm_mode_crtc now; memset(&now, 0, sizeof now);
        if (e && !ioctl(f, DRM_IOCTL_MODE_GETENCODER, &ge) && ge.crtc_id) { crtc = now.crtc_id = ge.crtc_id; if (!ioctl(f, DRM_IOCTL_MODE_GETCRTC, &now) && now.mode_valid) use = &now.mode; }   /* the mode in use is one the screen can show */
        struct drm_mode_create_dumb d = {.width = use->hdisplay, .height = use->vdisplay, .bpp = 32}; if (ioctl(f, DRM_IOCTL_MODE_CREATE_DUMB, &d)) continue;
        struct drm_mode_fb_cmd b = {.width = d.width, .height = d.height, .pitch = d.pitch, .bpp = 32, .depth = 24, .handle = d.handle}; struct drm_mode_map_dumb mp = {.handle = d.handle};
        if (ioctl(f, DRM_IOCTL_MODE_ADDFB, &b) || ioctl(f, DRM_IOCTL_MODE_MAP_DUMB, &mp)) continue;
        unsigned char *p = mmap(0, d.size, PROT_READ | PROT_WRITE, MAP_SHARED, f, mp.offset); if (p == MAP_FAILED) continue;
        pic = p; wide = d.width; high = d.height; pitch = d.pitch; picture(line, lines);
        struct drm_mode_crtc s; memset(&s, 0, sizeof s); s.crtc_id = crtc; s.fb_id = b.fb_id; s.set_connectors_ptr = (uintptr_t)&con[i]; s.count_connectors = 1; s.mode = *use; s.mode_valid = 1;
        if (!io(f, DRM_IOCTL_MODE_SETCRTC, &s)) return 1;
        perror("picture");
    }
    return 0;
}
