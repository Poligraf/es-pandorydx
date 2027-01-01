#!/bin/bash
# wifi_menu_test.sh WORKDIR ES INJ.SO [WxH]: the WI-FI page of ES, driven with the cabinet's keys on the PC. wifi.sh is a stand-in that keeps what it is given.
# ES = a PC build (tools/menutest/Makefile), INJ.SO = tools/menutest/inj.c. Checks: the password arrives exactly, and is in no log, file or command line.
W=$1; ES=$(readlink -f "$2"); INJ=$(readlink -f "$3"); Z=${4:-640x480}; HERE=$(cd "$(dirname "$0")/.." && pwd); D=$W/card; mkdir -p "$W"; [ -e "$D" ] && { echo "$D exists"; exit 1; }
RES=${RESOURCES:-/opt/pandorydx/ports/es/build/stage79/t/es-pandory/pandory/es/resources}
mkdir -p $D/pandory $D/roms_pandory/scripts $W/shots $W/tmp/es-wifi; cp -r $HERE/pandory/es $D/pandory/; E=$D/pandory/es; cp -r $RES $E/; H=$E/home/.emulationstation; mkdir -p $H $E/wifi; : > $E/wifi/cfg80211.ko
cp $E/defaults/es_settings.cfg $E/defaults/es_input.cfg $H/; : > $H/scraper.changed; echo '<string name="StartupSystem" value="ports" />' >> $H/es_settings.cfg
mkdir -p $D/roms_fc; echo x > $D/roms_fc/g.nes
for g in alpha beta; do echo "#!/bin/sh" > $D/roms_pandory/scripts/$g.sh; done
echo '<?xml version="1.0"?><systemList><system><name>ports</name><fullname>Ports</fullname><path>/mnt/usb0/roms_pandory/scripts</path><extension>.sh</extension><command>true %ROM%</command><platform>pc</platform><theme>ports</theme></system><system><name>nes</name><fullname>NES</fullname><path>/mnt/usb0/roms_fc</path><extension>.nes</extension><command>true %ROM%</command><platform>nes</platform><theme>nes</theme></system></systemList>' > $H/es_systems.cfg
# names: "Home Net", "Cafe" with a line break, an escape and a letter outside ASCII, an open network
cat > $E/wifi.sh <<'X'
#!/bin/sh
echo "$*" >> /mnt/usb0/calls; ls /proc/self/fd | wc -l >> /mnt/usb0/fds; tr '\0' ' ' < /proc/$$/cmdline >> /mnt/usb0/cmdlines
case "$1" in
    scan) echo "WORKING LOOKING FOR NETWORKS" > /tmp/es-wifi/state; sleep 1; printf '%s\n' "-50|ok|486f6d65204e6574" "-70|ok|436166650a1b5bc3a9" "-60|OPEN, NO PASSWORD|4672656557696669" "garbage" "-1|ok|zz" "-1|ok|abc" > /tmp/es-wifi/list; echo "LIST 3" > /tmp/es-wifi/state ;;
    connect) cat > /mnt/usb0/stdin; echo "OK 192.168.1.77" > /tmp/es-wifi/state; [ "$2" = keep ] && : > "${0%/*}/wifi/login.key" ;;
    forget) rm -f "${0%/*}/wifi/login.key"; echo OFF > /tmp/es-wifi/state ;;
    stop) echo OFF > /tmp/es-wifi/state ;;
