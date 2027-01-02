#!/bin/sh
# Called by EmulationStation with the full path of the chosen game. Picks the emulator from emulators.txt and
# starts it. RetroArch games run in pandory/retroarch (ra.sh) when installed, else in the stock RetroArch.
OPTIONS=""; if [ "$1" = --options ]; then OPTIONS=1; LAUNCH_NOW=1; shift; fi   # --options: only print whether the game can use two emulators
ROM="$1"; SYSN="$2"                       # SYSN: the front-end system the game was chosen in (may be empty)
[ -n "$ES_DIR" ] || ES_DIR="$(cd "$(dirname "$0")" && pwd)"
[ -n "$CARD" ] || CARD="$(cd "$ES_DIR/../.." && pwd)"
LOG="$ES_DIR/launch.log"; WORK=/tmp/es_launch; REC=/tmp/retro_tmp
mkdir -p "$WORK"; rm -rf "$WORK/ra" "$WORK/ctrlr" "$WORK/tate.cfg" "$WORK/old" "$WORK/new" "$WORK/root.old" "$WORK/run.out"   # nothing left from an earlier run that stopped half way
CR="$(printf '\r')"
say() { [ -n "$OPTIONS" ] || echo "$*" >> "$LOG"; }
# Default: the front end quits while a game runs (es.sh starts it again afterwards). Called from the front end,
# this only leaves a request for es.sh and stops the front end; es.sh then calls this script again with LAUNCH_NOW=1.
if [ -z "$LAUNCH_NOW" ] && [ "${ES_EXIT_ON_LAUNCH:-1}" = 1 ] && [ -f "$ES_DIR/es.pid" ]; then
    printf '%s' "$ROM" > "$ES_DIR/pending"
    printf '%s' "$2" > "$ES_DIR/pending.sys"
    printf '%s' "$ES_RETURN_SYSTEM" > "$ES_DIR/pending.ret"
    P="$(cat "$ES_DIR/es.pid")"
    kill "$P" 2>/dev/null
    # the game only starts once the front end is gone: if it is still there after 8 s, end it
    ( N=0; while kill -0 "$P" 2>/dev/null; do N=$((N + 1)); [ "$N" -gt 8 ] && { echo "es did not close by itself: stopped it" >> "$ES_DIR/es.log"; kill -9 "$P" 2>/dev/null; break; }; sleep 1; done ) > /dev/null 2>&1 &
    exit 0
fi
# Games and emulators get the environment of the stock menu, not the front end's (its libraries and SDL settings broke RetroArch).
if [ -n "${ES_ORIG_HOME+x}" ]; then
    HOME="$ES_ORIG_HOME"; export HOME
    if [ -n "$ES_ORIG_LD" ]; then LD_LIBRARY_PATH="$ES_ORIG_LD"; export LD_LIBRARY_PATH; else unset LD_LIBRARY_PATH; fi
    if [ -n "$ES_ORIG_SDLV" ]; then SDL_VIDEODRIVER="$ES_ORIG_SDLV"; export SDL_VIDEODRIVER; else unset SDL_VIDEODRIVER; fi
    if [ -n "$ES_ORIG_SDLA" ]; then SDL_AUDIODRIVER="$ES_ORIG_SDLA"; export SDL_AUDIODRIVER; else unset SDL_AUDIODRIVER; fi
    unset ES_VIDEO_MAX_WIDTH ES_VIDEO_THREADS AUDIODEV
fi
[ -n "$OPTIONS" ] || echo "== $(date 2>/dev/null) $ROM" >> "$LOG"
# --options only asks a question: nothing of the sound setup or the process scan below runs for it
if [ -z "$OPTIONS" ]; then
say "env: LD=$LD_LIBRARY_PATH HOME=$HOME SDLV=$SDL_VIDEODRIVER SDLA=$SDL_AUDIODRIVER"
say "memory before: $(grep MemAvailable /proc/meminfo)"
# which programs hold the sound card right now (a busy card means no sound in the game)
sndusers() { for P in /proc/[0-9]*; do ls -l "$P/fd" 2>/dev/null | grep -q -E '/dev/(snd/pcm|dsp)' && echo "$(cat "$P/comm" 2>/dev/null)($(basename "$P"))"; done | tr '\n' ' '; }
say "sound card used by: $(sndusers)"
FREED="$(sh "$ES_DIR/sound-release.sh" 2>&1)"; [ -n "$FREED" ] && say "$FREED"
# sound set-up of the stock menu: before EVERY game (cheap, and the stock menu may have changed it since), then what the mixer says
if [ ! -f /tmp/es-sound.done ]; then sh "$ES_DIR/sound.sh" >> "$LOG" 2>&1 && touch /tmp/es-sound.done; fi   # once per boot, again only if it failed
say "sound: Playback Path value $(amixer cget name='Playback Path' 2>/dev/null | grep ': values=' | tr -d ' ') (3 = HP), $(amixer sget Master 2>/dev/null | tail -n 1 | tr -s ' ')"
say "sound: pcm names in /etc/asound.conf: $(grep -o '^pcm\.[!A-Za-z0-9_]*' /etc/asound.conf 2>/dev/null | tr '\n' ' ')"
fi
ROMNAME="$(basename "$ROM")"
# the keys of choose.txt / choices.txt are read without the spaces around them: a file name that starts or ends with one is compared the same way
KEYNAME="$(printf '%s' "$ROMNAME" | sed 's/^ *//; s/ *$//')"
REL_FULL="${ROM#$CARD/}"                 # roms_mame2003/mame2003/x.zip
RELDIR="$(dirname "$REL_FULL")"          # roms_mame2003/mame2003
FOLDER="${REL_FULL%%/*}"                 # roms_mame2003
case "$REL_FULL" in roms_pandory/*/*) FOLDER="roms_pandory/$(echo "$REL_FULL" | cut -d/ -f2)" ;; esac   # roms_pandory/gba
case "$REL_FULL" in roms/mame2010/*) FOLDER="roms/mame2010" ;; esac
case "$REL_FULL" in pandory/es/games/*/*) FOLDER="es/games/$(echo "$REL_FULL" | cut -d/ -f4)" ;; esac   # the built-in games (2048 ...), listed in Ports

