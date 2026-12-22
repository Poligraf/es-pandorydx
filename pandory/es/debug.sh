#!/bin/sh
# Diagnostics for Pandory ES. es.sh starts this while pandory/es/debug exists. It only reads; the one file it writes is
# es-debug.log plus the raw controller recordings es-input-*.bin, all in pandory/es/.
D="${1:-.}"; OUT="$D/es-debug.log"
SECS="${ES_DEBUG_SECS:-60}"          # how long the controllers are recorded
R="${ES_DEBUG_ROOT:-}"               # test hook: another root for /sys, /proc, /dev and /tmp

sec() { echo; echo "===== $* ====="; }
show() { for F in "$@"; do [ -e "$F" ] && { echo "--- $F"; cat "$F" 2>/dev/null | head -n 80; echo; }; done; }

screen() {
    for C in "$R"/sys/class/drm/card*-*; do
        [ -d "$C" ] || continue
        echo "--- $C: status $(cat "$C/status" 2>/dev/null), enabled $(cat "$C/enabled" 2>/dev/null)"
        echo "modes: $(tr '\n' ' ' < "$C/modes" 2>/dev/null)"
    done
    show "$R/sys/class/graphics/fb0/virtual_size" "$R/sys/class/graphics/fb0/modes" "$R/tmp/drm_mode.cfg" "$R/tmp/pandory_display"
}
# which plane shows which buffer, at what position and size (this is what tells where ES's picture really is)
planes() {
    [ -e "$R/sys/kernel/debug/dri/0/summary" ] || mount -t debugfs none /sys/kernel/debug 2>/dev/null
    show "$R/sys/kernel/debug/dri/0/summary" "$R/sys/kernel/debug/dri/0/state"
    command -v modetest >/dev/null 2>&1 && { echo "--- modetest"; modetest -M rockchip -p 2>&1 | head -n 150; }
}

{
    echo "Pandory ES diagnostics, uptime $(cut -d' ' -f1 /proc/uptime) s"
    sec "system"; show "$R/proc/cmdline" "$R/proc/version"; grep -E 'MemTotal|MemAvailable' "$R/proc/meminfo"
    sec "screen before ES"; screen
    sec "input devices"; show "$R/proc/bus/input/devices"
    ls -l "$R"/dev/input "$R"/dev/input/by-id 2>&1
    sec "ES input config"; cat "$D/home/.emulationstation/es_input.cfg" 2>&1
} > "$OUT"
sync

# record the raw events of every input device (16 bytes an event)
rm -f "$D"/es-input-*.bin
PIDS=""
for E in "$R"/dev/input/event*; do
    [ -e "$E" ] || continue
    N="${E##*/}"
    cat "$E" > "$D/es-input-$N.bin" 2>/dev/null &
    PIDS="$PIDS $!"
done

sleep "${ES_DEBUG_PLANES_AFTER:-15}"
{ sec "screen while ES runs"; screen; planes; } >> "$OUT" 2>&1
sync
sleep "$SECS"
for P in $PIDS; do kill "$P" 2>/dev/null; done

{
    sec "recorded events (bytes per device; 0 = nothing came from it)"
    for F in "$D"/es-input-*.bin; do [ -e "$F" ] && echo "${F##*/}: $(wc -c < "$F") bytes"; done
    sec "es.log"; tail -n 80 "$D/es.log" 2>&1
    sec "ES's own log (screen and joysticks)"
    grep -i -E 'window|joystick|GL |input|resolution|error|built' "$D/home/.emulationstation/es_log.txt" 2>/dev/null | head -n 60
    sec "done"
} >> "$OUT" 2>&1
sync
