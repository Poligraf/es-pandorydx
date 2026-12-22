#!/bin/sh
# Called by EmulationStation with the full path of the chosen game. Picks the emulator from emulators.txt and
# starts it. RetroArch games run in pandory/retroarch (ra.sh).
OPTIONS=""; if [ "$1" = --options ]; then OPTIONS=1; LAUNCH_NOW=1; shift; fi   # --options: only print whether the game can use two emulators
ROM="$1"; SYSN="$2"                       # SYSN: the front-end system the game was chosen in (may be empty)
[ -n "$ES_DIR" ] || ES_DIR="$(cd "$(dirname "$0")" && pwd)"
[ -n "$CARD" ] || CARD="$(cd "$ES_DIR/../.." && pwd)"
LOG="$ES_DIR/launch.log"; WORK=/tmp/es_launch
mkdir -p "$WORK"; rm -rf "$WORK/ra" "$WORK/ctrlr" "$WORK/tate.cfg"   # nothing left from an earlier run that stopped half way
CR="$(printf '\r')"
say() { [ -n "$OPTIONS" ] || echo "$*" >> "$LOG"; }
# Default: the front end quits while a game runs (es.sh starts it again afterwards). Called from the front end,
# this only leaves a request for es.sh and stops the front end; es.sh then calls this script again with LAUNCH_NOW=1.
if [ -z "$LAUNCH_NOW" ] && [ "${ES_EXIT_ON_LAUNCH:-1}" = 1 ] && [ -f "$ES_DIR/es.pid" ]; then
    printf '%s' "$ROM" > "$ES_DIR/pending"
    printf '%s' "$2" > "$ES_DIR/pending.sys"
    kill "$(cat "$ES_DIR/es.pid")" 2>/dev/null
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
say "env: LD=$LD_LIBRARY_PATH HOME=$HOME SDLV=$SDL_VIDEODRIVER SDLA=$SDL_AUDIODRIVER"
say "memory before: $(grep MemAvailable /proc/meminfo)"
# which programs hold the sound card right now (a busy card means no sound in the game)
sndusers() { for P in /proc/[0-9]*; do ls -l "$P/fd" 2>/dev/null | grep -q '/dev/snd/pcm' && echo "$(cat "$P/comm" 2>/dev/null)($(basename "$P"))"; done | tr '\n' ' '; }
say "sound card used by: $(sndusers)"
# sound set-up of the stock menu: before EVERY game (cheap, and the stock menu may have changed it since), then what the mixer says
if [ ! -f /tmp/es-sound.done ]; then sh "$ES_DIR/sound.sh" >> "$LOG" 2>&1 && touch /tmp/es-sound.done; fi   # once per boot, again only if it failed
say "sound: Playback Path value $(amixer cget name='Playback Path' 2>/dev/null | grep ': values=' | tr -d ' ') (3 = HP), $(amixer sget Master 2>/dev/null | tail -n 1 | tr -s ' ')"
say "sound: pcm names in /etc/asound.conf: $(grep -o '^pcm\.[!A-Za-z0-9_]*' /etc/asound.conf 2>/dev/null | tr '\n' ' ')"
ROMNAME="$(basename "$ROM")"
REL_FULL="${ROM#$CARD/}"                 # roms_mame2003/mame2003/x.zip
RELDIR="$(dirname "$REL_FULL")"          # roms_mame2003/mame2003
FOLDER="${REL_FULL%%/*}"                 # roms_mame2003
case "$REL_FULL" in roms_pandory/*/*) FOLDER="roms_pandory/$(echo "$REL_FULL" | cut -d/ -f2)" ;; esac   # roms_pandory/gba
case "$REL_FULL" in roms/mame2010/*) FOLDER="roms/mame2010" ;; esac

# --- find the rule: the game first, then the system / folder from systems.txt, then emulators.txt
RULE=""; RULEBY=""
SYSF="$ES_DIR/systems.merged"; [ -f "$SYSF" ] || SYSF="$ES_DIR/systems.txt"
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
case "$SYSN" in arcade) [ "$RULEBY" = folder ] && RULEBY=sys ;; esac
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
if [ -n "$OPTIONS" ]; then
    # line 1: "both" when a "standalone x || retroarch y" rule has its standalone script installed, else "single"
    # line 2 (only when a RetroArch rule lists two or more cores): "cores a b c" - the launch menu offers them
    ENG=single; RA=""
    case "$RULE" in
    standalone\ *\ \|\|\ *) SA="${RULE#standalone }"; SA="${SA%% || *}"; [ -f "$CARD/roms_pandory/scripts/${SA%% *}" ] && ENG=both; RA="${RULE#* || }" ;;
    retroarch\ *) RA="$RULE" ;;
    esac
    echo "$ENG"
    case "$RA" in retroarch\ *) RC="${RA#retroarch }"; set -- $RC; [ $# -ge 2 ] && echo "cores $RC" ;; esac
    exit 0
fi

# core preference: "<system, folder or file name> core = <core>" in choose.txt (yours) and choices.txt (the launch menu); the file name wins
corepref() {
    CP=""; CPG=""
    for CHF in "$ES_DIR/choose.txt" "$ES_DIR/choices.txt"; do
        [ -f "$CHF" ] || continue
        while IFS= read -r CL || [ -n "$CL" ]; do
            CL="${CL%"$CR"}"
            case "$CL" in \#*|"") continue ;; esac
            CK="$(echo "${CL%%=*}" | sed 's/^ *//; s/ *$//')"; CV="$(echo "${CL#*=}" | sed 's/^ *//; s/ *$//')"
            case "$CK" in *" core") ;; *) continue ;; esac
            CK="$(echo "${CK% core}" | sed 's/ *$//')"
            if [ "$CK" = "$ROMNAME" ]; then CPG="$CV"; continue; fi
            for CM in $SYSN $FOLDER ${FOLDER#roms_} ${FOLDER##*/}; do [ "$CK" = "$CM" ] && CP="$CV"; done
        done < "$CHF"
    done
    [ -n "$CPG" ] && CP="$CPG"
    [ "$CP" = auto ] && CP=""
    echo "$CP"
}

