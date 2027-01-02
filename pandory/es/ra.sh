#!/bin/sh
# Used by launch.sh: run one game in pandory/retroarch, with the picture turned by 90 degrees for TATE.
#   ra.sh <off|cw|ccw> <card> <rom> <work folder> <core> [core ...]
# The game goes through the RetroArch package's own wrapper (free play, saves, core options); ES adds one config for the run:
# the BIOS folder of Pandory (roms_pandory/bios), upright vertical games and, for TATE, the turned picture and stick.
# From launch.sh (GAME OPTIONS): ES_SHAPE = keep|stretch, ES_EFFECT = smooth|scanlines, ES_CONTINUE = on, ES_FREEPLAY = off; empty = nothing is changed.

# ra.sh remap <cw|ccw> <RetroArch folder> <core> <rom> <new remap folder>: called by the wrapper before a TATE game starts.
# The stick is turned with a RetroArch button remap, because a remap counts in the game only: the RetroArch menu is not turned
# with the picture, so there up must stay up. It starts from the remap the game would use anyway (game, folder or core).
if [ "$1" = remap ]; then
    INFO="$3/userdata/retroarch/cores/$4_libretro.info"
    NAME="$(sed -n 's/^corename = "\(.*\)"/\1/p' "$INFO" 2>/dev/null | head -n 1)"; [ -n "$NAME" ] || NAME="$4"
    ALT="${NAME% (*}"                                     # some cores call themselves "MAME 2003 Midway", without the "(0.78)"
    GAME="${5##*/}"; GAME="${GAME%.*}"; IN="${5%/*}"; IN="${IN##*/}"
    FROM=/dev/null
    for N in "$NAME" "$ALT"; do
        for F in "$GAME" "$IN" "$N"; do [ -s "$3/remaps/$N/$F.rmp" ] && { FROM="$3/remaps/$N/$F.rmp"; break 2; }; done
    done
    for N in "$NAME" "$ALT"; do
        mkdir -p "$6/$N"
        awk -v dir="$2" 'BEGIN { split("up down left right", d, " "); for (p = 1; p <= 4; p++) for (i = 1; i <= 4; i++) v[p, i] = i + 3 }
            { for (p = 1; p <= 4; p++) for (i = 1; i <= 4; i++)
                if (index($0, "input_player" p "_btn_" d[i] " ") == 1) { x = $0; gsub(/[^0-9-]/, " ", x); n = split(x, a, " "); v[p, i] = a[n]; next }
              print }
            END {   # 4 up, 5 down, 6 left, 7 right.  Turned right: the key that now points to the top of the picture is "right"
                split(dir == "cw" ? "6 7 5 4" : "7 6 4 5", t, " ")
                for (p = 1; p <= 4; p++) for (i = 1; i <= 4; i++) {
                    x = v[p, i] + 0; if (x >= 4 && x <= 7) x = t[x - 3]
                    printf "input_player%d_btn_%s = \"%d\"\n", p, d[i], x } }' "$FROM" > "$6/$N/$GAME.rmp"
    done
    exit 0
fi
# ra.sh coins <off|on> <RetroArch folder> <core> <rom>: called by the wrapper before every game, after it has switched on a new game's own free play.
# FREE PLAY: OFF (GAME OPTIONS) switches that option off and notes it in freeplay.off; free play again switches on only what stands there, so a
# "Free play" the player changed in RetroArch's menu stays.
if [ "$1" = coins ]; then
    O="$3/pandory-options.cfg"; N="${5##*/}"; N="${N%.*}"; K="$4_dipswitch_${N}_Free_play"; OFF="$3/freeplay.off"
    case "$N" in ""|*[!A-Za-z0-9_-]*) exit 0 ;; esac
    if [ "$2" = off ]; then
        grep -q "^$K = \"On\"" "$O" 2>/dev/null || exit 0
        { grep -qx "$K" "$OFF" 2>/dev/null || echo "$K" >> "$OFF"; } && sed -i "s/^$K = .*/$K = \"Off\"/" "$O" && echo "$K set to Off"
    elif grep -qx "$K" "$OFF" 2>/dev/null; then
        sed -i "s/^$K = .*/$K = \"On\"/" "$O" && sed -i "/^$K\$/d" "$OFF" && echo "$K set to On again"
    fi
    exit 0
