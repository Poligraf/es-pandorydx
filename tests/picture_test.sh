#!/bin/bash
# picture_test.sh WORKDIR [ES_DIR [CASE ...]]: PICTURE SHAPE, PICTURE EFFECT, CONTINUE LAST GAME and the built-in games. Runs the real launch.sh, ra.sh and
# RetroArch wrapper with the console's own shell and tools (as cores_test.sh). RetroArch is a stand-in that keeps its arguments and settings and
# saves / loads "states" the way the real one does. ES_DIR = another pandory/es, e.g. an older one or one broken on purpose, which must FAIL here.
ROOT=${BOXROOT:-/opt/pandorydx/ports/cfw/firmware/dx-1.4-jamma-k6392-20210720/root}; HERE=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$1" || exit 1; W=$(cd "$1" && pwd); E=${2:-$HERE/pandory/es}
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
spaces() {   # a file name that starts with a space: what GAME OPTIONS saved for it counts (the menu writes the name as it is)
    F=$FUNCNAME; card $F; echo x > "$W/$F/roms_md/ sor.md"
    set_ $F ' sor.md shape = stretch\n sor.md core = picodrive\n'; run $F "roms_md/ sor.md" md; cfg $F aspect_ratio_index 24 "name with a leading space: STRETCH"
    grep -q '^picodrive ' $W/$F/story && ok "$F: its chosen core" || bad "$F: its chosen core: $(cat $W/$F/story)"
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
free() {   # FREE PLAY in RetroArch: Start as coin and the game's own option
    F=$FUNCNAME; card $F; R=$W/$F/pandory/retroarch; : > $R/redirect.log; printf 'fbalpha2012_dipswitch_old_Free_play = "Off"\nfbalpha2012_dipswitch_old_Lives = "3"\n' > $R/pandory-options.cfg; echo fbalpha2012_dipswitch_old_Free_play > $R/freeplay.done; echo z > $W/$F/roms/old.zip
    sed -i 's/^#!.*/&\necho "$PANDORY_AUTOCREDIT" >> \/media\/usb0\/credit/' $R/retroarch
    opt() { V="$(sed -n "s/^fbalpha2012_dipswitch_$1_Free_play = //p" $R/pandory-options.cfg)"; C="$(tail -n 1 $W/$F/credit)"; [ "$V" = "\"$2\"" ] && [ "$C" = $3 ] && ok "$F: $4: option $V, Start is a coin: $C" || bad "$F: $4: option $V (expected $2), Start is a coin: $C (expected $3)"; }
    A='arcade core = fbalpha2012\n'; g() { set_ $F "$A$1"; run $F roms/$2.zip arcade; }
    g '' 1942; opt 1942 On 1 "nothing set: free play"; g '1942.zip freeplay = off\n' 1942; opt 1942 Off 0 "OFF for the game"; g '1942.zip freeplay = off\n' 1942; opt 1942 Off 0 "OFF a second time"
    g '' 1942; opt 1942 On 1 "ON again"; [ -s $R/freeplay.off ] && bad "$F: freeplay.off not empty" || ok "$F: nothing is left noted"
    g '' old; opt old Off 1 "the player's own choice stays"; g 'arcade freeplay = off\n' old; g '' old; opt old Off 1 "... also after OFF and ON"
    g 'arcade freeplay = off\n1942.zip freeplay = auto\n' 1942; opt 1942 On 1 "ON for one game of an OFF system"; g 'emulator retroarch freeplay = off\n' 1942; opt 1942 Off 0 "OFF for the whole emulator"; g 'emulator mame freeplay = off\n' 1942; opt 1942 On 1 "another emulator's OFF"
    grep -q 'Lives = "3"' $R/pandory-options.cfg && ok "$F: other options are not touched" || bad "$F: other options"
    set_ $F 'emulator retroarch freeplay = off\n'; run $F roms_md/sonic.md md; [ "$(tail -n 1 $W/$F/credit)" = 0 ] && ok "$F: a console game as before" || bad "$F: console"
    rm $R/freeplay.done; printf '' > $R/pandory-options.cfg; echo > $R/pandory-options.cfg; g 'arcade freeplay = off\n' 1942; opt 1942 Off 0 "OFF at the very first start"; g '' 1942; opt 1942 On 1 "and ON later"
}
free2() {   # MAME 2010 and a launcher that says #ES-FREEPLAY (Geolith)
    F=$FUNCNAME; card $F; mkdir -p $W/$F/pandory/mame/ctrlr $W/$F/roms_pandory/neogeo_neo $W/$F/pandory/es/home/.emulationstation; cp ${MAMECFG:-/opt/pandorydx/ports/mame0139/src/pandory/package/pandory.cfg} $W/$F/pandory/mame/ctrlr/pandory.cfg; echo n > $W/$F/roms_pandory/neogeo_neo/g.neo
    printf '#!/bin/sh\necho "$*" >> /media/usb0/mame.args\ncp /tmp/es_launch/ctrlr/* /media/usb0/x/ 2>/dev/null\n' > $W/$F/roms_pandory/scripts/mame.sh
    printf '#!/bin/sh\n#ES-EMULATOR: geolith\n#ES-FREEPLAY: GEOLITH_FREEPLAY\necho "${GEOLITH_FREEPLAY-none}" >> /media/usb0/geo.args\n' > $W/$F/roms_pandory/scripts/geolith.sh
    m() { set_ $F "$1"; rm -f $W/$F/x/*.cfg; run $F roms/mame2010/dkong.zip mame2010; }; coin() { python3 -c "import re,sys;print(' '.join(sum((re.search('\"%s\">.*?standard\">(.*?)<'%p,open(sys.argv[1]).read(),re.S).group(1).split() for p in sys.argv[2:]),[])))" "$@" 2>&1 | tail -n 1; }
    m ''; [ "$(tail -n 1 $W/$F/mame.args)" = dkong ] && ok "$F: MAME ON: nothing added" || bad "$F: MAME ON: $(tail -n 1 $W/$F/mame.args)"
    m 'dkong.zip freeplay = off\n'; G="$(tail -n 1 $W/$F/mame.args)"; C="$(coin $W/$F/x/coin.cfg COIN1 COIN2 START1 START2)"; [ "$G" = "dkong -ctrlrpath /tmp/es_launch/ctrlr -ctrlr coin" ] && [ "$C" = "KEYCODE_I OR KEYCODE_5 KEYCODE_9 OR KEYCODE_6 KEYCODE_1 KEYCODE_2" ] && ok "$F: MAME OFF: $G, $C" || bad "$F: MAME OFF: $G, $C"
    [ "$(diff $W/$F/pandory/mame/ctrlr/pandory.cfg $W/$F/x/coin.cfg | grep -c '^>')" = 2 ] && ok "$F: only the two coin lines differ" || bad "$F: more than the coins differs"
    echo '<string name="Tate.mame2010.dkong.zip" value="cw" />' > $W/$F/pandory/es/home/.emulationstation/es_settings.cfg; m 'emulator mame freeplay = off\n'; G="$(tail -n 1 $W/$F/mame.args)"; C="$(coin $W/$F/x/tate.cfg COIN1 P1_JOYSTICK_UP)"; case "$G" in "dkong -ror -ctrlrpath /tmp/es_launch/ctrlr -ctrlr tate") [ "${C% KEYCODE*}" = "KEYCODE_I OR KEYCODE_5" ] && ok "$F: MAME OFF + TATE: $G, $C" || bad "$F: TATE: $C" ;; *) bad "$F: TATE: $G" ;; esac
    for X in '' 'g.neo freeplay = off\n' 'emulator geolith freeplay = off\n' 'emulator geolith freeplay = off\ng.neo freeplay = auto\n'; do set_ $F "geolith = geolith\\n$X"; GEOLITH_FREEPLAY=left run $F roms_pandory/neogeo_neo/g.neo geolith; done; G="$(tr '\n' ',' < $W/$F/geo.args)"; [ "$G" = none,0,0,none, ] && ok "$F: Geolith: $G" || bad "$F: Geolith: $G"
    A="$(run $F roms_pandory/neogeo_neo/g.neo geolith --options | grep '^can')"; case "$A" in *freeplay:geolith*) ok "$F: the menu offers it: $A" ;; *) bad "$F: menu: $A" ;; esac
    A="$(run $F roms/1942.zip arcade --options | grep '^can')"; case "$A" in *freeplay:retroarch*) ok "$F: the menu offers it: $A" ;; *) bad "$F: menu: $A" ;; esac
}
menu() {
    F=$FUNCNAME; card $F; A="$(run $F roms_md/sonic.md md --options | grep '^can')"; [ "$A" = "can shape:retroarch effect:retroarch continue:retroarch" ] && ok "$F: Mega Drive: $A" || bad "$F: Mega Drive: $A"
    A="$(run $F roms/mame2010/dkong.zip mame2010 --options | grep '^can' | tr -s ' ')"; [ "$A" = "can shape:mame freeplay:mame" ] && ok "$F: MAME 2010: $A" || bad "$F: MAME 2010: $A"
    A="$(run $F pandory/es/games/retroarch/2048.core ports --options)"; [ "$A" = "engines " ] && ok "$F: 2048 has none" || bad "$F: 2048: $A"
    rm $W/$F/pandory/retroarch/retroarch; A="$(run $F roms_md/sonic.md md --options | grep '^can')"; [ -z "$A" ] && ok "$F: stock RetroArch has none" || bad "$F: stock: $A"
}
if [ $# -gt 2 ]; then shift 2; else shift $#; fi; T="${*:-shape shape2 shape3 spaces effect tate continue_ continue2 continue3 continue4 badstate userstate builtin_ mame ports_ emulator_ portlist free free2 menu}"
# four at a time: every case runs some hundred ARM programs through qemu
N=0; for F in $T; do $F > $W/$F.res 2>&1 < /dev/null & N=$((N + 1)); [ $((N % ${JOBS:-4})) = 0 ] && wait; done; wait
for F in $T; do cat $W/$F.res; grep -q '^ok' $W/$F.res || echo "FAIL  $F: no result at all" | tee -a $W/$F.res; done; for F in $T; do grep -q "^ok" $W/$F.res || { echo "FAIL  $F: no result"; exit 1; }; done; ! grep -q FAIL $W/*.res
