#!/bin/bash
# picture_test.sh WORKDIR [ES_DIR [CASE ...]]: PICTURE SHAPE, PICTURE EFFECT, CONTINUE LAST GAME and the built-in games. Runs the real launch.sh, ra.sh and
# RetroArch wrapper with the console's own shell and tools (as cores_test.sh). RetroArch is a stand-in that keeps its arguments and settings and
# saves / loads "states" the way the real one does. ES_DIR = another pandory/es, e.g. an older one or one broken on purpose, which must FAIL here.
ROOT=${BOXROOT:-/opt/pandorydx/ports/cfw/firmware/dx-1.4-jamma-k6392-20210720/root}; HERE=$(cd "$(dirname "$0")/.." && pwd); W=$1; E=${2:-$HERE/pandory/es}
WRAP=${ZZZ:-/opt/pandorydx/ports/retroarch/repo/redirect.sh}
card() {
    D=$W/$1; mkdir -p $D/{pandory/es/games/retroarch,roms_pandory/scripts,roms_pandory/gamegear,roms/mame2010,roms_md,roms,tmp,x}
    cp -r $E/*.sh $E/*.txt $E/shaders $D/pandory/es/ 2>/dev/null; cp $D/pandory/es/systems.txt $D/pandory/es/systems.merged; : > $D/tmp/es-sound.done; rm -f $D/pandory/es/choices.txt
    echo x > $D/roms_md/sonic.md; echo y > $D/roms_pandory/gamegear/sonic.gg; echo z > $D/roms/1942.zip; echo m > $D/roms/mame2010/dkong.zip; echo 2048 > $D/pandory/es/games/retroarch/2048.core
    R=$D/pandory/retroarch; mkdir -p $R/userdata/retroarch/cores; cp $WRAP $D/roms_pandory/scripts/zzzredirect.sh
    printf 'video_driver = "gl"\naspect_ratio_index = "0"\nvideo_smooth = "false"\n' > $R/retroarch.cfg; echo > $R/pandory-options.cfg; echo > $R/retroarch.overrides.cfg
    for X in genesis_plus_gx picodrive mame2003 fbalpha2012 2048; do : > $R/userdata/retroarch/cores/${X}_libretro.so; done
    cat > $R/retroarch <<'X'
#!/bin/sh
N=$(ls /media/usb0/run.*.args 2>/dev/null | wc -l); echo "$*" > /media/usb0/run.$N.args; P=""; G=""; C=""; A=""
for X in "$@"; do case "$P" in -L) C="${X##*/}" ;; --appendconfig) A="${X##*|}" ;; esac; P="$X"; G="$X"; done
cat "$A" > /media/usb0/run.$N.cfg; C="${C%_libretro.so}"; B="${G##*/}"; S="$HOME/data/retroarch/states/${B%.*}.state.auto"
is() { grep -q "^$1 = \"true\"" "$A"; }
L=no; if is savestate_auto_load && [ -f "$S" ]; then L="$(cat "$S")"; fi
echo "$C loaded:$L" >> /media/usb0/story
[ "$L" != no ] && [ -e /media/usb0/crashload ] && exit 139
is savestate_auto_save && { mkdir -p "${S%/*}"; echo "$C/${G#/media/usb0/}" > "$S"; }
exit 0
X
    printf '#!/bin/sh\necho "$*" >> /media/usb0/mame.args\n' > $D/roms_pandory/scripts/mame.sh
    printf '#!/bin/sh\nexit 0\n' > $D/x/amixer; cp $D/x/amixer $D/x/av_config_hp.sh; cp $D/x/amixer $D/x/pkill; chmod 755 $R/retroarch $D/x/*
}
run() {   # $1 = card, $2 = game, $3 = system, rest = arguments before the game
    D=$W/$1; G=$2; Y=$3; shift 3
    bwrap --unshare-user --unshare-pid --unshare-net --die-with-parent --uid 0 --gid 0 --ro-bind $ROOT / --proc /proc --dev /dev --bind $D/tmp /tmp --tmpfs /media --bind $D /media/usb0 --clearenv --setenv PATH /media/usb0/x:/usr/sbin:/usr/bin:/sbin:/bin \
      --setenv HOME / --setenv ES_TEST 1 --setenv LAUNCH_NOW 1 /bin/sh /media/usb0/pandory/es/launch.sh "$@" "/media/usb0/$G" $Y 2>> $D/err.txt < /dev/null
}
set_() { printf '%b' "$2" > $W/$1/pandory/es/choices.txt; }
last() { ls $W/$1/run.*.$2 2>/dev/null | sort -V | tail -n 1; }
ok() { echo "ok    $1"; }; bad() { echo "FAIL  $1"; }
cfg() { V="$(sed -n "s/^$2 = \"\(.*\)\"/\1/p" "$(last $1 cfg)" 2>/dev/null)"; [ "$V" = "$3" ] && ok "$1: $4: $2 = '${3:-not set}'" || bad "$1: $4: $2 = '$(echo $V)', expected '$3'"; }      # a name that stands there twice fails too
shape() {
    F=$FUNCNAME; card $F
    run $F roms_md/sonic.md md; cfg $F aspect_ratio_index "" "console, AUTO"; cfg $F video_smooth "" "console, OFF"; cfg $F savestate_auto_save "" "console, off"
    run $F roms/1942.zip arcade; cfg $F aspect_ratio_index 22 "arcade, AUTO"; cfg $F video_allow_rotate true "arcade, AUTO"
    set_ $F 'sonic.md shape = stretch\nsonic.md effect = smooth\n'; run $F roms_md/sonic.md md; cfg $F aspect_ratio_index 24 "game STRETCH"; cfg $F video_smooth true "game SMOOTH"; cfg $F video_scale_integer false "game STRETCH"
    run $F roms_pandory/gamegear/sonic.gg gamegear; cfg $F aspect_ratio_index "" "another game is not touched"
    set_ $F 'md shape = keep\r\n'; run $F roms_md/sonic.md md; cfg $F aspect_ratio_index 22 "system KEEP, Windows line end"
}
shape2() {
    F=$FUNCNAME; card $F
    set_ $F 'sonic.md shape = stretch\nmd shape = keep\n'; run $F roms_md/sonic.md md; cfg $F aspect_ratio_index 24 "the game wins over its system"
    set_ $F 'md shape = keep\nsonic.md shape = auto\n'; run $F roms_md/sonic.md md; cfg $F aspect_ratio_index "" "AUTO for one game of a KEEP system"
}
shape3() {
    F=$FUNCNAME; card $F
    echo 'md shape = stretch' >> $W/$F/pandory/es/choose.txt; run $F roms_md/sonic.md md; cfg $F aspect_ratio_index 24 "choose.txt"
    set_ $F 'md shape = keep\n'; run $F roms_md/sonic.md md; cfg $F aspect_ratio_index 22 "choices.txt wins over choose.txt"
}
effect() {
    F=$FUNCNAME; card $F; run $F roms_md/sonic.md md; grep -q set-shader "$(last $F args)" && bad "$F: shader without asking" || ok "$F: OFF has no shader"
    set_ $F 'sonic.md effect = scanlines\n'; run $F roms_md/sonic.md md; cfg $F video_shader_enable true SCANLINES
    P=$(tr ' ' '\n' < "$(last $F args)" | sed -n 's/^--set-shader=//p'); [ -n "$P" ] && [ -s "$W/$F/${P#/media/usb0/}" ] && ok "$F: the shader file is there: $P" || bad "$F: no shader file: '$P'"
    G=$(tail -c 22 "$(last $F args)"); case "$G" in *roms_md/sonic.md) ok "$F: the game is still the last argument" ;; *) bad "$F: last argument $G" ;; esac
    set_ $F 'sonic.md effect = rubbish\nsonic.md shape = "; reboot"\n'; run $F roms_md/sonic.md md; cfg $F video_smooth "" "unknown words are ignored"; cfg $F aspect_ratio_index "" "unknown words are ignored"
}
tate() {
    F=$FUNCNAME; card $F; mkdir -p $W/$F/pandory/es/home/.emulationstation; echo '<string name="Tate.arcade.1942.zip" value="cw" />' > $W/$F/pandory/es/home/.emulationstation/es_settings.cfg
    run $F roms/1942.zip arcade; cfg $F video_rotation 3 TATE; cfg $F aspect_ratio_index 22 TATE; cfg $F input_remapping_directory /tmp/es_launch/remaps TATE
    set_ $F '1942.zip shape = stretch\n'; run $F roms/1942.zip arcade; cfg $F video_rotation 3 TATE+STRETCH; cfg $F aspect_ratio_index 24 TATE+STRETCH; cfg $F video_scale_integer false TATE+STRETCH; cfg $F config_save_on_exit false TATE+STRETCH
}
story() { GOT="$(tr '\n' ',' < $W/$1/story)"; [ "$GOT" = "$2" ] && ok "$1: $3" || bad "$1: $3: $GOT, expected $2"; }
continue_() {
    F=$FUNCNAME; card $F; S=$W/$F/pandory/retroarch/data/retroarch/states; set_ $F 'md continue = on\ngamegear continue = on\n';
    run $F roms_md/sonic.md md; run $F roms_md/sonic.md md; story $F "genesis_plus_gx loaded:no,genesis_plus_gx loaded:genesis_plus_gx/roms_md/sonic.md," "saved, then loaded"
}
continue2() {
    F=$FUNCNAME; card $F; set_ $F 'md continue = on\ngamegear continue = on\n'; run $F roms_md/sonic.md md; : > $W/$F/story
    run $F roms_pandory/gamegear/sonic.gg gamegear; run $F roms_md/sonic.md md; run $F roms_pandory/gamegear/sonic.gg gamegear
    story $F "genesis_plus_gx loaded:no,genesis_plus_gx loaded:genesis_plus_gx/roms_md/sonic.md,genesis_plus_gx loaded:genesis_plus_gx/roms_pandory/gamegear/sonic.gg," "same name on two consoles, same core: each its own point"
}
continue3() {
    F=$FUNCNAME; card $F; set_ $F 'md continue = on\n'; run $F roms_md/sonic.md md; : > $W/$F/story
    set_ $F 'md continue = on\nsonic.md core = picodrive\n'; run $F roms_md/sonic.md md; set_ $F 'md continue = on\n'; echo > $W/$F/pandory/es/cores.txt; run $F roms_md/sonic.md md
    story $F "picodrive loaded:no,genesis_plus_gx loaded:genesis_plus_gx/roms_md/sonic.md," "another core does not get the point"
}
continue4() {
    F=$FUNCNAME; card $F; S=$W/$F/pandory/retroarch/data/retroarch/states; set_ $F 'md continue = on\n'; run $F roms_md/sonic.md md; : > $W/$F/story
    set_ $F ''; run $F roms_md/sonic.md md; set_ $F 'md continue = on\n'; run $F roms_md/sonic.md md; story $F "genesis_plus_gx loaded:no,genesis_plus_gx loaded:no," "switched off and on: from the beginning"; [ -f $S/sonic.state.auto.old ] && ok "$F: the old point is kept as a file" || bad "$F: the old point is gone"
}
continue5() {      # MAME cores do not really go on: FBA / FBNeo first when they have the whole game, also before a chosen MAME core
    F=$FUNCNAME; card $F; cp $E/corepick $E/arcade.idx $W/$F/pandory/es/; : > $W/$F/pandory/retroarch/userdata/retroarch/cores/fbneo_libretro.so
    python3 - $W/$F/roms $E/arcade.idx <<'P'
import struct, sys
m = open(sys.argv[2], 'rb').read(); n, rb, sb = struct.unpack_from('<III', m, 4)
def crcs(core, game):
    for i in range(n):
        name, cnt, off = struct.unpack_from('<24sII', m, 16 + 32 * i)
        if name.rstrip(b'\0') != core: continue
        for g in range(cnt):
            nm, ro, nr = struct.unpack_from('<IIH', m, off + 20 * g)
            if m[sb + nm:m.index(b'\0', sb + nm)] == game: return struct.unpack_from('<%dI' % nr, m, rb + 4 * ro)
    return ()
def write(game, want):      # only a list of contents: the checksums count
    c = b''.join(struct.pack('<4s6H3I5H2I', b'PK\1\2', 20, 20, 0, 0, 0, 0, x, 1, 1, 1, 0, 0, 0, 0, 0, 0) + b'f' for x in want); k = len(want)
    open(f'{sys.argv[1]}/{game.decode()}.zip', 'wb').write(c + struct.pack('<4s4H2IH', b'PK\5\6', 0, 0, k, k, len(c), 0, 0))
write(b'88games', sorted({x for c in (b'mame2003', b'fbalpha2012', b'fbneo') for x in crcs(c, b'88games')}))
fb = set(crcs(b'fbalpha2012', b'aliens')) | set(crcs(b'fbneo', b'aliens')); write(b'aliens', [x for x in crcs(b'mame2003', b'aliens') if x not in sorted(fb)[:1]] )
P
    set_ $F '88games.zip core = mame2003\n'; run $F roms/88games.zip arcade; story $F "mame2003 loaded:no," "88games, continue off: the chosen MAME core"; : > $W/$F/story
    set_ $F '88games.zip core = mame2003\n88games.zip continue = on\n'; run $F roms/88games.zip arcade; run $F roms/88games.zip arcade
    story $F "fbalpha2012 loaded:no,fbalpha2012 loaded:fbalpha2012/roms/88games.zip," "88games, continue on: a core that really goes on, twice"; : > $W/$F/story
    set_ $F '88games.zip core = fbneo\n88games.zip continue = on\n'; run $F roms/88games.zip arcade; story $F "fbneo loaded:no," "a chosen core that can do it stays"; : > $W/$F/story
    set_ $F 'aliens.zip core = mame2003\naliens.zip continue = on\n'; run $F roms/aliens.zip arcade; story $F "mame2003 loaded:no," "files missing for FBA and FBNeo: MAME stays"
    grep -q 'may start from the beginning' $W/$F/pandory/es/launch.log && ok "$F: ... and launch.log says so" || bad "$F: launch.log is silent"
}
badstate() {
    F=$FUNCNAME; card $F; set_ $F 'md continue = on\n'; run $F roms_md/sonic.md md; : > $W/$F/crashload; : > $W/$F/story; run $F roms_md/sonic.md md
    story $F "genesis_plus_gx loaded:genesis_plus_gx/roms_md/sonic.md,genesis_plus_gx loaded:no," "a point that crashes the game: the same core again without it"
    grep -q '^bad' $W/$F/pandory/es/cores.txt 2>/dev/null && bad "$F: the core got the blame" || ok "$F: the core is not blamed"
    : > $W/$F/story; run $F roms_md/sonic.md md; case "$(head -n 1 $W/$F/story)" in *"loaded:genesis"*) ok "$F: the next point is used again" ;; *) bad "$F: $(cat $W/$F/story)" ;; esac
}
userstate() {   # a state the player's own RetroArch settings wrote: not ours, kept
    F=$FUNCNAME; card $F; S=$W/$F/pandory/retroarch/data/retroarch/states; mkdir -p $S; echo mine > $S/sonic.state.auto; run $F roms_md/sonic.md md; [ "$(cat $S/sonic.state.auto)" = mine ] && ok "$F: not touched while CONTINUE is off" || bad "$F: changed"
    set_ $F 'md continue = on\n'; run $F roms_md/sonic.md md; story $F "genesis_plus_gx loaded:no,genesis_plus_gx loaded:no," "not loaded"; [ "$(cat $S/sonic.state.auto.before)" = mine ] && ok "$F: kept as .before" || bad "$F: lost"
}
builtin_() { F=$FUNCNAME; card $F; run $F pandory/es/games/retroarch/2048.core ports; story $F "2048 loaded:no," "2048 starts from Ports"; }
mame() {
    F=$FUNCNAME; card $F; run $F roms/mame2010/dkong.zip mame2010; set_ $F 'dkong.zip shape = stretch\ndkong.zip effect = smooth\n'; run $F roms/mame2010/dkong.zip mame2010; set_ $F 'mame2010 shape = keep\n'; run $F roms/mame2010/dkong.zip mame2010
    G="$(tr '\n' ',' < $W/$F/mame.args)"; [ "$G" = "dkong,dkong -nokeepaspect -nowindow,dkong -keepaspect," ] && ok "$F: $G" || bad "$F: $G"
}
ports_() {   # a port that says "#ES-SHAPE: NAME" gets PICTURE SHAPE; AUTO leaves nothing behind
    F=$FUNCNAME; card $F; for P in ob other bad; do printf '#!/bin/sh\n#ES-NAME: %s\n%s\necho "%s:${OB_SCALE-none}:$PATH" >> /media/usb0/port.args\n' $P "$(case $P in ob) echo '#ES-SHAPE: OB_SCALE' ;; bad) echo '#ES-SHAPE: PATH' ;; esac)" $P > $W/$F/roms_pandory/scripts/$P.sh; done
    go() { set_ $F "$2"; OB_SCALE=left run $F roms_pandory/scripts/$1.sh ports; }
    go ob ''; go ob 'ob.sh shape = stretch\n'; go other 'ob.sh shape = stretch\n'; go ob 'ob.sh shape = keep\n'; go ob 'ob.sh shape = auto\n'; go ob 'ports shape = stretch\nob.sh shape = auto\n'; go bad 'bad.sh shape = stretch\n'
    G="$(cut -d: -f1,2 $W/$F/port.args | tr '\n' ',')"; [ "$G" = "ob:none,ob:stretch,other:none,ob:fit,ob:none,ob:none,bad:none," ] && ok "$F: $G" || bad "$F: $G"
    [ "$(cut -d: -f3- $W/$F/port.args | sort -u | wc -l)" = 1 ] && ok "$F: a launcher cannot have PATH changed" || bad "$F: PATH changed"
    A="$(run $F roms_pandory/scripts/ob.sh ports --options | grep '^can' | tr -s ' ')"; [ "$A" = "can shape:ob" ] && ok "$F: the menu offers it: $A" || bad "$F: menu: $A"
    A="$(run $F roms_pandory/scripts/other.sh ports --options | grep '^can')"; [ -z "$A" ] && ok "$F: not for a port without the line" || bad "$F: other: $A"
}
emulator_() {   # "emulator NAME shape": every game of that emulator; the system and the game win over it
    F=$FUNCNAME; card $F; M() { set_ $F "$1"; run $F roms/mame2010/dkong.zip mame2010; }
    M 'emulator mame shape = stretch\n'; M 'emulator mame shape = stretch\nmame2010 shape = keep\n'; M 'emulator mame shape = stretch\nmame2010 shape = auto\n'; M 'mame2010 shape = keep\nemulator mame shape = stretch\ndkong.zip shape = auto\n'; M 'emulator retroarch shape = stretch\n'; M 'emulator mame shape = auto\n'
    G="$(tr '\n' ',' < $W/$F/mame.args)"; [ "$G" = "dkong -nokeepaspect -nowindow,dkong -keepaspect,dkong,dkong,dkong,dkong," ] && ok "$F: MAME: $G" || bad "$F: MAME: $G"
    set_ $F 'emulator retroarch shape = stretch\nemulator mame shape = keep\n'; run $F roms_md/sonic.md md; cfg $F aspect_ratio_index 24 "RetroArch STRETCH"; run $F roms/1942.zip arcade; cfg $F aspect_ratio_index 24 "RetroArch STRETCH, another system"
    set_ $F 'emulator retroarch shape = stretch\nmd shape = auto\n'; run $F roms_md/sonic.md md; cfg $F aspect_ratio_index "" "AUTO for one system"
}
portlist() {   # ports that were installed before ES knew this: named in shapes.txt
    F=$FUNCNAME; card $F; for P in sdlpop ISSD other; do printf '#!/bin/sh\necho "%s:${PANDORYPOP_SCALE-none}:${ISSD_SCALE-none}" >> /media/usb0/port.args\n' $P > $W/$F/roms_pandory/scripts/$P.sh; done
    set_ $F 'ports shape = stretch\n'; for P in sdlpop ISSD other; do run $F roms_pandory/scripts/$P.sh ports; done; set_ $F 'ports shape = stretch\nsdlpop.sh shape = auto\nISSD.sh shape = keep\n'; for P in sdlpop ISSD; do run $F roms_pandory/scripts/$P.sh ports; done
    G="$(tr '\n' ',' < $W/$F/port.args)"; [ "$G" = "sdlpop:stretch:none,ISSD:none:stretch,other:none:none,sdlpop:none:none,ISSD:none:fit," ] && ok "$F: $G" || bad "$F: $G"
    A="$(run $F roms_pandory/scripts/ISSD.sh ports --options | grep '^can' | tr -s ' ')"; [ "$A" = "can shape:ISSD" ] && ok "$F: the menu offers it: $A" || bad "$F: menu: $A"
}
menu() {
    F=$FUNCNAME; card $F; A="$(run $F roms_md/sonic.md md --options | grep '^can')"; [ "$A" = "can shape:retroarch effect:retroarch continue:retroarch" ] && ok "$F: Mega Drive: $A" || bad "$F: Mega Drive: $A"
    A="$(run $F roms/mame2010/dkong.zip mame2010 --options | grep '^can' | tr -s ' ')"; [ "$A" = "can shape:mame" ] && ok "$F: MAME 2010: $A" || bad "$F: MAME 2010: $A"
    A="$(run $F pandory/es/games/retroarch/2048.core ports --options)"; [ "$A" = "engines " ] && ok "$F: 2048 has none" || bad "$F: 2048: $A"
    rm $W/$F/pandory/retroarch/retroarch; A="$(run $F roms_md/sonic.md md --options | grep '^can')"; [ -z "$A" ] && ok "$F: stock RetroArch has none" || bad "$F: stock: $A"
}
if [ $# -gt 2 ]; then shift 2; else shift $#; fi; T="${*:-shape shape2 shape3 effect tate continue_ continue2 continue3 continue4 continue5 badstate userstate builtin_ mame ports_ emulator_ portlist menu}"
# four at a time: every case runs some hundred ARM programs through qemu
N=0; for F in $T; do $F > $W/$F.res 2>&1 < /dev/null & N=$((N + 1)); [ $((N % ${JOBS:-4})) = 0 ] && wait; done; wait
for F in $T; do cat $W/$F.res; grep -q '^ok' $W/$F.res || echo "FAIL  $F: no result at all" | tee -a $W/$F.res; done; ! grep -q FAIL $W/*.res