fi
DIR="$1"; CARD="$2"; ROM="$3"; WORK="$4"; shift 4
RA="$CARD/pandory/retroarch"; ES_RA_SH="$CARD/pandory/es/ra.sh"
say() { echo "retroarch: $*"; }
HW_SCREENS=0; HW_BIG=""; HW_SELECT=""; [ -f "$CARD/pandory/es/hardware.sh" ] && . "$CARD/pandory/es/hardware.sh"
say "hardware: screens $HW_SCREENS, large picture ${HW_BIG:-no}, select on I and 9 ${HW_SELECT:-no}"

# the wrapper zzzredirect.sh installs, written to our work folder; one line added so it also takes our config
RA_GAME_DIR="$RA" sh "$CARD/roms_pandory/scripts/zzzredirect.sh" wrapper "$WORK/ra_wrapper.sh" > /dev/null
sed -i '/^say "game=$GAME core=/i [ -n "$RA_TATE_CFG" ] \&\& APPEND="$APPEND|$RA_TATE_CFG"; [ -n "$RA_TATE_TURN" ] \&\& sh "$RA_TATE_SH" remap "$RA_TATE_TURN" "$GAME_DIR" "${USE_BASE:-$RA_TATE_CORE}" "$RA_TATE_ROM" "$RA_TATE_REMAPS"' "$WORK/ra_wrapper.sh"
# FREE PLAY: OFF: Start does not put in a coin, and the game's own free play option is off
if grep -q '^export PANDORY_AUTOCREDIT$' "$WORK/ra_wrapper.sh"; then
    sed -i -e '/^export PANDORY_AUTOCREDIT$/i [ "$ES_FREEPLAY" != off ] || { PANDORY_AUTOCREDIT=0; say "auto credit: off (FREE PLAY in GAME OPTIONS)"; }' \
           -e '/^say "game=$GAME core=/i FPS="$(sh "$RA_TATE_SH" coins "${ES_FREEPLAY:-on}" "$GAME_DIR" "$USE_BASE" "$GAME")"; [ -z "$FPS" ] || say "free play: $FPS"' "$WORK/ra_wrapper.sh"
elif [ "$ES_FREEPLAY" = off ]; then say "free play: this zzzredirect.sh cannot switch it off"; fi
# scanlines are a shader: RetroArch takes it on its command line only
sed -i 's/^\( *\)-L "\$USE_CORE" "\$GAME"/\1${RA_ES_SHADER:+"--set-shader=$RA_ES_SHADER"} &/' "$WORK/ra_wrapper.sh"
grep -q 'APPEND|$RA_TATE_CFG' "$WORK/ra_wrapper.sh" || { say "zzzredirect.sh is not a version this script knows: not started"; exit 1; }

CFG="$WORK/es.cfg"; ROT=0; mkdir -p "$WORK"
# the box's own retroarch.cfg says "default" = BIOS files beside each game; Pandory keeps them all in roms_pandory/bios
printf 'system_directory = "%s"\nsystemfiles_in_content_dir = "false"\n' "$CARD/roms_pandory/bios" > "$CFG"
# The FBA cores leave it to RetroArch to turn vertical games upright, and the box's retroarch.cfg forbids that (video_allow_rotate
# = "false"): 1942 then lies on its side with TATE off, the same picture as 90 RIGHT.  Shape 22 = the game's own: a vertical game
# is tall, a horizontal one still fills a 4:3 screen.  Only in place of the box's "0" (always 4:3), another choice stays.
# PICTURE SHAPE (ES_SHAPE): keep = 22, the game's own shape; stretch = 24, the whole screen.
# Every name stands in this file only once: RetroArch takes the first line of a name and ignores the others.
SHAPE=""; ROTATE=""; TURN=""
# Arcade games on a large picture (HDMI): more sound in reserve, and the game stays off core 0, where USB makes thousands of interrupts a second. Measured by
# ArcadeLaoban on a Saga DX 2 Plus at 1280x720, ESPGaluda: 716 ms of holes in the sound before, 181 ms after. The resampler stays CC. heavy.txt: games that do without rewind there.
FAST=""; HEAVY=""; PIN=""
case " $*" in *" fba"*|*" fbneo"*|*" mame"*)
    FAST="$HW_BIG"; ROTATE=1; SHAPE="$(cat "$RA/retroarch.cfg" "$RA/retroarch.overrides.cfg" 2>/dev/null | sed -n 's/^aspect_ratio_index = "\(.*\)"/\1/p' | tail -n 1)"
    case "$SHAPE" in ""|0) SHAPE=22 ;; esac ;;
