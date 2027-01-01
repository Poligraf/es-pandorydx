#!/bin/bash
# net_menu_test.sh WORKDIR ES INJ.SO CASE: RETROACHIEVEMENTS, NETPLAY, NETWORK AT START and NETWORK FOLDER in the Start menu, with a stand-in for retroachievements.org (https, own
# certificate) in a closed network. CASE: login | wrong | badcert | off | netplay | atstart | share | look. ES = PC build, INJ.SO = tools/menutest/inj.c.
# The password must reach the server exactly and be in no file, log or command line; the token is only kept locked.
W=$1; ES=$(readlink -f "$2"); INJ=$(readlink -f "$3"); CASE=$4; HERE=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$W"; W=$(cd "$W" && pwd); D=$W/card; [ -e "$D" ] && { echo "$D exists"; exit 1; }
RES=${RESOURCES:-/opt/pandorydx/ports/es/build/stage79/t/es-pandory/pandory/es/resources}; E=$D/pandory/es; H=$E/home/.emulationstation
mkdir -p $D/pandory/retroarch $D/roms_fc $W/{shots,tmp,pki}; : > $D/pandory/retroarch/retroarch; cp -r $HERE/pandory/es $D/pandory/; cp -r $RES $E/; mkdir -p $H; cp $E/defaults/es_settings.cfg $E/defaults/es_input.cfg $H/; mkdir -p $E/drivers; : > $E/drivers/usbnet.ko
printf '#!/bin/sh\nexit 0\n' > $E/net.sh; echo x > "$D/roms_fc/Good Game.nes"; echo '<string name="StartupSystem" value="nes" />' >> $H/es_settings.cfg; : > $H/scraper.changed
echo '<?xml version="1.0"?><systemList><system><name>nes</name><fullname>NES</fullname><path>/mnt/usb0/roms_fc</path><extension>.nes</extension><command>true %ROM%</command><platform>nes</platform><theme>nes</theme></system></systemList>' > $H/es_systems.cfg
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -keyout $W/pki/k.pem -out $W/pki/c.pem -subj "/CN=retroachievements.org" -addext "subjectAltName=DNS:retroachievements.org" 2>/dev/null; [ $CASE = badcert ] || cp $W/pki/c.pem $E/cacert.pem
cat > $W/server.py <<'X'
import http.server, ssl, sys, urllib.parse
W = sys.argv[1]
class S(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self): open(W + '/asked', 'a').write('GET ' + self.path + '\n'); self.send_response(404); self.end_headers()
    def do_POST(self):
        b = self.rfile.read(int(self.headers['content-length'])).decode(); q = dict(urllib.parse.parse_qsl(b)); good = q == {'r': 'login2', 'u': 'Me_1', 'p': 'aB3#&x+%'}
        open(W + '/asked', 'a').write(f'{self.path} {"right" if good else "wrong"}\n')
        b = b'{"Success":true,"User":"Me_1","AvatarUrl":"x","Token":"TokTokTok1234567","Score":5}' if good else b'{"Success":false,"Status":401,"Code":"invalid_credentials"}'
        self.send_response(200 if good else 401); self.send_header('Content-Length', str(len(b))); self.end_headers(); self.wfile.write(b)