# A merged list (into= in systems.txt): the game follows the line of the folder it is in, and that line's name keeps
# working in choose.txt / choices.txt / emulators.txt. ESSYS = the list ES showed it in.
ESSYS="$SYSN"
SYSF="$ES_DIR/systems.merged"; [ -f "$SYSF" ] || SYSF="$ES_DIR/systems.txt"
if [ -n "$SYSN" ] && [ -f "$SYSF" ]; then
    LINE_OF="$(awk -F';' -v n="$SYSN" -v f="$FOLDER" '
        function t(s) { sub(/^[ \t]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
        /^[ \t]*#/ { next }
        t($3) == f { m = split(t($6), o, " "); into = ""; for (i = 1; i <= m; i++) if (o[i] == "into=" n) into = n
                     if (t($1) == n || into != "") { print t($1); exit } }' "$SYSF")"
    [ -n "$LINE_OF" ] && SYSN="$LINE_OF"
fi
[ "$ESSYS" = "$SYSN" ] && ESSYS=""   # not merged

# --- find the rule: the game first, then the system / folder from systems.txt, then emulators.txt
RULE=""; RULEBY=""
if [ -f "$SYSF" ]; then
    # the system the game was chosen in (by name); without it the first system with this folder
    SYSRULE="$(awk -F';' -v n="$SYSN" -v f="$FOLDER" '
        function t(s) { sub(/^[ \t]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
        /^[ \t]*#/ { next }
        { if (n != "" && t($1) == n && t($5) != "") { print "S\t" t($5); exit } if (t($3) == f && t($5) != "" && !fr) fr = t($5) }
        END { if (fr != "") print "F\t" fr }' "$SYSF" | head -n 1)"
    case "$SYSRULE" in S*) RULE="${SYSRULE#S	}"; RULEBY=sys ;; F*) RULE="${SYSRULE#F	}"; RULEBY=folder ;; esac
fi
while IFS= read -r LINE || [ -n "$LINE" ]; do
    LINE="${LINE%"$CR"}"
    case "$LINE" in \#*|"") continue ;; esac
    KEY="$(echo "${LINE%%=*}" | sed 's/^ *//; s/ *$//')"
    VAL="$(echo "${LINE#*=}" | sed 's/^ *//; s/ *$//')"
    [ "$KEY" = "rom:$ROMNAME" ] && { RULE="$VAL"; RULEBY=rom; break; }
    [ -n "$SYSN" ] && [ "$KEY" = "sys:$SYSN" ] && [ "$RULEBY" != sys ] && { RULE="$VAL"; RULEBY=sys; }
    [ "$KEY" = "$FOLDER" ] && [ -z "$RULE" ] && { RULE="$VAL"; RULEBY=folder; }
done < "$ES_DIR/emulators.txt"
# the front end already sorted this zip (arcade set / console game); only "other consoles" still needs a closer look
case "$SYSN" in arcade*) [ "$RULEBY" = folder ] && RULEBY=sys ;; esac
# --- what is inside the zip? one NES / Mega Drive / SNES ... file means that system, not an arcade set
if [ "$FOLDER" = roms ] && [ "$RULEBY" != rom ] && [ "$RULEBY" != sys ] && { [ -z "$RULE" ] || [ "${RULE%% *}" != "cmd" ]; }; then
  case "$ROMNAME" in *.zip|*.ZIP)
    if :; then
        if command -v unzip >/dev/null 2>&1; then
            INNER="$(unzip -l "$ROM" 2>/dev/null | sed -n 's/^ *[0-9][0-9]* *[0-9-]\{8,10\} *[0-9:]\{4,8\} *//p' | head -n 20)"
        else
            INNER="$(head -c 160 "$ROM" 2>/dev/null | strings -a -n 4 | head -n 1)"
        fi
        # read the zip directory directly (works without unzip): entry count from the end record, first name from the first header
        EOCD=""; [ -n "$INNER" ] || EOCD="$(tail -c 22 "$ROM" 2>/dev/null | od -An -tu1 2>/dev/null | tr -s ' \n' ' ')"   # only without unzip
        case "$EOCD" in " 80 75 5 6 "*)
            N1="$(echo "$EOCD" | cut -d' ' -f12)"; N2="$(echo "$EOCD" | cut -d' ' -f13)"; ZCNT=$((N1 + 256 * N2))
            LH="$(dd if="$ROM" bs=1 count=30 2>/dev/null | od -An -tu1 | tr -s ' \n' ' ')"
            case "$LH" in " 80 75 3 4 "*)
                NL="$(echo "$LH" | cut -d' ' -f28)"
                ZNAME="$(dd if="$ROM" bs=1 skip=30 count="$NL" 2>/dev/null)"
                if [ -n "$ZNAME" ]; then INNER="$ZNAME"; [ "$ZCNT" -gt 1 ] && INNER="$ZNAME
