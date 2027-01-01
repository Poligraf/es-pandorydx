/* unplug [SECONDS]: the last screen after "shut down", for boxes without a power button: "SAFE TO UNPLUG NOW". These boxes cannot switch themselves off, the picture
 * only went black. Ends with 0 when Start is pressed (cabinet, keyboard or USB pad): es.sh then restarts the box. Ends with 1 when there is no picture to draw on,
 * with 2 after SECONDS (for tests). Draws straight on the screen (DRM), needs no library and no file: the card can be read only by then.
 * Build: arm-linux-gnueabihf-gcc -O2 -static -s -o unplug unplug.c        unplug print: the text, for the test */
#include <fcntl.h>
#include <linux/input.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>
#include "screen.h"
static const char *const line[] = {"SAFE TO UNPLUG NOW", "", "START = SWITCH ON AGAIN"};
int main(int n, char **a) {
    if (n > 1 && !strcmp(a[1], "print")) { for (int l = 0; l < 3; l++) for (int y = 0; y < 7; y++) { for (size_t x = 0; x < strlen(line[l]) * 6; x++) putchar(dot(line[l], x, y) ? '#' : ' '); putchar('\n'); } return 0; }
    if (!screen(line, 3)) return 1;
    time_t end = n > 1 ? atoi(a[1]) : 0; struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); if (end) end += t.tv_sec;
    int fd[32]; memset(fd, -1, sizeof fd); double look = 0;
    for (;;) {
        clock_gettime(CLOCK_MONOTONIC, &t); if (end && t.tv_sec >= end) return 2;
        if (t.tv_sec >= look) { look = t.tv_sec + 1; for (int i = 0; i < 32; i++) if (fd[i] < 0) { char p[32]; snprintf(p, sizeof p, "/dev/input/event%d", i); fd[i] = open(p, O_RDONLY | O_NONBLOCK | O_CLOEXEC); } }   /* a pad switched on later */
        struct pollfd q[32]; for (int i = 0; i < 32; i++) { q[i].fd = fd[i]; q[i].events = POLLIN; q[i].revents = 0; }
        if (poll(q, 32, 500) <= 0) continue;
        for (int i = 0; i < 32; i++) if (q[i].revents) {
            struct input_event e; ssize_t r;
            while ((r = read(fd[i], &e, sizeof e)) == (ssize_t)sizeof e)
                if (e.type == EV_KEY && e.value == 1 && (e.code == KEY_1 || e.code == KEY_2 || e.code == KEY_ENTER || e.code == BTN_START || e.code == BTN_BASE4 || e.code == BTN_TR2)) return 0;   /* the last two: button 10 of plain USB pads */
            if (r == 0 || q[i].revents & (POLLERR | POLLHUP)) { close(fd[i]); fd[i] = -1; }
        }
    }
}
