#!/bin/sh
# address.sh: called by udhcpc. What the router sends is only used when it looks like an address: nothing else of it reaches the shell or a file.
ROOT="${WIFI_ROOT:-}"
ip() { case "$1" in ""|*[!0-9.]*|.*|*.|*..*) return 1 ;; esac; O="$IFS"; IFS=.; set -- $1; IFS="$O"; [ $# = 4 ] || return 1; for X; do [ "${#X}" -le 3 ] && [ "$X" -le 255 ] || return 1; done; }
set -f; case "$interface" in ""|*[!a-z0-9]*) exit 1 ;; esac
case "$1" in
    deconfig) ifconfig "$interface" 0.0.0.0 ;;
    bound|renew)
        M="${subnet:-255.255.255.0}"; ip "$ip" && ip "$M" || exit 1
        case "$ip" in 0.*|127.*|22[4-9].*|2[345][0-9].*) exit 1 ;; esac
        ifconfig "$interface" "$ip" netmask "$M" || exit 1
        while route del default gw 0.0.0.0 dev "$interface" 2>/dev/null; do :; done
        for G in $router; do ip "$G" && { route add default gw "$G" dev "$interface"; break; }; done
        L=""; N=0; for S in $dns; do ip "$S" && [ "$N" -lt 3 ] && { L="${L}nameserver $S
"; N=$((N + 1)); }; done
        [ -n "$L" ] && printf '%s' "$L" > "$ROOT/tmp/es-wifi/addr/dns" ;;
esac
exit 0
