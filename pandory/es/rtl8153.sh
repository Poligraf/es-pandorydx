#!/bin/sh
# rtl8153.sh DRIVERS: USB network adapters with a newer Realtek RTL8153 (USB revision 3100 = RTL8153B, and later). The r8152 driver of Linux 4.4 does
# not know them: it changes their configuration, resets them and ends with "Unknown version 0x6010"; a Saga DX 2 Plus froze twice right after the network
# loaded the drivers. They also speak the standard protocol CDC Ethernet (their configuration 2). cdc_ether leaves this chip to r8152, but an ID given
# at run time goes before that list; "0 0" = treat it like any CDC Ethernet device.
# Call it BEFORE the other drivers are loaded. Exit 0 = there is such an adapter and only its drivers were loaded (do not load r8152), 1 = there is none.
B="${RTL_SYS:-/sys/bus/usb}"; N="$B/drivers/cdc_ether/new_id"; M="${RTL_MODULES:-/proc/modules}"; FOUND=1
mark() { echo "rtl8153: $*"; sync; }      # on the card at once: if the box stops, the log says where
for U in "$B"/devices/*; do
    [ -f "$U/idVendor" ] && [ "$(cat "$U/idVendor")" = 0bda ] && [ "$(cat "$U/idProduct")" = 8153 ] || continue
    case "$(cat "$U/bcdDevice")" in 3[1-9a-f]??|[4-9a-f]???) ;; *) continue ;; esac
    UP=; for X in "$U":*/net/*; do [ -e "$X" ] && UP=1; done; [ -z "$UP" ] || { FOUND=0; continue; }
    grep -q '^r8152 ' "$M" && { mark "r8152 is loaded already: ${U##*/} is left alone, switch the box off and on"; continue; }
    FOUND=0; C="$(cat "$U/bConfigurationValue")"
    [ ! -e "$N" ] || ! grep -qi "0bda 8153" "$N" || [ "$C" != 2 ] || continue      # done before
    mark "${U##*/} revision $(cat "$U/bcdDevice"), configuration $C"
    for D in mii usbnet cdc_ether; do grep -q "^$D " "$M" && continue; mark "loading $D"; insmod "$1/$D.ko" || mark "$D failed"; done
    [ -w "$N" ] || { mark "no cdc_ether driver"; continue; }
    grep -qi "0bda 8153" "$N" || { mark "giving the adapter to cdc_ether"; echo "0bda 8153 2 0 0" > "$N" || mark "refused"; }
    [ "$C" = 2 ] || { mark "configuration $C -> 2"; echo 2 > "$U/bConfigurationValue"; }
    mark "done"
done
exit $FOUND
