#!/bin/sh
# Used by launch.sh: run one game in pandory/retroarch, with the picture turned by 90 degrees for TATE.
#   ra.sh <off|cw|ccw> <card> <rom> <work folder> <core> [core ...]
# The game goes through the RetroArch package's own wrapper (free play, saves, core options); ES adds one config for the run:
# the BIOS folder of Pandory (roms_pandory/bios), upright vertical games and, for TATE, the turned picture and stick.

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
DIR="$1"; CARD="$2"; ROM="$3"; WORK="$4"; shift 4
RA="$CARD/pandory/retroarch"; ES_RA_SH="$CARD/pandory/es/ra.sh"
say() { echo "retroarch: $*"; }

# the wrapper zzzredirect.sh installs, written to our work folder; one line added so it also takes our config
RA_GAME_DIR="$RA" sh "$CARD/roms_pandory/scripts/zzzredirect.sh" wrapper "$WORK/ra_wrapper.sh" > /dev/null
sed -i '/^say "game=$GAME core=/i [ -n "$RA_TATE_CFG" ] \&\& APPEND="$APPEND|$RA_TATE_CFG"; [ -n "$RA_TATE_TURN" ] \&\& sh "$RA_TATE_SH" remap "$RA_TATE_TURN" "$GAME_DIR" "${USE_BASE:-$RA_TATE_CORE}" "$RA_TATE_ROM" "$RA_TATE_REMAPS"' "$WORK/ra_wrapper.sh"
grep -q 'APPEND|$RA_TATE_CFG' "$WORK/ra_wrapper.sh" || { say "zzzredirect.sh is not a version this script knows: not started"; exit 1; }

CFG="$WORK/es.cfg"; ROT=0; mkdir -p "$WORK"
# the box's own retroarch.cfg says "default" = BIOS files beside each game; Pandory keeps them all in roms_pandory/bios
printf 'system_directory = "%s"\nsystemfiles_in_content_dir = "false"\n' "$CARD/roms_pandory/bios" > "$CFG"
# The FBA cores leave it to RetroArch to turn vertical games upright, and the box's retroarch.cfg forbids that (video_allow_rotate
# = "false"): 1942 then lies on its side with TATE off, the same picture as 90 RIGHT.  Shape 22 = the game's own: a vertical game
# is tall, a horizontal one still fills a 4:3 screen.  Only in place of the box's "0" (always 4:3), another choice stays.
SHAPE=0
case " $*" in *" fba"*|*" fbneo"*|*" mame"*)
    SHAPE="$(cat "$RA/retroarch.cfg" "$RA/retroarch.overrides.cfg" 2>/dev/null | sed -n 's/^aspect_ratio_index = "\(.*\)"/\1/p' | tail -n 1)"
    case "$SHAPE" in ""|0) SHAPE=22 ;; esac
    printf 'video_allow_rotate = "true"\naspect_ratio_index = "%s"\n' "$SHAPE" >> "$CFG" ;;
esac
TURN=""
if [ "$DIR" = cw ] || [ "$DIR" = ccw ]; then TURN="$DIR"; rm -rf "$WORK/remaps"
# video_rotation counts counter-clockwise: 1 = 90 left, 3 = 90 right
if [ "$DIR" = cw ]; then ROT=3; else ROT=1; fi
{
    echo 'video_allow_rotate = "true"'
    echo "video_rotation = \"$ROT\""
    echo "aspect_ratio_index = \"$SHAPE\""
    echo 'video_aspect_ratio_auto = "false"'
    echo 'video_scale_integer = "false"'
    echo 'config_save_on_exit = "false"'
    printf 'auto_remaps_enable = "true"\nnotification_show_remap_load = "false"\ninput_remapping_directory = "%s"\n' "$WORK/remaps"
} >> "$CFG"

fi

mkdir -p "$WORK/ra"; printf '%s\n' "$ROM" > "$WORK/ra/pandory_rom"
[ -f /tmp/pandory-options.cfg ] && cat /tmp/pandory-options.cfg > "$WORK/ra/pandory-options.cfg"
# a few cores have another name in the stock menu's lists
N=$#; while [ "$N" -gt 0 ]; do C="$1"; shift; [ "$C" = genesisplusgx ] && C=genesis_plus_gx; set -- "$@" "$C"; N=$((N - 1)); done
RC=1
for CORE in "$@"; do
    [ -f "$RA/userdata/retroarch/cores/${CORE}_libretro.so" ] || { say "core $CORE is not in pandory/retroarch: skipped"; continue; }
    say "core $CORE, tate $DIR (rotation $ROT), log: pandory/retroarch/redirect.log"
    T0=$(cut -d. -f1 /proc/uptime)
    ( cd "$CARD/pandory" && RA_TMP="$WORK/ra" RA_STOCKCOPY=/nonexistent RA_TATE_CFG="$CFG" \
        RA_TATE_TURN="$TURN" RA_TATE_SH="$ES_RA_SH" RA_TATE_CORE="$CORE" RA_TATE_ROM="$ROM" RA_TATE_REMAPS="$WORK/remaps" \
        sh "$WORK/ra_wrapper.sh" --fullscreen -L "$RA/userdata/retroarch/cores/${CORE}_libretro.so" )
    RC=$?
    T=$(( $(cut -d. -f1 /proc/uptime) - T0 ))
    say "core $CORE: exit $RC after $T s"
    # only a game that never started goes on to the next core (a quick quit by the player, or a crash on the way out, does not)
    C="$CORE"; [ "$C" = genesis_plus_gx ] && C=genesisplusgx   # the name in systems.txt
    if sh "$CARD/pandory/es/cores.sh" ended "$RC" "$T"; then
        [ "$T" -ge 10 ] && sh "$CARD/pandory/es/cores.sh" note own "$ROM" "$C" ok
        break
    fi
    sh "$CARD/pandory/es/cores.sh" note own "$ROM" "$C" bad
done
exit $RC
