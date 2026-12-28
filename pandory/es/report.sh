#!/bin/sh
# Writes pandory/es/pandory-report.txt: everything that can differ between two consoles (screen, buttons, sound, USB, network,
# memory) and the last logs, in one file to send with a bug report. It only reads. es.sh runs it in the background after the
# start and after each game; Start > SAVE LOG FOR SUPPORT runs it at once. Usage: report.sh <why>
ES_DIR="${ES_DIR:-$(cd "$(dirname "$0")" && pwd)}"; CARD="${CARD:-$(cd "$ES_DIR/../.." && pwd)}"
OUT="$ES_DIR/pandory-report.txt"; R="${ES_REPORT_ROOT:-}"      # R: another root for /proc, /sys, /etc and /tmp (tests)
mkdir "/tmp/es-report.lock" 2>/dev/null || exit 0
trap 'rmdir /tmp/es-report.lock 2>/dev/null' EXIT
HE="$ES_DIR/home/.emulationstation"
sec() { echo; echo "===== $* ====="; }
show() { for F in "$@"; do [ -f "$F" ] && { echo "--- $F"; head -n 60 "$F" 2>/dev/null | tr '\000' ' '; echo; }; done; }
last() { [ -f "$2" ] && { echo "--- $2 (last $1 lines)"; tail -n "$1" "$2" | cut -c1-300; }; }
hide() { sed 's/\([0-9A-Fa-f][0-9A-Fa-f]:[0-9A-Fa-f][0-9A-Fa-f]:[0-9A-Fa-f][0-9A-Fa-f]\):[0-9A-Fa-f][0-9A-Fa-f]:[0-9A-Fa-f][0-9A-Fa-f]:[0-9A-Fa-f][0-9A-Fa-f]/\1:xx:xx:xx/g; s/\(serial[a-z]*[=:] *\)[^ ]*/\1hidden/g; s/\(Serial.*: \).*/\1hidden/'; }
{
    echo "PANDORY ES REPORT ($1). Send this file with a description of the problem."
    echo "It holds no passwords; network card numbers and serial numbers are hidden. It does hold the names of the last games played."
    echo "uptime $(cat "$R/proc/uptime" 2>/dev/null)"

    sec "VERSION"
    sed -n '/^v[0-9]/{p;q;}' "$ES_DIR/CHANGELOG.txt" 2>/dev/null
    grep -h 'built' "$HE/es_log.txt" 2>/dev/null | head -n 1
    ls -l "$ES_DIR/es" "$CARD/pandory/pandory" "$CARD/pandory/retroarch/retroarch" 2>&1
    echo "started at switch-on: $(grep -q "Pandory ES boot hook" "$CARD/pandory/boot.sh" 2>/dev/null && echo yes || echo no)"

    sec "CONSOLE"
    show "$R/proc/version" "$R/proc/cmdline" "$R/proc/device-tree/model" "$R/proc/device-tree/compatible" "$R/etc/issue" "$R/etc/os-release" "$R/etc/version"
    grep -E 'Hardware|Revision|model name' "$R/proc/cpuinfo" 2>/dev/null | sort -u
    ls -l "$R"/usr/lib/libSDL2-2.0.so* "$R"/usr/lib/libmali* "$R"/usr/bin/pandory "$R"/usr/bin/gamemenu "$R"/usr/bin/loader2 "$R"/usr/bin/emulotar "$R"/usr/bin/snd_test 2>/dev/null
    grep -E 'MemTotal|MemFree|MemAvailable|SwapTotal' "$R/proc/meminfo"
    echo "card $CARD: $(grep " $(echo "$CARD") " "$R/proc/mounts" 2>/dev/null)"; df -h "$CARD" 2>/dev/null
    for T in "$R"/sys/class/thermal/thermal_zone*/temp; do [ -f "$T" ] && echo "temperature: $(cat "$T" 2>/dev/null)"; done
    for G in governor cur_freq max_freq; do echo "cpu $G: $(cat "$R/sys/devices/system/cpu/cpu0/cpufreq/scaling_$G" 2>/dev/null)"; done

    sec "SCREEN"
    grep -h -E '^es screen:|^display:|GL (vendor|renderer|version)' "$ES_DIR/es.log" "$HE/es_log.txt" 2>/dev/null | tail -n 12
    for C in "$R"/sys/class/drm/card*-*; do
        [ -d "$C" ] || continue
        echo "${C##*/}: $(cat "$C/status" 2>/dev/null), $(cat "$C/enabled" 2>/dev/null), modes: $(tr '\n' ' ' < "$C/modes" 2>/dev/null)"
    done
    show "$R/sys/class/graphics/fb0/virtual_size" "$R/sys/class/graphics/fb0/modes" "$R/tmp/drm_mode.cfg" "$R/tmp/pandory_display" "$R/sys/kernel/debug/dri/0/summary"
    grep -h -i -E 'video_(fullscreen|driver|rotation|aspect|scale)|custom_viewport|video_smooth' "$CARD/pandory/retroarch/retroarch.cfg" 2>/dev/null

    sec "CORES (what ran a game, what could not start it)"
    last 40 "$ES_DIR/cores.txt"

    sec "BUTTONS"
    echo "what was pressed (es input: lines; '->' is what the menu takes it for, '-> nothing' = not assigned):"
    grep -h '^es input:' "$ES_DIR/es.log" 2>/dev/null | tail -n 120
    echo; cat "$R/proc/bus/input/devices" 2>/dev/null
    ls -l "$R"/dev/input 2>/dev/null
    show "$HE/es_input.cfg"
    ls -l "$CARD/pandory/pandory.xml" 2>&1

    sec "SOUND"
    show "$R/proc/asound/cards" "$R/proc/asound/pcm" "$R/tmp/alsa_device.cfg"
    for S in "$R"/proc/asound/card*/pcm*p/sub*/status; do
        [ -f "$S" ] || continue
        O="$(sed -n 's/^owner_pid *: *//p' "$S")"
        echo "$S: $(tr '\n' ' ' < "$S")${O:+ held by $(cat "$R/proc/$O/comm" 2>/dev/null)}"
        echo "  format: $(tr '\n' ' ' < "${S%status}hw_params")"
    done
    for P in "$R"/proc/[0-9]*; do ls -l "$P/fd" 2>/dev/null | grep -q -E '/dev/(snd/pcm|dsp)' && echo "has the sound card open: $(cat "$P/comm" 2>/dev/null)"; done
    amixer contents 2>&1 | head -n 80
    grep -h '^ *pcm\.' "$R/etc/asound.conf" 2>/dev/null
    grep -h -E '^es sound:|sdl get_audio_device|ALSA|sound card|sound program' "$ES_DIR/es.log" 2>/dev/null | tail -n 15
    last 15 "$ES_DIR/sound.log"
    echo "nosound file: $([ -e "$ES_DIR/nosound" ] && echo yes || echo no)"

    sec "USB AND NETWORK"
    for U in "$R"/sys/bus/usb/devices/*; do
        [ -f "$U/idVendor" ] && echo "usb ${U##*/}: $(cat "$U/idVendor"):$(cat "$U/idProduct") $(cat "$U/manufacturer" 2>/dev/null) $(cat "$U/product" 2>/dev/null)"
    done
    echo "network: $(ls "$R/sys/class/net" 2>/dev/null | tr '\n' ' ')"
    cut -d' ' -f1 "$R/proc/modules" 2>/dev/null | tr '\n' ' '; echo
    last 40 "$ES_DIR/net.log"

    sec "GAMES"
    for D in "$CARD/roms" "$CARD"/roms_*/ "$CARD"/roms_pandory/*/; do [ -d "$D" ] && echo "$(ls "$D" 2>/dev/null | wc -l) in ${D#"$CARD"/}"; done
    grep -h 'gb\|no games' "$HE/es_log.txt" 2>/dev/null | grep -c 'has no games' | sed 's/$/ consoles without games/'
    show "$ES_DIR/choices.txt" "$ES_DIR/bootgame.txt"

    sec "ES SETTINGS"
    grep -v -i -E 'pass|user|token' "$HE/es_settings.cfg" 2>/dev/null

    sec "KERNEL MESSAGES"
    dmesg 2>/dev/null | grep -i -E 'error|fail|warn|killed|segfault|usb|input|drm|vop|lvds|hdmi|tve|alsa|asoc|codec|i2s|mmc|fat' | tail -n 80

    sec "LOGS"
    last 160 "$ES_DIR/es.log"
    last 60 "$ES_DIR/es.log.old"
    grep -h 'lvl[01]' "$HE/es_log.txt" 2>/dev/null | grep -v -E 'is not a directory|has no games' | tail -n 30
    last 150 "$ES_DIR/launch.log"
    sec "END"
} 2>&1 | hide > "$OUT.new" && mv "$OUT.new" "$OUT"
sync
