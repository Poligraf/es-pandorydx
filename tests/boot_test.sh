#!/bin/bash
# boot_test.sh WORKDIR [ES_SH]: es.sh at switch-on, with the console's own shell (as cores_test.sh). ES is a stand-in that stays up 22 s, then quits.
# ES must be started ONCE, also when ports or settings changed, and the sound must become ready behind it.
ROOT=${BOXROOT:-/opt/pandorydx/ports/cfw/firmware/dx-1.4-jamma-k6392-20210720/root}; HERE=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$1" || exit 1; W=$(cd "$1" && pwd); L=${2:-$HERE/pandory/es/es.sh}
card() {
    D=$W/$1; mkdir -p $D/{pandory/mpv/libs,roms_pandory/scripts,roms_pandory/bios,roms,roms_md,tmp,x}; cp -r $HERE/pandory/es $D/pandory/; cp "$L" $D/pandory/es/es.sh; : > $D/pandory/mpv/libs/libavcodec.so.58
    cp $HERE/roms_pandory/scripts/*.sh $D/roms_pandory/scripts/; echo x > $D/roms_md/a.md
    cat > $D/pandory/es/es <<'X'
#!/bin/sh
echo "$(cut -d' ' -f1 /proc/uptime) ES up; ports in the list: $(grep -c '<system>' home/.emulationstation/es_systems.cfg) $(cat home/.emulationstation/systems.names 2>/dev/null | tr ';' '\n' | grep -c newport)" >> /media/usb0/starts
trap 'exit 0' TERM; N=0; while [ $N -lt ${ES_STUB:-22} ]; do sleep 1; N=$((N+1)); done; exit 0
X
    chmod 755 $D/pandory/es/es; printf '#!/bin/sh\nexit 0\n' > $D/x/amixer; cp $D/x/amixer $D/x/av_config_hp.sh; chmod 755 $D/x/*
}
run() { D=$W/$1; bwrap --unshare-user --unshare-pid --unshare-net --die-with-parent --uid 0 --gid 0 --ro-bind $ROOT / --ro-bind $D/x/av_config_hp.sh /usr/bin/av_config_hp.sh --proc /proc --dev /dev --bind $D/tmp /tmp --tmpfs /media --bind $D /media/usb0 \
    --clearenv --setenv PATH /media/usb0/x:/usr/sbin:/usr/bin:/sbin:/bin --setenv HOME / --setenv ES_STUB ${2:-22} /bin/sh /media/usb0/pandory/es/es.sh > $D/out.txt 2>&1 < /dev/null; }
says() { grep -q "$2" $W/$1/pandory/es/es.log && echo "ok    $1: log says '$2'" || echo "FAIL  $1: log lacks '$2'"; }
starts() { N=$(wc -l < $W/$1/starts); [ "$N" = "$2" ] && echo "ok    $1: ES started $N time(s)" || echo "FAIL  $1: ES started $N times, expected $2"; }
first() { card $1; run $1 0; rm -f $W/$1/starts; rm -rf $W/$1/tmp/*; }       # an earlier start made the settings and the list
unchanged() { first $FUNCNAME; run $FUNCNAME 12; starts $FUNCNAME 1; says $FUNCNAME "list unchanged"; [ -e $W/$FUNCNAME/tmp/es-sound.ready ] && echo "ok    $FUNCNAME: sound ready" || echo "FAIL  $FUNCNAME: sound never ready"; }
newport() { first $FUNCNAME; cp $W/$FUNCNAME/roms_pandory/scripts/mame.sh $W/$FUNCNAME/roms_pandory/scripts/newport.sh; run $FUNCNAME; starts $FUNCNAME 1; grep -q " 1$" $W/$FUNCNAME/starts && echo "ok    $FUNCNAME: in the list at once" || echo "FAIL  $FUNCNAME: not in the first list"; }
changed() { first $FUNCNAME; echo "# edited" >> $W/$FUNCNAME/pandory/es/systems.txt; run $FUNCNAME; starts $FUNCNAME 1; [ -e $W/$FUNCNAME/tmp/es-newlist ] && echo "ok    $FUNCNAME: ES is told" || echo "FAIL  $FUNCNAME: ES is not told"; }
nosound() { first $FUNCNAME; : > $W/$FUNCNAME/pandory/es/nosound; run $FUNCNAME 6; [ -e $W/$FUNCNAME/tmp/es-sound.ready ] && echo "FAIL  $FUNCNAME: sound opened" || echo "ok    $FUNCNAME: card left alone"; }
T="unchanged newport changed nosound"; for F in $T; do $F > $W/$F.res 2>&1 & done; wait; for F in $T; do cat $W/$F.res; done; for F in $T; do grep -q "^ok" $W/$F.res || { echo "FAIL  $F: no result"; exit 1; }; done; ! grep -q FAIL $W/*.res
