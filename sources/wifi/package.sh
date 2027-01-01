#!/bin/bash
# package.sh ES_DIR: (EXTRA=1: also the experimental drivers for newer Realtek sticks, out/extra, see build-8821cu.sh and build-more.sh) puts wifi.sh and the folder wifi/ (drivers, login programs, firmware with licences, list of sticks) into a pandory/es folder
set -e
H=$(cd "$(dirname "$0")" && pwd); D=$1; [ -d "$D" ] || { echo "no folder $D" >&2; exit 1; }; W=$D/wifi; FW=${FIRMWARE:-/usr/lib/firmware}; L=${LICENSES:-/usr/share/licenses}
mkdir -p "$W/fw/rtlwifi" "$W/licenses"; cp "$H/src/wifi.sh" "$D/"; cp "$H"/out/*.ko "$H"/out/{wpa_supplicant,wpa_cli,wifikey,jail} "$H/src/address.sh" "$W/"
# the sticks: what the drivers themselves say they know, nothing else
[ -z "$EXTRA" ] || for X in "$H"/out/extra/*.ko; do X=$(basename "$X" .ko); F=$X; [ $X = 8188fu ] && F=rtl8188fu; cp "$H/out/extra/$X.ko" "$W/$F.ko"; cp "$H/out/extra/$X-LICENSE.txt" "$W/licenses/$X.txt"; done
for M in mt7601u rt2800usb rtl8192cu ${EXTRA:+$(cd "$H/out/extra"; ls *.ko | sed "s/.ko//")}; do F=$M; [ $M = 8188fu ] && F=rtl8188fu; /usr/bin/modinfo -F alias "$W/$F.ko" | sed -n "s/^usb:v\(....\)p\(....\)d.*/\1:\2 $M/p"; done | tr 'A-F' 'a-f' | sort -u > "$W/sticks.txt"
for F in mt7601u.bin rt2870.bin rtlwifi/rtl8192cufw.bin rtlwifi/rtl8192cufw_A.bin rtlwifi/rtl8192cufw_B.bin rtlwifi/rtl8192cufw_TMSC.bin; do zstd -dqf "$FW/$F.zst" -o "$W/fw/$F"; done
for F in LICENCE.ralink_a_mediatek_company_firmware LICENCE.ralink-firmware.txt LICENCE.rtlwifi_firmware.txt; do cp "$(find "$L" -name "$F" | head -n 1)" "$W/licenses/"; done
cp "$H/build/hostap/COPYING" "$W/licenses/wpa_supplicant.txt"; cp "$H/build/libnl/COPYING" "$W/licenses/libnl.txt"
chmod 755 "$D/wifi.sh" "$W"/{address.sh,wpa_supplicant,wpa_cli,wifikey,jail}; echo "$(wc -l < "$W/sticks.txt") sticks, $(du -sk "$W" | cut -f1) KB"