s = http.server.ThreadingHTTPServer(('127.0.0.1', 443), S); c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(W + '/pki/c.pem', W + '/pki/k.pem'); s.socket = c.wrap_socket(s.socket, server_side=True); s.serve_forever()
X
printf '127.0.0.1 localhost retroachievements.org\n' > $W/hosts; { grep -v '^Serial' /proc/cpuinfo; printf 'Serial\t\t: 1234567890abcdef\n'; } > $W/cpuinfo
T=3500; I=""; k() { for s in "$@"; do case $s in w*) T=$((T + ${s#w})) ;; s:*) I="$I$T:s:${s#s:};"; T=$((T + 60)) ;; *) I="$I$T:d:$s;$((T + 40)):u:$s;"; T=$((T + 80)) ;; esac; done; }
SETS=("1234567890 qwertyuiop asdfghjkl- zxcvbnm._@" "1234567890 QWERTYUIOP ASDFGHJKL- ZXCVBNM._@" "!\"#\$%&'()* +,-./:;<=> ?@[\\]^_\`{| }~")
len() { [ $R = 4 ] && { echo 4; return; }; set -f; A=(${SETS[$S]}); set +f; echo ${#A[$R]}; }
go() { while [ $R -lt $1 ]; do k down; R=$((R + 1)); L=$(len); [ $C -ge $L ] && C=$((L - 1)); done; while [ $R -gt $1 ]; do k up; R=$((R - 1)); L=$(len); [ $C -ge $L ] && C=$((L - 1)); done; while [ $C -lt $2 ]; do k right; C=$((C + 1)); done; while [ $C -gt $2 ]; do k left; C=$((C - 1)); done; }
find_() { set -f; A=(${SETS[$S]}); set +f; for r in 0 1 2 3; do X=${A[$r]%%"$1"*}; [ "$X" != "${A[$r]}" ] && { echo "$r ${#X}"; return; }; done; }
type_() { R=1; C=0; S=0; for ((i = 0; i < ${#1}; i++)); do c=${1:i:1}; while P=$(find_ "$c"); [ -z "$P" ]; do go 4 0; k a; S=$(((S + 1) % 3)); done; go $P; k a; done; go 4 3; k a w300; }

[ $CASE = share ] && { mkdir -p $E/share; : > $E/share/smbd; printf '#!/bin/sh\nPW=; [ "$1" = start ] && read -r PW; echo "$1 $PW" >> %s/calls; mkdir -p /tmp/es-share; if [ "$1" = start ]; then echo "OK 192.168.1.20" > /tmp/es-share/state; else rm -rf /tmp/es-share; fi\n' $W > $E/share.sh; }
menu() { k 1 w400; for n in $(seq $1); do k down; done; k w150 s:menu a w500; }      # the line of the Start menu, 0 = the first
RA=${RA:-6} NP=${NP:-7} AT=${AT:-9}
case $CASE in
look) k 1 w400 s:1; for n in $(seq 8); do k down; done; k w200 s:2; for n in $(seq 8); do k down; done; k w200 s:3 ;;
login|badcert|off) menu $RA; type_ Me_1; type_ 'aB3#&x+%'; k w1800 s:result a w300; [ $CASE = off ] && { menu $RA; k s:account a w400; } ;;
wrong) menu $RA; type_ Me_1; type_ wrongwrong; k w1800 s:result a w300 ;;
netplay) menu $NP; k right w100 right w200 s:home b w300; menu $NP; k s:again b w300 ;;
atstart) menu $AT; k right w200 s:ethernet b w300 ;;
share) menu 10; k s:ask a w1500 s:shared right right a w1500 s:newpw right a w500; menu 10; k s:off b w300 ;;
esac
I="$I$((T + 300)):q;"
timeout 55 bwrap --dev-bind / / --unshare-user --unshare-net --ro-bind $W/hosts /etc/hosts --unshare-pid --proc /proc --uid 0 --gid 0 --cap-add ALL --ro-bind $W/cpuinfo /proc/cpuinfo --tmpfs /mnt --bind $D /mnt/usb0 --bind $W/tmp /tmp --dir /tmp/x --bind $W/shots /tmp/x --bind $W $W --ro-bind "$INJ" /mnt/inj.so --ro-bind "$ES" /mnt/es --chdir /mnt/usb0/pandory/es \
 --setenv HOME /mnt/usb0/pandory/es/home --setenv ES_DIR /mnt/usb0/pandory/es --setenv CARD /mnt/usb0 --unsetenv ES_VIDEO_DIR --setenv SDL_VIDEODRIVER offscreen --setenv SDL_AUDIODRIVER dummy --setenv INJ "$I" --setenv SHOTS /tmp/x \
 /bin/sh -c "ip link set lo up; python3 -I $W/server.py $W > $W/server.log 2>&1 & sleep 1; LD_PRELOAD=/mnt/inj.so /mnt/es --no-splash --resolution 640 480 --windowed; echo \"exit \$?\"; /mnt/es --achievements > $W/config; echo \"config \$?\"; kill %1" > $W/es.log 2>&1
R=0; ok() { echo "ok    $CASE: $1"; }; bad() { echo "FAIL  $CASE: $1"; R=1; }; is() { [ "$2" = "$3" ] && ok "$1" || bad "$1: '$2', expected '$3'"; }
is "ES ends with 0" "$(sed -n 's/^exit //p' $W/es.log)" 0; PLAIN=$(grep -rlaF -e 'aB3#&x+%' -e 'aB3%23%26x' -e TokTokTok -e wrongwrong $D $W/es.log $W/tmp 2>/dev/null)
case $CASE in
login) is "the server got name and password exactly, once" "$(cat $W/asked)" "/dorequest.php right"; is "password and token in no file in plain" "$PLAIN" ""; is "only the owner can read the kept login" "$(stat -c %a $H/retroachievements.key 2>/dev/null)" 600; [ -e $H/achievements.on ] && ok "switched on" || bad "not on"
    is "the lines for RetroArch" "$(tr '\n' ' ' < $W/config)" 'cheevos_enable = "true" cheevos_username = "Me_1" cheevos_password = "" cheevos_token = "TokTokTok1234567" ' ;;
off) is "switched off: no lines for RetroArch" "$(cat $W/config)$(sed -n 's/^config //p' $W/es.log)" 1; [ -s $H/retroachievements.key ] && ok "the login is still kept" || bad "login lost" ;;
wrong) is "the server was asked" "$(cat $W/asked)" "/dorequest.php wrong"; is "nothing kept" "$(ls $H | grep -E 'retroach|achiev')" ""; is "the password in no file" "$PLAIN" "" ;;
badcert) is "a server with a wrong certificate gets nothing" "$(cat $W/asked 2>/dev/null)" ""; is "nothing kept" "$(ls $H | grep -E 'retroach|achiev')" "" ;;
netplay) is "the choice for ra.sh" "$(cat $E/netplay.txt 2>/dev/null)" home ;;
share) A=$(sed -n 's/^start //p' $W/calls | sed -n 1p); B=$(sed -n 's/^start //p' $W/calls | sed -n 2p); [ ${#A} = 10 ] && [ ${#B} = 10 ] && [ "$A" != "$B" ] && ok "a password of 10 letters, another one when asked for" || bad "passwords: '$A' '$B'"
    is "switched off at the end" "$(tail -n 1 $W/calls)" "stop "; is "the password in no file in plain" "$(grep -rlaF -e "$A" -e "$B" $D $W/es.log $W/tmp 2>/dev/null)" ""; [ -s $H/share.key ] && ok "kept locked" || bad "not kept" ;;
atstart) is "the choice for es.sh" "$(cat $E/netstart.txt 2>/dev/null)" ethernet ;;
esac; exit $R
