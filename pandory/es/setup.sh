#!/bin/sh
# Run by es.sh at every start: whatever a clean card lacks is created (nothing that exists is changed).
#   setup.sh <card> <es folder>
CARD="$1"; ESD="$2"; P="$CARD/pandory"; RA="$P/retroarch"; D="$ESD/defaults"
T="${ES_TMP:-/tmp}"; TARGET="${RA_TARGET:-/usr/bin/retroarch}"
say() { echo "setup: $*"; }

mkdir -p "$P/keymaps" "$CARD/roms/mame2010" "$CARD/roms_md" "$CARD/roms_sfc" "$CARD/roms_fc" "$CARD/roms_fba2012" "$CARD/roms_mame2003" "$CARD/movies" 2>/dev/null

# pandory.xml: none, or only the few lines the stock launcher writes by itself when there is none (kept as pandory.xml.minimal)
if [ -f "$P/pandory.xml" ] && ! grep -q '<roms\|keymap=' "$P/pandory.xml"; then mv "$P/pandory.xml" "$P/pandory.xml.minimal"; say "the launcher's minimal pandory.xml is kept as pandory.xml.minimal"; fi
[ -f "$P/pandory.xml" ] || { cat "$D/pandory.xml" > "$P/pandory.xml" && say "pandory.xml created"; }
for F in "$D"/keymaps/*.rmp; do
    [ -f "$F" ] && [ ! -f "$P/keymaps/${F##*/}" ] && cat "$F" > "$P/keymaps/${F##*/}"
done

# a card without any game: an empty test game, so EmulationStation has something to show
if [ -z "$(for F in "$CARD"/roms/* "$CARD"/roms/mame2010/* "$CARD"/roms_md/* "$CARD"/roms_sfc/* "$CARD"/roms_fc/* "$CARD"/roms_fba2012/* "$CARD"/roms_mame2003/* "$CARD"/roms_pandory/*/*.zip; do
          case "${F##*/}" in had.zip|hadc.zip|rade.zip) continue ;; esac   # the box's own asset files, not games
          [ -f "$F" ] && { echo x; break; }; done)" ]; then
    { printf 'PK\005\006'; dd if=/dev/zero bs=1 count=18 2>/dev/null; } > "$CARD/roms/test.zip" && say "no games on the card: empty test game roms/test.zip created"
fi

# RetroArch's settings come from THIS box (the boxes differ): retroarch.cfg and the core options the stock launcher writes.
[ -x "$RA/retroarch" ] || { say "pandory/retroarch is missing"; exit 0; }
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
