#!/bin/sh
# Starts a core of pandory/retroarch that needs no game (2048, Anarch ...). The entry file holds the core's name.
#   core.sh <entry file>
CARD="${CARD:-$(cd "$(dirname "$0")/../.." && pwd)}"; RA="$CARD/pandory/retroarch"
CORE="$(head -n 1 "$1" | tr -cd 'A-Za-z0-9_')"
SO="$RA/userdata/retroarch/cores/${CORE}_libretro.so"
[ -x "$RA/retroarch" ] && [ -f "$SO" ] || { echo "core: $CORE needs the RetroArch package (pandory/retroarch) on the card"; exit 1; }
[ -f "$RA/retroarch.cfg" ] || { echo "core: pandory/retroarch/retroarch.cfg is missing: start any other RetroArch game once"; exit 1; }
cd "$RA" || exit 1
PANDORY_ALSA_S16=1; export PANDORY_ALSA_S16
CFG=/tmp/es-core.cfg
printf 'system_directory = "%s"\nsystemfiles_in_content_dir = "false"\n' "$CARD/roms_pandory/bios" > "$CFG"
HOME="$RA" ./retroarch -c "$RA/retroarch.cfg" --appendconfig "$RA/retroarch.overrides.cfg|$CFG" -L "$SO"
