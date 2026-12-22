#!/bin/sh
#ES-NAME: OpenBOR 6297
# OpenBOR 6297.   ob6297.sh            -> starts OpenBOR (its own pak menu / the single pak in Paks)   [as before]
#                 ob6297.sh game.pak   -> starts just that pak: it is linked (or moved, on a FAT card) into the empty Paks folder, because OpenBOR
#                                        starts by itself when Paks holds exactly one pak; afterwards the link is removed / the pak moved back.
VER=6297
PAK="$1"

# Find the card: the folder this script sits in (<card>/roms_pandory/scripts), else the usual mount points.
ROOT="$(cd "$(dirname "$0")/../.." 2>/dev/null && pwd)"
[ -d "$ROOT/pandory/openbor/openbor-$VER" ] || for M in /media/usb0 /media/sdcard /mnt/sdcard /media/mmcblk1p1; do
    [ -d "$M/pandory/openbor/openbor-$VER" ] && ROOT="$M" && break
done

OPENBOR_DIR="$ROOT/pandory/openbor/openbor-$VER"
OPENBOR="$OPENBOR_DIR/OpenBOR"
LIBS="$ROOT/pandory/openbor/libs"
LOG="$OPENBOR_DIR/openbor-launch.log"

cd "$OPENBOR_DIR" || exit 1

if [ -n "$PAK" ]; then
    case "$PAK" in /*) ;; *) PAK="$OLDPWD/$PAK" ;; esac
    [ -f "$PAK" ] || { echo "pak not found: $PAK - starting the OpenBOR menu instead" >> "$LOG"; PAK=""; }
fi
# a pak that an earlier run moved in and could not move back (power cut): back to where it came from
if [ -f Paks/.moved-from ]; then
    M="$(cat Paks/.moved-from)"; [ -f "Paks/$(basename "$M")" ] && [ ! -e "$M" ] && mv "Paks/$(basename "$M")" "$M"
    rm -f Paks/.moved-from
fi
MOVED=""
if [ -n "$PAK" ]; then
    mkdir -p Paks
    for L in Paks/*; do [ -L "$L" ] && rm -f "$L"; done
    B="$(basename "$PAK")"
    if [ -e "Paks/$B" ]; then
        :                                   # the same pak is already in Paks: just use it
    elif ln -s "$PAK" "Paks/$B" 2>/dev/null; then
        :
    else
        # the card cannot hold links (FAT): move the pak in instead (a rename on the same card) and back afterwards
        echo "$PAK" > Paks/.moved-from && mv "$PAK" "Paks/$B" && MOVED=1
    fi
fi

{
    echo "========================================"
    echo "OpenBOR starting: $(date)"
    echo "Executable: $OPENBOR"
    echo "Library directory: $LIBS"
    echo "Working directory: $(pwd)"
    [ -n "$PAK" ] && echo "Pak: $PAK"
    echo "========================================"
} >> "$LOG"

LD_LIBRARY_PATH="$LIBS${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    "$OPENBOR" >> "$LOG" 2>&1

EXIT_CODE=$?

if [ -n "$PAK" ]; then
    for L in Paks/*; do [ -L "$L" ] && rm -f "$L"; done
    [ -n "$MOVED" ] && mv "Paks/$B" "$PAK" && rm -f Paks/.moved-from
fi

{
    echo "========================================"
    echo "OpenBOR exited with code: $EXIT_CODE"
    echo "OpenBOR ended: $(date)"
    echo "========================================"
} >> "$LOG"

exit "$EXIT_CODE"
