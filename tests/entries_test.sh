#!/bin/bash
# entries_test.sh [ES_DIR]: the entries in Ports for cores that need no game (2048 ...) follow the cores on the card, and es.sh notices a change.
HERE=$(cd "$(dirname "$0")/.." && pwd); E=${1:-$HERE/pandory/es}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; BAD=0
D=$W/pandory/es; C=$W/pandory/retroarch/userdata/retroarch/cores; mkdir -p "$D/home/.emulationstation" "$C" "$W/roms_pandory/bios" "$W/tmp"; cp -r "$E/defaults" "$D/"; cp "$E/setup.sh" "$D/"
printf '#!/bin/sh\n' > "$W/pandory/retroarch/retroarch"; chmod 755 "$W/pandory/retroarch/retroarch"; echo x > "$W/pandory/retroarch/retroarch.cfg"; echo x > "$W/pandory/retroarch/pandory-options.cfg"
setup() { ES_TMP=$W/tmp sh "$D/setup.sh" "$W" "$D" > "$W/log" 2>&1; }
is() { G=$(ls "$D/games/retroarch" 2>/dev/null | tr '\n' ' '); [ "$G" = "$2" ] && echo "ok    $1: ${G:-none}" || { echo "FAIL  $1: '$G', expected '$2'"; BAD=1; }; }
need() { N=$(cd "$D" && CARD=$W && eval "$(sed -n '/^HE=home/,/^if \[ -x "\$RA\/retroarch" \]; then/p' "$E/es.sh" | sed '$d')" && echo "$NEED"); [ "$N" = "$2" ] && echo "ok    $1: setup.sh $([ -n "$N" ] && echo runs || echo "does not run")" || { echo "FAIL  $1: NEED='$N', expected '$2'"; BAD=1; }; }
setup; is "no cores" ""; need "no cores, nothing to do" ""
: > "$C/2048_libretro.so"; need "a core was added" 1; setup; is "one core" "2048.core "; need "one core, nothing to do" ""
rm "$C/2048_libretro.so"; need "the core is gone" 1; setup; is "core removed" ""
for X in 2048 anarch gong mrboom; do : > "$C/${X}_libretro.so"; done; setup; is "all cores" "2048.core Anarch.core Gong.core Mr.Boom.core "; [ "$(cat "$D/games/retroarch/Mr.Boom.core")" = mrboom ] || { echo "FAIL  core name"; BAD=1; }
exit $BAD
