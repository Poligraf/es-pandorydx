#!/bin/bash
# uml-kernel.sh: a Linux that runs as a normal program (User Mode Linux) with two pretended Wi-Fi radios (mac80211_hwsim), for tests/wpa2_test.sh. Output: build/uml/linux
set -e
V=6.18.71; H=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$H/build/uml"; cd "$H/build/uml"
[ -d linux-$V ] || { curl -sfLO https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-$V.tar.xz; tar xJf linux-$V.tar.xz; }
cd linux-$V; make ARCH=um defconfig > /dev/null
./scripts/config -e NET -e INET -e PACKET -e UNIX -e NAMESPACES -e NET_NS -e PID_NS -e SYSCTL -e HOSTFS -e TMPFS -e DEVTMPFS -e WIRELESS -e CFG80211 -e MAC80211 -e WLAN -e WLAN_VENDOR_REALTEK -e MAC80211_HWSIM -e RFKILL \
    -d MODULES -d WERROR -d DEBUG_INFO -d SOUND -e NETDEVICES -e VETH -e CRYPTO_CCM -e CRYPTO_CMAC -e CRYPTO_GCM -e CRYPTO_AES -e SECCOMP -e SECCOMP_FILTER
make ARCH=um olddefconfig > /dev/null; grep -E 'CONFIG_(MAC80211_HWSIM|CFG80211|HOSTFS|NET_NS)=' .config
# the firewall, built in; its test switch leaves the interfaces of the pretended routers alone
cp "$H/src/guard/wifiguard.c" drivers/net/wireless/virtual/wifiguard.c; grep -q wifiguard drivers/net/wireless/virtual/Makefile || printf 'obj-y += wifiguard.o\nCFLAGS_wifiguard.o := -DWIFIGUARD_TEST\n' >> drivers/net/wireless/virtual/Makefile
nice -n 10 make ARCH=um -j10 linux; cp linux ../linux; echo "uml kernel ready"
