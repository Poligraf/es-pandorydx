#!/bin/sh
# Brings up the network for scraping: USB-Ethernet drivers from pandory/es/drivers (shipped with ES), DHCP, a name server
# that answers, then the clock. Started from the front end. Does nothing when the file "nonet" exists here. Log: net.log
ES_DIR="${ES_DIR:-$(cd "$(dirname "$0")" && pwd)}"; CARD="${CARD:-$(cd "$ES_DIR/../.." && pwd)}"
LOG="$ES_DIR/net.log"
RESOLV="${NET_RESOLV:-/etc/resolv.conf}"
NAME=api.thegamesdb.net
[ -e "$ES_DIR/nonet" ] && exit 0
[ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -lt 40000 ] || : > "$LOG"   # earlier attempts of this and former starts are kept
echo "=== net: $(date)" >> "$LOG"
PROBLEM=/tmp/es-net.problem; rm -f "$PROBLEM"   # the scraper shows this line when a download fails
usb_list() {
    echo "USB devices:"
    for U in /sys/bus/usb/devices/*; do
        [ -f "$U/idVendor" ] && echo "  $(basename "$U") $(cat "$U/idVendor"):$(cat "$U/idProduct") $(cat "$U/product" 2>/dev/null)"
    done
    echo "interfaces: $(ls /sys/class/net | tr '\n' ' ')"
    dmesg 2>/dev/null | grep -i -E 'usb|eth|asix|r8152|cdc|rndis' | tail -n 15
}
stamp() { echo "[$(cut -d' ' -f1 /proc/uptime) s] $1" >> "$LOG"; }
stamp "start"
alive() { [ -f "$ES_DIR/es.pid" ]; }   # false once a game has been started: then nothing here may run
has_ip() { ifconfig 2>/dev/null | grep -A1 -E '^(eth|usb|enx|wlan)' | grep -q 'inet addr'; }
resolves() { nslookup "$NAME" > /dev/null 2>&1; }
dhcp() { ifconfig "$1" up >> "$LOG" 2>&1; sleep 3; alive || exit 0; udhcpc -i "$1" -n -q -t 5 >> "$LOG" 2>&1; }
gateway() { route -n 2>/dev/null | awk '$1 == "0.0.0.0" { print $2; exit }'; }
state() {   # everything needed to see from the log why a name does not resolve
    echo "--- $1"
    ifconfig 2>&1 | grep -A1 -E '^(eth|usb|enx|wlan)'
    echo "routes:"; route -n 2>&1
    echo "name servers ($(ls -l "$RESOLV" 2>&1)):"; cat "$RESOLV" 2>&1
}
if ! has_ip; then
    # the drivers come with ES (pandory/es/drivers): nothing is read from pandory/mods
    MODS="$ES_DIR/drivers"
    if [ ! -f "$MODS/usbnet.ko" ]; then echo "no usbnet.ko in $MODS: no network" >> "$LOG"; exit 0; fi
    alive || exit 0
    NEWRTL=; sh "$ES_DIR/rtl8153.sh" "$MODS" >> "$LOG" 2>&1 && NEWRTL=1   # a newer Realtek chip than r8152 knows: only its own drivers
    for m in mii libphy usbnet cdc_ether cdc_ncm rndis_host asix ax88179_178a r8152 dm9601 sr9700 mcs7830 rtl8150 smsc95xx; do
        [ -z "$NEWRTL" ] || break
        [ -f "$MODS/$m.ko" ] || continue
        lsmod | grep -q "^$m " && continue
        insmod "$MODS/$m.ko" >> "$LOG" 2>&1 || echo "insmod $m failed" >> "$LOG"
    done
    for N in 1 2 3 4 5 6 7 8 9 10; do   # the adapter can take a while to appear
        sleep 1
        ls /sys/class/net | grep -q -E '^(eth|usb|enx)' && break
    done
    alive || exit 0
    for I in $(ls /sys/class/net | grep -E '^(eth|usb|enx)'); do
        dhcp "$I"
        has_ip && break
    done
fi
if ! has_ip; then
    if ls /sys/class/net | grep -q -E '^(eth|usb|enx)'; then WHY="the adapter got no address: check the cable and the router"
    else WHY="no network adapter found: plug the USB Ethernet adapter in again"; fi
    echo "no address: $WHY" >> "$LOG"; echo "$WHY" > "$PROBLEM"; usb_list >> "$LOG"; exit 1
fi
alive || exit 0
stamp "address"
if ! resolves; then
    state "the address is there but $NAME does not resolve" >> "$LOG"
    # ask DHCP again: an address that was already set may have come without a route or name servers
    I="$(ifconfig 2>/dev/null | grep -oE '^(eth|usb|enx)[^ :]*' | head -n 1)"
    [ -n "$I" ] && dhcp "$I"
fi
if ! resolves; then
    # the router's name servers do not answer: put public ones first. Only the file in memory that DHCP writes.
    case "$(readlink -f "$RESOLV" 2>/dev/null)" in
        /tmp/*|/run/*|/var/*)
            OLD="$(grep '^nameserver' "$RESOLV" 2>/dev/null | head -n 1)"
            printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n%s\n' "$OLD" > "$RESOLV" 2>> "$LOG" && echo "trying public name servers (1.1.1.1, 8.8.8.8)" >> "$LOG" ;;
        *) echo "$RESOLV cannot be changed here ($(ls -l "$RESOLV" 2>&1))" >> "$LOG" ;;
    esac
fi
if resolves; then
    echo "network up: $NAME resolves" >> "$LOG"
else
    state "still not resolving" >> "$LOG"
    G="$(gateway)"
    if [ -z "$G" ]; then WHY="there is no default route (DHCP gave no router)"
    elif ! ping -c 1 -W 3 "$G" > /dev/null 2>&1; then WHY="the router $G does not answer"
    elif ! ping -c 1 -W 3 1.1.1.1 > /dev/null 2>&1; then WHY="the router answers but the internet (1.1.1.1) does not"
    else WHY="the internet answers but no name server does"; fi
    echo "network: NOT usable for scraping: $WHY" >> "$LOG"
    echo "$WHY" > "$PROBLEM"
fi
stamp "name lookup checked"
# the clock starts at 1970 without a battery: certificates need the date (NTP; failing that the front end skips the date check)
alive || exit 0
if [ "$(date +%Y)" -lt 2024 ]; then
    for S in time.google.com pool.ntp.org; do
        command -v ntpd > /dev/null 2>&1 && ntpd -q -n -p "$S" >> "$LOG" 2>&1 && break
    done
    # no ntpd, or no answer: read the date from a plain-HTTP reply (busybox wget); by address when names do not work
    for U in http://www.google.com http://1.1.1.1; do
        [ "$(date +%Y)" -lt 2024 ] || break
        D="$(wget -S --spider -T 8 "$U" 2>&1 | sed -n 's/^ *[Dd]ate: *//p' | head -n 1)"
        T="$(echo "$D" | awk '{ split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec", m, " "); for (i = 1; i <= 12; i++) if (m[i] == $3) mo = i; printf "%04d-%02d-%02d %s", $4, mo, $2, $5 }')"
        case "$T" in 20[2-9][0-9]-*) date -u -s "$T" >> "$LOG" 2>&1 ;; *) echo "could not read the date from $U ($D)" >> "$LOG" ;; esac
    done
    echo "date now: $(date)" >> "$LOG"
fi
stamp "done"
exit 0