esac
X
T=3500; I=""; NEXT=0
k() { for s in "$@"; do case $s in w*) T=$((T + ${s#w})) ;; s:*) I="$I$T:s:${s#s:};"; T=$((T + 60)) ;; *) I="$I$T:d:$s;$((T + 40)):u:$s;"; T=$((T + 80)) ;; esac; done; }
# types a text on the on-screen keyboard, from the place where the last letter was
SETS=("1234567890 qwertyuiop asdfghjkl- zxcvbnm._@" "1234567890 QWERTYUIOP ASDFGHJKL- ZXCVBNM._@" "!\"#\$%&'()* +,-./:;<=> ?@[\\]^_\`{| }~"); R=1; C=0; S=0
go() { while [ $R -lt $1 ]; do k down; R=$((R + 1)); L=$(len); [ $C -ge $L ] && C=$((L - 1)); done; while [ $R -gt $1 ]; do k up; R=$((R - 1)); L=$(len); [ $C -ge $L ] && C=$((L - 1)); done; while [ $C -lt $2 ]; do k right; C=$((C + 1)); done; while [ $C -gt $2 ]; do k left; C=$((C - 1)); done; }
len() { [ $R = 4 ] && { echo 4; return; }; set -f; A=(${SETS[$S]}); set +f; echo ${#A[$R]}; }
find_() { set -f; A=(${SETS[$S]}); set +f; for r in 0 1 2 3; do X=${A[$r]%%"$1"*}; [ "$X" != "${A[$r]}" ] && { echo "$r ${#X}"; return; }; done; }
type_() { for ((i = 0; i < ${#1}; i++)); do c=${1:i:1}; if [ "$c" = " " ]; then go 4 1; k a; continue; fi; while P=$(find_ "$c"); [ -z "$P" ]; do go 4 0; k a; S=$(((S + 1) % 3)); done; go $P; k a; done; }
PW='aZ9 _}~"x'; SECRET=$PW
k 1 w300; for n in $(seq ${DOWN:-7}); do k down; done; k w200 s:1menu a w400 s:2home a w2200 s:3nets up a w200 s:4open        # up from the first = the last, the open network: must be refused
{ k down a w300 s:5typing; type_ short; go 4 3; k a w200 s:6short; for n in 1 2 3 4 5; do k b; done; k w50; type_ "$PW"; k w100 s:7typed; go 4 3; k a w300 s:8keep down a w1200 s:9connected; }
I="$I$((T + 300)):q;"
timeout 55 bwrap --dev-bind / / --tmpfs /mnt --bind $D /mnt/usb0 --bind $W/tmp /tmp --dir /tmp/x --bind "$W/shots" /tmp/x --ro-bind "$INJ" /mnt/inj.so --ro-bind "$ES" /mnt/es --unshare-net --unshare-pid --proc /proc --chdir /mnt/usb0/pandory/es \
 --setenv HOME /mnt/usb0/pandory/es/home --setenv ES_DIR /mnt/usb0/pandory/es --setenv CARD /mnt/usb0 --setenv SDL_VIDEODRIVER offscreen --setenv SDL_AUDIODRIVER dummy --setenv LD_PRELOAD /mnt/inj.so --setenv INJ "$I" --setenv SHOTS /tmp/x \
 /mnt/es --no-splash --resolution ${Z%x*} ${Z#*x} --windowed > $W/es.log 2>&1; RC=$?
ok() { echo "ok    $1"; }; bad() { echo "FAIL  $1"; }
[ $RC = 0 ] && ok "ES ends with 0" || bad "ES ended with $RC"
[ "$(tr '\n' ',' < $D/calls 2>/dev/null)" = "scan,connect keep," ] && ok "wifi.sh: scan, then connect keep" || bad "wifi.sh got: $(tr '\n' ',' < $D/calls 2>/dev/null)"
[ "$(cat $D/stdin 2>/dev/null)" = "486f6d65204e6574
$PW" ] && ok "name and password arrive exactly" || bad "stdin: $(cat -A $D/stdin 2>/dev/null)"
[ "$(sort -n $D/fds 2>/dev/null | tail -n 1)" -le 4 ] 2>/dev/null && ok "nothing of ES is open in wifi.sh" || bad "open files: $(cat $D/fds)"
grep -qF -- "$SECRET" $D/cmdlines $W/es.log $W/tmp/es-wifi/* 2>/dev/null && bad "the password is in a log or command line" || ok "the password is in no log or command line"
N=$(grep -c '^es input: key' $W/es.log); [ "$N" -ge 5 ] && [ "$N" -le 12 ] && ok "es.log: $N presses before the page, none on it" || bad "es.log has $N presses"
rm -f "$D/stdin"; grep -rqF -- "$SECRET" $D $W/tmp 2>/dev/null && bad "the password is in a file" || ok "the password is in no file"
