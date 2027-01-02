#!/bin/bash
# cores_test.sh WORKDIR [LAUNCH_SH]: which core launch.sh starts, and when it stops trying. Runs the real scripts with the console's own
# shell and tools (its root folder, read only, in bwrap; ARM programs through qemu/binfmt). RetroArch is a stand-in that prints and ends the
# way the real one does. LAUNCH_SH = another launch.sh, e.g. an older one, which must FAIL here.
ROOT=${BOXROOT:-/opt/pandorydx/ports/cfw/firmware/dx-1.4-jamma-k6392-20210720/root}; HERE=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$1" || exit 1; W=$(cd "$1" && pwd); L=${2:-$HERE/pandory/es/launch.sh}
WRAP=${ZZZ:-/opt/pandorydx/ports/retroarch/repo/redirect.sh}
card() {   # $1 = name, $2 = own|stock
    D=$W/$1; mkdir -p $D/{pandory/es/defaults,roms_pandory/scripts,roms_md,roms,tmp,cores}
    cp $HERE/pandory/es/{ra,cores,sound,sound-release,sound-check}.sh $HERE/pandory/es/{systems,emulators,choose}.txt $HERE/pandory/es/corepick $HERE/pandory/es/arcade.idx $D/pandory/es/; cp "$L" $D/pandory/es/launch.sh
    cp $HERE/pandory/es/defaults/retro_tmp.template $D/pandory/es/defaults/ 2>/dev/null || head -c 828 /dev/zero > $D/pandory/es/defaults/retro_tmp.template
    echo x > $D/roms_md/game.md; : > $D/tmp/es-sound.done      # no sound set-up here: it would wait for a mixer the PC does not have
    # a zip with only a list of contents: the names do not matter, the checksums do. 1942 as FB Alpha 2012 wants it.
    python3 - $D/roms/1942.zip $HERE/pandory/es/arcade.idx <<'P'
import struct, sys
m = open(sys.argv[2], 'rb').read(); n, rb, sb = struct.unpack_from('<III', m, 4); c = b''; k = 0
for i in range(n):
    name, cnt, off = struct.unpack_from('<24sII', m, 16 + 32 * i)
    if name.rstrip(b'\0') != b'fbalpha2012': continue
    for g in range(cnt):
        nm, ro, nr = struct.unpack_from('<IIH', m, off + 20 * g)
        if m[sb + nm:m.index(b'\0', sb + nm)] == b'1942':
            for x in struct.unpack_from('<%dI' % nr, m, rb + 4 * ro): c += struct.pack('<4s6H3I5H2I', b'PK\1\2', 20, 20, 0, 0, 0, 0, x, 1, 1, 1, 0, 0, 0, 0, 0, 0) + b'f'; k += 1
open(sys.argv[1], 'wb').write(c + struct.pack('<4s4H2IH', b'PK\5\6', 0, 0, k, k, len(c), 0, 0))
P
    for X in genesisplusgx picodrive mame2003 fbalpha2012; do : > $D/cores/${X}_libretro.so; done
    # how a core behaves: how.<core> = "<seconds> <exit code> <text>"
    cat > $D/tmp/pandory <<'X'
#!/bin/sh
C=""; P=""; for A in "$@"; do [ "$P" = -L ] && C="$A"; P="$A"; done; C="${C##*/}"; C="${C%_libretro.so}"
echo "$C" >> /media/usb0/started; read -r S R T < "/media/usb0/how.$C"
echo "[frontend_hhh]: hhh_init."; [ "$T" = "${T#shown}" ] || echo "Set video mode: 640x480"
sleep "$S"; case "$T" in *crash) echo "Segmentation fault (core dumped)" ;; esac; echo "[frontend_hhh]: hhh_exit."; exit "$R"
X
    chmod 755 $D/tmp/pandory
    if [ "$2" = own ]; then
        R=$D/pandory/retroarch; mkdir -p $R/userdata/retroarch/cores $R/data; cp $D/tmp/pandory $R/retroarch; cp $WRAP $D/roms_pandory/scripts/zzzredirect.sh; echo 'video_driver = "gl"' > $R/retroarch.cfg; echo > $R/pandory-options.cfg; echo > $R/retroarch.overrides.cfg
        for X in genesis_plus_gx picodrive mame2003 fbalpha2012 fbneo; do : > $R/userdata/retroarch/cores/${X}_libretro.so; done
    fi
}
run() {   # $1 = name, $2 = game, $3 = system, rest = extra arguments before the game
    D=$W/$1; G=$2; Y=$3; shift 3
    bwrap --unshare-user --unshare-pid --unshare-net --die-with-parent --uid 0 --gid 0 --ro-bind $ROOT / --proc /proc --dev /dev --bind $D/tmp /tmp --tmpfs /media --bind $D /media/usb0 --clearenv --setenv PATH /usr/sbin:/usr/bin:/sbin:/bin --setenv HOME / --setenv ES_TEST 1 --setenv LAUNCH_NOW 1 \
      --setenv ES_STOCKCORES /media/usb0/cores /bin/sh /media/usb0/pandory/es/launch.sh "$@" /media/usb0/$G $Y 2>> $D/err.txt
}
want() { GOT=$(tr '\n' ' ' < $W/$1/started 2>/dev/null); if [ "$GOT" = "$2 " ]; then echo "ok    $1: $2"; else echo "FAIL  $1: started '$GOT', expected '$2'"; fi; }
how() { echo "$3" > $W/$1/how.$2; }
stock_quitcrash() { card $FUNCNAME stock; how $FUNCNAME genesisplusgx "6 0 shown crash"; how $FUNCNAME picodrive "1 0 shown"; run $FUNCNAME roms_md/game.md md; want $FUNCNAME genesisplusgx; }
stock_longcrash() { card $FUNCNAME stock; how $FUNCNAME genesisplusgx "13 0 crash"; how $FUNCNAME picodrive "1 0 shown"; run $FUNCNAME roms_md/game.md md; want $FUNCNAME genesisplusgx; }
stock_quickquit() { card $FUNCNAME stock; how $FUNCNAME genesisplusgx "1 0 shown"; how $FUNCNAME picodrive "1 0 shown"; run $FUNCNAME roms_md/game.md md; want $FUNCNAME genesisplusgx; }
stock_startcrash() { card $FUNCNAME stock; how $FUNCNAME genesisplusgx "1 0 shown crash"; how $FUNCNAME picodrive "1 0 shown"; run $FUNCNAME roms_md/game.md md; want $FUNCNAME "genesisplusgx picodrive"; }
stock_learns() { card $FUNCNAME stock; how $FUNCNAME genesisplusgx "1 0 x"; how $FUNCNAME picodrive "1 0 shown"; run $FUNCNAME roms_md/game.md md; run $FUNCNAME roms_md/game.md md; want $FUNCNAME "genesisplusgx picodrive picodrive"; }
stock_onlyreal() { card $FUNCNAME stock; for C in genesisplusgx picodrive genesis_plus_gx_wide clownmdemu; do how $FUNCNAME $C "1 0 x"; done; run $FUNCNAME roms_md/game.md md; want $FUNCNAME "genesisplusgx picodrive"; }
stock_arcade() { card $FUNCNAME stock; for C in mame2003 fbalpha2012; do how $FUNCNAME $C "1 0 shown"; done; run $FUNCNAME roms/1942.zip arcade; want $FUNCNAME fbalpha2012; }
own_quitcrash() { card $FUNCNAME own; how $FUNCNAME genesis_plus_gx "9 139 x"; how $FUNCNAME picodrive "1 0 x"; run $FUNCNAME roms_md/game.md md; want $FUNCNAME genesis_plus_gx; }
own_quickquit() { card $FUNCNAME own; how $FUNCNAME genesis_plus_gx "1 0 x"; how $FUNCNAME picodrive "1 0 x"; run $FUNCNAME roms_md/game.md md; want $FUNCNAME genesis_plus_gx; }
own_learns() { card $FUNCNAME own; how $FUNCNAME genesis_plus_gx "1 1 x"; how $FUNCNAME picodrive "11 0 x"; run $FUNCNAME roms_md/game.md md; run $FUNCNAME roms_md/game.md md; want $FUNCNAME "genesis_plus_gx picodrive picodrive"; }
own_arcade() { card $FUNCNAME own; for C in mame2003 fbalpha2012 fbneo; do how $FUNCNAME $C "1 0 x"; done; run $FUNCNAME roms/1942.zip arcade; want $FUNCNAME fbalpha2012; }
own_choice() { card $FUNCNAME own; for C in mame2003 fbalpha2012 fbneo; do how $FUNCNAME $C "1 0 x"; done; echo "1942.zip core = fbneo" > $W/$FUNCNAME/pandory/es/choices.txt; run $FUNCNAME roms/1942.zip arcade; want $FUNCNAME fbneo; }
stock_nochoice() { card $FUNCNAME stock; for C in fbneo mame2003 fbalpha2012; do how $FUNCNAME $C "1 0 shown"; done; echo "1942.zip core = fbneo" > $W/$FUNCNAME/pandory/es/choices.txt; run $FUNCNAME roms/1942.zip arcade; want $FUNCNAME fbalpha2012; }
own_menu() { card $FUNCNAME own; run $FUNCNAME roms/1942.zip arcade --options | grep cores | cut -d' ' -f2- | tr ' ' '\n' > $W/$FUNCNAME/started; want $FUNCNAME "fbalpha2012 fbneo mame2003"; }
T="stock_quitcrash stock_longcrash stock_quickquit stock_startcrash stock_learns stock_onlyreal stock_arcade stock_nochoice own_quitcrash own_quickquit own_learns own_arcade own_choice own_menu"
for F in $T; do $F > $W/$F.res 2>&1 < /dev/null & done; wait; for F in $T; do cat $W/$F.res; done; for F in $T; do grep -q "^ok" $W/$F.res || { echo "FAIL  $F: no result"; exit 1; }; done; ! grep -q FAIL $W/*.res
