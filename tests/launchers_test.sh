#!/bin/bash
# launchers_test.sh [SCRIPTS]: the port launchers that come with ES start what the ports' own releases put on the card (a stand-in program says so).
H=$(cd "$(dirname "$0")/.." && pwd); S=${1:-$H/roms_pandory/scripts}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; BAD=0
go() { sed "s|/media/usb0|$W/$1|g" "$S/$2" > "$W/$1/roms_pandory/scripts/$2"; (cd / && sh "$W/$1/roms_pandory/scripts/$2" > "$W/out" 2>&1); echo $? > "$W/rc"; }
prog() { mkdir -p "$(dirname "$1")"; printf '#!/bin/sh\necho "%s in $(pwd) sound:$AUDIODEV" >> "%s/story"; exit 7\n' "$2" "$W" > "$1"; chmod 755 "$1"; }
is() { : >> "$W/story"; if { [ -z "$2" ] || grep -q "$2" "$W/story"; } && [ "$(cat "$W/rc")" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1: rc $(cat "$W/rc"), $(cat "$W/story" "$W/out")"; BAD=1; fi; rm -f "$W/story"; }
for C in new old both none mame; do mkdir -p "$W/$C/roms_pandory/scripts"; done
prog "$W/new/pandory/cgenius/CGeniusExe" release; go new cgenius_launcher.sh; is "Commander Genius, the release: starts in its folder, sound on the stock card" "release in $W/new/pandory/cgenius sound:internal" 7
for C in old both; do prog "$W/$C/pandory/CGenius-package/patchelf/ld-linux-armhf.so.3" loader; prog "$W/$C/pandory/CGenius-package/CGeniusExe" old; done
go old cgenius_launcher.sh; is "Commander Genius, the first package: still starts" "loader in" 7
prog "$W/both/pandory/cgenius/CGeniusExe" release; go both cgenius_launcher.sh; is "both on the card: the release" "release in" 7
go none cgenius_launcher.sh; is "neither: says so and stops" "" 1; grep -q "not found" "$W/out" || { echo "FAIL  no message"; BAD=1; }
prog "$W/mame/pandory/mame/mame" mame; go mame mame.sh; is "MAME 2010: sound on the stock card, its exit code comes back" "mame in $W/mame/pandory/mame sound:internal" 7
exit $BAD
