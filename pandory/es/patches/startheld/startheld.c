/* startheld: exit 0 when a Start button (key 1 or 2) is down right now, 1 when not. es.sh asks it before a START AT BOOT game, so that a
 * game that hangs or cannot be quit does not keep the player out of ES. The console's buttons are read by polling, which starts when the
 * device is opened: so it looks for up to 150 ms. */
#include <fcntl.h>
#include <linux/input.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>
int main(void)
{
    int fd[16], n = 0, i, t; char p[32]; unsigned char k[KEY_MAX / 8 + 1];
    for (i = 0; i < 16; i++) { snprintf(p, sizeof p, "/dev/input/event%d", i); if ((fd[n] = open(p, O_RDONLY | O_NONBLOCK)) >= 0) n++; }
    for (t = 0; n && t < 6; t++) {
        for (i = 0; i < n; i++) {
            memset(k, 0, sizeof k);
            if (ioctl(fd[i], EVIOCGKEY(sizeof k), k) >= 0 && (k[KEY_1 / 8] & (1 << KEY_1 % 8 | 1 << KEY_2 % 8))) return 0;
        }
        usleep(25000);
    }
    return 1;
}
