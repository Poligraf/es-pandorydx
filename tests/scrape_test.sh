#!/bin/bash
# scrape_test.sh WORKDIR ES INJ.SO CASE: the scraper with a stand-in ScreenScraper (https, own certificate) in a closed network. CASE: account | badaccount | videos | onlyvideos | onlypictures | badvideo | full | badcert
# ES = PC build, INJ.SO = tools/menutest/inj.c. The account must be in no log, settings or plain file; a video is whole or not there at all.
W=$1; ES=$(readlink -f "$2"); INJ=$(readlink -f "$3"); CASE=$4; HERE=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$W"; W=$(cd "$W" && pwd); D=$W/card; [ -e "$D" ] && { echo "$D exists"; exit 1; }
RES=${RESOURCES:-/opt/pandorydx/ports/es/build/stage79/t/es-pandory/pandory/es/resources}; E=$D/pandory/es; H=$E/home/.emulationstation
mkdir -p $D/pandory $D/roms_fc $W/{shots,tmp,pki}; cp -r $HERE/pandory/es $D/pandory/; cp -r $RES $E/; mkdir -p $H; cp $E/defaults/es_settings.cfg $E/defaults/es_input.cfg $H/; rm -rf $E/drivers
echo x > "$D/roms_fc/Good Game.nes"; echo x > "$D/roms_fc/Unknown.nes"; echo '<string name="StartupSystem" value="nes" />' >> $H/es_settings.cfg
echo '<?xml version="1.0"?><systemList><system><name>nes</name><fullname>NES</fullname><path>/mnt/usb0/roms_fc</path><extension>.nes</extension><command>true %ROM%</command><platform>nes</platform><theme>nes</theme></system></systemList>' > $H/es_systems.cfg
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -keyout $W/pki/k.pem -out $W/pki/c.pem -subj "/CN=www.screenscraper.fr" -addext "subjectAltName=DNS:www.screenscraper.fr,DNS:neoclone.screenscraper.fr" 2>/dev/null; [ $CASE = badcert ] || cp $W/pki/c.pem $E/cacert.pem
cat > $W/server.py <<'X'
import http.server, ssl, sys, urllib.parse
W, CASE = sys.argv[1:3]
class S(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def out(self, code, body, kind='text/xml', length=None):
        self.send_response(code); self.send_header('Content-Type', kind); self.send_header('Content-Length', str(length or len(body))); self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        p = urllib.parse.urlparse(self.path); q = dict(urllib.parse.parse_qsl(p.query)); open(W + '/asked', 'a').write(p.path.split('/')[-1] + ' ' + ' '.join(f'{k}={q[k]}' for k in ('romnom', 'ssid', 'sspassword', 'maxwidth', 'maxheight') if k in q) + '\n')
        if 'ssuserInfos' in p.path: return self.out(200, b'<Data><ssuser><id>x</id><maxrequestsperday>20000</maxrequestsperday></ssuser></Data>') if q.get('ssid') == 'Me_1' and q.get('sspassword') == 'aB3#&x' else self.out(403, b'Erreur de login')
        if 'jeuInfos' in p.path:
            if q.get('romnom') != 'Good Game.nes': return self.out(404, b'Erreur : Rom/Iso/Dossier non trouvee !')
            b = 'https://neoclone.screenscraper.fr/api2/'
            return self.out(200, f'<Data><jeu id="1"><noms><nom region="wor">The Good Game</nom></noms><medias><media type="box-2D" region="wor" format="png">{b}mediaJeu.php?a=1</media><media type="video" format="mp4" size="5000000">{b}mediaVideoJeu.php?big=1</media><media type="video-normalized" format="mp4" size="300000">{b}mediaVideoJeu.php?a=1</media></medias></jeu></Data>'.replace('&', '&amp;').encode())
        if 'mediaJeu' in p.path: return self.out(200, open(W + '/pic.png', 'rb').read(), 'image/png')
        v = b'\0\0\0\x20ftypisom' + b'v' * 300000
        if CASE == 'badvideo': return self.out(200, b'NOMEDIA ' * 300)
        if CASE == 'cutvideo': return self.out(200, v, 'video/mp4', len(v) + 500000)
        self.out(200, v, 'video/mp4')
s = http.server.ThreadingHTTPServer(('127.0.0.1', 443), S); c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(W + '/pki/c.pem', W + '/pki/k.pem'); s.socket = c.wrap_socket(s.socket, server_side=True); s.serve_forever()
X
magick -size 300x400 xc:red $W/pic.png 2>/dev/null || convert -size 300x400 xc:red $W/pic.png; printf '127.0.0.1 localhost www.screenscraper.fr neoclone.screenscraper.fr\n' > $W/hosts; { cat /proc/cpuinfo; printf 'Serial\t\t: 1234567890abcdef\n'; } > $W/cpuinfo
T=3500; I=""; k() { for s in "$@"; do case $s in w*) T=$((T + ${s#w})) ;; s:*) I="$I$T:s:${s#s:};"; T=$((T + 60)) ;; *) I="$I$T:d:$s;$((T + 40)):u:$s;"; T=$((T + 80)) ;; esac; done; }
SETS=("1234567890 qwertyuiop asdfghjkl- zxcvbnm._@" "1234567890 QWERTYUIOP ASDFGHJKL- ZXCVBNM._@" "!\"#\$%&'()* +,-./:;<=> ?@[\\]^_\`{| }~")
len() { [ $R = 4 ] && { echo 4; return; }; set -f; A=(${SETS[$S]}); set +f; echo ${#A[$R]}; }
go() { while [ $R -lt $1 ]; do k down; R=$((R + 1)); L=$(len); [ $C -ge $L ] && C=$((L - 1)); done; while [ $R -gt $1 ]; do k up; R=$((R - 1)); L=$(len); [ $C -ge $L ] && C=$((L - 1)); done; while [ $C -lt $2 ]; do k right; C=$((C + 1)); done; while [ $C -gt $2 ]; do k left; C=$((C - 1)); done; }
find_() { set -f; A=(${SETS[$S]}); set +f; for r in 0 1 2 3; do X=${A[$r]%%"$1"*}; [ "$X" != "${A[$r]}" ] && { echo "$r ${#X}"; return; }; done; }
type_() { R=1; C=0; S=0; for ((i = 0; i < ${#1}; i++)); do c=${1:i:1}; while P=$(find_ "$c"); [ -z "$P" ]; do go 4 0; k a; S=$(((S + 1) % 3)); done; go $P; k a; done; go 4 3; k a w300; }
k 1 w300; for n in $(seq ${DOWN:-5}); do k down; done; k a w400 s:1scraper
ACC=${ACC:-2}; NOW=${NOW:-4}      # the places of SCREENSCRAPER ACCOUNT and SCRAPE NOW in the menu (0 = the first line)
if [ $CASE = onlyvideos ]; then mkdir -p $H/gamelists/nes $H/downloaded_images/nes; cp $W/pic.png $H/downloaded_images/nes/mine.png
    echo '<?xml version="1.0"?><gameList><game><path>./Good Game.nes</path><name>Old name</name><image>~/.emulationstation/downloaded_images/nes/mine.png</image><favorite>true</favorite><playcount>7</playcount></game></gameList>' > $H/gamelists/nes/gamelist.xml; fi
case $CASE in
onlyvideos|onlypictures) k down down down right w200; [ $CASE = onlyvideos ] && k right w200; k s:2choice down a w500 s:2now down down down a w2500 s:3search w3500 s:4done a w800 a w300 ;;      # in the menu: DOWNLOAD
account|badaccount) for n in $(seq $ACC); do k down; done; k a w400; type_ "${LIVE_NAME:-Me_1}"; if [ $CASE = account ]; then type_ "${LIVE_PW:-aB3#&x}"; else type_ wrong; fi; k w1800 s:2result a w300 ;;
*) for n in $(seq $NOW); do k down; done; k a w500 s:2now down down down a w2500 s:3search w${LONG:-3500} s:4done a w800 a w300 ;;
esac
I="$I$((T + 300)):q;"; NET=(--unshare-net --ro-bind $W/hosts /etc/hosts); [ -n "$LIVE" ] && { NET=(); cp $HERE/pandory/es/cacert.pem $E/; [ -n "$GAME" ] && echo x > "$D/roms_fc/$GAME"; }      # LIVE=1: the real server
FULL=(); [ $CASE = full ] && FULL=(--size 60000000 --tmpfs /mnt/usb0/movies); mkdir -p $W/empty
timeout 55 bwrap --dev-bind / / --unshare-user "${NET[@]}" --unshare-pid --proc /proc --uid 0 --gid 0 --cap-add ALL --ro-bind $W/cpuinfo /proc/cpuinfo --tmpfs /mnt --bind $D /mnt/usb0 "${FULL[@]}" --bind $W/tmp /tmp --dir /tmp/x --bind $W/shots /tmp/x --bind $W $W --ro-bind "$INJ" /mnt/inj.so --ro-bind "$ES" /mnt/es --chdir /mnt/usb0/pandory/es \
 --setenv HOME /mnt/usb0/pandory/es/home --setenv ES_DIR /mnt/usb0/pandory/es --setenv CARD /mnt/usb0 --unsetenv ES_VIDEO_DIR --setenv SDL_VIDEODRIVER offscreen --setenv SDL_AUDIODRIVER dummy --setenv INJ "$I" --setenv SHOTS /tmp/x \
 /bin/sh -c "ip link set lo up; python3 -I $W/server.py $W $CASE > $W/server.log 2>&1 & sleep 1; LD_PRELOAD=/mnt/inj.so /mnt/es --no-splash --resolution 640 480 --windowed; echo \"exit \$?\"; ls -la /mnt/usb0/movies /mnt/usb0/pandory/es/home/.emulationstation/downloaded_images/nes; kill %1" > $W/es.log 2>&1
R=0; ok() { echo "ok    $CASE: $1"; }; bad() { echo "FAIL  $CASE: $1"; R=1; }; is() { [ "$2" = "$3" ] && ok "$1" || bad "$1: '$2', expected '$3'"; }; has() { grep -q -- "$2" "$3" 2>/dev/null && ok "$1" || bad "$1"; }
has "ES ends with 0" "^exit 0" $W/es.log; V="$D/movies/Good Game.mp4"; G=$H/gamelists/nes/gamelist.xml
case $CASE in
account) has "the server is asked with the account" "ssuserInfos.php ssid=Me_1 sspassword=aB3#&x" $W/asked; [ -s $H/screenscraper.key ] && ok "kept" || bad "not kept"; is "only the owner can read it" "$(stat -c %a $H/screenscraper.key 2>/dev/null)" 600
    is "password and name in no file in plain" "$(grep -rlaF -e 'aB3#&x' -e 'aB3%23%26x' -e Me_1 $D $W/es.log $W/tmp 2>/dev/null)" "" ;;
badaccount) has "the server is asked" "ssuserInfos" $W/asked; [ -e $H/screenscraper.key ] && bad "kept all the same" || ok "a wrong one is not kept" ;;
videos) is "the video is there, whole" "$(stat -c %s "$V" 2>/dev/null)" 300012; has "the normalized one was taken" "^mediaVideoJeu.php $" $W/asked; has "the picture in the right size" "mediaJeu.php maxwidth=400" $W/asked; has "name and picture are kept" "The Good Game" $G; has "picture in the list" "<image>" $G; has "ES knows the new video at once" "Good Game.nes: found as .*picture yes, video yes" $W/es.log; is "nothing half done is left" "$(ls $D/movies | grep -c part)" 0; has "no account: none is sent" "jeuInfos.php romnom=Good Game.nes$" $W/asked ;;
onlyvideos) is "the video is there, whole" "$(stat -c %s "$V" 2>/dev/null)" 300012; is "no picture is asked for" "$(grep -c mediaJeu.php $W/asked)" 0; has "the game's own picture stays" "nes/mine.png" $G; has "the favorite mark stays" "<favorite>true" $G; has "the play count stays" "<playcount>7" $G
    has "the name is the found one" "The Good Game" $G; has "the choice is kept" '"ScrapeImages" value="false"' $H/es_settings.cfg; is "asked about games without a video only" "$(grep -c jeuInfos $W/asked)" 2 ;;
onlypictures) is "no video" "$(ls $D/movies 2>/dev/null)" ""; is "no video is asked for" "$(grep -c mediaVideoJeu $W/asked)" 0; has "the picture is there" "<image>" $G ;;
badvideo|cutvideo) is "no video file" "$(ls $D/movies 2>/dev/null)" ""; has "the game is kept all the same" "The Good Game" $G ;;
full) grep -q "Good Game.mp4" $W/es.log && grep -q "^-.*Good Game.mp4" $W/es.log && bad "written to a full card" || ok "nothing on the full card"; has "says so in the log" "the card is full" $W/es.log ;;
badcert) is "a server with a wrong certificate gets no question" "$(cat $W/asked 2>/dev/null)" "" ;;
esac; exit $R
