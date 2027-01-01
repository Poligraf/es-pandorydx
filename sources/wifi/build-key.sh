#!/bin/bash
# build-key.sh: wifikey for the box (out/wifikey), and one with a made-up serial number for the tests (build/wifikey-test-*)
set -e
H=$(cd "$(dirname "$0")" && pwd); T=${PANDORY_SDK:-/opt/pandorydx}/existing_toolchain_gcc_6.3.1_linaro/bin/arm-linux-gnueabihf; O=${SSL:-/opt/pandorydx/ports/es/build/deps/prefix}
cc() { "$T-gcc" -std=gnu11 -O2 -Wall -Wextra -Wno-misleading-indentation -mcpu=cortex-a7 -mfpu=neon-vfpv4 -mfloat-abi=hard -fstack-protector-strong -D_FORTIFY_SOURCE=2 -fPIE -pie -Wl,-z,relro,-z,now -s -I"$O/include" "$@" "$H/src/wifikey.c" -L"$O/lib" -lcrypto -lpthread -ldl; }
mkdir -p "$H/out" "$H/build"; cc -o "$H/out/wifikey"
"$T-gcc" -std=gnu11 -O2 -Wall -Wextra -mcpu=cortex-a7 -mfpu=neon-vfpv4 -mfloat-abi=hard -fstack-protector-strong -D_FORTIFY_SOURCE=2 -fPIE -pie -Wl,-z,relro,-z,now -s -o "$H/out/jail" "$H/src/jail.c"; gcc -O2 -Wall -o "$H/build/jail-pc" "$H/src/jail.c"
for B in a b none; do cc -DROOT="\"$H/build/box-$B\"" -o "$H/build/wifikey-test-$B"; mkdir -p "$H/build/box-$B/proc"; done
echo 'x androidboot.serialno=A1B2C3D4E5 root=1' > "$H/build/box-a/proc/cmdline"; printf 'Hardware : x\nSerial\t\t: 1234abcd5678ef90\n' > "$H/build/box-a/proc/cpuinfo"
echo 'x androidboot.serialno=A1B2C3D4E6 root=1' > "$H/build/box-b/proc/cmdline"; cp "$H/build/box-a/proc/cpuinfo" "$H/build/box-b/proc/"
echo 'x root=1' > "$H/build/box-none/proc/cmdline"; printf 'Serial\t\t: 0000000000000000\n' > "$H/build/box-none/proc/cpuinfo"
