#!/bin/bash
# hardware_test.sh WORKDIR [ES_DIR]: what depends on the box: screens, Select, shut down, a menu that crashed, the sound program on HDMI, newer Realtek adapters. The real scripts with the
# console's own shell (functions of picture_test.sh and boot_test.sh); RetroArch, ES and the hardware are stand-ins. An older ES_DIR must FAIL. After ideas of ArcadeLaoban.
mkdir -p "$1"; W=$(cd "$1" && pwd); H=$(cd "$(dirname "$0")/.." && pwd); ES=${2:-$H/pandory/es}; R=0
ok() { echo "ok    $1"; }; bad() { echo "FAIL  $1"; }; is() { [ "$2" = "$3" ] && ok "$1" || bad "$1: '$2', expected '$3'"; }
( set -- "$W" "$ES"; source <(sed '/^if \[ \$# -gt 2/,$d; s|^ROOT=.*HERE=[^;]*;|ROOT=${BOXROOT:-/opt/pandorydx/ports/cfw/firmware/dx-1.4-jamma-k6392-20210720/root}; HERE='"$H"';|' "$H/tests/picture_test.sh")
ok() { echo "ok    $1"; }
card screens; D=$W/screens; cp $ES/hardware.sh $ES/heavy.txt $D/pandory/es/ 2>/dev/null; echo r > $D/roms/espgal.zip; G=roms_md/sonic.md; Y=md; printf '#!/bin/sh\n[ "$2" = true ] || echo pinned > /media/usb0/pinned\nshift; exec "$@"\n' > $D/x/taskset; chmod 755 $D/x/taskset; echo 640x480 > $D/tmp/drm_mode.cfg; cat > $D/pandory/retroarch/retroarch <<'X'
#!/bin/sh
A=""; P=""; for X in "$@"; do [ "$P" = --appendconfig ] && A="${X##*|}"; P="$X"; done; cat "$A" > /media/usb0/last.cfg
M="$(sed -n 's/^video_monitor_index = "\(.*\)"/\1/p' "$A")"; printf '%s ' "${M:-none}" >> /media/usb0/tries
G="$(cat /media/usb0/good)"; case " $G " in *" ${M:-none} "*) ;; *) exit 1 ;; esac
[ -z "$M" ] || { grep -v video_monitor_index /media/usb0/pandory/retroarch/retroarch.cfg > /tmp/c; echo "video_monitor_index = \"$M\"" >> /tmp/c; cat /tmp/c > /media/usb0/pandory/retroarch/retroarch.cfg; }      # the real one saves its settings
exit 0
X
hw() { rm -rf $D/hw; mkdir -p $D/hw/drm/card0-{HDMI-A-1,LVDS-1} $D/hw/input/event0/device/capabilities; echo connected > $D/hw/drm/card0-LVDS-1/status; echo $1 > $D/hw/drm/card0-HDMI-A-1/status; echo gpio-keys > $D/hw/input/event0/device/name; echo "$2" > $D/hw/input/event0/device/capabilities/key; }
run2() { rm -f $D/tries; echo "$1" > $D/good; bwrap --unshare-user --unshare-pid --unshare-net --die-with-parent --uid 0 --gid 0 --ro-bind $ROOT / --proc /proc --dev /dev --bind $D/tmp /tmp --tmpfs /media --bind $D /media/usb0 --clearenv --setenv PATH /media/usb0/x:/usr/sbin:/usr/bin:/sbin:/bin \
  --setenv HOME / --setenv ES_TEST 1 --setenv LAUNCH_NOW 1 --setenv ES_DRM /media/usb0/hw/drm --setenv HW_INPUT /media/usb0/hw/input /bin/sh /media/usb0/pandory/es/launch.sh /media/usb0/$G $Y 2>> $D/err.txt < /dev/null; cat $D/tries; }
