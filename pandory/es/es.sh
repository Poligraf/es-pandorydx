#!/bin/sh
# EmulationStation front end for Pandory DX. Start it from the stock menu (Scripts > EmulationStation);
# quitting it (Start > Quit) returns to the stock menu. Files: <card>/pandory/es/.
CARD=""
for C in $ES_CARD /media/usb0 /media/sdcard /mnt/sdcard /media/mmcblk1p1; do
    if [ -x "$C/pandory/es/es" ]; then CARD="$C"; break; fi
done
[ -n "$CARD" ] || { echo "ERROR: pandory/es/es not found" >&2; exit 1; }
ES_DIR="$CARD/pandory/es"; LOG="$ES_DIR/es.log"
cd "$ES_DIR" || exit 1
echo "es start: card $CARD, uptime $(cut -d' ' -f1 /proc/uptime) s, $(grep MemAvailable /proc/meminfo)" > "$LOG"

# governor: fast from the very start (building the system list and starting the front end are slow on a cold boot), put back afterwards
OLDGOV="$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null)"
for G in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do echo performance > "$G" 2>/dev/null; done


# FFmpeg comes from the mpv package (mpv.zip: <card>/pandory/mpv/libs).
LIBS="$CARD/pandory/mpv/libs"
if [ ! -f "$LIBS/libavcodec.so.58" ]; then
    echo "ERROR: $LIBS/libavcodec.so.58 missing: install mpv.zip first" | tee -a "$LOG" >&2
    exit 1
fi

# a clean card: pandory.xml, keymaps, folders, a test game and RetroArch's settings are created when missing
sh "$ES_DIR/setup.sh" "$CARD" "$ES_DIR" >> "$LOG" 2>&1

# videos: movies/<romname>.mp4 on the card (first folder that exists)
ES_VIDEO_DIR=""
for D in "$CARD/movies" "$CARD/pandory/movies"; do
    if [ -d "$D" ]; then ES_VIDEO_DIR="$D"; break; fi
done
echo "videos: ${ES_VIDEO_DIR:-none found}" >> "$LOG"

