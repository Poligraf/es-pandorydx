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
# Speed: until "starting es" this script starts next to no other programs and waits for nothing. ES opens with the list of the last
# start; whether the list is still right is looked at behind it (by contents and names, never dates: the clock starts at 1970).
UP=""; read -r UP REST < /proc/uptime
[ -f "$LOG" ] && mv -f "$LOG" "$LOG.old"     # the last start's log is kept for the report
echo "es start: card $CARD, uptime $UP s" > "$LOG"
export ES_DIR CARD

# governor: fast from the very start, put back afterwards
OLDGOV=""; { read -r OLDGOV < /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor; } 2>/dev/null
for G in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do { echo performance > "$G"; } 2>/dev/null; done

# FFmpeg comes from the mpv package (mpv.zip: <card>/pandory/mpv/libs).
LIBS="$CARD/pandory/mpv/libs"
if [ ! -f "$LIBS/libavcodec.so.58" ]; then
    echo "ERROR: $LIBS/libavcodec.so.58 missing: install mpv.zip first" | tee -a "$LOG" >&2
    sh "$ES_DIR/report.sh" "es could not start"
    exit 1
fi

# X-input pads the kernel does not know by name, at once: an 8BitDo that no driver takes within about 1.5 s goes away and comes back as a Nintendo pad, again and
# again. This one and those seen before (xinput.ids); padkeys looks for new ones every second. (ArcadeLaoban)
if [ -w /sys/bus/usb/drivers/xpad/new_id ]; then
    for K in 2dc8:310b $(tr -d '\r' < home/.emulationstation/xinput.ids 2>/dev/null); do
        case "$K" in [0-9a-f][0-9a-f][0-9a-f][0-9a-f]:[0-9a-f][0-9a-f][0-9a-f][0-9a-f]) echo "${K%:*} ${K#*:} ff" > /sys/bus/usb/drivers/xpad/new_id ;; esac
    done 2>/dev/null
fi
# a new card or a new part: settings, folders and RetroArch's settings are created when missing (setup.sh runs only then)
HE=home/.emulationstation; RA="$CARD/pandory/retroarch"; NEED=""
for F in "$HE/es_settings.cfg" "$HE/es_input.cfg" "$HE/collections.done"; do [ -f "$F" ] || NEED=1; done
# the entries in Ports for cores that need no game: there when the core is on the card, gone when it is not
for G in 2048:2048 Anarch:anarch Gong:gong Mr.Boom:mrboom; do
    if [ -x "$RA/retroarch" ] && [ -f "$RA/userdata/retroarch/cores/${G#*:}_libretro.so" ]; then [ -f "games/retroarch/${G%:*}.core" ] || NEED=1
    else [ ! -f "games/retroarch/${G%:*}.core" ] || NEED=1; fi
done
{ [ -s "$HE/es_settings.cfg" ] && [ -s "$HE/es_input.cfg" ] && [ -d "$CARD/roms_pandory/bios" ]; } || NEED=1
if [ -x "$RA/retroarch" ]; then { [ -s "$RA/retroarch.cfg" ] && [ -s "$RA/pandory-options.cfg" ]; } || NEED=1; fi
[ -n "$NEED" ] && sh "$ES_DIR/setup.sh" "$CARD" "$ES_DIR" >> "$LOG" 2>&1

# videos: movies/<romname>.mp4 on the card (first folder that exists)
ES_VIDEO_DIR=""
for D in "$CARD/movies" "$CARD/pandory/movies"; do
    if [ -d "$D" ]; then ES_VIDEO_DIR="$D"; break; fi
done
echo "videos: ${ES_VIDEO_DIR:-none found}" >> "$LOG"

