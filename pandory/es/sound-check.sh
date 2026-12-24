#!/bin/sh
# Finds out why there is no sound: plays a moment of silence on the outputs and, when the cabinet's output ("internal")
# cannot be opened, writes who holds the sound card to sound.log. Prints one line. Usage: sound-check.sh ES_DIR LABEL
DIR="$1"; LABEL="$2"; LOG="$DIR/sound.log"
command -v aplay > /dev/null 2>&1 || { echo "sound check: no aplay on this system"; exit 0; }
head -c 8820 /dev/zero > /tmp/es-silence.raw
try() {   # $1 = output; a stuck player is ended after 3 s
    aplay -q -D "$1" -t raw -f S16_LE -r 44100 -c 2 /tmp/es-silence.raw > /tmp/es-aplay.err 2>&1 &
    P=$!
    ( sleep 3; kill "$P" 2>/dev/null ) > /dev/null 2>&1 &
    W=$!
    wait "$P"; RC=$?
    kill "$W" 2>/dev/null
    [ "$RC" = 0 ] && { echo "$1 ok"; return 0; }
    echo "$1 FAILS ($(tail -n 1 /tmp/es-aplay.err))"; return 1
}
if RES="$(try internal)"; then echo "sound check ($LABEL): $RES"; exit 0; fi
RES="$RES, $(try default), $(try hdmi)"
[ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 100000 ] && : > "$LOG"
{
    echo "=================== $LABEL, uptime $(cut -d' ' -f1 /proc/uptime) s"
    echo "$RES"
    cat /proc/asound/cards 2>&1
    for F in /proc/asound/card*/pcm*p/sub*/status; do
        echo "--- $F"; cat "$F" 2>&1
        O="$(sed -n 's/^owner_pid *: *//p' "$F" 2>/dev/null)"
        [ -n "$O" ] && echo "owner: $(cat "/proc/$O/comm" 2>/dev/null): $(tr '\000' ' ' < "/proc/$O/cmdline" 2>/dev/null)"
    done
    echo "--- programs with a sound device open or mapped"
    for P in /proc/[0-9]*; do
        H="$( { ls -l "$P/fd" 2>/dev/null; cat "$P/maps" 2>/dev/null; } | grep -o -E '/dev/(snd/[A-Za-z0-9]+|dsp[0-9]*|audio[0-9]*)' | sort -u | tr '\n' ' ')"
        [ -n "$H" ] && echo "$(basename "$P") $(cat "$P/comm" 2>/dev/null): $H"
    done
    echo "--- mixer: $(amixer cget name='Playback Path' 2>/dev/null | grep ': values=' | tr -d ' ') $(amixer sget Master 2>/dev/null | tail -n 1 | tr -s ' ')"
    echo "--- processes"; ps 2>&1
} >> "$LOG" 2>&1
echo "sound check ($LABEL): $RES (details in sound.log)"
