#!/bin/sh
# Asks the console's sound program (snd_test) to let go of the sound card, the way the stock menu does before every game.
# snd_test plays the stock menu's sounds and holds the card from switching on. The stock menu leaves it messages in the file
# /tmp/pipes (command, volume, size) and sends 0xCC01 before it starts a game. ES at boot runs before that menu, so nobody
# sent it, and ES and every game were silent. snd_test must keep running (never end it: the stock menu needs it); it opens
# the card again when the stock menu starts. Prints a line only when there was something to do.
PROC="${SND_PROC:-/proc}"; BOX="${SND_BOX:-/tmp/pipes}"
holds() {   # does snd_test have the cabinet's card open? Any output counts: on HDMI boxes it can hold pcm1p, which shares the clock, and then ES hangs
    for F in "$PROC"/asound/card0/pcm*p/sub*/status; do
        O="$(sed -n 's/^owner_pid *: *//p' "$F" 2>/dev/null)"
        [ -n "$O" ] && [ "$(cat "$PROC/$O/comm" 2>/dev/null)" = snd_test ] && return 0
    done
    return 1
}
nap() { sleep 0.1 2>/dev/null || sleep 1; }
holds || exit 0
N=0; while [ -e "$BOX" ] && [ "$N" -lt 20 ]; do nap; N=$((N + 1)); done   # an earlier message is still waiting
if [ -e "$BOX" ]; then echo "sound: snd_test holds the card and does not read its messages"; exit 1; fi
printf '\001\314\000\000\143\000\000\000\000' > "$BOX.es" && mv "$BOX.es" "$BOX"   # 0xCC01, volume 99, no data
N=0; while holds && [ "$N" -lt 30 ]; do nap; N=$((N + 1)); done
if holds; then
    [ -e "$BOX" ] && { rm -f "$BOX"; echo "sound: snd_test did not read the message, it still holds the card"; exit 1; }
    echo "sound: snd_test read the message but still holds the card"; exit 1
fi
echo "sound: snd_test let go of the card when asked"
exit 0
