#!/bin/sh
# Same sound setup as the stock menu does when it starts (found in its program): play on the internal card, output path HP.
# When ES starts at boot the card may not be ready yet, so the output path is retried until the mixer accepts it.
# Exit status: 0 = set up, 1 = not possible (the caller tries again before the next game). Prints one line for the log.
# USB audio switched on (usb_audio_default.sh): leave the cabinet muted
if grep -q 'pandory usb audio default' /etc/asound.conf 2>/dev/null; then echo "sound: USB audio is on, left alone"; exit 0; fi
N=0
while :; do
    [ -x /usr/bin/av_config_hp.sh ] && /usr/bin/av_config_hp.sh --set-playback internal >/dev/null 2>&1
    if amixer cset name='Playback Path' 'HP' >/dev/null 2>&1; then OK=1; else OK=""; fi
    [ -n "$OK" ] && break
    N=$((N + 1)); [ "$N" -ge 8 ] && break
    sleep 1
done
amixer -q set Master unmute >/dev/null 2>&1   # the box's MUTE key mutes at system level and it stays
if [ -n "$OK" ]; then echo "sound: set up (path HP, $N retries)"; exit 0; fi
echo "sound: the mixer did not accept the output path after $N tries"
exit 1
