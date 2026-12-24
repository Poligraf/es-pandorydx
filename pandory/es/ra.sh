#!/bin/sh
# Used by launch.sh: run one game in pandory/retroarch, with the picture turned by 90 degrees for TATE.
#   ra.sh <off|cw|ccw> <card> <rom> <work folder> <core> [core ...]
# The game goes through the RetroArch package's own wrapper (free play, saves, core options); ES adds one config for the run:
# the BIOS folder of Pandory (roms_pandory/bios) and, for TATE, the turned picture and stick.
DIR="$1"; CARD="$2"; ROM="$3"; WORK="$4"; shift 4
RA="$CARD/pandory/retroarch"
say() { echo "retroarch: $*"; }

# the wrapper zzzredirect.sh installs, written to our work folder; one line added so it also takes our config
RA_GAME_DIR="$RA" sh "$CARD/roms_pandory/scripts/zzzredirect.sh" wrapper "$WORK/ra_wrapper.sh" > /dev/null
sed -i '/^say "game=$GAME core=/i [ -n "$RA_TATE_CFG" ] \&\& APPEND="$APPEND|$RA_TATE_CFG"' "$WORK/ra_wrapper.sh"
grep -q 'APPEND|$RA_TATE_CFG' "$WORK/ra_wrapper.sh" || { say "zzzredirect.sh is not a version this script knows: not started"; exit 1; }

# a setting as RetroArch will see it: the overrides file wins over retroarch.cfg
get() {
    for F in "$RA/retroarch.overrides.cfg" "$RA/retroarch.cfg"; do
        V="$(sed -n "s/^$1 = \"\(.*\)\"/\1/p" "$F" 2>/dev/null | tail -n 1)"
        [ -n "$V" ] && { echo "$V"; return; }
    done
    echo "$2"
}
CFG="$WORK/es.cfg"; ROT=0; mkdir -p "$WORK"
# the box's own retroarch.cfg says "default" = BIOS files beside each game; Pandory keeps them all in roms_pandory/bios
printf 'system_directory = "%s"\nsystemfiles_in_content_dir = "false"\n' "$CARD/roms_pandory/bios" > "$CFG"
if [ "$DIR" = cw ] || [ "$DIR" = ccw ]; then
# video_rotation counts counter-clockwise: 1 = 90 left, 3 = 90 right
if [ "$DIR" = cw ]; then ROT=3; else ROT=1; fi
{
    echo 'video_allow_rotate = "true"'
    echo "video_rotation = \"$ROT\""
    echo 'aspect_ratio_index = "0"'
    echo 'video_aspect_ratio_auto = "false"'
    echo 'video_scale_integer = "false"'
    echo 'config_save_on_exit = "false"'
    # the screen is turned, so the stick is too: the key that now points up moves up
    for P in 1 2 3 4; do
        case $P in
        1) U="$(get input_player1_up up)"; D="$(get input_player1_down down)"; L="$(get input_player1_left left)"; R="$(get input_player1_right right)" ;;
        *) U="$(get input_player${P}_up nul)"; D="$(get input_player${P}_down nul)"; L="$(get input_player${P}_left nul)"; R="$(get input_player${P}_right nul)" ;;
        esac
        if [ "$DIR" = cw ]; then set -- "$R" "$L" "$U" "$D" "$@"; else set -- "$L" "$R" "$D" "$U" "$@"; fi
        printf 'input_player%s_up = "%s"\ninput_player%s_down = "%s"\ninput_player%s_left = "%s"\ninput_player%s_right = "%s"\n' $P "$1" $P "$2" $P "$3" $P "$4"
        shift 4
    done
} >> "$CFG"

fi

mkdir -p "$WORK/ra"; printf '%s\n' "$ROM" > "$WORK/ra/pandory_rom"
[ -f /tmp/pandory-options.cfg ] && cat /tmp/pandory-options.cfg > "$WORK/ra/pandory-options.cfg"
# a few cores have another name in the stock menu's lists
N=$#; while [ "$N" -gt 0 ]; do C="$1"; shift; [ "$C" = genesisplusgx ] && C=genesis_plus_gx; set -- "$@" "$C"; N=$((N - 1)); done
LAST=""; for C in "$@"; do LAST="$C"; done
RC=1
for CORE in "$@"; do
    [ -f "$RA/userdata/retroarch/cores/${CORE}_libretro.so" ] || { say "core $CORE is not in pandory/retroarch: skipped"; continue; }
    say "core $CORE, tate $DIR (rotation $ROT), log: pandory/retroarch/redirect.log"
    T0=$(cut -d. -f1 /proc/uptime)
    ( cd "$CARD/pandory" && RA_TMP="$WORK/ra" RA_STOCKCOPY=/nonexistent RA_TATE_CFG="$CFG" \
        sh "$WORK/ra_wrapper.sh" --fullscreen -L "$RA/userdata/retroarch/cores/${CORE}_libretro.so" )
    RC=$?
    T=$(( $(cut -d. -f1 /proc/uptime) - T0 ))
    say "core $CORE: exit $RC after $T s"
    # only a start that failed goes on to the next core (a quick quit by the player does not)
    [ "$RC" -ne 0 ] && [ "$T" -lt 5 ] && [ "$CORE" != "$LAST" ] && continue
    break
done
exit $RC