esac
if [ "$DIR" = cw ] || [ "$DIR" = ccw ]; then
    TURN="$DIR"; ROTATE=1; rm -rf "$WORK/remaps"; [ -n "$SHAPE" ] || SHAPE=0
    # video_rotation counts counter-clockwise: 1 = 90 left, 3 = 90 right
    if [ "$DIR" = cw ]; then ROT=3; else ROT=1; fi
fi
case "$ES_SHAPE" in keep) SHAPE=22 ;; stretch) SHAPE=24 ;; esac
if [ -n "$FAST" ]; then
    [ "$(grep -c ^processor /proc/cpuinfo)" = 4 ] && taskset e true 2>/dev/null && PIN="taskset e"
    HN="${ROM##*/}"; HN="${HN%.*}"
    [ ! -f "$CARD/pandory/es/heavy.txt" ] || while read -r H || [ -n "$H" ]; do H="${H%"$(printf '\r')"}"; case "$H" in ""|"#"*) ;; *) case "$HN" in $H) HEAVY=1 ;; esac ;; esac; done < "$CARD/pandory/es/heavy.txt"
    say "large picture: more sound in reserve${PIN:+, off core 0}${HEAVY:+, no rewind (heavy.txt)}"
fi
RA_ES_SHADER=""
if [ "$ES_EFFECT" = scanlines ]; then
    if grep -q 'RA_ES_SHADER' "$WORK/ra_wrapper.sh"; then RA_ES_SHADER="$CARD/pandory/es/shaders/scanlines.glslp"
    else say "scanlines: not possible with this zzzredirect.sh"; fi
fi
export RA_ES_SHADER
{
    [ -z "$ROTATE" ] || echo 'video_allow_rotate = "true"'
    # Select: the box's retroarch.cfg waits for the keys 5 and 6, but these Select buttons (and USB pads) press I and 9, which were hotkeys (netplay, pause)
    [ -z "$HW_SELECT" ] || printf 'input_player1_select = "i"\ninput_player2_select = "num9"\ninput_netplay_game_watch = "nul"\ninput_pause_toggle = "nul"\n'
    # a game's own saves go to the card while it runs, not only when it ends: people cut the power
    echo 'autosave_interval = "10"'
    [ -z "$FAST" ] || echo 'audio_latency = "128"'
    [ -z "$HEAVY" ] || echo 'rewind_enable = "false"'
    [ -z "$SHAPE" ] || echo "aspect_ratio_index = \"$SHAPE\""
    if [ -n "$TURN$ES_SHAPE" ]; then echo 'video_scale_integer = "false"'; echo 'video_aspect_ratio_auto = "false"'; fi
    [ "$ES_EFFECT" != smooth ] || echo 'video_smooth = "true"'
    [ -z "$RA_ES_SHADER" ] || echo 'video_shader_enable = "true"'
    # a setting of one game must not end up in retroarch.cfg, where it would count for all
    [ -z "$TURN$ES_SHAPE$ES_EFFECT$ES_CONTINUE" ] || echo 'config_save_on_exit = "false"'
    if [ -n "$TURN" ]; then
        echo "video_rotation = \"$ROT\""
        printf 'auto_remaps_enable = "true"\nnotification_show_remap_load = "false"\ninput_remapping_directory = "%s"\n' "$WORK/remaps"
    fi
} >> "$CFG"

# RETROACHIEVEMENTS (Start menu of ES): the player's login, which ES keeps locked to this box, only goes into this file in memory, and only when there is
# a network: without one RetroArch would complain at every game. RetroArch does not write it to retroarch.cfg, because the run's settings are not saved.
chmod 600 "$CFG"
if [ -e "$CARD/pandory/es/home/.emulationstation/achievements.on" ]; then
    if route -n 2>/dev/null | grep -q '^0\.0\.0\.0 '; then
        if LD_LIBRARY_PATH="$CARD/pandory/mpv/libs" HOME="$CARD/pandory/es/home" "$CARD/pandory/es/es" --achievements >> "$CFG" 2> /dev/null; then
            say "retroachievements: on"; grep -q '^config_save_on_exit' "$CFG" || echo 'config_save_on_exit = "false"' >> "$CFG"
        else say "retroachievements: no login for this box"; fi
    else say "retroachievements: no network, left out"; fi
