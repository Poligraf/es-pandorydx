#!/bin/bash
# padkeys_test.sh WORKDIR PADKEYS: the pad helper (PC build) in a small real Linux (ports/wifi/build/uml/linux-fat: UINPUT, EVDEV) with a pretended cabinet (gpio-keys), XInput pads and a plain USB pad.
# A "game" reads gpio-keys only; another one reads the pad itself and must not see it while it is a player's.
W=$1; P=$(readlink -f "$2"); mkdir -p "$W"; W=$(cd "$W" && pwd); UML=/opt/pandorydx/ports/wifi/build/uml/linux-fat
cat > $W/t.py <<'X'
import ctypes, fcntl, os, signal, struct, subprocess, sys, time, select
W, P = sys.argv[1:3]; EV, ABS = 1, 3; SZ = struct.calcsize('llHHi')
def dev(name, keys, axes=(), product=1):
    f = os.open('/dev/uinput', os.O_RDWR); io = lambda r, v: fcntl.ioctl(f, r, v)
    io(0x40045564, EV); [io(0x40045565, k) for k in keys]
    mx, mn = [0] * 64, [0] * 64
    if axes: io(0x40045564, ABS)
    for c, lo, hi in axes: io(0x40045567, c); mn[c], mx[c] = lo, hi
    os.write(f, struct.pack('80sHHHHi', name.encode(), 3, 1, product, 1, 0) + struct.pack('64i64i64i64i', *mx, *mn, *[0] * 128)); io(0x5501, 0); time.sleep(.3); return f
def ev(f, t, c, v): os.write(f, struct.pack('llHHi', 0, 0, t, c, v) + struct.pack('llHHi', 0, 0, 0, 0, 0)); time.sleep(.03)
def node(name):
    for n in range(32):
        try:
            fd = os.open(f'/dev/input/event{n}', os.O_RDONLY | os.O_NONBLOCK); b = bytearray(80); fcntl.ioctl(fd, 0x80504506, b)
            if b.split(b'\0')[0].decode() == name: return fd
            os.close(fd)
        except OSError: pass
def got(fd):
    time.sleep(.12); out = []
    while select.select([fd], [], [], 0)[0]:
        b = os.read(fd, SZ * 64)
        for i in range(0, len(b), SZ):
            t, c, v = struct.unpack('llHHi', b[i:i + SZ])[2:]
            if t == EV: out.append((c, v))
            elif t == ABS: out.append(('a%d' % c, v))
    return out
def ok(what, a, b=None): print('RESULT', 'ok   ' if (a == b if b is not None else a) else 'FAIL ', what, '' if b is None or a == b else f'{a} expected {b}', flush=True)
CAB = [2, 3, 10, 11, 16, 18, 19, 23, 24, 25, 30, 32, 33, 34, 35, 36, 37, 38, 46, 48, 49, 50] + list(range(102, 110))
XB = [304, 305, 307, 308, 310, 311, 314, 315, 316, 317, 318]; XA = [(0, -32768, 32767), (1, -32768, 32767), (2, 0, 255), (5, 0, 255), (16, -1, 1), (17, -1, 1)]
cab = dev('gpio-keys', CAB); pad = dev('Generic X-Box pad', XB, XA); game = node('gpio-keys'); own = node('Generic X-Box pad')
# USB folder of an 8BitDo pad nobody drives, one that has a driver, a Wi-Fi stick
U = W + '/usb'; subprocess.run(['rm', '-rf', U])
for d, v, p, c, s, r, drv in (('1-1', '2dc8', '310a', 'ff', '5d', '01', 0), ('1-2', '045e', '028e', 'ff', '5d', '01', 1), ('1-3', '2001', '330d', 'ff', 'ff', 'ff', 0), ('1-4', '045e', '0b12', 'ff', '47', 'd0', 0), ('1-5', '045e', '02ea', 'ff', '47', 'd0', 1), ('1-6', '045e', '02ea', 'ff', '47', 'd0', 1)):
    i = f'{U}/devices/{d}:1.0'; os.makedirs(i); os.makedirs(f'{U}/devices/{d}')
    for n, x in (('bInterfaceClass', c), ('bInterfaceSubClass', s), ('bInterfaceProtocol', r)): open(f'{i}/{n}', 'w').write(x + '\n')
    open(f'{U}/devices/{d}/idVendor', 'w').write(v + '\n'); open(f'{U}/devices/{d}/idProduct', 'w').write(p + '\n')
    for n, x in (('busnum', '1'), ('devnum', d[-1] + '0')): open(f'{U}/devices/{d}/{n}', 'w').write(x + '\n')
    open(i + '/bInterfaceNumber', 'w').write('00\n'); [os.mkdir(f'{i}/{x}') for x in ('ep_02', 'ep_82')]; os.makedirs(W + '/bus/001', exist_ok=True); open(f'{W}/bus/001/{int(d[-1] + "0"):03d}', 'w')
    if drv: os.mkdir(i + '/driver')
