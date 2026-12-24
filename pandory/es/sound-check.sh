#!/bin/sh
# Records who holds the cabinet's sound card. It only reads /proc: the card is never opened and no program is touched.
# Prints one line; when another program holds the card, the details go to sound.log. Usage: sound-check.sh ES_DIR LABEL
DIR="$1"; LABEL="$2"; LOG="$DIR/sound.log"
PROC="${SND_PROC:-/proc}"
for F in "$PROC"/asound/card0/pcm0p/sub*/status; do
    O="$(sed -n 's/^owner_pid *: *//p' "$F" 2>/dev/null)"
    [ -n "$O" ] || continue
    C="$(cat "$PROC/$O/comm" 2>/dev/null)"
    [ "$C" = es ] && continue
    [ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 100000 ] && : > "$LOG"
    { echo "=================== $LABEL, uptime $(cut -d' ' -f1 /proc/uptime) s"; cat "$F"; echo "owner: $C (pid $O)"; } >> "$LOG" 2>&1
    echo "sound check ($LABEL): the card is held by $C (pid $O): no sound until it lets go (see sound.log)"
    exit 0
done
echo "sound check ($LABEL): no other program holds the card"
