#!/bin/bash
# build.sh: the kernel modules for USB Wi-Fi sticks, built outside the box's kernel (4.4.159) with the Pandory toolchain. Output: out/*.ko
# Source: rockchip-linux/kernel at the commit of the box's kernel version; settings: /proc/config.gz of a DX 5000 (the same as on a DX 3A).
# The Wi-Fi code itself is the one of linux-4.4.y-st, where the Civil Infrastructure Platform still adds security fixes to 4.4 after its official end
# (state of November 2026; has KRACK, FragAttacks and later ones): build/cip, laid over the box's version. It only touches files that the box's kernel was built without (CONFIG_WIRELESS is off there).
# Nothing may be switched on that would change the kernel itself (WIRELESS_EXT, LEDS_TRIGGERS): the box's own kernel stays as it is.
set -e
H=$(cd "$(dirname "$0")" && pwd); K=$H/build/k; O=$H/out; TC=${PANDORY_SDK:-/opt/pandorydx}/existing_toolchain_gcc_6.3.1_linaro/bin/arm-linux-gnueabihf-
mkdir -p "$H/build/tc" "$O"
get() { [ -d "$K" ] || { git clone -q --filter=blob:none --no-checkout --single-branch -b develop-4.4 --shallow-since=2018-09-20 https://github.com/rockchip-linux/kernel "$K"; git -C "$K" checkout -q 8f3cd5ef835c52e645b83a906b4d9d0fa265a814; }
    [ -d "$H/build/cip" ] || { git init -q "$H/build/cip"; git -C "$H/build/cip" fetch -q --depth 1 https://git.kernel.org/pub/scm/linux/kernel/git/cip/linux-cip.git ef8b74499ebfe85a6f500bcf2a03852e92da37d9
        git -C "$H/build/cip" checkout -q FETCH_HEAD; }; }
get
for P in net/wireless net/mac80211 drivers/net/wireless/mediatek/mt7601u drivers/net/wireless/rt2x00 drivers/net/wireless/realtek/rtlwifi; do cp -r "$H/build/cip/$P/." "$K/$P/"; done
# 4 tries a packet (mac80211's general limit) lost 90 % of the packets on a cabinet with a strong signal, 48 tries 0 to 10 % (D-Link DWA-131 B1, 2027-01-01)
patch -s -d "$K" -p1 < "$H/patches/rtlwifi-retries.patch"
# these drivers keep negative numbers (signal, corrections of the transmit power) in plain char, which has no minus on ARM: a strong signal counted as none
for P in realtek/rtlwifi mediatek/mt7601u rt2x00; do grep -q fsigned-char "$K/drivers/net/wireless/$P/Makefile" || echo 'subdir-ccflags-y += -fsigned-char' >> "$K/drivers/net/wireless/$P/Makefile"; done
cp "$H/build/cip/include/net/"{cfg80211,mac80211}.h "$K/include/net/"; cp "$H/build/cip/include/linux/ieee80211.h" "$K/include/linux/"
for T in ld as ar nm objcopy objdump strip readelf size; do ln -sf "$TC$T" "$H/build/tc/box-$T"; done
printf '#!/bin/sh\nexec %sgcc -mfloat-abi=soft "$@"\n' "$TC" > "$H/build/tc/box-gcc"; chmod +x "$H/build/tc/box-gcc"
export ARCH=arm CROSS_COMPILE="$H/build/tc/box-"
km() { make -C "$K" HOSTCFLAGS="-O2 -fcommon -w -std=gnu89" KCFLAGS="-w -fno-pic -Werror=implicit-function-declaration" -j"$(nproc)" "$@"; }
cp "$H/box-dx5000.config" "$K/.config"
sed -i '/+= extract-cert$/d' "$K/scripts/Makefile"      # a program for this PC that signs kernels: not needed, and does not link with today's OpenSSL
(cd "$K" && scripts/config -e WIRELESS -m CFG80211 -d CFG80211_WEXT -d CFG80211_DEFAULT_PS -d RFKILL -d CFG80211_DEBUGFS -d CFG80211_INTERNAL_REGDB -d LOCALVERSION_AUTO \
    -e WLAN -m MAC80211 -d MAC80211_LEDS -d MAC80211_DEBUGFS -d MAC80211_MESH -m RT2X00 -m RT2800USB -e RT2800USB_RT33XX -e RT2800USB_RT35XX -e RT2800USB_RT53XX -e RT2800USB_RT55XX \
    -e WL_MEDIATEK -m MT7601U -m RTL_CARDS -m RTL8192CU -d RTLWIFI_DEBUG -d RTL8XXXU -d ATH_CARDS -d R8188EU)
km olddefconfig; km modules_prepare
! grep -E '^CONFIG_(WIRELESS_EXT|LEDS_TRIGGERS)=' "$K/.config" || { echo "wrong kernel settings"; exit 1; }
for M in net/wireless net/mac80211 drivers/net/wireless; do km M=$M modules; done
km M="$H/src/guard" modules; cp "$H/src/guard/wifiguard.ko" "$O/"; "${TC}strip" --strip-debug "$O/wifiguard.ko"; km M="$H/src/guard" clean > /dev/null
N=$K/drivers/net/wireless; R=$N/realtek/rtlwifi
for M in "$K/net/wireless/cfg80211.ko" "$K/net/mac80211/mac80211.ko" "$N/mediatek/mt7601u/mt7601u.ko" "$N"/rt2x00/{rt2x00lib,rt2x00usb,rt2800lib,rt2800usb}.ko \
    "$R"/{rtlwifi,rtl_usb}.ko "$R/rtl8192c/rtl8192c-common.ko" "$R/rtl8192cu/rtl8192cu.ko"; do "${TC}strip" --strip-debug -o "$O/${M##*/}" "$M"; echo "built ${M##*/}"; done
