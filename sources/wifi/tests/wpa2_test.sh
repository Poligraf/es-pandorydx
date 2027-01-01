#!/bin/bash
# wpa2_test.sh WORKDIR [WIFI_SH]: the real login, then attacks from the same network. BOOT="wifiguard.off=1" with a wifi.sh that does not ask for the firewall must FAIL. A small Linux (tests/uml-kernel.sh) with six pretended radios: one is the box's stick, the others are routers (hostapd).
# Real here: wifi.sh, address.sh, wifikey (box build), the console's own udhcpc and ifconfig, and wpa_supplicant from the same source and settings (built for the PC). Not real: the stick, its driver, the box's kernel.
H=$(cd "$(dirname "$0")/.." && pwd); W=$1; S=${2:-$H/src/wifi.sh}; mkdir -p "$W"; W=$(cd "$W" && pwd); S=$(readlink -f "$S"); R=${BOXROOT:-/opt/pandorydx/ports/cfw/firmware/dx-1.4-jamma-k6392-20210720/root}
cat > "$W/dhcpd.py" <<'X'
import socket, struct
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.setsockopt(1, 6, 1); s.setsockopt(1, 25, b'wlan1\0'); s.bind(('0.0.0.0', 67))
me = socket.inet_aton('10.9.8.1')
while True:
    d, _ = s.recvfrom(2000); o = d[240:]; t = 0; i = 0
    while i < len(o) and o[i] != 255:
        if o[i] == 0: i += 1; continue
        if o[i] == 53: t = o[i + 2]
        i += 2 + o[i + 1]
    if t not in (1, 3): continue
    r = struct.pack('!BBBB4sHH4s4s4s4s', 2, 1, 6, 0, d[4:8], 0, 0x8000, b'\0' * 4, socket.inet_aton('10.9.8.7'), me, b'\0' * 4) + d[28:44] + b'\0' * 192 + b'\x63\x82\x53\x63'
    r += bytes([53, 1, 2 if t == 1 else 5, 54, 4]) + me + bytes([51, 4, 0, 0, 14, 16, 1, 4, 255, 255, 255, 0, 3, 4]) + me + bytes([6, 4]) + me + b'\xff'
    s.sendto(r, ('255.255.255.255', 68))
X
cat > "$W/attack.py" <<'X'
# what a stranger in the same network tries. Prints what the box answers
import socket, sys
me = '10.9.8.7'; got = []
for port in (22, 2222):
    s = socket.socket(); s.settimeout(2)
    try: s.connect((me, port)); got.append(f'tcp{port}:open')
    except ConnectionRefusedError: got.append(f'tcp{port}:refused')
    except OSError: got.append(f'tcp{port}:silent')
u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); u.settimeout(1); u.connect((me, 9999)); r = 'silent'
for n in (10, 4000):      # 4000 goes out in pieces
    try: u.send(b'x' * n); u.recv(10)
    except ConnectionRefusedError: r = 'refused'
    except OSError: pass
got.append('udp:' + r); print('RESULT attack:', ' '.join(got))
X
cat > "$W/server.py" <<'X'
import socket
s = socket.socket(); s.setsockopt(1, 2, 1); s.bind(('0.0.0.0', 80)); s.listen(5)
while True:
    c, _ = s.accept(); q = c.recv(300); c.sendall(b'HTTP/1.1 200 OK\r\nDate: Fri, 05 Feb 2027 03:23:33 GMT\r\nContent-Length: 0\r\n\r\n' if b'HTTP' in q else b'y' * 200000); c.close()
X
cat > "$W/dns.py" <<'X'
import socket
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.bind(('10.9.8.1', 53))
while True:
    d, a = s.recvfrom(600); q = d[12:]; n = q.index(b'\0') + 5; A = q[n - 4:n - 2] == b'\0\x01'
    s.sendto(d[:2] + b'\x81\x80\0\x01' + (b'\0\x01' if A else b'\0\0') + b'\0\0\0\0' + q[:n] + (b'\xc0\x0c\0\x01\0\x01\0\0\0\x3c\0\x04\x0a\x09\x08\x01' if A else b''), a)
