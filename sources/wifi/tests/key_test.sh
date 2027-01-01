#!/bin/bash
# key_test.sh: wifikey as the box runs it (ARM, emulated): right key, nothing readable in the file, no use in another box, no leak.
H=$(cd "$(dirname "$0")/.." && pwd); B=$H/build; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; BAD=0
q() { local p=$1; shift; qemu-arm-static -L "$H/../.sysroot" "$p" "$@"; }; A=$B/wifikey-test-a
is() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1: '$2', expected '$3'"; BAD=1; fi; }
N=$(printf IEEE | xxd -p); PSK=f42c6fc52df0ebef9ebb4b90b38a5f902e83fe1b135a70e23aed762e9710a12e      # the example of the IEEE 802.11 standard
printf '%s\npassword\n' $N | q $A new $W/k $W/c; is "new" $? 0; is "key as in the standard's example" "$(sed -n 's/.*[^_]psk=//p' $W/c)" $PSK; is "rights of both files" "$(stat -c %a $W/k $W/c | tr '\n' ' ')" "600 600 "
is "only WPA2 with AES" "$(grep -cE 'proto=RSN$|pairwise=CCMP$|group=CCMP$' $W/c)" 3
for S in password $PSK "$(echo $PSK | xxd -r -p | head -c 6 | xxd -p)"; do is "not in the file: ${S:0:8}..." "$(xxd -p $W/k | tr -d '\n' | grep -c "$S"; grep -c "$S" $W/k)" $'0\n0'; done
q $A load $W/k $W/c2; is "load" $? 0; cmp $W/c $W/c2 && echo "ok    the same login again" || BAD=1; is "name" "$(q $A name $W/k)" $N
rm $W/c2; q $B/wifikey-test-b load $W/k $W/c2 2> $W/e; is "another box: refused" $? 4; [ ! -e $W/c2 ] || { echo "FAIL  wrote a file"; BAD=1; }
printf '%s\npassword\n' $N | q $B/wifikey-test-none new $W/k3 $W/c3 2> /dev/null; is "no serial number: not kept" $? 3; [ ! -e $W/k3 ] && [ ! -e $W/c3 ] || { echo "FAIL  wrote a file"; BAD=1; }
printf '%s\npassword\n' $N | q $B/wifikey-test-none new - $W/c3; is "no serial number, for this time only: works" $? 0
printf '%s\npassword\n' $N | q $A new $W/k4 $W/c4; cmp -s <(tail -c 32 $W/k) <(tail -c 32 $W/k4) && { echo "FAIL  same bytes twice"; BAD=1; } || echo "ok    every file is locked differently"
G=0; for I in 0 9 25 40 53 54 86 117; do cp $W/k $W/t; printf "\\x$(printf %02x $((0x$(xxd -s $I -l 1 -p $W/k) ^ 1)))" | dd of=$W/t bs=1 seek=$I conv=notrunc status=none; q $A load $W/t $W/c5 2> /dev/null && G=1; done; is "8 changed bytes: all refused" $G 0
head -c 100 $W/k > $W/t; q $A load $W/t $W/c5 2> /dev/null; is "cut off: refused" $? 4; { cat $W/k; echo x; } > $W/t; q $A load $W/t $W/c5 2> /dev/null; is "too long: refused" $? 4
ln -s $W/victim $W/l; printf '%s\npassword\n' $N | q $A new - $W/l; [ ! -e $W/victim ] && echo "ok    does not write through a link" || { echo "FAIL  followed a link"; BAD=1; }
for P in short "$(printf 'x%.0s' {1..65})" $'tab\tinside'; do printf '%s\n%s\n' $N "$P" | q $A new - $W/c6 2> $W/e; is "refused: ${P:0:10}" $? 2; grep -qF "$P" $W/e && { echo "FAIL  the message shows the password"; BAD=1; }; done
printf '%s\n%s\n' 'zz' password | q $A new - $W/c6 2> /dev/null; is "bad name refused" $? 2; printf '%s\n%s\n' "$(printf '"\n}\nnetwork={' | xxd -p | tr -d '\n')" password | q $A new - $W/c7; is "a network's name cannot add lines" "$(grep -c 'network={' $W/c7)" 1
is "no way to give another box's number" "$(strings -a $H/out/wifikey | grep -c 'build/box')" 0
exit $BAD