(+$((ZCNT - 1)) more)"; fi ;;
            esac ;;
        esac
        CNT="$(printf '%s\n' "$INNER" | grep -c .)"
        # the game file can be anywhere in the list (readme.txt or a save file may come first)
        IEXT="$(printf '%s\n' "$INNER" | grep -i -o -E '\.(nes|fds|unf|sfc|smc|swc|fig|md|gen|smd|sms|gg|32x|gb|gbc|gba|pce|a26|vb)$' | head -n 1 | tr -d . | tr 'A-Z' 'a-z')"
        [ -n "$IEXT" ] || IEXT="$(printf '%s\n' "$INNER" | head -n 1 | sed -n 's/.*\.\([A-Za-z0-9]\{1,4\}\)[^A-Za-z0-9]*$/\1/p' | tr 'A-Z' 'a-z')"
        [ -n "$IEXT" ] || IEXT="$(printf '%s' "$INNER" | grep -a -o -i -E '\.(nes|fds|sfc|smc|md|gen|smd|gb|gbc|gba|pce|sms|gg|32x|a26)' | head -n 1 | tr -d . | tr 'A-Z' 'a-z')"
        say "zip content: ${INNER:+$(printf '%s' "$INNER" | head -n 1)} (extension ${IEXT:-?}, $CNT listed)"
        if [ -n "$IEXT" ]; then
            while IFS= read -r LINE || [ -n "$LINE" ]; do
                LINE="${LINE%"$CR"}"
                case "$LINE" in \#*|"") continue ;; esac
                KEY="$(echo "${LINE%%=*}" | sed 's/^ *//; s/ *$//')"
                if [ "$KEY" = "ext:$IEXT" ]; then EXTHIT=1; RULEBY="zip content (.$IEXT)"; RULE="$(echo "${LINE#*=}" | sed 's/^ *//; s/ *$//')"; break; fi
            done < "$ES_DIR/emulators.txt"
        fi
        # one file inside but no known extension (odd or non-English names): try the console cores, then the arcade ones
        FIRSTN="$(printf '%s\n' "$INNER" | grep -v -i -E '\.(txt|nfo|diz|srm|sav)$' | head -n 1)"
        # a readable title ("Name (USA)", with spaces) means a console game; short codes like buf1 / 11676 / 064boss-p1.bin mean an arcade set
        case "$FIRSTN" in *" "*|*"("*) TITLE=1 ;; *) TITLE="" ;; esac
        if [ -z "$EXTHIT" ] && [ -n "$TITLE" ]; then
            RULE="retroarch fceumm genesisplusgx snes9x2002 fbalpha2012"; RULEBY="zip content (title)"; say "zip looks like a console game: trying console cores first"
        fi
    fi ;;
  esac
fi
say "rule: ${RULE:-none} (from ${RULEBY:-zip content}, folder $FOLDER, system ${SYSN:-?})"
[ -n "$RULE" ] || { [ -n "$OPTIONS" ] && { echo single; exit 0; }; say "no rule for this game: add one to emulators.txt"; exit 1; }
# The standalone emulators installed for this game: the rule's own, the ones named in systems.txt (emulators=a,b) and any
# roms_pandory/scripts/<name>.sh with a line "#ES-EMULATOR: <system>, <system>". EMUS = their names (script without .sh)
SCRIPTS="$CARD/roms_pandory/scripts"; EMUS=""; RULESA=""; RULEARG=""
addemu() { [ -f "$SCRIPTS/$1.sh" ] || return 0; case " $EMUS " in *" $1 "*) ;; *) EMUS="${EMUS:+$EMUS }$1" ;; esac; }
case "$RULE" in standalone\ *)
    RULESA="${RULE#standalone }"; RULESA="${RULESA%% || *}"; RULEARG="${RULESA#"${RULESA%% *}"}"; RULESA="${RULESA%% *}"; RULESA="${RULESA%.sh}"
    addemu "$RULESA" ;;
esac
if [ -n "$SYSN" ]; then
    for E in $(awk -F';' -v n="$SYSN" '{ s=$1; gsub(/[ \t]/,"",s) } s == n && substr($1,1,1) != "#" { m=split($6,o," "); for (i=1;i<=m;i++) if (substr(o[i],1,10) == "emulators=") print substr(o[i],11); exit }' "$SYSF" 2>/dev/null | tr ',\r' '  '); do addemu "$E"; done
    for F in $(grep -l '^#ES-EMULATOR:' "$SCRIPTS"/*.sh 2>/dev/null); do
        for S in $(sed -n 's/^#ES-EMULATOR://p' "$F" | tr ',\t\r' '   '); do
            if [ "$S" = "$SYSN" ] || [ "$S" = "$ESSYS" ]; then E="${F##*/}"; addemu "${E%.sh}"; fi
        done
    done
