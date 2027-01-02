#!/bin/bash
# upgrade_test.sh WORKDIR OLD_ES OLD_ES_DIR NEW_ES INJ.SO: a card whose settings an older version saved (OLD_ES = its PC build, OLD_ES_DIR = its pandory/es folder) is used by this
# version. Settings, favorites, play counts, GAME OPTIONS and the set-up pad must stay; the same screens are taken with both, for a look (WORKDIR/shots).
W=$1; OLD=$(readlink -f "$2"); OD=$(readlink -f "$3"); NEW=$(readlink -f "$4"); INJ=$(readlink -f "$5"); HERE=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$W"; W=$(cd "$W" && pwd); D=$W/card; [ -e "$D" ] && { echo "$D exists"; exit 1; }
RES=${RESOURCES:-/opt/pandorydx/ports/es/build/stage79/t/es-pandory/pandory/es/resources}; E=$D/pandory/es; H=$E/home/.emulationstation; BAD=0
ok() { echo "ok    $1"; }; bad() { echo "FAIL  $1"; BAD=1; }
mkdir -p $E $D/roms_pandory/scripts $D/roms_fc $W/tmp $W/shots; cp -r $OD/. $E/; cp -r $RES $E/; mkdir -p $H/gamelists/nes; for g in one two three; do echo $g > $D/roms_fc/$g.nes; done; echo '#!/bin/sh' > $D/roms_pandory/scripts/alpha.sh
cp $E/defaults/es_input.cfg $H/; : > $H/scraper.changed
# nothing at its normal value
sed -e 's/name="ScrapeVideos" value="true"/name="ScrapeVideos" value="false"/' -e '/"StartupSystem"\|"SortAllSystems"\|"ScreenSaverTime"\|"ScrapeVideos"\|"EnableSounds"/d' $E/defaults/es_settings.cfg > $H/es_settings.cfg
printf '%s\n' '<bool name="ScrapeVideos" value="false" />' '<bool name="EnableSounds" value="false" />' '<int name="ScreenSaverTime" value="420000" />' '<string name="StartupSystem" value="nes" />' '<string name="Tate.nes.one.nes" value="cw" />' '<string name="ScreenScraperUser" value="tester" />' >> $H/es_settings.cfg
printf 'one.nes shape = stretch\none.nes continue = on\nnes effect = scanlines\nemulator retroarch shape = keep\ntwo.nes core = nestopia\n' > $E/choices.txt
printf '<?xml version="1.0"?>\n<gameList><game><path>./one.nes</path><name>One</name><playcount>7</playcount><favorite>true</favorite><lastplayed>20261230T101010</lastplayed></game><game><path>./two.nes</path><name>Second</name><desc>text</desc></game></gameList>\n' > $H/gamelists/nes/gamelist.xml
cat > $H/es_systems.cfg <<'S'
<?xml version="1.0"?><systemList><system><name>ports</name><fullname>Ports</fullname><path>/mnt/usb0/roms_pandory/scripts</path><extension>.sh</extension><command>true %ROM%</command><platform>pc</platform><theme>ports</theme></system><system><name>nes</name><fullname>NES</fullname><path>/mnt/usb0/roms_fc</path><extension>.nes</extension><command>true %ROM%</command><platform>nes</platform><theme>nes</theme></system></systemList>
S
run() {   # name, ES, keys
    mkdir -p $W/shots/$1; timeout 40 bwrap --dev-bind / / --tmpfs /mnt --bind $D /mnt/usb0 --bind $W/tmp /tmp --bind $W/shots/$1 /mnt/shots --ro-bind "$INJ" /mnt/inj.so --ro-bind "$2" /mnt/es --unshare-net --unshare-pid --proc /proc --chdir /mnt/usb0/pandory/es \
     --setenv HOME /mnt/usb0/pandory/es/home --setenv ES_DIR /mnt/usb0/pandory/es --setenv CARD /mnt/usb0 --setenv SDL_VIDEODRIVER offscreen --setenv SDL_AUDIODRIVER dummy --setenv LD_PRELOAD /mnt/inj.so --setenv INJ "$3" --setenv SHOTS /mnt/shots \
     /mnt/es --no-splash --resolution 640 480 --windowed > $W/$1.log 2>&1; RC=$?; [ $RC = 0 ] && ok "$1: ES ends with 0" || bad "$1: ES ended with $RC"
}
p() { I="$I$T:d:$1;$((T + 40)):u:$1;"; T=$((T + ${2:-250})); }; s() { I="$I$T:s:$1;"; T=$((T + 100)); }
# the list, then each page of the Start menu with B back out: leaving a page saves the settings
T=4000; I=""; s list; p down; s list2; p up; p 1 500; s menu; for n in 1 2 3 4 5; do p down 120; done; p a 700; s scraper; p b 500; for n in 1 2 3 4; do p down 200; done; s row
for n in sound ui collections other; do p down 200; p a 700; s $n; p b 500; done; s menu2       # the WI-FI and NETWORK FOLDER rows close the menu behind it: passed by
p 1 500; s back; I="$I$T:q;"
run old "$OLD" "$I"; [ "${NOOLD:-}" ] || cp $H/es_settings.cfg $W/settings.old; cp $H/gamelists/nes/gamelist.xml $W/list.old; cp $E/choices.txt $W/choices.old; cp $H/es_input.cfg $W/input.old
cp -r $HERE/pandory/es/. $E/        # the update: the new files over the old ones
run new "$NEW" "$I"
norm() { grep -o '<[a-z]* name="[^"]*".*/>' "$1" | sort; }
L="$(diff <(norm $W/settings.old) <(norm $H/es_settings.cfg) | grep '^<' | grep -v LastPlayedStamp)"; [ -z "$L" ] && ok "every setting of the old version is still there" || bad "settings changed: $L"
echo "      new ones: $(diff <(norm $W/settings.old) <(norm $H/es_settings.cfg) | grep '^>' | tr '\n' ' ')"
for x in 'ScrapeVideos" value="false' 'StartupSystem" value="nes' 'Tate.nes.one.nes" value="cw' 'ScreenSaverTime" value="420000' 'EnableSounds" value="false'; do grep -q "$x" $H/es_settings.cfg && ok "kept: ${x%%\"*}" || bad "lost: $x"; done
for x in '<playcount>7<' '<favorite>true<' '<desc>text<' '<name>Second<' '20261230T101010'; do grep -q "$x" $H/gamelists/nes/gamelist.xml && ok "game list: $x" || bad "game list lost $x"; done
cmp -s $W/choices.old $E/choices.txt && ok "GAME OPTIONS (choices.txt) unchanged" || bad "choices.txt changed"; cmp -s $W/input.old $H/es_input.cfg && ok "set-up controllers unchanged" || bad "es_input.cfg changed"
grep -iE 'error|assert|crash' $W/new.log | grep -viE "alsa|audio" | sort -u | head -5
exit $BAD
