#!/bin/sh
# Which RetroArch core plays a game when the choice is AUTO, and what happened the last times. Used by launch.sh and ra.sh.
#   cores.sh order <own|stock> <game> <core> ...        prints the cores, best first (one line), and says why on stderr
#   cores.sh note  <own|stock> <game> <core> ok|bad     remembers that a core ran this game, or could not start it (cores.txt)
#   cores.sh failed <own|stock> <game> <core>           exit 0 = this core could not start this game the last time
#   cores.sh ended <exit code> <seconds>                exit 0 = the game had started, 1 = it had not (then the next core may try)
# Order: the core that ran this game before; then the cores that find every file they need in an arcade zip (corepick + arcade.idx);
# cores that miss files or do not know the game come later, and those that failed before come last. Equal cores keep their order.
# cores.txt can be deleted at any time. "own" = pandory/retroarch, "stock" = the console's RetroArch: their cores are not the same.
ES_DIR="${ES_DIR:-$(cd "$(dirname "$0")" && pwd)}"; MEM="$ES_DIR/cores.txt"
if [ "$1" = ended ]; then
    # RetroArch and the emulators end with 0 after a normal quit. 130, 143: somebody stopped it. A crash (128 + signal) after some
    # seconds is a crash while playing or on the way out: the game HAD started. A small number = "could not load it".
    case "$2" in 0|130|143) exit 0 ;; esac
    if [ "$2" -gt 128 ] && [ "$2" -le 192 ]; then [ "$3" -ge 8 ]; else [ "$3" -ge 20 ]; fi   # 255 is an error, not a signal
    exit $?
fi
MODE="$1"; WHICH="$2"; GAME="$3"; shift 3
SIZE="$(wc -c < "$GAME" 2>/dev/null | tr -d ' ')"; KEY="$WHICH ${SIZE:-0} ${GAME##*/roms}"   # another zip of the same name is another game
if [ "$MODE" = failed ]; then grep -qxF "bad $1 $KEY" "$MEM" 2>/dev/null; exit $?; fi
if [ "$MODE" = note ]; then
    if [ "$2" = bad ] && [ -f "$MEM" ] && grep -qxF "ok $1 $KEY" "$MEM"; then exit 0; fi    # it has worked: one failure proves nothing
    [ -f "$MEM" ] && [ "$(grep -F " $KEY" "$MEM" | tail -n 1)" = "$2 $1 $KEY" ] && exit 0      # nothing new: the card is not written
    { grep -vxF -e "ok $1 $KEY" -e "bad $1 $KEY" "$MEM" 2>/dev/null; echo "$2 $1 $KEY"; } > "$MEM.new" && cat "$MEM.new" > "$MEM"
    rm -f "$MEM.new"; exit 0
fi
LIST="$*"; WHY=""
if [ $# -ge 2 ] && [ -x "$ES_DIR/corepick" ] && [ -f "$ES_DIR/arcade.idx" ]; then
    S=""; [ "$WHICH" = stock ] && S=-s
    P="$("$ES_DIR/corepick" $S "$ES_DIR/arcade.idx" "$GAME" "$@" 2>/dev/null)"
    case "$P" in *" full"*|*" test"*|*" missing"*)   # an arcade game one of them knows: those that do not know it are left out
        LIST="$(echo "$P" | sed '/ unknown$/d; s/ .*//' | tr '\n' ' ')"; WHY="$(echo "$P" | tr '\n' ',')" ;;
    esac
fi
OK=""; MID=""; BAD=""
if [ -f "$MEM" ]; then
    SEEN="$(grep -F " $KEY" "$MEM")"
    for C in $LIST; do
        case "$(echo "$SEEN" | grep -xF -e "ok $C $KEY" -e "bad $C $KEY" | tail -n 1)" in ok*) OK="$OK $C" ;; bad*) BAD="$BAD $C" ;; *) MID="$MID $C" ;; esac
    done
    # several have worked: the last one first
    L="$(echo "$SEEN" | grep '^ok ' | tail -n 1 | cut -d' ' -f2)"
    case " $OK " in *" $L "*) [ -n "$L" ] && { R=""; for C in $OK; do [ "$C" = "$L" ] || R="$R $C"; done; OK=" $L$R"; } ;; esac
    LIST="$OK$MID$BAD"
fi
echo $LIST
echo "auto: $(echo $LIST)${WHY:+ (files: $WHY)}${OK:+ (ran before:$OK)}${BAD:+ (failed before:$BAD)}" >&2
exit 0