fi
# The cores for AUTO, best first (cores.sh: what ran this game before, and which core has all the files an arcade zip needs). Only cores
# that are really there count: the console has few of its own, and its RetroArch used to be started once for every missing one.
STOCKCORES="${ES_STOCKCORES:-/usr/lib/libretro}"; WHICHRA=stock
[ -x "$CARD/pandory/retroarch/retroarch" ] && [ -f "$CARD/roms_pandory/scripts/zzzredirect.sh" ] && [ -z "$ES_STOCKRA" ] && WHICHRA=own   # ES_STOCKRA=1: for tests
havecore() {   # is this core there?
    if [ "$WHICHRA" = own ]; then F="$1"; [ "$1" = genesisplusgx ] && F=genesis_plus_gx; [ -f "$CARD/pandory/retroarch/userdata/retroarch/cores/${F}_libretro.so" ]
    else [ -f "$CARD/pandory/cores/$1_libretro.so" ] || [ -f "$STOCKCORES/$1_libretro.so" ]; fi
}
autocores() {   # $@ = the rule's cores; prints the order, the reason goes to stderr
    AH=""; for X in "$@"; do havecore "$X" && AH="$AH $X"; done
    [ -z "$AH" ] || set -- $AH
    sh "$ES_DIR/cores.sh" order "$WHICHRA" "$ROM" "$@"
}
# A launcher that can show its picture in another shape says so with a line "#ES-SHAPE: NAME", or stands in shapes.txt: NAME=fit or NAME=stretch
# is then set for this run (PICTURE SHAPE: KEEP, STRETCH) and nothing for AUTO.
shapevar() {
    SV="$(sed -n 's/^#ES-SHAPE: *\([A-Z][A-Z0-9_]*\).*/\1/p' "$1" 2>/dev/null | head -n 1)"
    if [ -z "$SV" ] && [ -f "$1" ]; then
        SN="$(echo "${1##*/}" | sed 's/\.sh$//' | tr 'A-Z' 'a-z')"
        SV="$(tr -d '\r' < "$ES_DIR/shapes.txt" 2>/dev/null | awk -v n="$SN" -F' *= *' '!/^#/ && $1 == n { print $2; exit }')"
    fi
    case "$SV" in *[!A-Z0-9_]*) ;; *_SCALE) echo "$SV" ;; esac      # never another variable, e.g. PATH
}
# A launcher whose emulator can wait for a real coin says so with a line "#ES-FREEPLAY: NAME": NAME=0 is then set for FREE PLAY: OFF
coinvar() { CV="$(sed -n 's/^#ES-FREEPLAY: *\([A-Z][A-Z0-9_]*\).*/\1/p' "$1" 2>/dev/null | head -n 1)"; case "$CV" in *_FREEPLAY) echo "$CV" ;; esac; }
if [ -n "$OPTIONS" ]; then
    # line 1: "engines a b retroarch"; line 2 (only when a RetroArch rule lists two or more cores): "cores a b c"
    RA=""
    case "$RULE" in
    standalone\ *\ \|\|\ *) RA="${RULE#* || }" ;;
    retroarch\ *) RA="$RULE" ;;
    esac
    ENG="$EMUS"; case "$RA" in retroarch\ *) ENG="${ENG:+$ENG }retroarch" ;; esac
    echo "engines $ENG"
    case "$RA" in retroarch\ *) RC="${RA#retroarch }"; RC="$(autocores $RC 2>/dev/null)"; set -- $RC; [ $# -ge 2 ] && echo "cores $RC" ;; esac
    # line 3: the picture settings, free play (arcade games) and which of the emulators can do them. The console's own RetroArch cannot: its settings are written anew at each start.
    CAN=""
    [ "$WHICHRA" = own ] && case "$RA" in retroarch\ *) CAN="shape:retroarch effect:retroarch continue:retroarch"; case "$RC" in fba*|fbneo*|mame*) CAN="$CAN freeplay:retroarch" ;; esac ;; esac
    case " $EMUS " in *" mame "*) CAN="$CAN shape:mame freeplay:mame" ;; esac
    for E in $EMUS; do [ -n "$(coinvar "$SCRIPTS/$E.sh")" ] && CAN="$CAN freeplay:$E"; done
    for E in $EMUS; do [ "$E" != mame ] && [ -n "$(shapevar "$SCRIPTS/$E.sh")" ] && CAN="$CAN shape:$E"; done
    case "$ROM" in *.sh) [ -n "$(shapevar "$ROM")" ] && CAN="$CAN shape:${ROMNAME%.sh}" ;; esac
    [ -n "$CAN" ] && echo "can $CAN"
    exit 0
fi

# core preference: "<system, folder or file name> core = <core>" in choose.txt (yours) and choices.txt (the launch menu); the file name wins
corepref() {
    CP=""; CPG=""
    for CHF in "$ES_DIR/choose.txt" "$ES_DIR/choices.txt"; do
        [ -f "$CHF" ] || continue
        CPL=""; CPS=""   # in one file, the folder's own name wins over the merged list's name
        while IFS= read -r CL || [ -n "$CL" ]; do
            CL="${CL%"$CR"}"
            case "$CL" in \#*|"") continue ;; esac
            CK="$(echo "${CL%%=*}" | sed 's/^ *//; s/ *$//')"; CV="$(echo "${CL#*=}" | sed 's/^ *//; s/ *$//')"
            case "$CK" in *" core") ;; *) continue ;; esac
            CK="$(echo "${CK% core}" | sed 's/ *$//')"
            if [ "$CK" = "$KEYNAME" ]; then CPG="$CV"; continue; fi
            [ "$1" = game ] && continue
            [ -n "$ESSYS" ] && [ "$CK" = "$ESSYS" ] && CPL="$CV"
            for CM in $SYSN $FOLDER ${FOLDER#roms_} ${FOLDER##*/}; do [ "$CK" = "$CM" ] && CPS="$CV"; done
        done < "$CHF"
        [ -n "$CPL" ] && CP="$CPL"
        [ -n "$CPS" ] && CP="$CPS"
    done
    [ -n "$CPG" ] && CP="$CPG"
    [ "$CP" = auto ] && CP=""
    echo "$CP"
}