# "standalone <script> [args] || <fallback rule>": use the standalone emulator's launcher (roms_pandory/scripts/<script>) when it is
# installed, else the fallback. choose.txt can force RetroArch (or standalone) per system.
case "$RULE" in standalone\ *)
    SA="${RULE#standalone }"; FB=""
    case "$SA" in *" || "*) FB="${SA#* || }"; SA="${SA%% || *}" ;; esac
    SASCRIPT="${SA%% *}"
    FORCE=""; GSET=""; GFORCE=""
    ALIAS=""; case "$SYSN" in sfc) ALIAS=snes ;; snes) ALIAS=sfc ;; fc) ALIAS=nes ;; nes) ALIAS=fc ;; md) ALIAS=megadrive ;; megadrive) ALIAS=md ;; esac
    # choose.txt = your own lines ("<system, folder, emulator or file name> = retroarch | standalone");
    # choices.txt = written by the launch menu ("<system or file name> = ..."), read after choose.txt.
    # Later lines win, but a line for this game's file name always wins over the lines for its system.
    for CHF in "$ES_DIR/choose.txt" "$ES_DIR/choices.txt"; do
        [ -f "$CHF" ] || continue
        while IFS= read -r CL || [ -n "$CL" ]; do
            CL="${CL%"$CR"}"
            case "$CL" in \#*|"") continue ;; esac
            CK="$(echo "${CL%%=*}" | sed 's/^ *//; s/ *$//')"; CV="$(echo "${CL#*=}" | sed 's/^ *//; s/ *$//')"
            if [ "$CK" = "$ROMNAME" ]; then GSET=1; if [ "$CV" = retroarch ]; then GFORCE=1; else GFORCE=""; fi; continue; fi
            if [ "$CHF" = "$ES_DIR/choices.txt" ]; then KEYS="$SYSN"; else KEYS="$SYSN $ALIAS $FOLDER ${FOLDER#roms_} ${FOLDER##*/} ${SASCRIPT%.sh}"; fi
            for CM in $KEYS; do
                [ "$CK" = "$CM" ] && { if [ "$CV" = retroarch ]; then FORCE=1; else FORCE=""; fi; }
            done
        done < "$CHF"
    done
    [ -n "$GSET" ] && FORCE="$GFORCE"
    if [ -z "$FORCE" ] && [ -f "$CARD/roms_pandory/scripts/$SASCRIPT" ]; then
        RULE="cmd sh \"\$CARD/roms_pandory/scripts/$SASCRIPT\"${SA#"$SASCRIPT"}"; say "standalone: $SASCRIPT"
    elif [ -n "$FB" ]; then
        RULE="$FB"; if [ -n "$FORCE" ]; then say "standalone $SASCRIPT set to retroarch (choose.txt / choices.txt): using $FB"; else say "standalone $SASCRIPT not installed: using $FB"; fi
    else
        say "standalone $SASCRIPT not installed and no fallback"; exit 1
    fi ;;
esac
KIND="${RULE%% *}"; REST="${RULE#* }"

# TATE mode, per game (ES: Select on a game > TATE): off, cw (90 right) or ccw (90 left)
TATE=""
case "$SYSN" in arcade|mame2010)
    K="$(printf '%s' "Tate.$SYSN.$ROMNAME" | sed 's/&/\&amp;/g')"
    TATE="$(grep -F "name=\"$K\" value=" "$ES_DIR/home/.emulationstation/es_settings.cfg" 2>/dev/null | head -n 1 | sed 's/.* value="\([a-z]*\)".*/\1/')" ;;
