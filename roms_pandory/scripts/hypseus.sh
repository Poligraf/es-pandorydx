#!/bin/sh
#ES-SYSTEM: hypseus ; Laserdisc (Hypseus) ; es/games/hypseus ; .daphne ; cmd sh "$CARD/roms_pandory/scripts/hypseus.sh" %ROM% ; theme=daphne
# One launcher for every Hypseus game (same idea as RetroPie's daphne launcher).
#   hypseus.sh <game folder>        e.g. pandory/hypseus/vldp/aceeuro  or  roms_pandory/daphne/lair.daphne
#   hypseus.sh <NAME.daphne file>   a list entry made by the front end: line 1 = the game folder
# Everything is found from the FRAMEFILE  <folder>/<NAME>.txt :
#   <folder>/<NAME>.singe present  -> Singe game:  hypseus singe vldp -script <NAME>.singe -framefile <NAME>.txt
#   otherwise                      -> laserdisc:   hypseus <NAME> vldp -framefile <NAME>.txt   (NAME = Hypseus driver, rom roms/NAME.zip)
#   <folder>/<NAME>.commands       -> extra arguments for this game (e.g. -blend_sprites -js_range 5), optional
G="$1"
[ -f "$G" ] && [ ! -d "$G" ] && G="$(sed -n 1p "$G")"
G="${G%/}"; NAME="$(basename "$G")"; NAME="${NAME%.daphne}"
ROOT="$(cd "$(dirname "$0")/../.." 2>/dev/null && pwd)"
[ -d "$ROOT/pandory/hypseus" ] || for M in /media/usb0 /media/sdcard /mnt/sdcard /media/mmcblk1p1; do
    [ -d "$M/pandory/hypseus" ] && ROOT="$M" && break
done
H="$ROOT/pandory/hypseus"; BIN="$H/hypseus"; [ -f "$BIN" ] || BIN="$H/Hypseus"
LOG="$H/hypseus-launch.log"
[ -f "$BIN" ] || { echo "$(date): hypseus not found in $H" >> /tmp/hypseus-early.log; exit 1; }
FRAME="$G/$NAME.txt"
[ -f "$FRAME" ] || { echo "$(date): no framefile $FRAME" >> "$LOG"; exit 1; }
# the box's "default" sound device can be busy; "internal" is the one RetroArch and the front end use
export AUDIODEV="${AUDIODEV:-internal}"
# Played on "internal" the game was nearly silent: that card has a software volume ("Master Playback Volume") that sits at the
# knob's level (3% = -38 dB on the box) until a RetroArch game sets it. So the level is lifted to HYPSEUS_VOLUME percent (default 80)
# for this game when it is lower, and put back afterwards. HYPSEUS_VOLUME=0 leaves the mixer alone.
VOLCTL="Master Playback Volume"; VSET=""
VINFO="$(amixer cget name="$VOLCTL" 2>/dev/null)"
VMAX="$(echo "$VINFO" | sed -n 's/.*max=\([0-9]*\).*/\1/p' | head -n 1)"
VCUR="$(echo "$VINFO" | sed -n 's/.*: values=//p' | head -n 1)"
# ram/ may be a link into /tmp that does not exist yet after a boot
mkdir -p "$H/ram" 2>/dev/null; [ -L "$H/ram" ] && mkdir -p "$(readlink "$H/ram")" 2>/dev/null
SND="${ES_DIR:-$ROOT/pandory/es}/sound.sh"; [ -f "$SND" ] && sh "$SND"
if [ -f "$G/$NAME.singe" ]; then set -- singe vldp -script "$G/$NAME.singe"; mkdir -p "$H/ram/singe/$NAME/Cfg"
else set -- "$NAME" vldp; fi
EXTRA=""; [ -f "$G/$NAME.commands" ] && EXTRA="$(tr '\r\n' '  ' < "$G/$NAME.commands")"
echo "== $(date) $NAME ($1) $EXTRA" >> "$LOG"
if [ -n "$VMAX" ] && [ -n "$VCUR" ] && [ "${HYPSEUS_VOLUME:-80}" -gt 0 ]; then
    VWANT=$(( VMAX * ${HYPSEUS_VOLUME:-80} / 100 )); VOLD="${VCUR%%,*}"
    if [ "$VOLD" -lt "$VWANT" ]; then amixer cset name="$VOLCTL" "$VWANT,$VWANT" >/dev/null 2>&1 && VSET=1; fi
    echo "volume: $VOLCTL was $VCUR (max $VMAX), wanted at least $VWANT, changed: ${VSET:-no}" >> "$LOG"
fi
cd "$H" || exit 1
for GOV in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do [ -w "$GOV" ] && echo performance > "$GOV"; done
LD_LIBRARY_PATH="$H/libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    "$BIN" "$@" -framefile "$FRAME" -homedir "$H" -datadir "$H" -keymapfile hypinput.ini -sound_buffer "${SOUND_BUFFER:-4096}" -fullscreen $EXTRA \
    >> "$LOG" 2>&1 < /dev/null
RC=$?
echo "Hypseus exit code $RC" >> "$LOG"
[ -n "$VSET" ] && amixer cset name="$VOLCTL" "$VCUR" >/dev/null 2>&1   # the level as it was
# a failed start: the end of Hypseus' own log goes to the front end's launch.log too
[ "$RC" -ne 0 ] && { echo "hypseus failed ($RC), end of $LOG:"; tail -n 12 "$LOG"; } >&2
exit $RC
