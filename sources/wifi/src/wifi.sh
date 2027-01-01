#!/bin/sh
# wifi.sh: Wi-Fi with a USB stick, started only from the ES menu (WI-FI). Nothing here starts by itself, and es.sh switches it off before a game.
#   wifi.sh scan               looks for the stick, loads its driver, writes the networks to $R/list: "<signal>|<ok or why not>|<name in hex>"
#   wifi.sh connect keep|once  stdin: line 1 the name in hex, line 2 the password. keep = the login is kept on the card, locked to this box (wifikey)
#   wifi.sh saved              connects with the kept login          wifi.sh forget   deletes it          wifi.sh stop   everything off
# $R/state, one line for the menu:  WORKING text | LIST number | OK address | ERROR text | OFF
# Safety: only WPA2 with AES. The kernel on the box is old and has no firewall: wifiguard.ko (memory only, nothing on the box is changed) drops all that is
# not an answer to the box, and with any program that takes connections from the network Wi-Fi stays off all the same. What talks to strangers is not root (jail).
# No password in a file, a log or a command line. Names of networks come from strangers: they are only handled in hex.
ES_DIR="${ES_DIR:-$(cd "$(dirname "$0")" && pwd)}"; D="$ES_DIR/wifi"; KEY="$D/login.key"; ROOT="${WIFI_ROOT:-}"      # WIFI_ROOT: tests
R="$ROOT/tmp/es-wifi"; SYS="$ROOT/sys"; PROC="$ROOT/proc"; Z="${WIFI_NAP:-1}"; PATH="$PATH:/sbin:/usr/sbin"; umask 077
if [ -L "$R" ] || { [ -e "$R" ] && [ ! -d "$R" ]; }; then echo "$R is not a folder" >&2; exit 1; fi
mkdir -p "$R" && chmod 711 "$R" || exit 1      # 711: the login and address programs reach their own files in it, nothing else
BUILT=20270101      # no clock may say an earlier day than this version is from
LU=64001; AU=64002      # the users these two programs run as (jail.c): they own nothing else
LOG="$R/log"
say() { echo "[$(cut -d. -f1 "$PROC/uptime" 2>/dev/null) s] $*" >> "$LOG"; }
state() { echo "$*" > "$R/state.new" && mv "$R/state.new" "$R/state"; say "$*"; }
nap() { N1=0; while [ "$N1" -lt "$1" ]; do sleep "$Z"; N1=$((N1 + 1)); done; }
dev() { for I in "$SYS"/class/net/*; do [ -e "$I/phy80211" ] && { echo "${I##*/}"; return; }; done; }
cli() { "$D/jail" $LU "$D/wpa_cli" -p "$R/ctrl" -s "$R/ctrl" -i "$IF" "$@" 2>/dev/null < /dev/null; }
big() { echo "$*" | tr 'a-z' 'A-Z'; }
modules() {     # driver -> its files, in order
    case "$1" in
        rtl8192cu) echo "mac80211 rtlwifi rtl_usb rtl8192c-common rtl8192cu" ;;
        rt2800usb) echo "mac80211 rt2x00lib rt2x00usb rt2800lib rt2800usb" ;;
        mt7601u) echo "mac80211 mt7601u" ;;
        8188fu) echo "rtl8188fu" ;;
        8*) echo "$1" ;;      # newer chips: Realtek's own drivers, need no mac80211. Experimental
    esac
}
options() { case "$1" in rtl8192cu) echo "swenc=1" ;; esac; }      # AES by the kernel's own maintained code, not by the stick
end_program() {     # $1 = its pid file
    [ -s "$1" ] && read -r P < "$1" || return
    case "$P" in ""|*[!0-9]*|0|1) return ;; esac
    kill "$P" 2>/dev/null; N=0; while kill -0 "$P" 2>/dev/null; do N=$((N + 1)); [ "$N" -gt 5 ] && { kill -9 "$P" 2>/dev/null; break; }; nap 1; done
}
quit_programs() { end_program "$R/dhcp.pid"; end_program "$R/wpa.pid"; rm -f "${R:?}/dhcp.pid" "${R:?}/wpa.pid" "${R:?}/empty"; }
radio_off() { quit_programs; rm -f "${R:?}/login"; IF="$(dev)"; [ -n "$IF" ] && ifconfig "$IF" down 2>/dev/null; }
stop() {
    radio_off
    for M in rtl8192cu rtl8192c_common rtl_usb rtlwifi rt2800usb rt2800lib rt2x00usb rt2x00lib mt7601u 8821cu 8821au 8812au 88x2bu 8188eu rtl8188fu 8192eu mac80211 cfg80211 wifiguard; do
        grep -q "^$M " "$PROC/modules" 2>/dev/null && { rmmod "$M" 2>> "$LOG" || say "$M stays loaded"; }
    done
    if [ -f "$R/before" ]; then while read -r V; do [ -n "${V#*=}" ] && { echo "${V#*=}" > "$PROC/sys/net/ipv4/${V%%=*}"; } 2>/dev/null; done < "$R/before"; rm -f "${R:?}/before"; fi      # Ethernet and games find everything as it was
    if [ -f "$R/resolv.old" ]; then cat "$R/resolv.old" > "$ROOT/etc/resolv.conf"; fi
    rm -f "${R:?}/resolv.old" "${R:?}/list"
}
fail() { radio_off; rm -f "${KEY:?}.try" "${R:?}/new"; state "ERROR $*"; exit 1; }
# programs on this box that wait for connections from outside. tcp: state 0A = listening; udp: 07. 127.x is only reachable from inside
listeners() {
    for T in tcp udp; do awk -v t="$T" -v s="$([ "$T" = tcp ] && echo 0A || echo 07)" 'function h(x, i, v) { v = 0; for (i = 1; i <= length(x); i++) v = v * 16 + index("0123456789ABCDEF", substr(x, i, 1)) - 1; return v }
        NR > 1 && $4 == s { split($2, a, ":"); if (substr(a[1], 7, 2) != "7F") printf "%s port %d ", t, h(a[2]) }' "$PROC/net/$T" 2>/dev/null; done
}
closed() {
    [ -d "$ROOT/tmp/es-share" ] && sh "$ES_DIR/share.sh" stop > /dev/null 2>&1      # the network folder starts again when it is asked for
    [ -r "$PROC/net/tcp" ] && [ -r "$PROC/net/udp" ] || fail "CANNOT CHECK WHICH PROGRAMS LISTEN TO THE NETWORK"
    L="$(listeners)"; [ -z "$L" ] || fail "NOT SAFE: A PROGRAM ON THIS BOX TAKES CONNECTIONS FROM THE NETWORK ($(big $L)). STOP IT FIRST"
}
harden() {      # answers nobody, believes no redirects, and the known attack on TCP's SACK in kernels of this age has nothing to work on
    for V in icmp_echo_ignore_all=1 icmp_echo_ignore_broadcasts=1 ipfrag_low_thresh=0 ipfrag_high_thresh=0 tcp_sack=0 ip_forward=0 conf/all/accept_redirects=0 conf/all/secure_redirects=0 conf/all/send_redirects=0 conf/all/accept_source_route=0 \
        conf/all/rp_filter=1 conf/all/arp_ignore=1 conf/all/arp_announce=2 conf/all/arp_accept=0 conf/default/accept_redirects=0 conf/default/accept_source_route=0 conf/default/rp_filter=1 "conf/$IF/accept_redirects=0" "conf/$IF/secure_redirects=0" "conf/$IF/accept_source_route=0"; do
        F="$PROC/sys/net/ipv4/${V%=*}"; X=""; { read -r X < "$F"; } 2>/dev/null; case "$V" in conf/"$IF"/*) ;; *) grep -q "^${V%=*}=" "$R/before" 2>/dev/null || echo "${V%=*}=$X" >> "$R/before" ;; esac; { echo "${V#*=}" > "$F"; } 2>/dev/null; X=""; { read -r X < "$F"; } 2>/dev/null; [ "$X" = "${V#*=}" ] || fail "COULD NOT SET $(big "${V%=*}")"
    done
}
guarded() { read -r G < "$SYS/module/wifiguard/parameters/guarded"; case "$G" in ""|*[!0-9]*|0) false ;; esac; } 2>/dev/null
driver() {      # finds the stick and loads what it needs. Without the firewall (wifiguard.ko, hooked into the stick's interface) it is not switched on
    IF="$(dev)"; [ -n "$IF" ] && { guarded || fail "THE FIREWALL IS NOT ACTIVE"; return; }
    [ "$(cat "$PROC/sys/kernel/osrelease" 2>/dev/null)" = 4.4.159 ] || fail "THESE DRIVERS ARE FOR KERNEL 4.4.159, THIS BOX HAS ANOTHER ONE"
    W=""; for U in "$SYS"/bus/usb/devices/*; do
        [ -f "$U/idVendor" ] || continue; ID="$(cat "$U/idVendor"):$(cat "$U/idProduct")"
        X="$(sed -n "s/^$ID //p" "$D/sticks.txt" | head -n 1)"; [ -n "$X" ] && { W="$X"; say "stick $ID, driver $W"; break; }
    done
    [ -n "$W" ] || fail "NO WI-FI STICK FOUND THAT THIS VERSION KNOWS. PLUG IT IN AND TRY AGAIN"
    L="$(modules "$W")"; [ -n "$L" ] || fail "NO DRIVER FOR THIS STICK"
    printf '%s' "$D/fw" > "$SYS/module/firmware_class/parameters/path" || fail "COULD NOT SET THE FIRMWARE FOLDER"
    case "$W" in 8*) state "WORKING LOADING THE EXPERIMENTAL DRIVER" ;; *) state "WORKING LOADING THE DRIVER" ;; esac
    for M in wifiguard cfg80211 $L; do grep -q "^$(echo "$M" | tr - _) " "$PROC/modules" || insmod "$D/$M.ko" $(options "$M") 2>> "$LOG" || fail "THE DRIVER $(big "$M") DID NOT LOAD"; done
    N=0; while IF="$(dev)"; [ -z "$IF" ]; do N=$((N + 1)); [ "$N" -gt 15 ] && fail "THE STICK DOES NOT ANSWER"; nap 1; done
    guarded || fail "THE FIREWALL IS NOT ACTIVE"
}
login_program() {   # $1 = settings file
    rm -rf "${R:?}/ctrl" "${R:?}/wpa.pid"; mkdir "$R/ctrl" && : > "$R/wpa.pid" && chown $LU:$LU "$R/ctrl" "$R/wpa.pid" "$1" || fail "COULD NOT MAKE THE LOGIN PROGRAM'S FOLDER"
    "$D/jail" $LU "$D/wpa_supplicant" -D nl80211 -i "$IF" -c "$1" -P "$R/wpa.pid" -B -f /dev/null >> "$LOG" 2>&1 < /dev/null || fail "THE LOGIN PROGRAM DID NOT START"
    N=0; until cli ping | grep -q PONG; do N=$((N + 1)); [ "$N" -gt 10 ] && fail "THE LOGIN PROGRAM DOES NOT ANSWER"; nap 1; done
}
name_of() {     # the network's name in hex, from the raw part of a "bss" answer; nothing when it is hidden or wrong
    sed -n 's/^ie=\([0-9a-fA-F]*\)$/\1/p' "$1" | head -n 1 | awk 'function h(x) { x = tolower(x); return (index("0123456789abcdef", substr(x, 1, 1)) - 1) * 16 + index("0123456789abcdef", substr(x, 2, 1)) - 1 }
        { for (p = 1; p + 3 <= length($0); p += 4 + 2 * n) { n = h(substr($0, p + 2, 2)); if (substr($0, p, 2) == "00") { if (n >= 1 && n <= 32 && p + 3 + 2 * n <= length($0)) print tolower(substr($0, p + 4, 2 * n)); exit } } }'
}
scan() {
    state "WORKING LOOKING FOR THE STICK"; driver; quit_programs; ifconfig "$IF" up 2>> "$LOG" || fail "THE STICK DOES NOT START"
    printf 'ctrl_interface=%s\nap_scan=1\n' "$R/ctrl" > "$R/empty"; login_program "$R/empty"
    state "WORKING LOOKING FOR NETWORKS"; : > "$R/list.new"
    T=0; while [ "$T" -lt 3 ]; do T=$((T + 1)); cli scan > /dev/null; nap 6; [ "$(cli scan_results | wc -l)" -gt 1 ] && break; say "nothing heard, try $T"; done
    cli scan_results | awk -F '\t' 'NR > 1 && $1 ~ /^[0-9a-f][0-9a-f]:[0-9a-f:]+$/ { print $1, $3 }' | head -n 60 > "$R/seen"
    while read -r B S; do
        cli bss "$B" > "$R/bss"; NAME="$(name_of "$R/bss")"; FL="$(sed -n 's/^flags=//p' "$R/bss" | head -n 1)"
        case "$NAME" in "") continue ;; *[!0]*) ;; *) continue ;; esac
        case "$FL" in *WPA2-[?]*|*WPA2-*TKIP*) K="UNSAFE: TKIP IS STILL ON" ;; *WPA2-*PSK*CCMP*) K=ok ;; *EAP*) K="COMPANY LOGIN" ;; *SAE*|*WPA2--*) K="ONLY WPA3" ;; *WPA*) K="OLD AND UNSAFE (WPA1, TKIP)" ;; *WEP*) K="OLD AND UNSAFE (WEP)" ;; *) K="OPEN, NO PASSWORD" ;; esac
        case "$S" in ""|*[!0-9-]*) S=-99 ;; esac; echo "$S|$K|$NAME" >> "$R/list.new"
    done < "$R/seen"
    sort -t '|' -k1,1 -rn "$R/list.new" | awk -F '|' '!seen[$3]++' > "$R/list"; rm -f "${R:?}/list.new" "${R:?}/seen" "${R:?}/bss"
    radio_off; [ -s "$R/list" ] || fail "NO NETWORK FOUND"; state "LIST $(wc -l < "$R/list" | tr -d ' ')"
}
# The box starts in 1970, and then no certificate is valid: ES could not load anything. The date comes from the first line "Date:" of a web page, read without
# root's rights. It is a stranger's word: only an exact date between this version's day and 2036 is taken.
clock() {
    P="$ROOT/tmp/es-net.problem"; rm -f "$P"; [ "$(date +%Y%m%d)" -ge "$BUILT" ] && return
    state "WORKING SETTING THE CLOCK"
    for U in http://www.google.com http://1.1.1.1; do
        C="$("$D/jail" $AU wget -S --spider -T 8 "$U" 2>&1 < /dev/null | head -c 4000 | tr -d '\r' | sed -n 's/^ *[Dd]ate: *//p' | head -n 1 | awk '
            /^[A-Z][a-z][a-z], [0-3][0-9] [A-Z][a-z][a-z] 20[0-9][0-9] [0-2][0-9]:[0-5][0-9]:[0-5][0-9] GMT$/ { m = index("JanFebMarAprMayJunJulAugSepOctNovDec", $3); if (m % 3 == 1) printf "%s-%02d-%s %s", $4, (m + 2) / 3, $2, $5 }')"
        N="$(echo "${C%% *}" | tr -d -)"
        [ -n "$N" ] && [ "$N" -ge "$BUILT" ] && [ "$N" -lt 20370101 ] && date -u -s "$C" > /dev/null 2>&1 && { say "clock: $C, from $U"; return; }
        say "no usable date from $U"
    done
    echo "the clock of this box could not be set, so nothing can be loaded safely: switch Wi-Fi off and on again" > "$P"
}
numbers() { read -r G1 < "$SYS/module/wifiguard/parameters/passed"; read -r G2 < "$SYS/module/wifiguard/parameters/dropped"; echo "firewall let in $G1, dropped $G2, stick $(sed -n "s/^ *$IF: *//p" "$PROC/net/dev" | awk '{ print "received " $2 " errors " $3 " dropped " $4 ", sent " $10 " errors " $11 }')"; } 2>/dev/null
names_ok() { "$D/jail" $AU ping -c 1 -W 2 www.google.com 2>/dev/null < /dev/null | grep -q "^PING .*([0-9.]*)"; }      # only the name counts, not the answer. nslookup also asks for the name of every address: 80 s
# does anything come through? Every step leaves its numbers in the log, so that a log shows where it stops
check() {
    state "WORKING CHECKING THE CONNECTION"; GW="$(route -n 2>/dev/null | awk -v i="$IF" '$1 == "0.0.0.0" && $8 == i { print $2; exit }')"
    say "check: start, $(numbers)"
    if ping -c 3 -W 2 "${GW:-0.0.0.0}" > /dev/null 2>&1; then say "check: router $GW answers, $(numbers)"; else say "check: router ${GW:-none} does not answer, $(numbers), neighbours: $(awk 'NR > 1 { printf "%s %s %s; ", $1, $3, $6 }' "$PROC/net/arp" 2>/dev/null)"; fi
    if names_ok; then say "check: names work, $(numbers)"; return; fi
    say "check: no name server answers ($(tr '\n' ' ' < "$ROOT/etc/resolv.conf")), $(numbers)"
    { echo "nameserver 1.1.1.1"; echo "nameserver 8.8.8.8"; head -n 1 "$R/dns"; } > "$ROOT/etc/resolv.conf" 2>/dev/null
    if names_ok; then say "check: names work with public name servers"; return; fi
    say "check: public name servers do not answer either, $(numbers)"; return 1
}
online() {      # $R/login is there (in memory, only root can read it)
    state "WORKING CONNECTING"; ifconfig "$IF" up 2>> "$LOG" || fail "THE STICK DOES NOT START"
    login_program "$R/login"; rm -f "${R:?}/login"      # it is read: the key is now only in the program's memory
    N=0; HS=""; while S="$(cli status | sed -n 's/^wpa_state=//p')"; [ "$S" != COMPLETED ]; do
        N=$((N + 1)); [ "$S" = 4WAY_HANDSHAKE ] && HS=1
        [ "$N" -gt "${WIFI_WAIT:-30}" ] && { [ -n "$HS" ] && fail "THE PASSWORD IS WRONG"; fail "THIS NETWORK DOES NOT ANSWER, OR THE PASSWORD IS WRONG"; }; nap 1
    done
    cli status > "$R/status"; grep -q '^pairwise_cipher=CCMP$' "$R/status" && grep -q '^key_mgmt=WPA2-PSK' "$R/status" || fail "THE NETWORK DID NOT USE WPA2 WITH AES"
    rm -f "${R:?}/status"; harden; state "WORKING ASKING FOR AN ADDRESS"
    [ -f "$R/resolv.old" ] || cat "$ROOT/etc/resolv.conf" > "$R/resolv.old" 2>/dev/null
    rm -rf "${R:?}/addr" "${R:?}/dhcp.pid"; mkdir "$R/addr" && : > "$R/dhcp.pid" && chown $AU:$AU "$R/addr" "$R/dhcp.pid" || fail "COULD NOT MAKE THE ADDRESS PROGRAM'S FOLDER"
    WIFI_ROOT="$ROOT" "$D/jail" $AU udhcpc -i "$IF" -s "$D/address.sh" -p "$R/dhcp.pid" -t 6 -T 3 -b -S > /dev/null 2>&1 < /dev/null
    N=0; while IP="$(ifconfig "$IF" 2>/dev/null | sed -n 's/.*inet addr:\([0-9.]*\).*/\1/p')"; [ -z "$IP" ] || [ "$IP" = 0.0.0.0 ]; do N=$((N + 1)); [ "$N" -gt 25 ] && fail "THE ROUTER GAVE NO ADDRESS"; nap 1; done
    # the name servers: checked once more here, because this part is done by root
    nap 1; [ -f "$R/addr/dns" ] && [ ! -L "$R/addr/dns" ] && head -c 200 "$R/addr/dns" | grep -E '^nameserver ([0-9]{1,3}[.]){3}[0-9]{1,3}$' | head -n 3 > "$R/dns" && [ -s "$R/dns" ] && cat "$R/dns" > "$ROOT/etc/resolv.conf"
    chmod 644 "$ROOT/etc/resolv.conf"      # the clock's web page is asked for without root's rights
    if check; then clock; else echo "Wi-Fi is connected, but nothing comes through. The details are in the file wifi/last.log" > "$ROOT/tmp/es-net.problem"; fi
    cat "$LOG" > "$D/last.log" 2>/dev/null      # no password and no key is ever in it
    closed; state "OK $IP"
}
busy() { [ -s "$R/busy" ] && read -r P < "$R/busy" && case "$P" in ""|*[!0-9]*|0|1) false ;; esac && kill -0 "$P" 2>/dev/null; }
if [ "$1" = stop ]; then busy && { kill "$P" 2>/dev/null; nap 1; }      # what is still being done ends first
else busy && exit 1; echo $$ > "$R/busy"; trap 'rm -f "${R:?}/busy"' EXIT; trap 'exit 1' HUP INT TERM; fi
case "$1" in
    scan) : > "$LOG"; scan ;;
    connect)    # the password first: from standard input straight into wifikey
        T=-; [ "$2" = keep ] && T="$KEY.try"; M="$("$D/wifikey" new "$T" "$R/new" 2>&1)" || fail "$(big "$M")"
        exec < /dev/null; quit_programs; mv "$R/new" "$R/login"; closed; driver; online
        [ "$2" = keep ] && { mv "$KEY.try" "$KEY" || say "the login could not be kept"; } ;;      # only a login that works is kept
    saved) quit_programs; M="$("$D/wifikey" load "$KEY" "$R/login" 2>&1)" || fail "$(big "${M:-no login is kept}")"; closed; driver; online ;;
    forget) rm -f "${KEY:?}"; state "OFF" ;;
    stop) stop; rm -f "${R:?}/busy"; state "OFF" ;;
    *) echo "wifi.sh scan | connect keep|once | saved | forget | stop" >&2; exit 2 ;;
esac
