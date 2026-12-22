#!/bin/sh
# Used by launch.sh: pandory.xml on stdin, on stdout a copy that turns every RetroArch game by $1 (video_rotation 1 or 3).
# Per-game and per-emulator screen settings are taken out of the copy, because they would win over the general ones.
# aspectRatio 0 = 4:3, the whole screen; allowRotate true keeps the game's own orientation and adds the rotation to it.
ROT="$1"
NAMES='rotate\|rotateMode\|allowRotation\|allowRotate\|aspectRatio\|forceWidth\|forceHeight\|customRatio\|integerScale'
ADD="<setting name=\"allowRotation\" value=\"true\"/><setting name=\"rotate\" value=\"$ROT\"/><setting name=\"rotateMode\" value=\"4:3\"/><setting name=\"allowRotate\" value=\"true\"/><setting name=\"aspectRatio\" value=\"0\"/>"
tr -d '\r' | sed \
    -e "/<setting[[:space:]]*name=\"\($NAMES\)\"/d" \
    -e "/<\(rom\|emulator\)[[:space:]]/s/[[:space:]]\($NAMES\)=\"[^\"]*\"//g" \
    -e "s|<system>|<system>$ADD|"
