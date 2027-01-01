#!/bin/bash
# build-8821cu.sh: Realtek's own driver for RTL8811CU/RTL8821CU sticks (Wi-Fi 5), for the box's kernel. Run build.sh first. Output: out/extra/8821cu.ko
# EXPERIMENTAL and an extra: unlike the other drivers it is not part of Linux, and nobody reliably adds security fixes to it. Everything a box that only
# connects does not need is left out (access point, Wi-Fi Direct, monitor, bridge, TDLS). The chip's firmware is inside. Runs on a DX 5000 since 2027-01-01.
set -e
H=$(cd "$(dirname "$0")" && pwd); S=$H/build/rtl8821cu; W=$H/build/rtl8821cu-box; K=$H/build/k; TC=$H/build/tc/box-; V=bda65aa
[ -d "$S" ] || git clone -q https://github.com/morrownr/8821cu-20210916 "$S"
git -C "$S" cat-file -e $V^{commit} 2>/dev/null || git -C "$S" fetch -q --unshallow
rm -rf "$W"; mkdir -p "$W" "$H/out/extra"; git -C "$S" archive $V | tar x -C "$W"; cd "$W"
for O in AP_MODE P2P WIFI_MONITOR TDLS BR_EXT POWER_SAVING RTW_DEBUG PLATFORM_AUTODETECT WOWLAN; do sed -i "s/^CONFIG_$O *=.*/CONFIG_$O = n/" Makefile; grep -q "^CONFIG_$O = n" Makefile; done
sed -i 's/^CONFIG_PLATFORM_I386_PC *=.*/CONFIG_PLATFORM_I386_PC = y/; /^ccflags-y += -mhard-float/d; /^ccflags-y += -mfloat-abi=hard/d' Makefile      # I386_PC: only means "little endian, cfg80211"
cat >> core/rtw_xmit.c <<'C'

#ifndef CONFIG_AP_MODE
/* built without the access point mode: no station sleeps here and no channel of our own is changed */
u8 mgmt_xmitframe_enqueue_for_sleeping_sta(_adapter *padapter, struct xmit_frame *pxmitframe) { return _FALSE; }
u8 rtw_change_bss_chbw_cmd(_adapter *adapter, int flags, u8 ifbmp, u8 excl_ifbmp, s16 req_ch, s8 req_bw, s8 req_offset) { return _SUCCESS; }
#endif
C
make -C "$W" ARCH=arm CROSS_COMPILE="$TC" KVER=4.4.159 KSRC="$K" HOSTCFLAGS="-O2 -fcommon -w -std=gnu89" KCFLAGS="-w -fno-pic -fsigned-char -Werror=implicit-function-declaration" -j"$(nproc)" modules
"${TC}strip" --strip-debug -o "$H/out/extra/8821cu.ko" 8821cu.ko; cp LICENSE "$H/out/extra/8821cu-LICENSE.txt"
# no function may be missing, and no floating point: both would only show on the box
N=$( (awk '{print $3}' "$H/box-kallsyms.txt"; "${TC}nm" "$H/out/cfg80211.ko" | awk '{print $NF}'; printf '%s\n' arm_delay_ops jiffies param_array_ops param_ops_charp param_ops_int param_ops_uint system_wq) | sort -u | comm -13 - <("${TC}nm" -u 8821cu.ko | awk '{print $2}' | sort -u))
[ -z "$N" ] || { echo "the box's kernel does not have: $N"; exit 1; }
[ "$("${TC}objdump" -d 8821cu.ko | awk '{print $3}' | grep -cE '^v(ldr|str|mov|add|mul|cvt|push|pop|ldm|stm)')" = 0 ] || { echo "floating point in the driver"; exit 1; }
echo "built 8821cu.ko"