os.makedirs(U + '/drivers/xpad'); os.mkfifo(U + '/drivers/xpad/new_id'); ids = os.open(U + '/drivers/xpad/new_id', os.O_RDWR | os.O_NONBLOCK)
open(W + '/ids', 'w').write('rubbish\n1234:abcd\n'); log = open(W + '/padkeys.log', 'w'); h = subprocess.Popen([P, '/tmp/pid'], stderr=log, env=dict(os.environ, PADKEYS_USB=U, PADKEYS_BUS=W + '/bus', PADKEYS_DB=W + '/db', PADKEYS_CFG=W + '/cfg', PADKEYS_IDS=W + '/ids', PADKEYS_HOW=W + '/how', LD_PRELOAD=sys.argv[3], USBLOG=W + '/usblog')); time.sleep(1)
ok('unknown XInput pads are given to the driver, nothing else is', sorted(os.read(ids, 200).decode().split('\n')[:-1]), ['045e 0b12 ff', '1234 abcd ff', '2dc8 310a ff', '2dc8 310b ff']); ok('... and the new ones are remembered', sorted(open(W + '/ids').read().split()), ['045e:0b12', '1234:abcd', '2dc8:310a', 'rubbish']); calls = open(W + '/usblog').read().split('\n'); want_ = lambda n, extra: [f'{n} disconnect 0', f'{n} claim 0', f'{n} send ep 2: 05 20 00 01 00'] + extra + [f'{n} release 0', f'{n} connect 0']
for n, what, extra in (('040', 'Series pad', []), ('050', 'One S pad', ['050 send ep 2: 05 20 01 0f 06'])): ok(f'{what}: taken, woken up, given back, once', [c for c in calls if c.startswith(n)], want_(n, extra))
ok('360 pads and other sticks are left alone', [c for c in calls if c[:3] in ('010', '020', '030')], [])
ok('its pid file', open('/tmp/pid').read().strip(), str(h.pid))
ev(pad, EV, 304, 1); ev(pad, EV, 304, 0); ok('in ES: no cabinet button is pressed', got(game), []); ok('in ES: the pad is free', len(got(own)) == 2)
on = lambda: (h.send_signal(signal.SIGUSR1), time.sleep(.2)); off = lambda: (h.send_signal(signal.SIGUSR2), time.sleep(.2))
on(); M = {304: 30, 305: 48, 307: 46, 308: 32, 310: 18, 311: 33, 315: 2, 314: 23}
for a, b in M.items(): ev(pad, EV, a, 1); ev(pad, EV, a, 0); ok(f'player 1: pad {a} = key {b}', got(game), [(b, 1), (b, 0)])
ev(pad, EV, 316, 1); ev(pad, EV, 316, 0); time.sleep(.6); ok('the middle button = Start 1 + Start 2 (menu)', got(game), [(2, 1), (3, 1), (3, 0), (2, 0)])
ev(pad, EV, 315, 1); ev(pad, EV, 314, 1); time.sleep(.6); ok('Start, then Back = Start 1 stays down, and Start 2 (menu)', got(game), [(2, 1), (3, 1), (3, 0), (2, 0)])
ev(pad, EV, 314, 0); ev(pad, EV, 314, 1); ev(pad, EV, 314, 0); ev(pad, EV, 315, 0); ok('... once, and nothing more until all is let go', got(game), [])
ev(pad, EV, 314, 1); ev(pad, EV, 315, 1); time.sleep(.6); ok('Back, then Start: the menu too', got(game), [(23, 1), (23, 0), (2, 1), (3, 1), (3, 0), (2, 0)]); ev(pad, EV, 315, 0); ev(pad, EV, 314, 0)
QUIT = [(23, 1), (32, 1), (23, 0), (32, 0), (2, 1), (32, 1), (32, 0), (2, 0)]
ev(pad, EV, 314, 1); ev(pad, EV, 308, 1); time.sleep(.8); k = got(game); ok('Back, then button 4 = Select + button 4, then Start + button 4 (quit)', (k[:2], sorted(k[2:4]), k[4:]), (QUIT[:2], [(23, 0), (32, 0)], QUIT[4:])); ev(pad, EV, 308, 0); ev(pad, EV, 308, 1); ok('... once', got(game), []); ev(pad, EV, 308, 0); ev(pad, EV, 314, 0)
ev(pad, EV, 308, 1); ev(pad, EV, 314, 1); time.sleep(.9); k = got(game); ok('button 4, then Back: Select is down first there too', (k[0], sorted(k[1:3]), k[3], k[-4:]), ((32, 1), [(23, 1), (32, 0)], (32, 1), QUIT[4:])); ev(pad, EV, 314, 0); ev(pad, EV, 308, 0)
ev(pad, EV, 314, 1); ev(pad, EV, 308, 1); off(); time.sleep(.6); k = got(game); ok('a game that is over after Select + button 4 gets no Start', (k[:2], sorted(k[2:])), (QUIT[:2], [(23, 0), (32, 0)])); ev(pad, EV, 308, 0); ev(pad, EV, 314, 0); on(); got(game); got(own)
ev(pad, EV, 304, 1); ev(pad, EV, 304, 0); ok('... and the buttons count again', got(game), [(30, 1), (30, 0)])
for c, v, k in ((17, -1, 103), (17, 1, 108), (16, -1, 105), (16, 1, 106), (1, -32768, 103), (1, 32767, 108), (0, -32768, 105), (0, 32767, 106)):
    ev(pad, ABS, c, v); ev(pad, ABS, c, 0); ok(f'player 1: axis {c} at {v} = key {k}', got(game), [(k, 1), (k, 0)])
