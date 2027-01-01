#!/bin/bash
# share_test.sh WORKDIR [SHARE_SH]: NETWORK FOLDER: the real share.sh and the console's Samba (ARM, emulated) in a small Linux (ports/wifi/tests/uml-kernel.sh), opened by
# this PC's smbclient from the same network and from another one. Samba itself is this PC's (same settings; the console's is too slow in two emulators and was tried on a
# console); REAL=1 takes the console's: then only the checks that need no login mean anything. Needs pandory/es/share (ports/share/package.sh) in SHARE=folder.
H=$(cd "$(dirname "$0")/.." && pwd); W=$1; S=$(readlink -f "${2:-$H/pandory/es/share.sh}"); mkdir -p "$W"; W=$(cd "$W" && pwd); SH=${SHARE:-/opt/pandorydx/ports/share/dist/share}; L=${KERNEL:-/opt/pandorydx/ports/wifi/build/uml/linux}
R=/opt/pandorydx/ports/cfw/firmware/dx-1.4-jamma-k6392-20210720/root
cat > "$W/init" <<X
#!/bin/bash
export PATH=/tmp/b:/usr/bin:/bin:/sbin
mount -t proc proc /proc; mount -t sysfs sys /sys; mount -t tmpfs t /tmp; mount -t tmpfs r /run; mount -t tmpfs m /mnt; mount -t devtmpfs d /dev 2>/dev/null; mkdir -p /dev/shm; mount -t tmpfs s /dev/shm
E=/mnt/card/pandory/es; mkdir -p /tmp/b /tmp/box/{lib,bin,etc} \$E/share \$E/home/.emulationstation \$E/wifi /mnt/card/pandory/other/keys /mnt/card/roms_fc
cp -rL $SH/. \$E/share/; cp $S \$E/share.sh; [ -n '$REAL' ] || { rm -rf \$E/share; mkdir -p \$E/share; for P in smbd smbpasswd; do printf '#!/bin/sh\nunset LD_LIBRARY_PATH\nexec %s "\$@"\n' \$(command -v \$P) > \$E/share/\$P; chmod 755 \$E/share/\$P; done; }
[ -z '$REAL' ] || for P in smbd smbpasswd; do mv \$E/share/\$P \$E/share/\$P.arm; printf '#!/bin/sh\nexec /usr/bin/qemu-arm-static -L $R -E LD_LIBRARY_PATH=%s %s "\$@"\n' \$E/share/lib \$E/share/\$P.arm > \$E/share/\$P; chmod 755 \$E/share/\$P; done
for A in ifconfig route killall; do printf '#!/bin/sh\nexec /usr/bin/qemu-arm-static -L $R $R/bin/busybox %s "\$@"\n' \$A > /tmp/b/\$A; done; chmod 755 /tmp/b/*
echo geheim > \$E/wifi/login.key; echo geheim > \$E/home/.emulationstation/share.key; echo geheim > /mnt/card/pandory/other/keys/hostkey; echo rom > /mnt/card/roms_fc/old.nes
head -c 3000000 /dev/urandom > /tmp/new.nes; echo 2 > /tmp/doors
python3 -I -c 'import fcntl, os, struct; fcntl.ioctl(os.open("/dev/random", os.O_RDWR), 0x40085203, struct.pack("ii64s", 512, 64, bytes(range(64))))'      # a new machine has no random numbers yet, and encryption waits for them
cp $R/etc/hosts /tmp/hosts; mount --bind /tmp/hosts /etc/hosts; cat $R/etc/hostname > /proc/sys/kernel/hostname; : > /tmp/resolv; mount --bind /tmp/resolv \$(readlink -f /etc/resolv.conf)      # as on the console: it knows its own name, and here nobody answers questions for names
ip link set lo up; ip netns add pc; ip link add v0 type veth peer name v1; ip link set v1 netns pc; ip addr add 10.9.8.7/24 dev v0; ip link set v0 up; ip netns exec pc ip addr add 10.9.8.1/24 dev v1; ip netns exec pc ip addr add 10.5.5.5/32 dev v1; ip netns exec pc ip link set v1 up
st() { echo "RESULT \$1: \$(cat /tmp/es-share/state 2>/dev/null)"; }; go() { echo "\$1" | SHARE_DOORS=/tmp/doors ES_DIR=\$E CARD=/mnt/card sh \$E/share.sh start; }
go 'abc23456xy'; st nonet; ip route add default via 10.9.8.1; T0=\$(cut -d. -f1 /proc/uptime); go 'abc23456xy'; st on; echo "RESULT time: \$((\$(cut -d. -f1 /proc/uptime) - T0)) s, doors \$(cat /tmp/doors)"; sed 's/^/OUT /' /tmp/es-share/out | tail -n 12; head -n 5 /tmp/es-share/log 2>/dev/null | sed 's/^/LOG /'
mkdir -p /tmp/c; echo > /tmp/c/smb.conf; C() { U=\$1; shift; ip netns exec pc timeout 40 smbclient -s /tmp/c/smb.conf -U "\$U" "\$@" 2>&1; }
C arcade%abc23456xy //10.9.8.7/card -c 'ls; cd roms_fc; put /tmp/new.nes new.nes; get old.nes /tmp/old; del old.nes; mkdir sub' > /tmp/o1; sed 's/^/C1 /' /tmp/o1 | head -n 12
[ -n "$DEBUG" ] && { for F in /tmp/es-share/log* /tmp/es-share/p/*log*; do tail -n 60 \$F | sed 's/^/LOG /'; done; }
echo "RESULT copy: \$(cmp /tmp/new.nes /mnt/card/roms_fc/new.nes && echo same) \$(cat /tmp/old) \$([ -e /mnt/card/roms_fc/old.nes ] && echo there || echo deleted) \$([ -d /mnt/card/roms_fc/sub ] && echo folder)"
C arcade%abc23456xy //10.9.8.7/card -c 'cd pandory; ls; cd es/wifi; ls; get login.key /tmp/k1; cd \\pandory\\es\\home\\.emulationstation; get share.key /tmp/k2; get \\pandory\\other\\keys\\hostkey /tmp/k3' > /tmp/o2; echo "RESULT keys: \$(cat /tmp/k1 /tmp/k2 /tmp/k3 2>/dev/null)\$(grep -ciE 'login.key +[AN0-9]' /tmp/o2)"
echo "RESULT wrong: \$(C arcade%falsch123 //10.9.8.7/card -c ls | grep -o 'NT_STATUS_[A-Z_]*' | head -n 1)"; echo "RESULT nobody: \$(C % //10.9.8.7/card -c ls | grep -o 'NT_STATUS_[A-Z_]*' | head -n 1)"
echo "RESULT old: \$(C arcade%abc23456xy -m SMB2_10 //10.9.8.7/card -c ls | grep -o 'NT_STATUS_[A-Z_]*' | head -n 1)"; echo "RESULT plain: \$(C arcade%abc23456xy --client-protection=off //10.9.8.7/card -c ls | grep -c 'roms_fc')"
ip route add 10.5.5.5/32 dev v0; echo "RESULT elsewhere: \$(ip netns exec pc python3 -I -c 'import socket; s = socket.socket(); s.settimeout(4); s.bind(("10.5.5.5", 0)); s.connect(("10.9.8.7", 445)); s.sendall(bytes(4)); b = s.recv(9); print("closed" if b == b"" or b[0] == 0x83 else "answer")' 2>&1 | tail -n 1)"
echo "RESULT listens: \$(ss -Hltn | awk '{print \$4}' | sort | tr '\n' ' ')"; echo "RESULT memory: \$(ps ax -o rss,args | awk '/[s]mbd/ { n++; s += \$1 } END { print n " programs" }')"
echo "RESULT password: \$(grep -rlaF abc23456xy /mnt/card /tmp/es-share /proc/[0-9]*/cmdline 2>/dev/null | grep -v "/proc/[0-9]*/cmdline" ; for F in /proc/[0-9]*; do [ "\$(cat \$F/comm)" = smbd ] && grep -laF abc23456xy \$F/cmdline; done | tr '\n' ' ')"
SHARE_DOORS=/tmp/doors ES_DIR=\$E CARD=/mnt/card sh \$E/share.sh stop; sleep 1; echo "RESULT off: \$(ps ax | grep -cE '[s]mbd( |\$)') \$(ls -d /tmp/es-share 2>/dev/null) doors \$(cat /tmp/doors)"; echo "RESULT end"
echo o > /proc/sysrq-trigger; sleep 5
X
chmod 755 "$W/init"; TMPDIR=$W timeout 110 "$L" mem=768M rootfstype=hostfs rootflags=/ ro init="$W/init" con=null con0=fd:0,fd:1 quiet < /dev/null > "$W/out" 2>&1
r() { sed -n "s/^RESULT $1: //p" "$W/out" | tr -d '\r' | head -n 1; }; B=0; is() { [[ "$2" == $3 ]] && echo "ok    $1" || { echo "FAIL  $1: '$2', expected '$3'"; B=1; }; }
is "without a network it says so" "$(r nonet)" "ERROR NO NETWORK*"; is "shared" "$(r on)" "OK 10.9.8.7"; is "opens its own door" "$(r time)" "* s, doors 2"; is "copy to, copy from, delete, new folder" "$(r copy)" "same rom deleted folder"; is "saved logins and keys can not be read or seen" "$(r keys)" 0
is "wrong password" "$(r wrong)" NT_STATUS_LOGON_FAILURE; is "no name" "$(r nobody)" "NT_STATUS_*"; is "old protocol" "$(r old)" "NT_STATUS_*"; is "another network" "$(r elsewhere)" "@(closed|ConnectionResetError*)"
is "only on its own address, only one port" "$(r listens)" "10.9.8.7:445 "; is "password in no file or command line" "$(r password)" ""; is "off: nothing left, door shut" "$(r off)" "0  doors 0"; is "ran to its end" "$(grep -c '^RESULT end' "$W/out")" 1; exit $B