# the system list names this card's folders
# The list is built into a temporary file and only used when it looks complete; otherwise the prebuilt list (or the last good one) is used.
CFG=home/.emulationstation/es_systems.cfg
# v44: when nothing that goes into the list changed since the last start (systems.txt, mksystems.sh, the scripts and the Hypseus game
# folders: contents and names, no dates), the list from the last start is used as it is.  Delete home/.emulationstation/systems.stamp to force a rebuild.
STAMP=home/.emulationstation/systems.stamp
NOW="$( { echo "$CARD"; cat "$ES_DIR/systems.txt" "$ES_DIR/mksystems.sh" "$ES_DIR/emulators.txt" 2>&1
          ls "$CARD/roms_pandory/scripts" 2>&1; grep -H '^#ES-' "$CARD"/roms_pandory/scripts/*.sh 2>&1
          ls "$CARD/pandory/hypseus/singe" "$CARD/pandory/hypseus/vldp" "$CARD/roms_pandory/daphne" 2>&1; } | cksum )"   # contents and names only: the clock starts at 1970 on every boot
if [ "$NOW" = "$(cat "$STAMP" 2>/dev/null)" ] && [ -s "$CFG.good" ] && [ -s "$ES_DIR/systems.merged" ] && [ -f home/.emulationstation/names_auto.txt ]; then
    cat "$CFG.good" > "$CFG.new"
    echo "systems: list unchanged since the last start, not rebuilt" >> "$LOG"
else
    sh "$ES_DIR/mksystems.sh" "$ES_DIR" "$CARD" > "$CFG.new" 2>> "$LOG"
    rm -f "$STAMP"
    NEWSTAMP=1
fi
if [ -s "$CFG.new" ] && grep -q '</systemList>' "$CFG.new" && [ "$(grep -c '<system>' "$CFG.new")" -ge 3 ]; then
    cat "$CFG.new" > "$CFG"; cp "$CFG.new" "$CFG.good" 2>/dev/null
    [ -n "$NEWSTAMP" ] && echo "$NOW" > "$STAMP"
    echo "systems: $(grep -c '<system>' "$CFG") from systems.txt" >> "$LOG"
elif [ -s "$CFG.good" ]; then
    echo "WARNING: could not build the system list; using the last good one" >> "$LOG"; cat "$CFG.good" > "$CFG"
elif [ -f "$ES_DIR/es_systems.fallback.cfg" ]; then
    echo "WARNING: could not build the system list; using es_systems.fallback.cfg (card $CARD)" >> "$LOG"
    sed "s|/media/usb0|$CARD|g" "$ES_DIR/es_systems.fallback.cfg" > "$CFG"
fi
rm -f "$CFG.new"
# boot timeline (once per boot): when the programs still running were started, seconds after power-on
if [ ! -f /tmp/es.timeline ]; then
    for P in /proc/[0-9]*; do
        [ -n "$(head -c 1 "$P/cmdline" 2>/dev/null | tr -d "\000")" ] || continue   # kernel threads have no command line
        awk '{ printf "  %7.2f s  %s\n", $22 / 100, $2 }' "$P/stat" 2>/dev/null
    done | sort -n > /tmp/es.timeline
    { echo "boot timeline (program start times):"; cat /tmp/es.timeline; } >> "$LOG"
fi
echo "system list ready at uptime $(cut -d' ' -f1 /proc/uptime) s" >> "$LOG"

export ES_DIR CARD ES_VIDEO_DIR
export ES_ORIG_HOME="$HOME" ES_ORIG_LD="$LD_LIBRARY_PATH" ES_ORIG_SDLV="$SDL_VIDEODRIVER" ES_ORIG_SDLA="$SDL_AUDIODRIVER"
export HOME="$ES_DIR/home"
export LD_LIBRARY_PATH="$LIBS${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export SDL_VIDEODRIVER=kmsdrm
export SDL_AUDIODRIVER="${ES_AUDIODRIVER:-alsa}"          # menu click sounds; ES_AUDIODRIVER=dummy turns them off
export AUDIODEV="${ES_AUDIODEV:-internal}"
# decoder: picture width of the previews and decoder threads (see README)
export ES_VIDEO_MAX_WIDTH="${ES_VIDEO_MAX_WIDTH:-320}"
export ES_VIDEO_THREADS="${ES_VIDEO_THREADS:-2}"
# picture size: the screen's own current mode (HDMI and other panels are not 640x480). ES_RES="640 480" forces a size.
RESARG=""
[ -n "$ES_RES" ] && RESARG="--resolution $ES_RES"
echo "display: ${ES_RES:-the screen's own mode}; hdmi $(cat /sys/class/drm/card*-HDMI-A-1/status 2>/dev/null); drm_mode.cfg: $(tr '\n' ' ' < /tmp/drm_mode.cfg 2>/dev/null)" >> "$LOG"

# Loop: the front end runs; when a game is chosen launch.sh stops it and leaves a request in "pending". The game runs
# here with the front end closed (memory and display are free), then the front end starts again on the same system.
rm -f "$ES_DIR/pending" "$ES_DIR/pending.sys" "$ES_DIR/pending.ret" "$ES_DIR/es.pid"
# network for the scraper: nothing is loaded at boot (faster start). The USB-Ethernet drivers (pandory/es/drivers) are loaded only when
# you choose START NETWORK in the main menu or open SCRAPER (net.sh; it stops by itself once a game is started).
# In the first 90 s after switching on, the front end leaves sound alone (no mixer set-up, card not opened): the menu is
# silent and the card has time to start. Games set the sound up themselves. File "nosound" here: always like this.
UP="$(cut -d. -f1 /proc/uptime 2>/dev/null)"
QUIET=""; { [ "${UP:-999}" -lt 90 ] || [ -e "$ES_DIR/nosound" ]; } && QUIET=1
rm -f /tmp/es-sound.done
if [ -n "$QUIET" ]; then ES_NOSOUND=1; export ES_NOSOUND; echo "sound: left alone at this start (uptime ${UP:-?} s), menu sounds off" >> "$LOG"; fi
[ -n "$QUIET" ] || ( [ -e "$ES_DIR/debug" ] && sh "$ES_DIR/audio-debug.sh" "$ES_DIR" "ES start, before sound setup (boot hook: $(tr '\000' ' ' < /proc/$PPID/cmdline 2>/dev/null))"; sh "$ES_DIR/sound.sh" >> "$LOG" 2>&1 && touch /tmp/es-sound.done; echo "sound.sh finished at uptime $(cut -d' ' -f1 /proc/uptime) s" >> "$LOG"; sh "$ES_DIR/sound-check.sh" "$ES_DIR" "ES start" >> "$LOG" 2>&1; [ -e "$ES_DIR/debug" ] && sh "$ES_DIR/audio-debug.sh" "$ES_DIR" "ES start, after sound setup" ) &
rm -f /tmp/es-restart /tmp/es-sysrestart /tmp/es-shutdown /tmp/es-net.started /tmp/es-net.running
# diagnostics: while the file pandory/es/debug exists, screen and controller details go to pandory/es/es-debug.log
[ -e "$ES_DIR/debug" ] && sh "$ES_DIR/debug.sh" "$ES_DIR" > /dev/null 2>&1 &
sh "$ES_DIR/sound-release.sh" >> "$LOG" 2>&1   # the console's sound program lets go of the card
# scraper: TheGamesDB's monthly allowance runs out (HTTP 429), so change to ScreenScraper, once; the menu can change it back
SET=home/.emulationstation/es_settings.cfg
if [ -f "$SET" ] && [ ! -e home/.emulationstation/scraper.changed ]; then
    sed 's/name="Scraper" value="TheGamesDB"/name="Scraper" value="ScreenScraper"/' "$SET" > "$SET.new" && [ -s "$SET.new" ] && cat "$SET.new" > "$SET" && : > home/.emulationstation/scraper.changed
    rm -f "$SET.new"
fi
while :; do
    echo "starting es at uptime $(cut -d' ' -f1 /proc/uptime) s" >> "$LOG"
    ./es --no-splash $RESARG >> "$LOG" 2>&1 &
    ESPID=$!
    echo "$ESPID" > "$ES_DIR/es.pid"
    # memory of the front end 12 s after start, for the log
    ( sleep 12; echo "es memory: $(grep -E 'VmRSS|VmHWM' /proc/$ESPID/status 2>/dev/null | tr -s ' \n' ' ') $(grep MemAvailable /proc/meminfo)" >> "$LOG" ) &
    SAMPLER=$!
    wait $ESPID
    CODE=$?
    kill $SAMPLER 2>/dev/null; sleep 1
    rm -f "$ES_DIR/es.pid"
    [ -e "$ES_DIR/nosound" ] || unset ES_NOSOUND   # after the first run the menu has its sounds again
    echo "es exit code: $CODE, $(grep MemAvailable /proc/meminfo)" >> "$LOG"
    # QUIT menu: restart the front end / reboot / switch off (ES leaves a file in /tmp; the box has no "sudo")
    if [ -f /tmp/es-restart ]; then rm -f /tmp/es-restart; echo "restart of the front end chosen" >> "$LOG"; continue; fi
    if [ -f /tmp/es-sysrestart ]; then rm -f /tmp/es-sysrestart; echo "reboot chosen" >> "$LOG"; sync; reboot; exit 0; fi
    if [ -f /tmp/es-shutdown ]; then rm -f /tmp/es-shutdown; echo "power off chosen" >> "$LOG"; sync; poweroff; exit 0; fi
    [ -f "$ES_DIR/pending" ] || break
    GAME="$(cat "$ES_DIR/pending")"; rm -f "$ES_DIR/pending"
    # start the front end on the system the game belongs to
    SYS=""; REL="${GAME#$CARD/}"
    case "$REL" in roms/*) SYS=arcade ;; roms_pandory/*/*) SYS="$(echo "$REL" | cut -d/ -f2)" ;; roms_*/*) SYS="$(echo "$REL" | cut -d/ -f1 | sed 's/^roms_//')" ;; esac
    # the front end told us which of its systems the game came from (the roms folder holds several kinds)
    if [ -s "$ES_DIR/pending.sys" ]; then SYS="$(cat "$ES_DIR/pending.sys")"; fi
    rm -f "$ES_DIR/pending.sys"
    # come back to the list it was started from (Favorites, Last Played or the console's own)
    BACK="$(cat "$ES_DIR/pending.ret" 2>/dev/null)"; rm -f "$ES_DIR/pending.ret"; [ -n "$BACK" ] || BACK="$SYS"
    if [ -n "$SYS" ]; then
        SET=home/.emulationstation/es_settings.cfg
        grep -v 'name="StartupSystem"' "$SET" > "$SET.new" 2>/dev/null
        echo "<string name=\"StartupSystem\" value=\"$BACK\" />" >> "$SET.new"; cat "$SET.new" > "$SET"; rm -f "$SET.new"
    fi
    echo "game: $GAME" >> "$LOG"
    # hooks: your own scripts in hooks/ (onstart.sh before the game, onend.sh after it); args: system, rom, (onend: exit code)
    [ -f "$ES_DIR/hooks/onstart.sh" ] && sh "$ES_DIR/hooks/onstart.sh" "$SYS" "$GAME" >> "$LOG" 2>&1
    LAUNCH_NOW=1 sh "$ES_DIR/launch.sh" "$GAME" "$SYS"
    GAMERC=$?
    [ -f "$ES_DIR/hooks/onend.sh" ] && sh "$ES_DIR/hooks/onend.sh" "$SYS" "$GAME" "$GAMERC" >> "$LOG" 2>&1
    echo "game finished, $(grep MemAvailable /proc/meminfo)" >> "$LOG"
done
[ -n "$OLDGOV" ] && for G in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do echo "$OLDGOV" > "$G" 2>/dev/null; done
exit 0
