#!/bin/sh
# Same sound setup as the stock menu does when it starts (found in its program): play on the internal card, output path HP.
# When ES starts at boot the stock menu may not have done it yet; a port started from the stock list used to "fix" the sound.
# Usage: sound.sh   (log lines go to launch.log of the caller)
[ -x /usr/bin/av_config_hp.sh ] && /usr/bin/av_config_hp.sh --set-playback internal >/dev/null 2>&1
amixer cset name='Playback Path' 'HP' >/dev/null 2>&1
exit 0