ev(pad, ABS, 0, 9000); ev(pad, ABS, 0, 0); ok('a stick that is a little off does nothing', got(game), [])
ev(pad, ABS, 16, -1); ev(pad, ABS, 0, -32768); ev(pad, ABS, 16, 0); ok('cross and stick together: one press, held until both are free', got(game), [(105, 1)]); ev(pad, ABS, 0, 0); ok('... then let go', got(game), [(105, 0)])
ev(pad, ABS, 16, -1); ev(pad, ABS, 17, 1); ok('diagonal', got(game), [(105, 1), (108, 1)]); ev(pad, ABS, 16, 0); ev(pad, ABS, 17, 0); got(game)
ok('the game does not see the pad itself', got(own), [])
two = dev('USB Gamepad', list(range(288, 298)), [(0, 0, 255), (1, 0, 255)]); ev(two, ABS, 0, 128); ev(two, ABS, 1, 128); time.sleep(2.6); got(game)      # plugged in during the game: player 2
for a, b in {288: 37, 289: 38, 290: 50, 291: 49, 292: 24, 293: 25, 296: 10, 297: 3}.items(): ev(two, EV, a, 1); ev(two, EV, a, 0); ok(f'player 2: button {a - 287} = key {b}', got(game), [(b, 1), (b, 0)])
for c, v, k in ((1, 0, 104), (1, 255, 109), (0, 0, 102), (0, 255, 107)): ev(two, ABS, c, v); ev(two, ABS, c, 128); ok(f'player 2: axis {c} at {v} = key {k}', got(game), [(k, 1), (k, 0)])
ev(cab, EV, 30, 1); ev(cab, EV, 30, 0); ok("the cabinet's own buttons still work", got(game), [(30, 1), (30, 0)])
ev(pad, EV, 304, 1); got(game); off(); ok('back in ES: nothing stays pressed', got(game), [(30, 0)]); ev(pad, EV, 304, 0); got(own)
ev(pad, EV, 305, 1); ev(pad, EV, 305, 0); ok('back in ES: the pad is free again', len(got(own)) == 2); ok('... and presses no cabinet button', got(game), [])
ev(two, EV, 288, 1); ev(two, EV, 288, 0); on(); ev(two, EV, 288, 1); ev(two, EV, 288, 0); ok('the pad that was used last in ES is player 1', got(game), [(30, 1), (30, 0)]); off(); got(game)
ev(pad, EV, 315, 1); on(); ok('Start held while the game starts reaches it (GAME OPTIONS)', got(game), [(2, 1)]); ev(pad, EV, 315, 0); ok('... and is let go', got(game), [(2, 0)])
ev(pad, EV, 304, 1); got(game); fcntl.ioctl(pad, 0x5502); os.close(pad); time.sleep(.3); ok('pad pulled out with a button held: let go', got(game), [(30, 0)])
ADAPT = [272, 273] + list(range(304, 336)); off(); got(game); ada = dev('Old controller adapter', ADAPT, [(0, 0, 255), (1, 0, 255)], 2); ev(ada, ABS, 0, 128); ev(ada, ABS, 1, 128); time.sleep(2.6)
G = '03000000010000000200000001000000'; db = open(W + '/db', 'w'); db.write(f'{G},Other system,a:b0,platform:Windows,\n{G},Old adapter,a:b5,b:b4,x:b7,y:b6,leftshoulder:b8,rightshoulder:b9,back:b10,start:b11,guide:b12,dpup:-a1,dpdown:+a1,leftx:a0,platform:Linux,\n'); db.close()
ev(ada, EV, 309, 1); ev(ada, EV, 309, 0); on()
for a, b in {309: 30, 308: 48, 311: 46, 310: 32, 312: 18, 313: 33, 314: 23, 315: 2}.items(): ev(ada, EV, a, 1); ev(ada, EV, a, 0); ok(f'list of known pads: button {a} = key {b}', got(game), [(b, 1), (b, 0)])
for a in (304, 305, 272, 320): ev(ada, EV, a, 1); ev(ada, EV, a, 0)
ok('... a button that is not in the list does nothing', got(game), [])
for c, v, k in ((1, 0, 103), (1, 255, 108), (0, 0, 105), (0, 255, 106)): ev(ada, ABS, c, v); ev(ada, ABS, c, 128); ok(f'... axis {c} at {v} = key {k}', got(game), [(k, 1), (k, 0)])
ev(ada, EV, 316, 1); ev(ada, EV, 316, 0); time.sleep(.6); ok('... its middle button opens the menu', got(game), [(2, 1), (3, 1), (3, 0), (2, 0)])
ev(ada, EV, 315, 1); ev(ada, EV, 314, 1); time.sleep(.6); ok('... Start + Select open it too', got(game), [(2, 1), (3, 1), (3, 0), (2, 0)]); ev(ada, EV, 314, 0); ev(ada, EV, 315, 0); got(game)
off(); got(game); cfg = open(W + '/cfg', 'w'); cfg.write(f"""<?xml version="1.0"?>
<inputList>
	<inputConfig type="keyboard" deviceName="Keyboard" deviceGUID="-1">
		<input name="a" type="key" id="97" value="1" />
	</inputConfig>
	<inputConfig type="joystick" deviceName="Old" deviceGUID="0300abcd{G[8:]}">
		<input name="a" type="button" id="32" value="1" />
		<input name="up" type="axis" id="1" value="-1" />
		<input name="right" type="button" id="31" value="1" />
		<input name="start" type="button" id="4" value="1" />
	</inputConfig>
</inputList>
"""); cfg.close(); ev(ada, EV, 308, 1); on(); ok('set up in ES: counts at the next game; Start held goes into it', got(game), []); ev(ada, EV, 308, 0); got(game)
for a, b in {272: 30, 335: 106, 308: 2}.items(): ev(ada, EV, a, 1); ev(ada, EV, a, 0); ok(f'set up in ES: button {a} = key {b}', got(game), [(b, 1), (b, 0)])
ev(ada, EV, 309, 1); ev(ada, EV, 309, 0); ok('... wins over the list', got(game), []); ev(ada, ABS, 1, 0); ev(ada, ABS, 1, 128); ok('... up', got(game), [(103, 1), (103, 0)])
off(); on(); ev(ada, EV, 308, 1); off(); ev(ada, EV, 308, 0); got(game); ev(ada, EV, 308, 1); on(); ok('... Start held for GAME OPTIONS reaches the game', got(game), [(2, 1)]); ev(ada, EV, 308, 0); ok('... and is let go', got(game), [(2, 0)])
# ---- games that know neither Select nor Start + button 4: Back + button 4 held ends them; the normal keys are not touched
os.makedirs(W + '/g', exist_ok=True); open(W + '/g/launch.sh', 'w').write('sh "$(dirname "$0")/ra.sh" "$1"; echo "ended $?" > "$(dirname "$0")/end"\n'); open(W + '/g/ra.sh', 'w').write('python3 "$(dirname "$0")/game.py" "$1"; exit $?\n')
open(W + '/g/game.py', 'w').write('import signal, sys, time\nif sys.argv[1] == "hangs": signal.signal(signal.SIGTERM, signal.SIG_IGN)\nif sys.argv[1] == "saves": signal.signal(signal.SIGTERM, lambda *a: (time.sleep(1.5), sys.exit(0)))\ntime.sleep(60)\n')
other = subprocess.Popen(['python3', W + '/g/game.py', 'other'])
def play(kind): (os.path.exists(W + '/g/end') and os.unlink(W + '/g/end')); return subprocess.Popen(['sh', W + '/g/launch.sh', kind])
def ended(s):
    for _ in range(int(s * 10)):
        if os.path.exists(W + '/g/end'): time.sleep(.05); return open(W + '/g/end').read().strip()
        time.sleep(.1)
    return 'runs'
