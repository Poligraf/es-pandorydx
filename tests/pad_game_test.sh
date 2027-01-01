#!/bin/bash
# pad_game_test.sh WORKDIR ES PADKEYS INJ.SO (tools/menutest/inj.c: cabinet keys for ES, which cannot read them itself when it draws off-screen): the whole way in a small real Linux (see padkeys_test.sh): es.sh, ES (PC build) and padkeys; a pretended pad chooses a game, and the game reads only the cabinet's buttons.
# Then the same game is chosen with a cabinet button: the pad must stay a pad.
W=$1; ES=$(readlink -f "$2"); P=$(readlink -f "$3"); INJ=$(readlink -f "$4"); HERE=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$W"; W=$(cd "$W" && pwd); D=$W/card; UML=/opt/pandorydx/ports/wifi/build/uml/linux-fat
RES=${RESOURCES:-/opt/pandorydx/ports/es/build/stage79/t/es-pandory/pandory/es/resources}
mkdir -p $D/pandory/mpv/libs $D/roms_pandory/{scripts,bios}; : > $D/pandory/mpv/libs/libavcodec.so.58; cp -r $HERE/pandory/es $D/pandory/; E=$D/pandory/es; cp -r $RES $E/; cp $ES $E/es.real; cp $P $E/padkeys
cat > $E/es <<X
#!/bin/sh
export SDL_VIDEODRIVER=offscreen SDL_AUDIODRIVER=dummy LD_LIBRARY_PATH=
[ -e /tmp/enc ] && export LD_PRELOAD=$INJ INJ="7000:d:ctrl;7100:u:ctrl;9000:d:ctrl;9100:u:ctrl;11000:d:ctrl;11100:u:ctrl;"
[ -e /tmp/cab ] && export LD_PRELOAD=$INJ INJ="7000:d:a;7100:u:a;9000:d:a;9100:u:a;11000:d:a;11100:u:a;"
exec ./es.real "\$@" --windowed
X
H=$E/home/.emulationstation; mkdir -p $H; cp $E/defaults/es_settings.cfg $E/defaults/es_input.cfg $H/; : > $H/scraper.changed; : > $E/nosound
for g in alpha beta; do printf '#!/bin/sh\npython3 %s/game.py\n' $W > $D/roms_pandory/scripts/$g.sh; done; 
grep -v '"StartupSystem"' $H/es_settings.cfg > $H/x; mv $H/x $H/es_settings.cfg; echo '<string name="StartupSystem" value="ports" />' >> $H/es_settings.cfg
sed -n '/^import/,/^def ok/p' "$HERE/tests/padkeys_test.sh" | sed 's/^W, P = .*/EV, ABS = 1, 3; SZ = struct.calcsize("llHHi")/' > $W/lib.py; printf 'EV, ABS = 1, 3; SZ = struct.calcsize("llHHi")\n' >> $W/lib.py
cat > $W/game.py <<X
import sys; sys.path.insert(0, '$W')
from lib import *
g = node('gpio-keys'); open('/tmp/game', 'w').close(); got(g); time.sleep(3); f = open('/tmp/r', 'w'); f.write(repr(got(g))); f.close(); os.rename('/tmp/r', '/tmp/result')
X
chmod -R 755 $D
cat > $W/play.py <<X
import sys; sys.path.insert(0, '$W')
from lib import *
CAB = [2, 3, 10, 11, 16, 18, 19, 23, 24, 25, 30, 32, 33, 34, 35, 36, 37, 38, 46, 48, 49, 50] + list(range(102, 110))
cab = dev('gpio-keys', CAB); pad = dev('Generic X-Box pad', [304, 305, 307, 308, 310, 311, 314, 315, 316, 317, 318], [(0, -32768, 32767), (1, -32768, 32767), (2, 0, 255), (3, -32768, 32767), (4, -32768, 32767), (5, 0, 255), (16, -1, 1), (17, -1, 1)])
env = dict(os.environ, ES_CARD='/mnt/usb0', ES_AUDIODRIVER='dummy', ES_RES='640 480')
if sys.argv[1] == 'cab': open('/tmp/cab', 'w').close()
s = subprocess.Popen(['sh', '/mnt/usb0/pandory/es/es.sh'], env=env, stdout=open('/tmp/es.out', 'w'), stderr=subprocess.STDOUT)
def up():
    for _ in range(50):
        time.sleep(.2)
        if os.path.exists('/mnt/usb0/pandory/es/es.pid'): time.sleep(4); return True