X
cat > "$W/game.py" <<'X'
# an online game on the box: silent for a second, then it speaks to 10.9.8.1:6000. Says what reached its port
import socket, time
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.bind(('0.0.0.0', 7777)); s.settimeout(.2); got = set(); t = time.time()
while time.time() - t < 4:
    if time.time() - t > 1: s.sendto(b'hello', ('10.9.8.1', 6000))
    try: got.add(s.recvfrom(100)[0].decode())
    except OSError: pass
print('RESULT game:', ' '.join(sorted(got)) or 'nothing')
X
cat > "$W/peer.py" <<'X'
# the other player, who sends before the box has spoken to them, and two strangers (one pretends to be a time server)
import socket, time
def sock(p):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.setsockopt(1, 2, 1); s.bind(('10.9.8.1', p)); return s
a, b, d = sock(6000), sock(6001), sock(123); me = ('10.9.8.7', 7777); t = time.time()
while time.time() - t < 3.4: a.sendto(b'early' if time.time() - t < .5 else b'friend', me); b.sendto(b'stranger', me); d.sendto(b'clock', me); time.sleep(.05)
X
cat > "$W/doors.py" <<'X'
import socket, threading, time
for p in (55435, 445, 2223):
    s = socket.socket(); s.setsockopt(1, 2, 1); s.bind(('0.0.0.0', p)); s.listen(5)
    threading.Thread(target=lambda s=s: [s.accept() for _ in range(99)], daemon=True).start()
u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); u.bind(('0.0.0.0', 55435))
while True: d, a = u.recvfrom(100); u.sendto(b'here', a)
X
cat > "$W/knock.py" <<'X'
import socket, sys
def tcp(port, src='10.9.8.1'):
    s = socket.socket(); s.settimeout(1.2); s.bind((src, 0))
    try: s.connect(('10.9.8.7', port)); return 'open'
    except OSError: return '-'
def udp(to):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.settimeout(1); s.setsockopt(1, 6, 1); s.setsockopt(1, 25, b'wlan1\0'); s.sendto(b'RANQ', (to, 55435))
    try: return s.recv(9).decode()
    except OSError: return '-'