def both(v): ev(two, EV, 296, v); ev(two, EV, 291, v)
off(); ev(two, EV, 288, 1); ev(two, EV, 288, 0); on(); got(game)
play('plain'); time.sleep(.5); both(1); time.sleep(.5); both(0); ok('Back + button 4, short: the game gets its keys and goes on', (sorted(got(game)), ended(2)), (sorted(QUIT), 'runs'))
ev(two, EV, 296, 1); ev(two, EV, 297, 1); ok('... Back + Start held ends nothing', ended(3), 'runs'); ev(two, EV, 296, 0); ev(two, EV, 297, 0); got(game)
both(1); ok('... held: it is asked to end', ended(4), 'ended 143'); both(0); got(game)
play('saves'); time.sleep(.5); both(1); ok('a game that saves first has the time for it', ended(8), 'ended 0'); both(0); got(game)
off(); on(); got(game); play('hangs'); time.sleep(.5); both(1); time.sleep(1.5); both(0); ok('a game that hangs is not stopped at once', ended(1), 'runs'); ok('... but 3 s after it was asked', ended(3), 'ended 137'); ok('other programs go on', other.poll(), None) if other.poll() is not None else ok('other programs go on', True); other.kill(); got(game)
# ---- a board for two players on one plug
off(); got(game); c = open(W + '/cfg').read().replace('name="start" type="button" id="4" value="1" />', 'name="start" type="button" id="4" value="1" />\n\t\t<input name="a#p2" type="button" id="20" value="1" />\n\t\t<input name="left#p2" type="button" id="21" value="1" />\n\t\t<input name="start#p2" type="button" id="22" value="1" />\n\t\t<input name="select#p2" type="button" id="23" value="1" />'); open(W + '/cfg', 'w').write(c)
ev(ada, EV, 272, 1); ev(ada, EV, 272, 0); on(); got(game)
for a, b in {272: 30, 324: 37, 325: 102, 326: 3, 327: 10}.items(): ev(ada, EV, a, 1); ev(ada, EV, a, 0); ok(f'board for two: button {a} = key {b}', got(game), [(b, 1), (b, 0)])
ev(ada, EV, 272, 1); ev(ada, EV, 324, 1); ev(ada, EV, 272, 0); ok('board for two: both at once', got(game), [(30, 1), (37, 1), (30, 0)]); ev(ada, EV, 324, 0); got(game)
ev(two, EV, 288, 1); ev(two, EV, 288, 0); ok('... no third player beside it', got(game), [])
ev(ada, EV, 326, 1); ev(ada, EV, 327, 1); time.sleep(.6); ok('... player 2 can open the menu too', got(game)[-4:], [(2, 1), (3, 1), (3, 0), (2, 0)]); ev(ada, EV, 326, 0); ev(ada, EV, 327, 0); got(game)
# ---- keyboard encoders
KB = list(range(1, 89)) + [97, 100] + list(range(102, 110)); enc = dev('I-PAC 2', KB, product=7); ekey = node('I-PAC 2'); time.sleep(2.3); off(); got(game); got(ekey)
ev(two, EV, 288, 1); ev(two, EV, 288, 0); on(); ev(enc, EV, 29, 1); ev(enc, EV, 29, 0); ok('a keyboard in a game that was chosen with a pad: left alone', (got(game), got(ekey)), ([], [(29, 1), (29, 0)])); off(); got(game)
open(W + '/how', 'w').write('keyboard\n'); on(); got(ekey)
for a, b in {103: 103, 106: 106, 29: 30, 56: 48, 57: 46, 42: 32, 44: 18, 45: 33, 2: 2, 28: 2, 6: 23, 19: 104, 34: 107, 30: 37, 31: 38, 16: 50, 17: 49, 23: 24, 37: 25, 3: 3, 7: 10}.items(): ev(enc, EV, a, 1); ev(enc, EV, a, 0); ok(f'chosen with Ctrl: key {a} = key {b}', got(game), [(b, 1), (b, 0)])
ok('... the game does not see the keyboard itself', got(ekey), []); ev(two, EV, 288, 1); ev(two, EV, 288, 0); ok('... a pad beside it is player 2', got(game), [(37, 1), (37, 0)])
ev(enc, EV, 1, 1); time.sleep(.8); ev(enc, EV, 1, 0); ok('... Esc = quit', sorted(got(game)), sorted(QUIT)); ev(enc, EV, 15, 1); time.sleep(.6); ev(enc, EV, 15, 0); ok('... Tab = menu', got(game), [(2, 1), (3, 1), (3, 0), (2, 0)])
off(); got(game); ev(enc, EV, 29, 1); ev(enc, EV, 29, 0); ok('back in ES: the keyboard is free', (got(game), got(ekey)), ([], [(29, 1), (29, 0)])); os.unlink(W + '/how'); fcntl.ioctl(enc, 0x5502); os.close(enc)
fcntl.ioctl(ada, 0x5502); os.close(ada); time.sleep(.3); off(); got(game); ev(two, EV, 288, 1); ev(two, EV, 288, 0); on(); got(game)
ev(two, EV, 288, 1); got(game); h.terminate(); ok('ends at once', h.wait(3), 0); ok('... and leaves nothing pressed', got(game), [(30, 0)]); ok('pid file gone', not os.path.exists('/tmp/pid'))
ok('no error of the sanitizer', 'runtime error' not in open(W + '/padkeys.log').read())
X
cat > $W/usb.c <<'X'
// stands in for the USB calls: writes them down
#define _GNU_SOURCE
#include <dlfcn.h>
#include <linux/usbdevice_fs.h>
#include <linux/ioctl.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
int ioctl(int fd, unsigned long r, ...) {
    va_list a; va_start(a, r); void *p = va_arg(a, void *); va_end(a);
    if ((r >> 8 & 255) != 'U') return ((int (*)(int, unsigned long, void *))dlsym(RTLD_NEXT, "ioctl"))(fd, r, p);
    char l[64], n[300] = ""; snprintf(l, sizeof l, "/proc/self/fd/%d", fd); if (readlink(l, n, 299) < 0) n[0] = 0; FILE *f = fopen(getenv("USBLOG"), "a"); fprintf(f, "%s ", n + strlen(n) - 3); int rc = 0;
    if (r == USBDEVFS_IOCTL) { struct usbdevfs_ioctl *c = p; fprintf(f, "%s %d\n", c->ioctl_code == (int)USBDEVFS_DISCONNECT ? "disconnect" : "connect", c->ifno); }
    else if (r == USBDEVFS_CLAIMINTERFACE) fprintf(f, "claim %d\n", *(int *)p);
    else if (r == USBDEVFS_RELEASEINTERFACE) fprintf(f, "release %d\n", *(int *)p);
    else if (r == USBDEVFS_BULK) { struct usbdevfs_bulktransfer *t = p; fprintf(f, "send ep %u:", t->ep); for (unsigned i = 0; i < t->len; i++) fprintf(f, " %02x", ((unsigned char *)t->data)[i]); fprintf(f, "\n"); rc = t->len; }
    fclose(f); return rc; }
X
gcc -shared -fPIC -o $W/usb.so $W/usb.c -ldl || exit 1
cat > $W/init.sh <<X
#!/bin/bash
export PATH=/usr/bin:/usr/sbin; mount -t proc proc /proc; mount -t sysfs sys /sys; mount -t devtmpfs d /dev; mount -t tmpfs t /tmp; mkdir -p $W/out; mount -t tmpfs t2 $W/out; python3 $W/t.py $W/out $P $W/usb.so 2>&1; sed 's/^/LOG /' $W/out/padkeys.log; echo o > /proc/sysrq-trigger; sleep 5
X
mkdir -p $W/out; chmod 755 $W/init.sh; timeout 100 $UML mem=256M root=/dev/root rootfstype=hostfs rootflags=/ ro init=$W/init.sh con=null con0=fd:0,fd:1 quiet < /dev/null > $W/run.txt 2>&1
grep -E "RESULT|Traceback|Error" $W/run.txt | sed 's/^RESULT //'; grep -q "RESULT ok .*pid file gone" $W/run.txt && ! grep -qE "RESULT FAIL|Traceback" $W/run.txt