esac
case "$TATE" in cw|ccw) ;; *) TATE="" ;; esac
case "$KIND" in
cmd)
    NAME="${ROMNAME%.*}"
    CMD="$(printf '%s' "$REST" | sed 's#%ROM%#"$ROM"#g; s#%NAME%#"$NAME"#g')"    # quoted, so names with spaces work
    # standalone MAME turns the picture itself; its joystick ports are renamed so the stick turns with it
    if [ -n "$TATE" ] && [ "$SASCRIPT" = mame.sh ]; then
        CTL="$CARD/pandory/mame/ctrlr/pandory.cfg"
        if [ "$TATE" = cw ]; then ARG=-ror; SW='s/_UP"/_@L"/;s/_LEFT"/_@D"/;s/_DOWN"/_@R"/;s/_RIGHT"/_@U"/'
        else ARG=-rol; SW='s/_UP"/_@R"/;s/_RIGHT"/_@D"/;s/_DOWN"/_@L"/;s/_LEFT"/_@U"/'; fi
        if [ -f "$CTL" ] && mkdir -p "$WORK/ctrlr" && sed -e "/type=\"P[1-4]_JOYSTICK[A-Z]*_/{$SW;s/@L/LEFT/;s/@D/DOWN/;s/@R/RIGHT/;s/@U/UP/;}" "$CTL" > "$WORK/ctrlr/tate.cfg"; then
            CMD="$CMD $ARG -ctrlrpath \"$WORK/ctrlr\" -ctrlr tate"
        else
            CMD="$CMD $ARG"; say "tate: $CTL not found: the picture turns, the stick does not"
        fi
        say "tate: $TATE (MAME)"
    fi
    say "cmd: $CMD"
    # clean start for every standalone port, as after a fresh boot: no leftover emulator from an earlier game
    # (a hung or muted one keeps the sound card busy), then the stock sound setup (internal card, path HP)
    for LEFT in mame hypseus retroarch; do pkill -KILL -x "$LEFT" 2>/dev/null && say "stopped leftover $LEFT"; done
    sleep 1
    sh "$ES_DIR/sound.sh" >> "$LOG" 2>&1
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
    CORES="$REST"
    # a core named for this game in pandory.xml is tried first, as the stock menu did
    PX="$(grep -F "<rom " "$CARD/pandory/pandory.xml" 2>/dev/null | grep -F "name=\"$ROMNAME\"" | sed -n 's/.* core="\([^"]*\)".*/\1/p' | head -n 1)"
    case "$PX" in ""|*[!A-Za-z0-9_]*) ;; *) OTH=""; for X in $CORES; do [ "$X" = "$PX" ] || OTH="$OTH $X"; done; CORES="$PX$OTH"; say "core $PX (pandory.xml)" ;; esac
    CP="$(corepref)"
    if [ -n "$CP" ]; then
        case " $CORES " in
        *" $CP "*) OTH=""; for X in $CORES; do [ "$X" = "$CP" ] || OTH="$OTH $X"; done; CORES="$CP$OTH"; say "core $CP chosen (choose.txt / choices.txt), the others follow if it fails" ;;
        *) say "core $CP (choose.txt / choices.txt) is not in this rule ($CORES): ignored" ;;
        esac
    fi
    # every RetroArch game runs in pandory/retroarch (with the picture and stick turned when TATE is on for it)
    [ -x "$CARD/pandory/retroarch/retroarch" ] && [ -f "$CARD/roms_pandory/scripts/zzzredirect.sh" ] ||
        { say "pandory/retroarch or roms_pandory/scripts/zzzredirect.sh is missing on the card"; exit 1; }
    ( sleep 10; say "mixer 10 s into the RetroArch game: $(amixer sget Master 2>/dev/null | tail -n 1 | tr -s ' ')" ) &
    sh "$ES_DIR/ra.sh" "${TATE:-off}" "$CARD" "$ROM" "$WORK" $CORES >> "$LOG" 2>&1
    say "exit code $?"
    ;;
*)
    say "unknown rule type: $KIND"; exit 1 ;;
esac
say "memory after: $(grep MemAvailable /proc/meminfo)"
rm -rf "$WORK"
exit 0
