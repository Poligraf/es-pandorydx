#!/bin/bash
# build-more.sh [NAME ...]: more of Realtek's own drivers for newer and common USB sticks, for the box's kernel, as build-8821cu.sh: EXPERIMENTAL, without the parts a box that only
# connects does not need. Run build.sh first. Output: out/extra/NAME.ko, out/extra/NAME.ids. NAME: 8821au 8812au 88x2bu 8188eu 8188fu 8192eu
H=$(cd "$(dirname "$0")" && pwd); K=$H/build/k; TC=$H/build/tc/box-; mkdir -p "$H/out/extra" "$H/build/more"
repo() { case "$1" in 8821au) echo morrownr/8821au-20210708 1a81999 ;; 8812au) echo morrownr/8812au-20210820 4722250 ;; 88x2bu) echo morrownr/88x2bu-20210702 418d71c ;; 8188eu) echo aircrack-ng/rtl8188eus af3bf00 ;; 8188fu) echo kelebek333/rtl8188fu cefa918 ;; 8192eu) echo Mange/rtl8192eu-linux-driver c629cc9 ;; esac; }
one() {
    set -- "$1" $(repo "$1"); S=$H/build/more/rtl$1; W=$H/build/more/$1-box; [ -d "$S" ] || git clone -q https://github.com/$2 "$S"; git -C "$S" cat-file -e "$3^{commit}" 2>/dev/null || git -C "$S" fetch -q --unshallow
    rm -rf "$W"; mkdir -p "$W"; git -C "$S" archive "$3" | tar x -C "$W"; cd "$W" || return 1
    for O in AP_MODE P2P WIFI_MONITOR TDLS BR_EXT POWER_SAVING RTW_DEBUG PLATFORM_AUTODETECT WOWLAN MP_INCLUDED; do [ "$1$O" = 8188fuMP_INCLUDED ] && continue; sed -i "s/^CONFIG_$O *=.*/CONFIG_$O = n/" Makefile; done
    sed -i 's/^CONFIG_PLATFORM_I386_PC *=.*/CONFIG_PLATFORM_I386_PC = y/; /^\(ccflags-y\|EXTRA_CFLAGS\) += -mhard-float/d; /^\(ccflags-y\|EXTRA_CFLAGS\) += -mfloat-abi=hard/d' Makefile
    sed -i '/^EXTRA_CFLAGS += $(ccflags-y)$/d' Makefile      # 8192eu: refers to itself
    # 8188eu: one call as this kernel has it
    [ "$1" = 8188eu ] && python3 - <<'PY'
import re
p = 'os_dep/linux/ioctl_cfg80211.c'; s = open(p).read()
s, n = re.subn(r"cfg80211_connect_bss\(wdev_to_ndev\(pwdev\), cur_network->network\.MacAddress, bss\s*,(.*?), NL80211_TIMEOUT_UNSPECIFIED\);", r"cfg80211_connect_result(wdev_to_ndev(pwdev), cur_network->network.MacAddress,\1);", s, flags=re.S)
assert n == 1; open(p, 'w').write(s)
PY
    # built without the access point mode: no station sleeps here and no channel of our own is changed
    P=include/rtw_cmd.h; if ! grep -q "CONFIG_AP_MODE.*stand-ins" core/rtw_xmit.c; then { echo; echo '#ifndef CONFIG_AP_MODE /* stand-ins */'
        grep -q "u8 mgmt_xmitframe_enqueue_for_sleeping_sta(" include/rtw_xmit.h && echo 'u8 mgmt_xmitframe_enqueue_for_sleeping_sta(_adapter *padapter, struct xmit_frame *pxmitframe) { return _FALSE; }'
        grep -q "rtw_change_bss_chbw_cmd(_adapter \*adapter, int flags" $P && echo 'u8 rtw_change_bss_chbw_cmd(_adapter *adapter, int flags, u8 ifbmp, u8 excl_ifbmp, s16 req_ch, s8 req_bw, s8 req_offset) { return _SUCCESS; }'
        echo '#endif'; } >> core/rtw_xmit.c; fi
    make -C "$W" ARCH=arm CROSS_COMPILE="$TC" KVER=4.4.159 KSRC="$K" HOSTCFLAGS="-O2 -fcommon -w -std=gnu89" KCFLAGS="-w -fno-pic -fsigned-char -Werror=implicit-function-declaration" -j"${J:-6}" modules > "$W/build.log" 2>&1
    M=$(ls "$W"/*.ko 2>/dev/null | head -n 1); [ -n "$M" ] || { echo "$1: NOT BUILT: $(grep -m 2 -E 'error:|Error ' "$W/build.log" | tr '\n' ' ' | cut -c1-260)"; return 1; }
    N=$( (awk '{print $3}' "$H/box-kallsyms.txt"; "${TC}nm" "$H/out/cfg80211.ko" | awk '{print $NF}'; printf '%s\n' arm_delay_ops jiffies param_array_ops param_ops_charp param_ops_int param_ops_uint param_ops_byte param_ops_ushort system_wq kmalloc_caches init_net) | sort -u | comm -13 - <("${TC}nm" -u "$M" | awk '{print $2}' | sort -u) | tr '\n' ' ')
    F=$("${TC}objdump" -d "$M" | awk '{print $3}' | grep -cE '^v(ldr|str|mov|add|mul|cvt|push|pop|ldm|stm)'); [ -z "$N" ] && [ "$F" = 0 ] || { echo "$1: NOT USABLE: missing: $N floating point: $F"; return 1; }
    "${TC}strip" --strip-debug -o "$H/out/extra/$1.ko" "$M"; cp LICENSE "$H/out/extra/$1-LICENSE.txt" 2>/dev/null || cp "$H/out/extra/8821cu-LICENSE.txt" "$H/out/extra/$1-LICENSE.txt"
    echo "$1: built, $(stat -c %s "$H/out/extra/$1.ko") bytes, module name $("${TC}objcopy" -O binary -j .modinfo "$M" /dev/stdout 2>/dev/null | tr '\0' '\n' | sed -n 's/^name=//p')$(basename "$M" .ko), $(/usr/bin/modinfo -F alias "$M" | grep -c '^usb:') IDs"
}
for X in ${*:-8821au 8812au 88x2bu 8188eu 8188fu 8192eu}; do (one $X); done