# Picture shape, picture effect and "continue where you left off" (GAME OPTIONS): lines "<system, folder or file name> shape = keep|stretch",
# "... effect = smooth|scanlines", "... continue = on", "... freeplay = off" in choose.txt and choices.txt. The file name wins, then choices.txt; "auto" = nothing set.
# "emulator <name> shape = ..." counts for every game this emulator runs (retroarch, mame, geolith ...), unless the game or its system says something.
# One awk for all four: this runs before every game. Prints four words, "-" = nothing set.
gameprefs() {
    for F in "$ES_DIR/choose.txt" "$ES_DIR/choices.txt"; do echo "#=file"; [ -f "$F" ] && tr '\t\r' '  ' < "$F"; echo; done |
    PE="emulator $1" PG="$KEYNAME" PL="$ESSYS" PF=" $SYSN $FOLDER ${FOLDER#roms_} ${FOLDER##*/} " awk '
        function t(s) { sub(/^ +/, "", s); sub(/ +$/, "", s); return s }
        $0 == "#=file" { file++; next }
        /^ *#/ { next }
        { i = index($0, "="); if (!i) next
          k = t(substr($0, 1, i - 1)); v = t(substr($0, i + 1))
          if (k ~ / shape$/) o = "shape"; else if (k ~ / effect$/) o = "effect"; else if (k ~ / continue$/) o = "continue"; else if (k ~ / freeplay$/) o = "freeplay"; else next
          k = t(substr(k, 1, length(k) - length(o)))
          if (k == ENVIRON["PG"]) r = 100; else if (index(ENVIRON["PF"], " " k " ")) r = file * 10 + 2; else if (k == ENVIRON["PL"]) r = file * 10 + 1; else if (k == ENVIRON["PE"]) r = file; else next
          if (r >= rank[o] + 0) { rank[o] = r; val[o] = v } }
        function p(o) { if (val[o] ~ /^[a-z]+$/ && val[o] != "auto") return val[o]; return "-" }
        END { print p("shape"), p("effect"), p("continue"), p("freeplay") }'
}

# Which emulator: "standalone <script> [args] || <fallback rule>" uses the standalone one when installed, else the fallback; a
# "retroarch" rule uses RetroArch. choose.txt and the launch menu can pick retroarch, standalone or an emulator by name.
FB=""; SASCRIPT=""
case "$RULE" in
standalone\ *) SA="${RULE#standalone }"; case "$SA" in *" || "*) FB="${SA#* || }" ;; esac ;;
retroarch\ *) FB="$RULE" ;;
esac
if [ -n "$RULESA" ] || [ -n "$EMUS" ]; then
    PICK=""; GPICK=""; GSET=""
    ALIAS=""; case "$SYSN" in sfc) ALIAS=snes ;; snes) ALIAS=sfc ;; fc) ALIAS=nes ;; nes) ALIAS=fc ;; md) ALIAS=megadrive ;; megadrive) ALIAS=md ;; esac
    # choose.txt = your own lines ("<system, folder, emulator or file name> = retroarch | standalone | <emulator>");
    # choices.txt = written by the launch menu ("<system or file name> = ..."), read after choose.txt.
    # Later lines win, but a line for this game's file name always wins over the lines for its system.
    for CHF in "$ES_DIR/choose.txt" "$ES_DIR/choices.txt"; do
        [ -f "$CHF" ] || continue
        FL=""; FS=""   # in one file, the folder's own name wins over the merged list's name
        while IFS= read -r CL || [ -n "$CL" ]; do
            CL="${CL%"$CR"}"
            case "$CL" in \#*|"") continue ;; esac
            CK="$(echo "${CL%%=*}" | sed 's/^ *//; s/ *$//')"; CV="$(echo "${CL#*=}" | sed 's/^ *//; s/ *$//')"
            if [ "$CK" = "$KEYNAME" ]; then GSET=1; GPICK="$CV"; continue; fi
            if [ "$CHF" = "$ES_DIR/choices.txt" ]; then KEYS="$SYSN"; else KEYS="$SYSN $ALIAS $FOLDER ${FOLDER#roms_} ${FOLDER##*/} $RULESA"; fi
            [ -n "$ESSYS" ] && [ "$CK" = "$ESSYS" ] && FL="$CV"
            for CM in $KEYS; do [ "$CK" = "$CM" ] && FS="$CV"; done
        done < "$CHF"
        for FV in "$FL" "$FS"; do [ -n "$FV" ] && PICK="$FV"; done
    done
    [ -n "$GSET" ] && PICK="$GPICK"
    # what that means here: an installed emulator, retroarch, or the rule as it is
    FIRST="${EMUS%% *}"
    case "$PICK" in
    retroarch) if [ -n "$FB" ]; then SASCRIPT=""; else SASCRIPT="$FIRST"; fi ;;
    standalone) SASCRIPT="$FIRST" ;;
    *) case " $EMUS " in *" $PICK "*) SASCRIPT="$PICK" ;; *) [ -n "$RULESA" ] && [ -f "$SCRIPTS/$RULESA.sh" ] && SASCRIPT="$RULESA" ;; esac ;;
    esac
    if [ -n "$SASCRIPT" ]; then
        if [ "$SASCRIPT" = "$RULESA" ]; then ARGS="$RULEARG"; else ARGS=' %ROM%'; fi
        SASCRIPT="$SASCRIPT.sh"
        RULE="cmd sh \"\$CARD/roms_pandory/scripts/$SASCRIPT\"$ARGS"; say "standalone: $SASCRIPT"
    elif [ -n "$FB" ]; then
        RULE="$FB"; [ -z "$RULESA" ] || say "standalone $RULESA.sh not used: $FB"
    else
        say "standalone $RULESA.sh not installed and no fallback"; exit 1
    fi
fi
KIND="${RULE%% *}"; REST="${RULE#* }"

# TATE mode, per game (ES: Select on a game > TATE): off, cw (90 right) or ccw (90 left)
TATE=""
ARC=""; [ -n "$SYSN" ] && ARC="$(awk -F';' -v n="$SYSN" '{ s=$1; gsub(/[ \t]/,"",s) } s == n && $6 ~ /platform=arcade/ { print 1; exit }' "$SYSF" 2>/dev/null)"
case "$ARC" in 1)
    # ES saves it under the list it showed; an older setting is under the folder's own name
    for TS in $ESSYS $SYSN; do
        K="$(printf '%s' "Tate.$TS.$ROMNAME" | sed 's/&/\&amp;/g')"
        TATE="$(grep -F "name=\"$K\" value=" "$ES_DIR/home/.emulationstation/es_settings.cfg" 2>/dev/null | head -n 1 | sed 's/.* value="\([a-z]*\)".*/\1/')"
        [ -n "$TATE" ] && break
    done ;;
