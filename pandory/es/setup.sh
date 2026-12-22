#!/bin/sh
# Run by es.sh at every start: RetroArch's settings for pandory/retroarch are taken from THIS box when missing
# (nothing that exists is changed).   setup.sh <card> <es folder>
CARD="$1"; ESD="$2"; P="$CARD/pandory"; RA="$P/retroarch"; D="$ESD/defaults"
T="${ES_TMP:-/tmp}"; TARGET="${RA_TARGET:-/usr/bin/retroarch}"
say() { echo "setup: $*"; }

# ES's own settings and key map are only put there when missing, so copying a newer version over the card keeps yours
for F in es_settings.cfg es_input.cfg; do
    [ -s "$ESD/home/.emulationstation/$F" ] && continue
    mkdir -p "$ESD/home/.emulationstation" && cat "$D/$F" > "$ESD/home/.emulationstation/$F" && say "$F created"
done

# a folder for every system of systems.txt under roms_pandory/, so games only have to be copied in
N=0
for F in $(awk -F';' '!/^[ \t]*#/ && NF >= 3 { d=$3; gsub(/[ \t\r]/,"",d); if (d ~ /^roms_pandory\/[A-Za-z0-9_-]+$/ && d != "roms_pandory/scripts") print d }' "$ESD/systems.txt" | sort -u) roms_pandory/bios; do
    [ -d "$CARD/$F" ] || { mkdir -p "$CARD/$F" && N=$((N + 1)); }
done
[ "$N" = 0 ] || say "$N rom folders created under roms_pandory/"
# cores that take no game have no rom folder: they are listed from small entries inside ES (es/games/retroarch)
mkdir -p "$ESD/games/retroarch"
for G in 2048:2048 Anarch:anarch Gong:gong Mr.Boom:mrboom; do
    F="$ESD/games/retroarch/${G%:*}.core"
    [ -f "$F" ] || printf '%s\n' "${G#*:}" > "$F"
done

# RetroArch's settings come from THIS box (the boxes differ): retroarch.cfg and the core options the stock launcher writes.
[ -x "$RA/retroarch" ] || { say "pandory/retroarch is not installed: games use the stock RetroArch"; exit 0; }
[ -s "$RA/retroarch.cfg" ] && [ -s "$RA/pandory-options.cfg" ] && exit 0
if { [ ! -s "$T/retroarch.cfg" ] || [ ! -s "$T/pandory-options.cfg" ]; } && [ -x "$T/pandory" ]; then
    # run the stock launcher once with a do-nothing program over the stock RetroArch: it only writes its two files
    printf '#!/bin/sh\nexit 0\n' > "$T/es_stub.sh"; chmod 755 "$T/es_stub.sh"
    if mount --bind "$T/es_stub.sh" "$TARGET" 2>/dev/null; then
        MADE=""; [ -f "$T/retro_tmp" ] || { cat "$D/retro_tmp.template" > "$T/retro_tmp" && MADE=1; }
        HHH=hhhhhhhh; while [ ${#HHH} -lt 256 ]; do HHH="$HHH$HHH"; done
        ( cd "$P" && "$T/pandory" retroarch --fullscreen -c "$T/retroarch.cfg" -L fbalpha2012 "$HHH" ) > /dev/null 2>&1
        umount "$TARGET" 2>/dev/null || umount -l "$TARGET" 2>/dev/null
        [ -n "$MADE" ] && rm -f "$T/retro_tmp"
        say "asked the stock launcher for this box's settings"
    else
        say "could not cover $TARGET: settings not asked for"
    fi
    rm -f "$T/es_stub.sh"
fi
if [ ! -s "$RA/retroarch.cfg" ] && [ -s "$T/retroarch.cfg" ]; then
    # the same changes the RetroArch package makes on its first start
    sed -e 's/^audio_device = .*/audio_device = "internal"/' -e 's/^input_joypad_driver = .*/input_joypad_driver = "nul"/' \
        -e 's/^video_driver = "drm"/video_driver = "gl"/' -e 's/^menu_driver = "xmb"/menu_driver = "rgui"/' \
        -e 's/^audio_driver = "tinyalsa"/audio_driver = "alsathread"/' "$T/retroarch.cfg" > "$RA/retroarch.cfg" && say "retroarch.cfg copied from this box"
fi
if [ ! -s "$RA/pandory-options.cfg" ] && [ -s "$T/pandory-options.cfg" ]; then
    cat "$T/pandory-options.cfg" > "$RA/pandory-options.cfg" && say "core options copied from this box"
fi
exit 0
