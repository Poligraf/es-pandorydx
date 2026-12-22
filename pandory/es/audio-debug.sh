#!/bin/sh
# Sound snapshot for Pandory ES (only reads, apart from a silent 0.1 s test sound). Appends to es-audio-debug.log while
# pandory/es/debug exists. Usage: audio-debug.sh <es dir> <label> [delay seconds]
D="$1"; OUT="$D/es-audio-debug.log"
[ -n "$3" ] && sleep "$3"
[ -f "$OUT" ] && [ "$(wc -c < "$OUT")" -gt 600000 ] && mv -f "$OUT" "$OUT.old"
{
    echo; echo "===== $2, uptime $(cut -d' ' -f1 /proc/uptime) s ====="
    echo "device file: $(cat /tmp/alsa_device.cfg 2>/dev/null); AUDIODEV=$AUDIODEV SDL_AUDIODRIVER=$SDL_AUDIODRIVER; hdmi $(cat /sys/class/drm/card*-HDMI-A-1/status 2>/dev/null)"
    # who owns the card according to the kernel (also shows owners that the /proc fd search misses)
    for S in /proc/asound/card*/pcm*p/sub*/status; do
        [ -f "$S" ] || continue
        echo "$S: $(tr '\n' ' ' < "$S")"
        O="$(sed -n 's/^owner_pid *: *//p' "$S")"
        [ -n "$O" ] && echo "  owner $O: $(cat /proc/$O/comm 2>/dev/null) $(tr '\000' ' ' < /proc/$O/cmdline 2>/dev/null)"
        echo "  format: $(tr '\n' ' ' < "${S%status}hw_params")"
    done
    for P in /proc/[0-9]*; do ls -l "$P/fd" 2>/dev/null | grep -q '/dev/snd/' && echo "has /dev/snd open: ${P#/proc/} $(cat $P/comm 2>/dev/null)"; done
    amixer contents 2>&1
    # can the card be opened right now? (only before a game, never while one is playing)
    case "$2" in *"during game"*) ;; *)
        for DEV in internal default; do
            ( head -c 17640 /dev/zero | aplay -q -D "$DEV" -t raw -f S16_LE -r 44100 -c 2 > /tmp/es-aplay.out 2>&1; echo "rc $?" >> /tmp/es-aplay.out ) &
            T=$!; N=0
            while kill -0 $T 2>/dev/null && [ $N -lt 3 ]; do sleep 1; N=$((N + 1)); done
            if kill -0 $T 2>/dev/null; then echo "open test $DEV: still blocked after 3 s"; pkill -KILL -x aplay; else echo "open test $DEV: $(tr '\n' ' ' < /tmp/es-aplay.out)"; fi
        done ;;
    esac
    ps 2>/dev/null | grep -E 'emulotar|loader2|snd_test|gamemenu|pandory|hypseus|mame|retroarch|aplay|es\.sh' | grep -v grep
    dmesg 2>/dev/null | grep -i -E 'rk3128.*codec|rockchip.*i2s|asoc|alsa|pcm' | tail -n 15
} >> "$OUT" 2>&1
sync
