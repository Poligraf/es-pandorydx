#!/bin/sh
# Brings up the network for scraping: USB-Ethernet drivers from pandory/es/drivers (shipped with ES) and DHCP, then sets the clock.
# Started in the background by es.sh. Does nothing when a network interface already has an address, or when the file
# "nonet" exists in this folder. Log: net.log
ES_DIR="${ES_DIR:-$(cd "$(dirname "$0")" && pwd)}"; CARD="${CARD:-$(cd "$ES_DIR/../.." && pwd)}"
LOG="$ES_DIR/net.log"
[ -e "$ES_DIR/nonet" ] && exit 0
echo "net: $(date)" > "$LOG"
alive() { [ -f "$ES_DIR/es.pid" ]; }   # false once a game has been started: then nothing here may run
has_ip() { ifconfig 2>/dev/null | grep -A1 -E '^(eth|usb|enx|wlan)' | grep -q 'inet addr'; }
if ! has_ip; then
    # the drivers come with ES (pandory/es/drivers): nothing is read from pandory/mods
    MODS="$ES_DIR/drivers"
    if [ ! -f "$MODS/usbnet.ko" ]; then echo "no usbnet.ko in $MODS: no network" >> "$LOG"; exit 0; fi
    alive || exit 0
    for m in mii libphy usbnet cdc_ether cdc_ncm rndis_host asix ax88179_178a r8152 dm9601 sr9700 mcs7830 rtl8150 smsc95xx; do
        [ -f "$MODS/$m.ko" ] || continue
        lsmod | grep -q "^$m " && continue
        insmod "$MODS/$m.ko" >> "$LOG" 2>&1 || echo "insmod $m failed" >> "$LOG"
    done
    sleep 2
    alive || exit 0
    for I in $(ls /sys/class/net | grep -E '^(eth|usb|enx)'); do
        ifconfig "$I" up >> "$LOG" 2>&1; sleep 3
        alive || exit 0
        udhcpc -i "$I" -n -q -t 5 >> "$LOG" 2>&1
        has_ip && break
    done
fi
if has_ip; then echo "network up" >> "$LOG"; else echo "no address: cable or adapter missing?" >> "$LOG"; exit 1; fi
# the clock starts at 1970 without a battery: certificates need the date (NTP; failing that the front end skips the date check)
alive || exit 0
if [ "$(date +%Y)" -lt 2024 ]; then
    for S in time.google.com pool.ntp.org time.cloudflare.com; do
        ntpd -q -n -p "$S" >> "$LOG" 2>&1 && break
    done
    # no ntpd, or no answer: read the date from a plain-HTTP reply (busybox wget)
    if [ "$(date +%Y)" -lt 2024 ]; then
        D="$(wget -q -S --spider -T 8 http://www.google.com 2>&1 | sed -n 's/^ *[Dd]ate: *//p' | head -n 1)"
        T="$(echo "$D" | awk '{ split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec", m, " "); for (i = 1; i <= 12; i++) if (m[i] == $3) mo = i; printf "%04d-%02d-%02d %s", $4, mo, $2, $5 }')"
        case "$T" in 20[2-9][0-9]-*) date -u -s "$T" >> "$LOG" 2>&1 ;; *) echo "could not read the date ($D)" >> "$LOG" ;; esac
    fi
    echo "date now: $(date)" >> "$LOG"
fi
exit 0
