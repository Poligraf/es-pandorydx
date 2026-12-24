#!/bin/sh
# The stock program snd_test sometimes keeps playing on the cabinet's sound card after switching on (through /dev/dsp).
# Then nothing else can open the card: no sound in ES or the games, and Hypseus stops. This ends snd_test, only while it is
# the one holding the card. A file "keep_snd_test" in this folder turns this off. Prints a line only when it did something.
DIR="${1:-$(cd "$(dirname "$0")" && pwd)}"
PROC="${SND_PROC:-/proc}"
[ -e "$DIR/keep_snd_test" ] && exit 0
holder() {   # pid of snd_test when it holds the cabinet's card
    for F in "$PROC"/asound/card0/pcm0p/sub*/status; do
        O="$(sed -n 's/^owner_pid *: *//p' "$F" 2>/dev/null)"
        [ -n "$O" ] && [ "$(cat "$PROC/$O/comm" 2>/dev/null)" = snd_test ] && { echo "$O"; return 0; }
    done
    return 1
}
P="$(holder)" || exit 0
kill "$P" 2>/dev/null
for N in 1 2 3 4 5; do holder > /dev/null || break; sleep 0.2 2>/dev/null || sleep 1; done
if holder > /dev/null; then kill -9 "$P" 2>/dev/null; sleep 1; fi
if Q="$(holder)"; then echo "sound: snd_test (pid $Q) still holds the card"
else echo "sound: the card was held by snd_test (pid $P): stopped it"; fi
exit 0