print('RESULT doors', sys.argv[1] + ':', 'netplay', tcp(55435), udp('10.9.8.7'), udp('255.255.255.255'), 'share', tcp(445), 'other', tcp(2223), 'far', tcp(55435, '1.1.1.1'), tcp(445, '1.1.1.1'))
X
ap() { printf 'interface=%s\ndriver=nl80211\nssid=%s\nhw_mode=g\nchannel=%s\n%b' "$2" "$3" "$4" "$5" > "$W/$1.conf"; }
ap good wlan1 "Home Net" 1 'wpa=2\nwpa_key_mgmt=WPA-PSK\nrsn_pairwise=CCMP\nwpa_passphrase=aZ9 _}~"x\n'
ap open wlan2 "FreeWifi" 6 ''
ap old wlan3 "OldRouter" 11 'wpa=1\nwpa_key_mgmt=WPA-PSK\nwpa_pairwise=TKIP\nwpa_passphrase=oldoldold\n'
ap sae wlan4 "New3" 6 'wpa=2\nwpa_key_mgmt=SAE\nrsn_pairwise=CCMP\nieee80211w=2\nsae_password=newnewnew\n'
ap mixed wlan5 "Mixed" 1 'wpa=3\nwpa_key_mgmt=WPA-PSK\nwpa_pairwise=TKIP CCMP\nrsn_pairwise=CCMP\nwpa_passphrase=mixmixmix\n'
cat > "$W/init" <<X
#!/bin/bash
export PATH=/tmp/b:/usr/bin:/bin:/sbin
mount -t proc proc /proc; mount -t sysfs sys /sys; mount -t tmpfs t /tmp; mount -t tmpfs r /run; mkdir -p /tmp/b /tmp/es/wifi /tmp/w /tmp/box; : > /tmp/resolv; echo "nameserver 9.9.9.9" > /tmp/resolv; mount --bind /tmp/resolv /etc/resolv.conf
mkdir -p /tmp/box/lib /tmp/box/sbin /tmp/box/bin; cp -L $R/bin/busybox /tmp/box/bin/; cp -L $R/lib/ld-linux-armhf.so.3 $R/lib/libc.so.6 $R/lib/libm.so.6 $R/lib/libresolv.so.2 $R/lib/libnss_dns.so.2 $R/lib/libnss_files.so.2 /tmp/box/lib/; mkdir -p /tmp/box/etc; cp $R/etc/nsswitch.conf /tmp/box/etc/; for A in ifconfig udhcpc route wget ping; do ln -s ../bin/busybox /tmp/box/sbin/\$A; done; chmod -R a+rX /tmp/box      # the restricted users can not read this folder of the PC
for A in ifconfig udhcpc route wget ping; do printf '#!/bin/sh\nexec /usr/bin/qemu-arm-static -L /tmp/box /tmp/box/sbin/%s "\$@"\n' \$A > /tmp/b/\$A; done
printf '#!/bin/sh\nexec /usr/bin/qemu-arm-static -L $R $H/build/wifikey-test-a "\$@"\n' > /tmp/es/wifi/wifikey; cp $H/build/jail-pc /tmp/es/wifi/jail; chmod 755 /tmp/b/* /tmp/es/wifi/*
cp $S /tmp/es/wifi.sh; cp $H/src/address.sh $H/build/hostap-pc/wpa_supplicant/wpa_cli $H/build/hostap-pc/wpa_supplicant/wpa_supplicant /tmp/es/wifi/
export ES_DIR=/tmp/es; ip link set lo up; ip netns add ap; for N in 1 2 3 4 5; do iw phy phy\$N set netns name ap; done
for A in good open old sae mixed; do ip netns exec ap $H/build/hostap-pc/hostapd/hostapd -B -f /tmp/w/\$A.log $W/\$A.conf; done > /tmp/w/hostapd.out 2>&1
ip netns exec ap ip addr add 10.9.8.1/24 dev wlan1; ip netns exec ap ip addr add 1.1.1.1/32 dev lo; date -u -s '1970-01-01 01:00:00' > /dev/null; ip netns exec ap ip link set lo up; ip netns exec ap /usr/bin/python3 -I $W/dhcpd.py > /tmp/w/dhcpd.out 2>&1 &
ip netns exec ap /usr/bin/python3 -I $W/server.py > /tmp/w/server.out 2>&1 &
ip netns exec ap /usr/bin/python3 -I $W/dns.py > /tmp/w/dns.out 2>&1 &
sleep 2; P='aZ9 _}~"x'; N=\$(printf 'Home Net' | od -An -tx1 | tr -d ' \n'); st() { echo "RESULT \$1: \$(cat /tmp/es-wifi/state)"; }
sh /tmp/es/wifi.sh scan; st scan; sed 's/^/LIST /' /tmp/es-wifi/list
printf '%s\n%s\n' \$N 'wrongwrong' | WIFI_WAIT=12 sh /tmp/es/wifi.sh connect keep; st wrong; ls /tmp/es/wifi/login.key 2>/dev/null && echo "RESULT wrongkept"
printf '%s\n%s\n' \$N "\$P" | sh /tmp/es/wifi.sh connect keep; st connect; ping -c 1 -W 3 10.9.8.1 > /dev/null 2>&1 && echo "RESULT ping: reaches the router"; echo "RESULT raw name: \$(/usr/bin/python3 -I -c 'import socket; s = socket.socket(2, 2); s.settimeout(3); s.sendto(b"\x12\x34\x01\0\0\x01\0\0\0\0\0\0\x03www\x06google\x03com\0\0\x01\0\x01", ("10.9.8.1", 53)); print(len(s.recvfrom(600)[0]))' 2>&1 | tail -n 1)"; echo "RESULT check: \$(grep -o "check: .*" /tmp/es-wifi/log | cut -d, -f1 | tr "\n" ";")"; grep "check:\|clock" /tmp/es-wifi/log | sed "s/^/CHECK /"; echo "RESULT clock: \$(date -u +%Y-%m-%d)"; echo "RESULT dns: \$(tr '\n' ' ' < /etc/resolv.conf)"
echo "RESULT load: \$(/usr/bin/python3 -I -c 'import socket; s = socket.create_connection(("10.9.8.1", 80), 5); s.sendall(b"x"); n = 0
while True:
    d = s.recv(65536); n += len(d)
    if not d: break
print(n)' 2>&1 | tail -n 1)"
/usr/bin/python3 -I $W/game.py & sleep .3; ip netns exec ap /usr/bin/python3 -I $W/peer.py; wait \$!
/usr/bin/python3 -I $W/doors.py & sleep .5; ip netns exec ap /usr/bin/python3 -I $W/knock.py shut; echo 1 > /sys/module/wifiguard/parameters/doors; ip netns exec ap /usr/bin/python3 -I $W/knock.py netplay; echo 2 > /sys/module/wifiguard/parameters/doors; ip netns exec ap /usr/bin/python3 -I $W/knock.py share; echo 0 > /sys/module/wifiguard/parameters/doors; ip netns exec ap /usr/bin/python3 -I $W/knock.py again; kill \$!
for Q in wpa_supplicant udhcpc; do for D in /proc/[0-9]*; do tr '\0' ' ' < \$D/cmdline 2>/dev/null | grep -q "\$Q .*-i wlan0" && echo "RESULT rights \$Q: \$(awk '/^(Uid|Gid|CapEff|CapBnd|NoNewPrivs|Seccomp):/{printf "%s ", \$2}' \$D/status)"; done; done
/usr/bin/python3 -I -c 'import socket,time; s = socket.socket(); s.bind(("0.0.0.0", 2222)); s.listen(5); time.sleep(12)' & sleep 1; ip netns exec ap /usr/bin/python3 -I $W/attack.py; wait \$!; echo "RESULT guard: \$(cat /sys/module/wifiguard/parameters/guarded) \$(cat /sys/module/wifiguard/parameters/dropped)"
A=\$(ip netns exec ap ping -c 1 -W 2 10.9.8.7 2>/dev/null | grep -c '1 received'); echo "RESULT pinged: \$A"
echo "RESULT cipher: \$(/tmp/es/wifi/jail 64001 /tmp/es/wifi/wpa_cli -p /tmp/es-wifi/ctrl -s /tmp/es-wifi/ctrl -i wlan0 status | grep -E 'pairwise|key_mgmt' | tr '\n' ' ')"; echo "RESULT files: \$(grep -rlF -- "\$P" /tmp/es /tmp/es-wifi 2>/dev/null | tr '\n' ' ')"; echo "RESULT cmdline: \$(cat /proc/[0-9]*/cmdline > /tmp/w/cmdlines; grep -acF -- "_}~" /tmp/w/cmdlines)"
K=\$(python3 -I -c 'import hashlib,sys; print(hashlib.pbkdf2_hmac("sha1", sys.argv[1].encode(), b"Home Net", 4096, 32).hex())' "\$P"); echo "RESULT key: \$(grep -rliF -- \$K /tmp/es /tmp/es-wifi /etc/resolv.conf 2>/dev/null | tr '\n' ' ')"
sh /tmp/es/wifi.sh stop; st stop; echo "RESULT off: programs \$(ps ax | grep -cE '[w]pa_supplicant|[u]dhcpc'), up \$(ip link show wlan0 | grep -c 'state UP'), dns \$(tr '\n' ' ' < /etc/resolv.conf)"
sh /tmp/es/wifi.sh saved; st saved; sh /tmp/es/wifi.sh stop
printf '%s\n%s\n' \$(printf New3 | od -An -tx1 | tr -d ' \n') newnewnew | WIFI_WAIT=8 sh /tmp/es/wifi.sh connect once; st wpa3
printf '%s\n%s\n' \$(printf OldRouter | od -An -tx1 | tr -d ' \n') oldoldold | WIFI_WAIT=8 sh /tmp/es/wifi.sh connect once; st wpa1
echo "RESULT end"; sed 's/^/LOG /' /tmp/es-wifi/log | tail -n 60; sed 's/^/AP /' /tmp/w/hostapd.out | tail -n 20
echo o > /proc/sysrq-trigger; sleep 5
X
chmod 755 "$W/init"; TMPDIR=$W timeout 170 "${KERNEL:-$H/build/uml/linux}" mem=512M rootfstype=hostfs rootflags=/ ro init="$W/init" mac80211_hwsim.radios=6 $BOOT con=null con0=fd:0,fd:1 quiet < /dev/null > "$W/out" 2>&1
r() { sed -n "s/^RESULT $1: //p" "$W/out" | tr -d '\r'; }; is() { [[ "$2" == $3 ]] && echo "ok    $1" || echo "FAIL  $1: '$2', expected '$3'"; }; l() { tr -d '\r' < "$W/out" | sed -n 's/^LIST -*[0-9]*|//p' | grep -c -- "^$1$"; }
is "networks are found" "$(r scan)" "LIST 5"; is "WPA2 with AES may be used" "$(l 'ok|486f6d65204e6574')" 1; is "open network is refused" "$(l 'OPEN, NO PASSWORD|4672656557696669')" 1; is "WPA1 is refused" "$(l 'OLD AND UNSAFE (WPA1, TKIP)|4f6c64526f75746572')" 1; is "WPA3-only is refused" "$(l 'ONLY WPA3|4e657733')" 1
is "TKIP still on is refused" "$(l 'UNSAFE: TKIP IS STILL ON|4d69786564')" 1; is "wrong password" "$(r wrong)" "ERROR *PASSWORD*WRONG"; is "a wrong login is not kept" "$(grep -c 'RESULT wrongkept' "$W/out")" 0; is "right password" "$(r connect)" "OK 10.9.8.7"; is "traffic goes through" "$(r ping)" "reaches*"; is "a name lookup comes through the firewall" "$(r "raw name")" 48; is "the router and names answer" "$(r check)" "check: start;check: router 10.9.8.1 answers;check: names work;"; is "the clock is right" "$(r clock)" 2027-02-05; is "name server" "$(r dns)" "nameserver 10.9.8.1 "
is "the box does not answer pings" "$(r pinged)" 0; is "a download of 200000 bytes" "$(r load)" 200000; is "strangers get no answer" "$(r attack)" "tcp22:silent tcp2222:silent udp:silent"; is "doors shut" "$(r "doors shut")" "netplay - - - share - other - far - -"; is "door for netplay, only from home" "$(r "doors netplay")" "netplay open here here share - other - far - -"; is "door for the shared card, only from home" "$(r "doors share")" "netplay - - - share open other - far - -"; is "doors shut again" "$(r "doors again")" "netplay - - - share - other - far - -"
is "online game: only the one it spoke to" "$(r game)" friend; is "firewall is active and dropped them" "$(r guard)" "1 [1-9]*"
is "login program is not root" "$(r 'rights wpa_supplicant')" "64001 64001 0000000000003000 0000000000003000 1 2 "; is "address program is not root" "$(r 'rights udhcpc')" "64002 64002 0000000000003000 0000000000003000 1 2 "
is "cipher" "$(r cipher)" "pairwise_cipher=CCMP key_mgmt=WPA2-PSK* "; is "password in no file" "$(r files)" ""; is "password in no command line" "$(r cmdline)" 0; is "key in no file" "$(r key)" ""
is "off" "$(r stop)" OFF; is "off: nothing runs, old name server back" "$(r off)" "programs 0, up 0, dns nameserver 9.9.9.9 "; is "kept login" "$(r saved)" "OK 10.9.8.7"; is "no login to WPA3-only" "$(r wpa3)" "ERROR THIS NETWORK DOES NOT ANSWER*"; is "no login to WPA1" "$(r wpa1)" "ERROR THIS NETWORK DOES NOT ANSWER*"; is "ran to its end" "$(grep -c 'RESULT end' "$W/out")" 1