# The system list names this card's folders. It is built from systems.txt, the scripts and the Hypseus game folders.
CFG="$HE/es_systems.cfg"; STAMP="$HE/systems.stamp"
fingerprint() {
    { echo "$CARD"; cat "$ES_DIR/systems.txt" "$ES_DIR/mksystems.sh" 2>&1
      ls "$CARD/roms_pandory/scripts" 2>&1; grep -H '^#ES-' "$CARD"/roms_pandory/scripts/*.sh 2>&1
      ls "$CARD/pandory/hypseus/singe" "$CARD/pandory/hypseus/vldp" "$CARD/roms_pandory/daphne" 2>&1; } | cksum
}
build_list() {   # $1 = the fingerprint. The new list replaces the old one in one step, and only when it looks complete.
    sh "$ES_DIR/mksystems.sh" "$ES_DIR" "$CARD" > "$CFG.new" 2>> "$LOG"
    if grep -q '</systemList>' "$CFG.new" && [ "$(grep -c '<system>' "$CFG.new")" -ge 3 ] && mv "$CFG.new" "$CFG"; then
        echo "$1" > "$STAMP"; echo "systems: list built, $(grep -c '<system>' "$CFG") systems" >> "$LOG"; return 0
    fi
    rm -f "$CFG.new"; echo "WARNING: could not build the system list" >> "$LOG"; return 1
}
# The names alone (ports, laserdisc games) are looked at before ES starts: that starts no program, and a new port is in the list at once.
names() { for D in roms_pandory/scripts pandory/hypseus/singe pandory/hypseus/vldp roms_pandory/daphne; do for N in "$CARD/$D"/*; do printf '%s;' "${N##*/}"; done; done; }
NAMES="$(names)"; OLDNAMES=""; [ -f "$HE/systems.names" ] && IFS= read -r OLDNAMES < "$HE/systems.names"
LISTNEW=""
[ "$NAMES" = "$OLDNAMES" ] || { LISTNEW=1; echo "systems: ports were added or removed since the last start" >> "$LOG"; }
if [ -n "$LISTNEW" ] || [ ! -s "$CFG" ] || [ ! -s "$STAMP" ] || [ ! -s systems.merged ] || ! grep -q "<path>$CARD/" "$CFG" || ! grep -q '</systemList>' "$CFG"; then
    LISTNEW=1   # the first start (or the card is in another slot, or a file was cut off): now
    if build_list "$(fingerprint)"; then echo "$NAMES" > "$HE/systems.names"
    elif [ -s "$CFG" ] && grep -q "<path>$CARD/" "$CFG" && grep -q '</systemList>' "$CFG"; then echo "systems: the old list stays" >> "$LOG"
    elif [ -f es_systems.fallback.cfg ]; then
        echo "using es_systems.fallback.cfg" >> "$LOG"; sed "s|/media/usb0|$CARD|g" es_systems.fallback.cfg > "$CFG"
    fi
fi
check_list() {   # runs behind ES: when a file's contents changed (systems.txt, a script's header) the new list is made ready for the next
    # start of ES, which is after every game. ES is never restarted while it is in use: it only shows a message (/tmp/es-newlist).
    sleep 6
    NOW="$(fingerprint)"; OLD=""; read -r OLD < "$STAMP"
    [ "$NOW" = "$OLD" ] && { echo "systems: list unchanged" >> "$LOG"; return; }
    build_list "$NOW" || return
    echo "systems: the list changed, it shows at the next start of es" >> "$LOG"
    [ -f "$ES_DIR/pending" ] || : > /tmp/es-newlist
}
read -r UP REST < /proc/uptime
echo "system list ready at uptime $UP s" >> "$LOG"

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
( echo "display: ${ES_RES:-the screen's own mode}; hdmi $(cat /sys/class/drm/card*-HDMI-A-1/status 2>/dev/null); drm_mode.cfg: $(tr '\n' ' ' < /tmp/drm_mode.cfg 2>/dev/null)" >> "$LOG" ) &

# Loop: the front end runs; when a game is chosen launch.sh stops it and leaves a request in "pending". The game runs
# here with the front end closed (memory and display are free), then the front end starts again on the same system.
rm -f "$ES_DIR/pending" "$ES_DIR/pending.sys" "$ES_DIR/pending.ret" "$ES_DIR/es.pid"
# network for the scraper: nothing is loaded at boot (faster start). The USB-Ethernet drivers (pandory/es/drivers) are loaded only when
# you choose START NETWORK in the main menu or open SCRAPER (net.sh; it stops by itself once a game is started).
# Sound: at switch-on the console's own sound program (snd_test) has the sound card. It is asked to let go behind ES, then the stock sound
# set-up runs, then /tmp/es-sound.ready appears: ES opens the card at the first menu sound after that. Nothing waits for it.
# The file "nosound" here: no menu sounds, the card is left alone.
rm -f /tmp/es-sound.done /tmp/es-sound.ready /tmp/es-sound.busy /tmp/es-sound.game /tmp/es-newlist
if [ -e "$ES_DIR/nosound" ]; then ES_NOSOUND=1; export ES_NOSOUND; echo "sound: left alone (file nosound), menu sounds off" >> "$LOG"; fi
ES_SOUND_WAIT=/tmp/es-sound.ready; export ES_SOUND_WAIT
start_sound() {
    [ -e "$ES_DIR/debug" ] && sh "$ES_DIR/audio-debug.sh" "$ES_DIR" "ES start, before sound setup (boot hook: $(tr '\000' ' ' < /proc/$PPID/cmdline 2>/dev/null))"
    for T in 1 2 3; do sh "$ES_DIR/sound-release.sh" && break; [ "$T" = 3 ] && return; sleep 5; done
    { [ -e "$ES_DIR/nosound" ] || [ -e /tmp/es-sound.game ]; } && return   # a game was chosen meanwhile: launch.sh does the set-up itself
    : > /tmp/es-sound.busy; sh "$ES_DIR/sound.sh" && touch /tmp/es-sound.done; sh "$ES_DIR/sound-release.sh"; rm -f /tmp/es-sound.busy
    : > /tmp/es-sound.ready
    echo "sound: ready at uptime $(cut -d' ' -f1 /proc/uptime) s"
    sh "$ES_DIR/sound-check.sh" "$ES_DIR" "ES start"
    [ -e "$ES_DIR/debug" ] && sh "$ES_DIR/audio-debug.sh" "$ES_DIR" "ES start, after sound setup"
}
rm -f /tmp/es-restart /tmp/es-sysrestart /tmp/es-shutdown /tmp/es-net.started /tmp/es-net.running
# the power can be cut at any time: nothing waits longer than about 5 s in memory (the box's own value is 30 s), and after a game everything is written
{ echo 300 > /proc/sys/vm/dirty_expire_centisecs; echo 200 > /proc/sys/vm/dirty_writeback_centisecs; } 2>/dev/null
CRASHES=0
# diagnostics: while the file pandory/es/debug exists, screen and controller details go to pandory/es/es-debug.log
[ -e "$ES_DIR/debug" ] && sh "$ES_DIR/debug.sh" "$ES_DIR" > /dev/null 2>&1 &
# START AT BOOT (GAME OPTIONS of a game): bootgame.txt names a game that runs before ES does, once per switch-on. It takes the same way
# as a game chosen in ES (launch.sh: emulator, core, TATE), so ES comes up when it ends. Holding Start while switching on goes to ES.
BOOTGAME=""
if [ ! -e /tmp/es-bootgame.done ]; then
    : > /tmp/es-bootgame.done
    if [ -s bootgame.txt ]; then
        { IFS= read -r BG; IFS= read -r BGSYS; IFS= read -r BGRET; } < bootgame.txt
        CR="$(printf '\r')"; BG="${BG%"$CR"}"; BGSYS="${BGSYS%"$CR"}"; BGRET="${BGRET%"$CR"}"
        case "$BG" in /*) ;; *) BG="$CARD/$BG" ;; esac
        if [ ! -e "$BG" ]; then echo "boot game: $BG is not on the card, ES starts" >> "$LOG"
        elif ./startheld 2>/dev/null; then echo "boot game: Start is held, ES starts" >> "$LOG"
        else
            BOOTGAME=1; printf '%s' "$BG" > pending; printf '%s' "$BGSYS" > pending.sys; printf '%s' "$BGRET" > pending.ret
        fi
    fi
fi
[ -n "$BOOTGAME" ] || start_sound >> "$LOG" 2>&1 &      # before a game launch.sh does the set-up
[ -n "$LISTNEW" ] || check_list &
# scraper: TheGamesDB's monthly allowance runs out (HTTP 429), so change to ScreenScraper, once; the menu can change it back
SET=home/.emulationstation/es_settings.cfg
if [ -f "$SET" ] && [ ! -e home/.emulationstation/scraper.changed ]; then
    sed 's/name="Scraper" value="TheGamesDB"/name="Scraper" value="ScreenScraper"/' "$SET" > "$SET.new" && [ -s "$SET.new" ] && cat "$SET.new" > "$SET" && : > home/.emulationstation/scraper.changed
    rm -f "$SET.new"
fi
# USB pads (padkeys): XInput pads this old kernel does not know get their driver, and in a game that was chosen with a pad, pads press the
# cabinet's buttons (players 1 and 2). A game chosen with the cabinet's buttons finds the pads as before (players 3 and 4). pads.txt: ports that are left alone.
PADPID=/tmp/es-padkeys.pid; rm -f "$PADPID" /tmp/es-pad
if [ -f "$ES_DIR/padhold.ko" ] && [ ! -d /sys/module/padhold ]; then insmod "$ES_DIR/padhold.ko" >> "$LOG" 2>&1 || echo "padkeys: padhold.ko does not fit this console: held buttons count as taps" >> "$LOG"; fi
# which button is which: CONFIGURE INPUT (es_input.cfg), else the list of known pads
PADKEYS_CFG="$ES_DIR/$HE/es_input.cfg"; PADKEYS_DB="$ES_DIR/gamecontrollerdb.txt"; 
PADKEYS_HOW="$ES_DIR/$HE/padplayer"; PADKEYS_IDS="$ES_DIR/$HE/xinput.ids"; export PADKEYS_CFG PADKEYS_DB PADKEYS_HOW PADKEYS_IDS
[ -x "$ES_DIR/padkeys" ] && { "$ES_DIR/padkeys" "$PADPID" >> "$LOG" 2>&1 & }
pads() { read -r PP 2>/dev/null < "$PADPID" && kill "-$1" "$PP" 2>/dev/null; }
pads_game() {      # $1 = the game, $2 = it was started by START AT BOOT: then what counted for the last chosen game
    F="$ES_DIR/$HE/padplayer"
    if [ -z "$2" ]; then if [ -e /tmp/es-pad ]; then cmp -s /tmp/es-pad "$F" || cat /tmp/es-pad > "$F"; elif [ -e "$F" ]; then rm -f "$F"; fi; fi
    [ -e "$F" ] || return
    grep -qxF "$(basename "$1")" "$ES_DIR/pads.txt" 2>/dev/null && { echo "pads: left to the port" >> "$LOG"; return; }
    pads USR1
}
# Wi-Fi (menu WI-FI, wifi.sh): off before a game and when ES is left. It stays on in a game only when the player wants it: WI-FI IN GAMES
# (wifi/ingames), RETROACHIEVEMENTS (achievements.on) or NETPLAY (netplay.txt). Costs nothing when it was never used.
wifi_off() {
    [ -f "$ES_DIR/pending" ] && { [ -e "$ES_DIR/wifi/ingames" ] || [ -e "$ES_DIR/$HE/achievements.on" ] || [ -s "$ES_DIR/netplay.txt" ]; } && return
    [ -d /tmp/es-wifi ] && [ -f "$ES_DIR/wifi.sh" ] && sh "$ES_DIR/wifi.sh" stop > /dev/null 2>&1
}
# NETWORK AT START (Start menu; netstart.txt = ethernet or wifi): once per switch-on, a while after the list is up, so that it costs no start time.
net_at_start() {
    [ -s "$ES_DIR/netstart.txt" ] && [ ! -e /tmp/es-netstart.done ] || return
    : > /tmp/es-netstart.done; read -r NS < "$ES_DIR/netstart.txt"; NS="${NS%"$(printf '\r')"}"
    sleep "${NETSTART_WAIT:-8}"; [ -f "$ES_DIR/es.pid" ] || { rm -f /tmp/es-netstart.done; return; }      # a game was quicker: after it
    echo "network at start: $NS" >> "$LOG"
    case "$NS" in
        wifi) [ -f "$ES_DIR/wifi.sh" ] && [ -s "$ES_DIR/wifi/login.key" ] && [ ! -e /tmp/es-wifi/state ] && sh "$ES_DIR/wifi.sh" saved ;;
        ethernet) [ -f "$ES_DIR/drivers/usbnet.ko" ] && [ ! -e /tmp/es-net.running ] && { : > /tmp/es-net.running; sh "$ES_DIR/net.sh"; rm -f /tmp/es-net.running; } ;;
    esac > /dev/null 2>&1
}
while :; do
    if [ -n "$BOOTGAME" ]; then
        BOOTGAME=""; ATBOOT=1; read -r UP REST < /proc/uptime; echo "starting the boot game at uptime $UP s" >> "$LOG"
    else
        read -r UP REST < /proc/uptime; echo "starting es at uptime $UP s" >> "$LOG"
        ./es --no-splash $RESARG >> "$LOG" 2>&1 &
        ESPID=$!
        echo "$ESPID" > "$ES_DIR/es.pid"
        net_at_start &
        # memory of the front end 12 s after start, for the log
        ( sleep 12; echo "es memory: $(grep -E 'VmRSS|VmHWM' /proc/$ESPID/status 2>/dev/null | tr -s ' \n' ' ') $(grep MemAvailable /proc/meminfo)" >> "$LOG" ) &
        SAMPLER=$!
        # the report for bug reports (pandory-report.txt): a while after the start, and again when some buttons were pressed
        ( for S in 15 45 120; do sleep $S; [ -f "$ES_DIR/pending" ] && exit; kill -0 $ESPID 2>/dev/null || exit; nice -n 19 sh "$ES_DIR/report.sh" "es running"; done ) > /dev/null 2>&1 &
        wait $ESPID
        CODE=$?
        kill $SAMPLER 2>/dev/null; sleep 1
        rm -f "$ES_DIR/es.pid"
        echo "es exit code: $CODE, $(grep MemAvailable /proc/meminfo)" >> "$LOG"
        # the network folder is only there while ES is (a game needs the memory)
        [ -f /tmp/es-restart ] && [ ! -f "$ES_DIR/pending" ] || { [ -d /tmp/es-share ] && sh "$ES_DIR/share.sh" stop > /dev/null 2>&1; wifi_off; }
        # QUIT menu: restart the front end / reboot / switch off (ES leaves a file in /tmp; the box has no "sudo")
        if [ -f /tmp/es-restart ]; then rm -f /tmp/es-restart; [ -f "$ES_DIR/pending" ] || { echo "restart of the front end" >> "$LOG"; continue; }; fi
        if [ -f /tmp/es-sysrestart ]; then rm -f /tmp/es-sysrestart; echo "reboot chosen" >> "$LOG"; sync; reboot; sleep 60; exit 0; fi
        if [ -f /tmp/es-shutdown ]; then rm -f /tmp/es-shutdown; echo "power off chosen" >> "$LOG"; sync
            # These boxes do not switch themselves off: say when the plug can be pulled. The card can only be read by then. Start = on again.
            if cp "$ES_DIR/unplug" /tmp/unplug 2>/dev/null && chmod 755 /tmp/unplug; then
                cd /; echo u > /proc/sysrq-trigger; sleep 1; /tmp/unplug 2>/dev/null && { reboot; sleep 60; exit 0; }
            fi
            poweroff; sleep 60; exit 0
        fi
        # a menu that crashed is started again: three starts in all
        case "$CODE" in
            13[0-9]|14[0-2]|[2-9]*) if [ ! -f "$ES_DIR/pending" ] && [ "$CRASHES" -lt 2 ]; then
                CRASHES=$((CRASHES + 1)); cat "$LOG" > "$ES_DIR/es-crash.log"; echo "the menu crashed (es-crash.log): started again" >> "$LOG"; sync; sleep 2; continue
            fi ;;
        esac
        [ -f "$ES_DIR/pending" ] || { sh "$ES_DIR/report.sh" "es ended, exit code $CODE" > /dev/null 2>&1 & break; }
    fi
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
    rm -f /tmp/es-newlist; : > /tmp/es-sound.game
    N=0; while [ -e /tmp/es-sound.busy ] && [ "$N" -lt 5 ]; do sleep 1; N=$((N + 1)); done   # chosen right after switching on: the set-up ends first
    # hooks: your own scripts in hooks/ (onstart.sh before the game, onend.sh after it); args: system, rom, (onend: exit code)
    [ -f "$ES_DIR/hooks/onstart.sh" ] && sh "$ES_DIR/hooks/onstart.sh" "$SYS" "$GAME" >> "$LOG" 2>&1
    pads_game "$GAME" "$ATBOOT"; ATBOOT=""
    LAUNCH_NOW=1 sh "$ES_DIR/launch.sh" "$GAME" "$SYS"
    GAMERC=$?
    pads USR2
    rm -f /tmp/es-newlist   # a list made ready during the game is the one ES opens with now
    [ -e "$ES_DIR/nosound" ] || : > /tmp/es-sound.ready   # launch.sh freed the card and set the sound up
    [ -f "$ES_DIR/hooks/onend.sh" ] && sh "$ES_DIR/hooks/onend.sh" "$SYS" "$GAME" "$GAMERC" >> "$LOG" 2>&1
    echo "game finished, $(grep MemAvailable /proc/meminfo)" >> "$LOG"; sync
done
pads TERM
[ -n "$OLDGOV" ] && for G in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do echo "$OLDGOV" > "$G" 2>/dev/null; done
exit 0