esac
case "$TATE" in cw|ccw) ;; *) TATE="" ;; esac
ES_SHAPE=""; ES_EFFECT=""; ES_CONTINUE=""; ES_FREEPLAY=""
case "$KIND" in retroarch) EMUNAME=retroarch ;; *) EMUNAME="${SASCRIPT%.sh}" ;; esac
read -r ES_SHAPE ES_EFFECT ES_CONTINUE ES_FREEPLAY <<EOF
$(gameprefs "${EMUNAME:--}")
EOF
case "$ES_SHAPE" in keep|stretch) ;; *) ES_SHAPE="" ;; esac
case "$ES_EFFECT" in smooth|scanlines) ;; *) ES_EFFECT="" ;; esac
case "$ES_CONTINUE" in on) ;; *) ES_CONTINUE="" ;; esac
case "$ES_FREEPLAY" in off) say "free play: off, a coin is needed" ;; *) ES_FREEPLAY="" ;; esac
export ES_SHAPE ES_EFFECT ES_CONTINUE ES_FREEPLAY   # for ra.sh
[ -z "$ES_SHAPE$ES_EFFECT$ES_CONTINUE" ] || say "picture: shape ${ES_SHAPE:-auto}, effect ${ES_EFFECT:-off}, continue ${ES_CONTINUE:-off}"
case "$KIND" in
cmd)
    NAME="${ROMNAME%.*}"
    CMD="$(printf '%s' "$REST" | sed 's#%ROM%#"$ROM"#g; s#%NAME%#"$NAME"#g')"    # quoted, so names with spaces work
    # standalone MAME turns the picture itself; its joystick ports are renamed so the stick turns with it. FREE PLAY: OFF: Start is no coin any more.
    CTL="$CARD/pandory/mame/ctrlr/pandory.cfg"
    if [ -n "$ES_FREEPLAY" ] && [ "$SASCRIPT" = mame.sh ]; then
        if [ -f "$CTL" ] && mkdir -p "$WORK/ctrlr" && sed -e 's/KEYCODE_I OR KEYCODE_1\(.\{0,1\}\)$/KEYCODE_I OR KEYCODE_5\1/' -e 's/KEYCODE_9 OR KEYCODE_2\(.\{0,1\}\)$/KEYCODE_9 OR KEYCODE_6\1/' "$CTL" > "$WORK/ctrlr/coin.cfg"; then
            CTL="$WORK/ctrlr/coin.cfg"; [ -n "$TATE" ] || CMD="$CMD -ctrlrpath \"$WORK/ctrlr\" -ctrlr coin"
        else say "free play: $CTL not found: Start is still a coin"
        fi
    fi
    if [ -n "$TATE" ] && [ "$SASCRIPT" = mame.sh ]; then
        if [ "$TATE" = cw ]; then ARG=-ror; SW='s/_UP"/_@L"/;s/_LEFT"/_@D"/;s/_DOWN"/_@R"/;s/_RIGHT"/_@U"/'
        else ARG=-rol; SW='s/_UP"/_@R"/;s/_RIGHT"/_@D"/;s/_DOWN"/_@L"/;s/_LEFT"/_@U"/'; fi
        if [ -f "$CTL" ] && mkdir -p "$WORK/ctrlr" && sed -e "/type=\"P[1-4]_JOYSTICK[A-Z]*_/{$SW;s/@L/LEFT/;s/@D/DOWN/;s/@R/RIGHT/;s/@U/UP/;}" "$CTL" > "$WORK/ctrlr/tate.cfg"; then
            CMD="$CMD $ARG -ctrlrpath \"$WORK/ctrlr\" -ctrlr tate"
        else
            CMD="$CMD $ARG"; say "tate: $CTL not found: the picture turns, the stick does not"
        fi
        say "tate: $TATE (MAME)"
    fi
    if [ "$SASCRIPT" = mame.sh ]; then
        case "$ES_SHAPE" in keep) CMD="$CMD -keepaspect" ;; stretch) CMD="$CMD -nokeepaspect -nowindow" ;; esac   # -nowindow: MAME's window is as small as the game and is enlarged in its own shape
        [ -z "$ES_EFFECT$ES_CONTINUE" ] || say "picture effect and continue: only in RetroArch, not in MAME 2010"
    else
        case "$SASCRIPT" in ?*) SV="$(shapevar "$SCRIPTS/$SASCRIPT")" ;; *) case "$ROM" in *.sh) SV="$(shapevar "$ROM")" ;; *) SV="" ;; esac ;; esac
        if [ -n "$SV" ]; then
            unset "$SV"
            case "$ES_SHAPE" in keep) export "$SV=fit" ;; stretch) export "$SV=stretch" ;; esac
            say "picture shape: ${ES_SHAPE:-auto} ($SV=$(eval echo "\${$SV-}"))"
            [ -z "$ES_EFFECT$ES_CONTINUE" ] || say "picture effect and continue: only in RetroArch"
        elif [ -n "$ES_SHAPE$ES_EFFECT$ES_CONTINUE" ]; then say "picture settings: not possible with this emulator"
        fi
    fi
    case "$SASCRIPT" in ?*) CV="$(coinvar "$SCRIPTS/$SASCRIPT")"; if [ -n "$CV" ]; then unset "$CV"; [ -z "$ES_FREEPLAY" ] || export "$CV=0"; fi ;; esac
    say "cmd: $CMD"
    # clean start for every standalone port, as after a fresh boot: no leftover emulator from an earlier game
    # (a hung or muted one keeps the sound card busy), then the stock sound setup (internal card, path HP)
    for LEFT in mame hypseus retroarch; do pkill -KILL -x "$LEFT" 2>/dev/null && say "stopped leftover $LEFT"; done
    sleep 1
    sh "$ES_DIR/sound.sh" >> "$LOG" 2>&1
    say "$(sh "$ES_DIR/sound-check.sh" "$ES_DIR" "before $ROMNAME" 2>&1)"
    say "audio: AUDIODEV internal, device file $(cat /tmp/alsa_device.cfg 2>/dev/null), card used by: $(sndusers), $(amixer sget Master 2>/dev/null | tail -n 1 | tr -s ' ')"
    [ -e "$ES_DIR/debug" ] && sh "$ES_DIR/audio-debug.sh" "$ES_DIR" "before game $ROMNAME"
    [ -e "$ES_DIR/debug" ] && sh "$ES_DIR/audio-debug.sh" "$ES_DIR" "during game $ROMNAME" 8 &
    DBG=$!
    # SDL ports play on the card the stock system uses ("default" can be busy); a port script may still set its own
    ( cd "$CARD/pandory" && export AUDIODEV=internal && eval "$CMD" ) >> "$LOG" 2>&1
    RC=$?
    [ -e "$ES_DIR/debug" ] && kill "$DBG" 2>/dev/null
    say "exit code $RC"
    ;;