fi

# NETPLAY (Start menu of ES; netplay.txt): internet = through RetroArch's relay server, nothing is opened here or in the router; home = players in the same
# network find and join this box directly: for that the Wi-Fi firewall opens RetroArch's own port, only for the own network and only until the game ends.
NP=""; [ -s "$CARD/pandory/es/netplay.txt" ] && read -r NP < "$CARD/pandory/es/netplay.txt"; NP="${NP%"$(printf '\r')"}"
door() { D="${ES_DOORS:-/sys/module/wifiguard/parameters/doors}"; if [ -e "$D" ]; then echo "$1" > "$D"; fi; }
trap 'door 0; rm -f "$CFG" "$WORK/es-run.cfg"' EXIT      # the door is shut and no login is left in memory
case "$NP" in
    internet) printf 'netplay_use_mitm_server = "true"\nnetplay_public_announce = "true"\nnetplay_nat_traversal = "false"\n' >> "$CFG"; say "netplay: internet, through the relay server" ;;
    home) printf 'netplay_use_mitm_server = "false"\nnetplay_public_announce = "false"\nnetplay_nat_traversal = "false"\n' >> "$CFG"; say "netplay: home network"; door 1 ;;
esac

# CONTINUE WHERE YOU LEFT OFF (ES_CONTINUE): RetroArch saves the game when you quit it and loads that at the next start. It names the file after
# the game only (states/<game>.state.auto), but a state fits only the core that wrote it, and two consoles can have a game of the same name.
# So <game>.state.auto.owner says whose it is; the state of another core or game is put aside under its own name and comes back with it.
STATES="$RA/data/retroarch/states"; GN="${ROM##*/}"; GN="${GN%.*}"; ST="$STATES/$GN.state.auto"
owner() { OWN=""; [ -f "$ST.owner" ] && IFS= read -r OWN < "$ST.owner"; }
resume() {   # $1 = core: puts this core's state in place; sets LOAD when there is one
    LOAD=""; KEY="$1-$({ echo "${ROM#"$CARD"/}"; wc -c < "$ROM"; } 2>/dev/null | cksum | cut -d' ' -f1)"; mkdir -p "$STATES"; owner
    if [ "$OWN" != "$KEY" ]; then
        if [ -f "$ST" ]; then mv -f "$ST" "$ST.${OWN:-before}" && say "continue: the saved point of ${OWN:-an unknown core} is put aside"; fi
        [ -f "$ST.$KEY" ] && mv -f "$ST.$KEY" "$ST"
        printf '%s\n' "$KEY" > "$ST.owner"
    fi
    [ -f "$ST" ] && LOAD=1
    return 0
}
# played without it: the old point is not where you left off any more (kept as <game>.state.auto.old)
if [ -z "$ES_CONTINUE" ] && [ -f "$ST.owner" ]; then [ -f "$ST" ] && mv -f "$ST" "$ST.old"; rm -f "$ST.owner"; say "continue: off, the saved point is not used any more"; fi

mkdir -p "$WORK/ra"; printf '%s\n' "$ROM" > "$WORK/ra/pandory_rom"
[ -f /tmp/pandory-options.cfg ] && cat /tmp/pandory-options.cfg > "$WORK/ra/pandory-options.cfg"
# a few cores have another name in the stock menu's lists
N=$#; while [ "$N" -gt 0 ]; do C="$1"; shift; [ "$C" = genesisplusgx ] && C=genesis_plus_gx; set -- "$@" "$C"; N=$((N - 1)); done
RC=1; RUNCFG="$CFG"
# RetroArch takes the first screen that says "connected"; the built-in output of these boxes always does, also while HDMI is in use, and RetroArch then
# ends with 1. With two connected screens the other one is tried, and the one that works is remembered. With one screen nothing is named, except when
# RetroArch has saved another number in its settings (it does when a game ends): that screen is not there any more.
MONFILE="$RA/monitor_index"; MON=1
[ "$HW_SCREENS" -ge 2 ] && [ -s "$MONFILE" ] && read -r MON < "$MONFILE"
case "$MON" in 1|2) ;; *) MON=1 ;; esac
setmon() {
    M="$MON"; [ "$HW_SCREENS" -ge 2 ] || { grep -q '^video_monitor_index = "[1-9]' "$RA/retroarch.cfg" 2>/dev/null || return 0; M=0; }
    ( umask 077; grep -v "^video_monitor_index = " "$CFG" > "$CFG.mon" ); echo "video_monitor_index = \"$M\"" >> "$CFG.mon"; cat "$CFG.mon" > "$CFG"; rm -f "$CFG.mon"
}
start() {   # as start1, on the other screen too when there are two and the game ended at once with 1
    setmon; start1 "$@"
    [ "$HW_SCREENS" -ge 2 ] && [ "$RC" = 1 ] && [ "$T" -lt 20 ] || return 0
    WAS="$MON"; MON=$((3 - MON)); say "$HW_SCREENS screens are connected: the same core again on screen $MON"; setmon; start1 "$@"
    if [ "$RC" = 1 ] && [ "$T" -lt 20 ]; then MON="$WAS"; else echo "$MON" > "$MONFILE"; say "screen $MON works, remembered in retroarch/monitor_index"; fi
}
start1() {   # $1 = core, $2 = its file name
    if [ -n "$ES_CONTINUE" ]; then
        RUNCFG="$WORK/es-run.cfg"; : > "$RUNCFG"; chmod 600 "$RUNCFG"
        { cat "$CFG"; echo 'savestate_auto_save = "true"'; echo "savestate_auto_load = \"$([ -n "$LOAD" ] && echo true || echo false)\""; echo 'savestate_file_compression = "true"'; } > "$RUNCFG"
    fi
    T0=$(cut -d. -f1 /proc/uptime)
    ( cd "$CARD/pandory" && RA_TMP="$WORK/ra" RA_STOCKCOPY=/nonexistent RA_TATE_CFG="$RUNCFG" \
        RA_TATE_TURN="$TURN" RA_TATE_SH="$ES_RA_SH" RA_TATE_CORE="$1" RA_TATE_ROM="$ROM" RA_TATE_REMAPS="$WORK/remaps" \
        $PIN sh "$WORK/ra_wrapper.sh" --fullscreen -L "$2" )
    RC=$?
    T=$(( $(cut -d. -f1 /proc/uptime) - T0 ))
    say "core $1: exit $RC after $T s"
}
for CORE in "$@"; do
    SO="$RA/userdata/retroarch/cores/${CORE}_libretro.so"
    [ -f "$SO" ] || { say "core $CORE is not in pandory/retroarch: skipped"; continue; }
    say "core $CORE, tate $DIR (rotation $ROT), shape ${SHAPE:-as in retroarch.cfg}, effect ${ES_EFFECT:-off}, continue ${ES_CONTINUE:-off}, log: pandory/retroarch/redirect.log"
    LOAD=""
    if [ -n "$ES_CONTINUE" ]; then resume "$CORE"; if [ -n "$LOAD" ]; then say "continue: goes on from the saved point"; else say "continue: no saved point yet, starts from the beginning"; fi; fi
    start "$CORE" "$SO"
    C="$CORE"; [ "$C" = genesis_plus_gx ] && C=genesisplusgx   # the name in systems.txt
    # a saved point that stops the game from starting: put it aside and start the same core from the beginning
    if [ -n "$LOAD" ] && ! sh "$CARD/pandory/es/cores.sh" ended "$RC" "$T"; then
        mv -f "$ST" "$ST.bad" 2>/dev/null; LOAD=""; say "continue: the game did not start with its saved point (kept as $GN.state.auto.bad), now from the beginning"
        start "$CORE" "$SO"
    fi
    # only a game that never started goes on to the next core (a quick quit by the player, or a crash on the way out, does not)
    if sh "$CARD/pandory/es/cores.sh" ended "$RC" "$T"; then
        [ "$T" -ge 10 ] && sh "$CARD/pandory/es/cores.sh" note own "$ROM" "$C" ok
        if [ -n "$ES_CONTINUE" ]; then if [ -f "$ST" ]; then say "continue: saved point $(wc -c < "$ST") bytes"; else say "continue: this core saved nothing (not every core can)"; fi; fi
        break
    fi
    sh "$CARD/pandory/es/cores.sh" note own "$ROM" "$C" bad
done
exit $RC