def play(f, btn, what, expect):
    for x in ('/tmp/game', '/tmp/result'):
        if os.path.exists(x): os.unlink(x)
    if not up(): ok(what + ': ES is up', False); sys.exit(1)
    for t in range(4):      # the console's page, its list, the game
        ev(f, EV, btn, 1); time.sleep(.1); ev(f, EV, btn, 0); time.sleep(1.2)
        if os.path.exists('/mnt/usb0/pandory/es/pending') or os.path.exists('/tmp/game'): break
    for _ in range(100):
        if os.path.exists('/tmp/game'): break
        time.sleep(.2)
    ok(what + ': the game starts', os.path.exists('/tmp/game')); time.sleep(.4)
    ev(pad, EV, 304, 1); ev(pad, EV, 304, 0); ev(pad, ABS, 16, 1); ev(pad, ABS, 16, 0)
    for _ in range(20):
        if os.path.exists('/tmp/result'): break
        time.sleep(.25)
    ok(what, open('/tmp/result').read() if os.path.exists('/tmp/result') else 'nothing', repr(expect))
if sys.argv[1] == 'enc': open('/tmp/enc', 'w').close(); enc = dev('I-PAC 2', list(range(1, 89)) + [97, 100] + list(range(102, 110)), product=7)
if sys.argv[1] in ('setup', 'two'):
    TWO = sys.argv[1] == 'two'
    fcntl.ioctl(pad, 0x5502); os.close(pad); CFG = '/mnt/usb0/pandory/es/home/.emulationstation/es_input.cfg'
    pad = dev('Nobody knows this', list(range(288, 304)) + list(range(704, 720)), [(0, 0, 255), (1, 0, 255)], 9); ev(pad, ABS, 0, 128); ev(pad, ABS, 1, 128); up(); time.sleep(3)
    def tap(c): ev(pad, EV, c, 1); time.sleep(.15); ev(pad, EV, c, 0); time.sleep(.25)
    def way(a, v): ev(pad, ABS, a, v); time.sleep(.15); ev(pad, ABS, a, 128); time.sleep(.25)
    tap(705); time.sleep(.6)                                   # its first button opens the setup
    way(1, 0); way(1, 255); way(0, 0); way(0, 255)
    for c in (705, 704, 707, 706, 708, 303, 711, 710): tap(c)   # buttons 1-6, Start, Select
    tap(705); time.sleep(1); ok('the setup is saved', open(CFG).read().count('deviceName="Nobody knows this"') == 1)
    tap(713); tap(714); log = lambda: open('/mnt/usb0/pandory/es/es.log').read().count('setup opened'); ok('a tap on a button that is not set up opens nothing', log(), 1)
    ev(pad, EV, 713, 1); time.sleep(1.4); ev(pad, EV, 713, 0); time.sleep(.6); ok('... holding it opens the setup for another pad', log(), 2); way(1, 0); way(1, 255); way(0, 0); way(0, 255)      # another pad on the same adapter: its own buttons, the same directions
    for c in (713, 714, 715): tap(c)
    for c in range(5): ev(pad, EV, 716, 1); time.sleep(1.3); ev(pad, EV, 716, 0); time.sleep(.2)      # it has three buttons: the others are skipped
    if TWO: way(0, 255)      # SAVE AS PLAYER 2
    N2 = 'p2' if TWO else '2'; tap(713); time.sleep(1); ok('the second one is saved' + (' as player 2' if TWO else '') + ', the first one kept', [open(CFG).read().count(x) for x in ('name="a"', f'name="a#{N2}"', f'name="up#{N2}"', f'name="x#{N2}"', f'name="y#{N2}"', f'name="start#{N2}"', '#2"')], [2, 1, 1, 1, 0, 0, 0 if TWO else 7])
    print('LOG ' + open(CFG).read().replace('\n', '\nLOG '))
    for x in ('/tmp/game', '/tmp/result'):
        if os.path.exists(x): os.unlink(x)
    for t in range(4):
        tap(705); time.sleep(1.2)
        if os.path.exists('/mnt/usb0/pandory/es/pending') or os.path.exists('/tmp/game'): break
    for _ in range(100):
        if os.path.exists('/tmp/game'): break
        time.sleep(.2)
    ok('the pad that was set up starts a game', os.path.exists('/tmp/game')); time.sleep(.4); tap(705); tap(303); tap(715); ev(pad, ABS, 0, 255); ev(pad, ABS, 0, 128)
    for _ in range(20):
        if os.path.exists('/tmp/result'): break
        time.sleep(.25)
    ok('the game gets the buttons as they were set up', open('/tmp/result').read() if os.path.exists('/tmp/result') else 'nothing', repr([(30, 1), (30, 0), (33, 1), (33, 0)] + ([(50, 1), (50, 0), (106, 1), (107, 1), (106, 0), (107, 0)] if TWO else [(46, 1), (46, 0), (106, 1), (106, 0)])))