retroarch)
    ALL="$REST"
    CORES="$(autocores $ALL 2>> "$LOG")"; [ -n "$CORES" ] || CORES="$ALL"
    first() { OTH=""; for X in $CORES; do [ "$X" = "$1" ] || OTH="$OTH $X"; done; CORES="$1$OTH"; }
    # a core named for this game in pandory.xml is tried first, as the stock menu did
    PX="$(grep -F "<rom " "$CARD/pandory/pandory.xml" 2>/dev/null | grep -F "name=\"$ROMNAME\"" | sed -n 's/.* core="\([^"]*\)".*/\1/p' | head -n 1)"
    case "$PX" in ""|*[!A-Za-z0-9_]*) ;; *) if ! havecore "$PX"; then say "core $PX (pandory.xml) is not there: AUTO"; elif sh "$ES_DIR/cores.sh" failed "$WHICHRA" "$ROM" "$PX"; then say "core $PX (pandory.xml) could not start this game before: AUTO"
       else first "$PX"; say "core $PX (pandory.xml)"; fi ;; esac
    # your choice: for this game it is always tried first, for a whole system only where the core knows the game
    CP="$(corepref)"
    if [ -n "$CP" ] && ! havecore "$CP"; then say "core $CP (choose.txt / choices.txt) is not there: AUTO"
    elif [ -n "$CP" ]; then
        case " $ALL " in
        *" $CP "*)
            case " $CORES " in
            *" $CP "*) first "$CP"; say "core $CP chosen (choose.txt / choices.txt), the others follow if it fails" ;;
            *) if [ "$(corepref game)" = "$CP" ]; then first "$CP"; say "core $CP chosen for this game (choose.txt / choices.txt), the others follow if it fails"
               else say "core $CP is chosen for this system but does not have this game: AUTO"; fi ;;
            esac ;;
        *) say "core $CP (choose.txt / choices.txt) is not in this rule ($ALL): ignored" ;;
        esac
    fi
    set -- $CORES; [ $# -le 3 ] || { CORES="$1 $2 $3"; }   # a game that three cores cannot start is not a core problem
    say "cores: $CORES"
    # your RetroArch (pandory/retroarch) when it is installed on the card, else the stock one
    if [ "$WHICHRA" = own ]; then
        ( sleep 10; say "mixer 10 s into the RetroArch game: $(amixer sget Master 2>/dev/null | tail -n 1 | tr -s ' ')" ) &
        sh "$ES_DIR/ra.sh" "${TATE:-off}" "$CARD" "$ROM" "$WORK" $CORES >> "$LOG" 2>&1
        say "exit code $?"; say "memory after: $(grep MemAvailable /proc/meminfo)"; rm -rf "$WORK"; exit 0
    fi
    say "using the console's own RetroArch (pandory/retroarch or roms_pandory/scripts/zzzredirect.sh is not on the card)"
    [ -z "$TATE" ] || say "tate: not possible with the stock RetroArch, the game runs unrotated"
    [ -z "$ES_SHAPE$ES_EFFECT$ES_CONTINUE" ] || say "picture settings: not possible with the stock RetroArch"
    [ "$CARD" = /media/usb0 ] || [ -n "$ES_TEST" ] || { say "RetroArch games need the card in /media/usb0 (/udisk)"; exit 1; }
    [ -x /tmp/pandory ] || { say "/tmp/pandory is missing: start from the stock menu"; exit 1; }
    ( sleep 10; say "mixer 10 s into the RetroArch game: $(amixer sget Master 2>/dev/null | tail -n 1 | tr -s ' ')" ) &   # what level RetroArch plays at
    # The stock menu creates the game record when it starts a game. Before the menu has run (ES started at boot) there is none:
    # then it is made from retro_tmp.template (a real record) and removed again after the game.
    TEMPLATE="$ES_DIR/defaults/retro_tmp.template"; MADEREC=""
    # records the stock menu made for a game of the same folder (roms_md, roms ...) fit better than the general one
    mkdir -p "$ES_DIR/records" 2>/dev/null
    if [ -f "$REC" ] && [ "$(wc -c < "$REC")" -eq 828 ]; then
        RD="$(dd if="$REC" bs=1 skip=22 count=130 2>/dev/null | tr -d '\000' | tr -c 'A-Za-z0-9_\n' '_' | sed 's/_*$//')"
        # only a record exactly as the stock menu wrote it (not one this script changed before)
        { [ ! -f /tmp/es_rec_written ] || [ "$REC" -nt /tmp/es_rec_written ]; } && [ -n "$RD" ] && [ ! -f "$ES_DIR/records/$RD.rec" ] && cat "$REC" > "$ES_DIR/records/$RD.rec" && say "kept the stock menu record for $RD"
    fi
    RDG="$(echo "$RELDIR" | tr -c 'A-Za-z0-9_\n' '_' | sed 's/_*$//')"
    [ -f "$ES_DIR/records/$RDG.rec" ] && TEMPLATE="$ES_DIR/records/$RDG.rec"
    if [ ! -f "$REC" ] && [ -f "$TEMPLATE" ] && [ "$(wc -c < "$TEMPLATE")" -eq 828 ]; then
        cat "$TEMPLATE" > "$REC" && MADEREC=1 && say "menu record made from $(basename "$TEMPLATE") (no stock menu has run yet)"
    fi
    [ -f "$REC" ] && [ "$(wc -c < "$REC")" -eq 828 ] || { say "menu record $REC missing or not 828 bytes"; exit 1; }
    # keep a real record as the template for a start at boot
    [ -z "$MADEREC" ] && [ ! -f "$TEMPLATE" ] && cat "$REC" > "$TEMPLATE" 2>/dev/null
    FULL="/udisk/$REL_FULL"
    # the record has room for 127-byte names and 255-byte paths; longer ones would be cut and the game not found
    [ ${#ROMNAME} -le 127 ] && [ ${#FULL} -le 255 ] && [ ${#RELDIR} -le 129 ] || { say "file name or path too long for the stock launcher: shorten it"; exit 1; }
    field() { { printf '%s' "$3"; dd if=/dev/zero bs=1 count="$2" 2>/dev/null; } | head -c "$2" | dd of="$WORK/new" bs=1 seek="$1" conv=notrunc 2>/dev/null; }
    number() { printf "\\$(printf '%03o' $(($2 % 256)))\\$(printf '%03o' $(($2 / 256)))\\000\\000" | dd of="$WORK/new" bs=1 seek="$1" conv=notrunc 2>/dev/null; }
    cat "$REC" > "$WORK/old"; cat "$REC" > "$WORK/new"
    field 22 130 "$RELDIR/"; number 152 ${#ROMNAME}; field 156 128 "$ROMNAME"; field 284 256 "$FULL"; number 540 ${#FULL}
    cat "$WORK/new" > "$REC"
    touch /tmp/es_rec_written
    if ! cmp -s "$WORK/new" "$REC"; then
        cat "$WORK/old" > "$REC"; say "could not write the game record"; exit 1
    fi
    say "record holds: $(strings "$REC" | grep / | tr '\n' ' ')"
    # dxnative looks for card cores in <root>/cores, root = content of /tmp/pandory_root
    if [ -f /tmp/pandory_root ]; then cat /tmp/pandory_root > "$WORK/root.old"; say "pandory_root was: $(cat /tmp/pandory_root)"; else say "pandory_root was: (none)"; fi
    printf '%s\n' "$CARD/pandory" > /tmp/pandory_root
    HHH=hhhhhhhh; while [ ${#HHH} -lt 256 ]; do HHH="$HHH$HHH"; done
    for CORE in $CORES; do
        say "trying core: $CORE"
        if [ -f "$CARD/pandory/cores/${CORE}_libretro.so" ]; then COREFILE="$CARD/pandory/cores/${CORE}_libretro.so"; else COREFILE="/usr/lib/libretro/${CORE}_libretro.so"; fi
        say "core file: $COREFILE"
        T0=$(cut -d. -f1 /proc/uptime)
        ( cd "$CARD/pandory" && /tmp/pandory retroarch --fullscreen -c /tmp/retroarch.cfg -L "$CORE" "$HHH" ) > "$WORK/run.out" 2>&1
        RC=$?
        say "retroarch exit status: $RC"
        T1=$(cut -d. -f1 /proc/uptime)
        grep -v '^[0-9]*: ' "$WORK/run.out" | cut -c1-200 >> "$LOG"
        # Did the game start? The console's RetroArch prints "Set video mode" once a game is loaded. It often crashes on the way out, after
        # you quit: that used to count as "did not start" and the next core came up. Only a game that never started goes to the next core.
        T=$((T1 - T0)); SHOWN=""; CRASH=""
        grep -q 'Set video mode' "$WORK/run.out" && SHOWN=1
        grep -q -E 'Segmentation fault|Aborted|double free|core dumped' "$WORK/run.out" && CRASH=1
        if { [ -n "$SHOWN" ] && ! { [ -n "$CRASH" ] && [ "$T" -lt 5 ]; }; } || [ "$T" -ge 12 ]; then
            say "core $CORE ran $T s${CRASH:+, crashed at the end}: done"
            { [ -n "$SHOWN" ] || [ "$T" -ge 20 ]; } && sh "$ES_DIR/cores.sh" note stock "$ROM" "$CORE" ok
            break
        fi
        say "core $CORE did not start the game (${CRASH:+crash }after $T s)"
        sh "$ES_DIR/cores.sh" note stock "$ROM" "$CORE" bad
    done
    if [ -f "$WORK/root.old" ]; then cat "$WORK/root.old" > /tmp/pandory_root; else rm -f /tmp/pandory_root; fi
    if [ -n "$MADEREC" ]; then
        rm -f "$REC"; say "menu record removed again (it was made here)"
    else
        cat "$WORK/old" > "$REC"
        cmp -s "$WORK/old" "$REC" && say "menu record put back: yes" || say "menu record put back: NO (restart the console)"
    fi
    ;;
*)
    say "unknown rule type: $KIND"; exit 1 ;;
esac
say "memory after: $(grep MemAvailable /proc/meminfo)"
rm -rf "$WORK"
exit 0