rm -f $D/pandory/retroarch/userdata/retroarch/cores/picodrive_libretro.so
DX="3fc0 0 7407f 438d0c0c "; hw disconnected "$DX"
is "a cabinet with one screen: no screen is named" "$(run2 none)" "none "
is "its Select sends I and 9: set" "$(grep -c '_select = "i"\|_select = "num9"\|game_watch = "nul"\|pause_toggle = "nul"' $D/last.cfg)" 4
is "saves are written while the game runs" "$(grep -c 'autosave_interval = "10"' $D/last.cfg)" 1
hw connected "$DX"; is "HDMI: the second screen is tried" "$(run2 2)" "1 2 "; is "HDMI: remembered" "$(run2 2)" "2 "
is "HDMI: every name stands once" "$(cut -d= -f1 $D/last.cfg | sort | uniq -d)" ""
is "HDMI: changed back" "$(run2 1)" "2 1 "; is "HDMI: remembered again" "$(run2 1)" "1 "; run2 2 > /dev/null
hw disconnected "$DX"; is "HDMI pulled out: the saved screen 2 is taken back" "$(run2 "none 0")" "0 "; is "... once" "$(run2 "none 0")" "none "
rm -f $D/pandory/retroarch/monitor_index; hw connected "$DX"; is "a game that never works: both tried, nothing remembered" "$(run2 9)$(ls $D/pandory/retroarch/monitor_index 2>/dev/null)" "1 2 "
big() { rm -f $D/pinned; G=$1; Y=$2; run2 none > /dev/null; echo "$(grep -c 'audio_latency = "128"' $D/last.cfg)$(grep -c 'rewind_enable = "false"' $D/last.cfg)$(grep -c . $D/pinned 2>/dev/null)"; G=roms_md/sonic.md; Y=md; }
CPU=$([ "$(grep -c ^processor /proc/cpuinfo)" = 4 ] && echo 1)      # this PC may have another number of cores
is "640x480: an arcade game is left alone" "$(big roms/espgal.zip arcade)" 00; echo 1280x720 > $D/tmp/drm_mode.cfg
is "HDMI 1280x720: a heavy arcade game" "$(big roms/espgal.zip arcade)" 11$CPU; is "... another arcade game" "$(big roms/1942.zip arcade)" 10$CPU; is "... a console game is left alone" "$(big roms_md/sonic.md md)" 00; echo 640x480 > $D/tmp/drm_mode.cfg
hw disconnected "3fc0 0 7407f 438d08cc "; run2 none > /dev/null; is "a box whose Select sends 5 and 6: left alone" "$(grep -c _select $D/last.cfg)" 0
printf 'HW_SELECT=1\r\nrm -rf x\n' > $D/pandory/es/hardware.txt; run2 none > /dev/null; is "hardware.txt has the last word" "$(grep -c _select $D/last.cfg)" 2 ) > $W/a.res 2>&1 &
(   # es.sh: only the part after the menu has ended, with stand-ins
part() { rm -rf $W/p; mkdir -p $W/p/{es,bin,tmp}; for P in sync reboot poweroff sleep; do printf '#!/bin/sh\necho "%s $*" >> %s/calls\n' $P $W/p > $W/p/bin/$P; done; cat > $W/p/part.sh <<X
ES_DIR=$W/p/es; LOG=$W/p/es/es.log; : > \$LOG; CRASHES=0; N=0
while :; do N=\$((N + 1)); [ \$N -lt 9 ] || exit; CODE=\$(cat $W/p/code); echo menu >> $W/p/calls; [ ! -e $W/p/once ] || echo 0 > $W/p/code
$(sed -n '/^        if \[ -f \/tmp\/es-shutdown \]/,/^        \[ -f "\$ES_DIR\/pending" \] ||/p' "$ES/es.sh" | sed "s|/tmp/|$W/p/tmp/|g; s|/proc/sysrq-trigger|$W/p/sysrq|")
done
X
chmod 755 $W/p/bin/*; echo $1 > $W/p/code; }
go() { PATH=$W/p/bin:$PATH sh $W/p/part.sh > /dev/null 2>&1; tr '\n' ';' < $W/p/calls; }
part 0; : > $W/p/tmp/es-shutdown; printf '#!/bin/sh\necho screen >> %s/calls; exit 0\n' $W/p > $W/p/es/unplug; is "shut down: written, card read-only, the screen, Start = on again" "$(go) $(cat $W/p/sysrq 2>/dev/null)" "menu;sync ;sleep 1;screen;reboot ;sleep 60; u"
part 0; : > $W/p/tmp/es-shutdown; printf '#!/bin/sh\nexit 1\n' > $W/p/es/unplug; is "shut down without a picture" "$(go)" "menu;sync ;sleep 1;poweroff ;sleep 60;"
part 0; : > $W/p/tmp/es-shutdown; is "shut down without the program" "$(go)" "menu;sync ;poweroff ;sleep 60;"
part 134; : > $W/p/once; is "the menu crashed: started again" "$(go | tr ';' '\n' | grep -c menu)" 2; part 139; is "it crashes every time: given up" "$(go | tr ';' '\n' | grep -c menu)" 4; part 143; is "stopped on purpose: stays closed" "$(go | tr ';' '\n' | grep -c menu)" 1 ) > $W/b.res 2>&1 &
(   # the sound program on HDMI, network adapters
P=$W/s; rm -rf $P; mkdir -p $P/proc/asound/card0/pcm{0p,1p,0c}/sub0 $P/proc/226; echo snd_test > $P/proc/226/comm; for X in 0p 1p 0c; do echo closed > $P/proc/asound/card0/pcm$X/sub0/status; done
hold() { printf 'state: RUNNING\nowner_pid   : 226\n' > $P/proc/asound/card0/pcm$1/sub0/status; rm -f $P/pipes $P/got; ( for _ in $(seq 60); do [ -s $P/pipes ] && { mv $P/pipes $P/got; echo closed > $P/proc/asound/card0/pcm$1/sub0/status; exit; }; sleep .05; done; echo closed > $P/proc/asound/card0/pcm$1/sub0/status ) & SND_PROC=$P/proc SND_BOX=$P/pipes sh "$ES/sound-release.sh" > $P/out 2>&1; wait; [ -s $P/got ] && echo asked || echo not; }
is "snd_test on the cabinet's output is asked to let go" "$(hold 0p)" asked; is "... on HDMI too" "$(hold 1p)" asked; is "... recording does not count" "$(hold 0c)" not
U=$W/u; rm -rf $U; mkdir -p $U/bin $U/drivers; printf '#!/bin/sh\necho "${1##*/}" >> %s/l\ncase "$1" in */cdc_ether.ko) mkdir -p %s/drivers/cdc_ether; : > %s/drivers/cdc_ether/new_id ;; esac\n' $U $U $U > $U/bin/insmod; chmod 755 $U/bin/insmod; : > $U/mod
a() { rm -rf $U/devices $U/l $U/drivers/cdc_ether; mkdir -p $U/devices/1-1; echo 0bda > $U/devices/1-1/idVendor; echo $1 > $U/devices/1-1/idProduct; echo $2 > $U/devices/1-1/bcdDevice; echo 1 > $U/devices/1-1/bConfigurationValue; PATH=$U/bin:$PATH RTL_SYS=$U RTL_MODULES=$U/mod sh "$ES/rtl8153.sh" /d > /dev/null 2>&1; echo "$? $(tr '\n' ' ' < $U/l 2>/dev/null)$(cat $U/devices/1-1/bConfigurationValue)"; }
is "an older RTL8153 keeps its driver" "$(a 8153 3000)" "1 1"; is "another adapter is left alone" "$(a 8152 2000)" "1 1"; is "RTL8153B gets cdc_ether" "$(a 8153 3100)" "0 mii.ko usbnet.ko cdc_ether.ko 2"
is "net.sh then loads no other driver" "$(grep -c 'NEWRTL' "$ES/net.sh")" 2 ) > $W/c.res 2>&1 &
wait; cat $W/[abc].res; [ "$(cat $W/[abc].res | grep -c '^ok')" = 30 ] && ! grep -q FAIL $W/[abc].res