elif sys.argv[1] == 'enc':
    up(); [time.sleep(.2) for _ in range(150) if not os.path.exists('/tmp/game')]; ok('an encoder (Ctrl) chooses a game', os.path.exists('/tmp/game')); time.sleep(.4)
    for c in (29, 30): ev(enc, EV, c, 1); ev(enc, EV, c, 0)
    [time.sleep(.25) for _ in range(20) if not os.path.exists('/tmp/result')]
    ok('... and the game gets its keys as the buttons of both players', open('/tmp/result').read() if os.path.exists('/tmp/result') else 'nothing', repr([(30, 1), (30, 0), (37, 1), (37, 0)]))
elif sys.argv[1] == 'pad': play(pad, 304, "chosen with the pad: the pad presses the cabinet's buttons", [(30, 1), (30, 0), (106, 1), (106, 0)])
else: play(pad, 310, "chosen with a cabinet button: the pad stays a pad", [])
ok('END', True)
X
cat > $W/init.sh <<X
#!/bin/bash
[ -n "\$1" ] || set -- "\$WHO"; export PATH=/usr/bin:/usr/sbin; mount -t proc proc /proc; mount -t sysfs sys /sys; mount -t devtmpfs d /dev; mount -t tmpfs t /tmp; mount -t tmpfs r /run; mount -t tmpfs m /mnt; mkdir /mnt/usb0; mount -t tmpfs c /mnt/usb0; cp -a $D/. /mnt/usb0/
mkdir /tmp/bin; printf '#!/bin/sh\\necho "  : values=3"\\n' > /tmp/bin/amixer; chmod 755 /tmp/bin/amixer; PATH=/tmp/bin:\$PATH python3 $W/play.py \$1 2>&1; sed 's/^/LOG /' /mnt/usb0/pandory/es/es.log /tmp/es.out; sed 's/^/LAUNCH /' /mnt/usb0/pandory/es/launch.log; echo o > /proc/sysrq-trigger; sleep 5
X
chmod 755 $W/init.sh
for w in pad cab setup two enc; do timeout 58 $UML mem=600M root=/dev/root rootfstype=hostfs rootflags=/ ro init=$W/init.sh WHO=$w con=null con0=fd:0,fd:1 quiet < /dev/null > $W/$w.txt 2>&1 & done; wait
R=0; for w in pad cab setup two enc; do grep -E "RESULT|Traceback|Error:" $W/$w.txt | sed 's/^RESULT //'; grep -q "RESULT ok .*END" $W/$w.txt && ! grep -qE "RESULT FAIL|Traceback" $W/$w.txt || R=1; done; exit $R
