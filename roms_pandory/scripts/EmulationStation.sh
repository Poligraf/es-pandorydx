#!/bin/sh
# Menu entry: starts the EmulationStation front end (pandory/es). Quit it with Start > Quit.
for C in /media/usb0 /media/sdcard /mnt/sdcard /media/mmcblk1p1; do
    if [ -x "$C/pandory/es/es" ]; then exec sh "$C/pandory/es/es.sh"; fi
done
echo "ERROR: pandory/es/es not found" >&2
exit 1
