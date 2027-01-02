#!/bin/bash
# bootgame_test.sh WORKDIR [ES_SH]: START AT BOOT. The real es.sh, launch.sh and ra.sh with the console's own shell (as boot_test.sh); ES,
# RetroArch and the port are stand-ins that write their name into "starts". An older es.sh must FAIL here.
ROOT=${BOXROOT:-/opt/pandorydx/ports/cfw/firmware/dx-1.4-jamma-k6392-20210720/root}; HERE=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$1" || exit 1; W=$(cd "$1" && pwd); L=${2:-$HERE/pandory/es/es.sh}
WRAP=${ZZZ:-/opt/pandorydx/ports/retroarch/repo/redirect.sh}
card() {   # $1 = name, $2 = own|stock
    D=$W/$1; mkdir -p $D/{pandory/mpv/libs,roms_pandory/scripts,roms_pandory/bios,roms_md,tmp,x,cores}; cp -r $HERE/pandory/es $D/pandory/; cp "$L" $D/pandory/es/es.sh; : > $D/pandory/mpv/libs/libavcodec.so.58
    cp $HERE/roms_pandory/scripts/*.sh $D/roms_pandory/scripts/; echo x > "$D/roms_md/my game.md"
    printf '#!/bin/sh\necho "ES $(sed -n '"'"'s/.*StartupSystem" value="\\(.*\\)".*/\\1/p'"'"' home/.emulationstation/es_settings.cfg)" >> /media/usb0/starts\nsleep 1\nexit 0\n' > $D/pandory/es/es
    printf '#!/bin/sh\nexit 1\n' > $D/pandory/es/startheld       # no buttons here
    printf '#!/bin/sh\necho "port AUDIODEV=$AUDIODEV" >> /media/usb0/starts\n' > $D/roms_pandory/scripts/testport.sh
    cat > $D/tmp/pandory <<'X'
#!/bin/sh
C=""; P=""; for A in "$@"; do [ "$P" = -L ] && C="$A"; P="$A"; done; C="${C##*/}"; C="${C%_libretro.so}"
echo "core $C" >> /media/usb0/starts; echo "Set video mode: 640x480"; sleep 1; exit 0
X
    printf '#!/bin/sh\nexit 0\n' > $D/x/amixer; cp $D/x/amixer $D/x/av_config_hp.sh
    chmod 755 $D/x/* $D/tmp/pandory $D/pandory/es/{es,startheld} $D/roms_pandory/scripts/*.sh
    for X in genesisplusgx picodrive; do : > $D/cores/${X}_libretro.so; done
    if [ "$2" = own ]; then
        R=$D/pandory/retroarch; mkdir -p $R/userdata/retroarch/cores $R/data; cp $D/tmp/pandory $R/retroarch; cp $WRAP $D/roms_pandory/scripts/zzzredirect.sh; echo 'video_driver = "gl"' > $R/retroarch.cfg; echo > $R/pandory-options.cfg; echo > $R/retroarch.overrides.cfg
        for X in genesis_plus_gx picodrive; do : > $R/userdata/retroarch/cores/${X}_libretro.so; done
    fi
}
boot() { printf '%s\n' "$2" "$3" "$4" > $W/$1/pandory/es/bootgame.txt; }
run() { D=$W/$1; bwrap --unshare-user --unshare-pid --unshare-net --die-with-parent --uid 0 --gid 0 --ro-bind $ROOT / --ro-bind $D/x/av_config_hp.sh /usr/bin/av_config_hp.sh --proc /proc --dev /dev --bind $D/tmp /tmp --tmpfs /media --bind $D /media/usb0 \
    --clearenv --setenv PATH /media/usb0/x:/usr/sbin:/usr/bin:/sbin:/bin --setenv HOME / --setenv ES_TEST 1 --setenv ES_STOCKCORES /media/usb0/cores /bin/sh /media/usb0/pandory/es/es.sh > $D/out.txt 2>&1 < /dev/null; }
want() { GOT=$(tr '\n' ',' < $W/$1/starts 2>/dev/null); if [ "$GOT" = "$2," ]; then echo "ok    $1: $2"; else echo "FAIL  $1: '$GOT', expected '$2,'"; fi; }
port() { card $FUNCNAME; boot $FUNCNAME roms_pandory/scripts/testport.sh ports favorites; run $FUNCNAME; want $FUNCNAME "port AUDIODEV=internal,ES favorites"; }
port_crlf() { card $FUNCNAME; printf 'roms_pandory/scripts/testport.sh\r\nports\r\nports\r\n' > $W/$FUNCNAME/pandory/es/bootgame.txt; run $FUNCNAME; want $FUNCNAME "port AUDIODEV=internal,ES ports"; }
port_crash() { card $FUNCNAME; echo 'kill -SEGV $$' >> $W/$FUNCNAME/roms_pandory/scripts/testport.sh; boot $FUNCNAME roms_pandory/scripts/testport.sh ports ports; run $FUNCNAME; want $FUNCNAME "port AUDIODEV=internal,ES ports"; }
own_core() { card $FUNCNAME own; boot $FUNCNAME "roms_md/my game.md" md md; echo "my game.md core = picodrive" > $W/$FUNCNAME/pandory/es/choices.txt; run $FUNCNAME; want $FUNCNAME "core picodrive,ES md"; }
own_auto() { card $FUNCNAME own; boot $FUNCNAME "roms_md/my game.md" md md; run $FUNCNAME; want $FUNCNAME "core genesis_plus_gx,ES md"; }
stock_core() { card $FUNCNAME stock; boot $FUNCNAME "roms_md/my game.md" md md; echo "md core = picodrive" > $W/$FUNCNAME/pandory/es/choices.txt; run $FUNCNAME; want $FUNCNAME "core picodrive,ES md"; }
second() { card $FUNCNAME; boot $FUNCNAME roms_pandory/scripts/testport.sh ports ports; run $FUNCNAME; run $FUNCNAME; want $FUNCNAME "port AUDIODEV=internal,ES ports,ES ports"; }
setlater() { card $FUNCNAME; run $FUNCNAME; boot $FUNCNAME roms_pandory/scripts/testport.sh ports ports; run $FUNCNAME; want $FUNCNAME "ES ,ES "; }   # chosen after switching on: not before the next one
nextboot() { card $FUNCNAME; run $FUNCNAME; boot $FUNCNAME roms_pandory/scripts/testport.sh ports ports; cp $W/$FUNCNAME/tmp/pandory $W/$FUNCNAME/p; rm -rf $W/$FUNCNAME/tmp/*; cp $W/$FUNCNAME/p $W/$FUNCNAME/tmp/pandory; run $FUNCNAME; want $FUNCNAME "ES ,port AUDIODEV=internal,ES ports"; }
missing() { card $FUNCNAME; boot $FUNCNAME roms_md/gone.md md md; run $FUNCNAME; want $FUNCNAME "ES "; }
empty() { card $FUNCNAME; : > $W/$FUNCNAME/pandory/es/bootgame.txt; run $FUNCNAME; want $FUNCNAME "ES "; }
held() { card $FUNCNAME; boot $FUNCNAME roms_pandory/scripts/testport.sh ports ports; printf '#!/bin/sh\nexit 0\n' > $W/$FUNCNAME/pandory/es/startheld; run $FUNCNAME; want $FUNCNAME "ES "; }
nohelper() { card $FUNCNAME; boot $FUNCNAME roms_pandory/scripts/testport.sh ports ports; rm $W/$FUNCNAME/pandory/es/startheld; run $FUNCNAME; want $FUNCNAME "port AUDIODEV=internal,ES ports"; }
T="port port_crlf port_crash own_core own_auto stock_core second setlater nextboot missing empty held nohelper"
for F in $T; do $F > $W/$F.res 2>&1 & done; wait; for F in $T; do cat $W/$F.res; done; for F in $T; do grep -q "^ok" $W/$F.res || { echo "FAIL  $F: no result"; exit 1; }; done; ! grep -q FAIL $W/*.res
