#!/bin/sh
#ES-NAME: Commander Genius
# Commander Genius (Commander Keen) launcher for Pandory DX. Lives in <card>/roms_pandory/scripts/;
# the program is in <card>/pandory/cgenius/. Put your Keen games in <card>/pandory/cgenius/games/.
BIN_NAME="CGeniusExe"
GAME_DIR=""
for DIR in \
    "/media/usb0/pandory/cgenius" \
    "/media/sdcard/pandory/cgenius" \
    "/mnt/sdcard/pandory/cgenius" \
    "/media/mmcblk1p1/pandory/cgenius"
do
    if [ -x "${DIR}/${BIN_NAME}" ]; then GAME_DIR="$DIR"; break; fi
done
if [ -z "$GAME_DIR" ]; then
# no pandory/cgenius: the first package (pandory/CGenius-package), started the way it was then
PACKAGE_REL="pandory/CGenius-package"

# Check locations in this order (first the card this script sits on).
for MOUNT in \
    "$(cd "$(dirname "$0")/../.." 2>/dev/null && pwd)" \
    "/media/usb0" \
    "/media/sdcard" \
    "/mnt/sdcard" \
    "/media/mmcblk1p1"
do
    if [ -d "$MOUNT/$PACKAGE_REL" ]; then
        BUNDLE_DIR="$MOUNT/$PACKAGE_REL"
        break
    fi
done

# Stop if the package was not found.
if [ -z "${BUNDLE_DIR:-}" ]; then
    echo "ERROR: Commander Genius not found: no pandory/cgenius/CGeniusExe on the card, and no first package either." >&2
    echo "Checked:" >&2
    echo "  /media/usb0/$PACKAGE_REL" >&2
    echo "  /media/sdcard/$PACKAGE_REL" >&2
    echo "  /mnt/sdcard/$PACKAGE_REL" >&2
    echo "  /media/mmcblk1p1/$PACKAGE_REL" >&2
    exit 1
fi

LOADER="$BUNDLE_DIR/patchelf/ld-linux-armhf.so.3"
LIB_PATH="$BUNDLE_DIR/libs:$BUNDLE_DIR/patchelf"

# Private HOME for CGenius.
case "$1" in *.cg) if [ ! -f "$1" ]; then echo "no such game stub: $1 - starting the CG launcher instead" >&2; shift; else G="$(sed -n 1p "$1")"; shift; set -- "dir=games/$G" "$@"; cd "$BUNDLE_DIR" || exit 1; fi ;; esac

GAME_HOME="$BUNDLE_DIR/home"
mkdir -p "$GAME_HOME"

# Verify required files.
if [ ! -x "$LOADER" ]; then
    echo "ERROR: Bundled loader not found or not executable:" >&2
    echo "$LOADER" >&2
    exit 1
fi

if [ ! -x "$BUNDLE_DIR/CGeniusExe" ]; then
    echo "ERROR: CGeniusExe not found or not executable:" >&2
    echo "$BUNDLE_DIR/CGeniusExe" >&2
    exit 1
fi

# IMPORTANT:
#
# HOME is assigned only to this single child process using env.
# Therefore it does NOT overwrite HOME in the parent launcher
# environment and should not interfere with the RetroArch launcher
# after CGenius exits.
env \
  HOME="$GAME_HOME" \
  SDL_VIDEODRIVER=kmsdrm \
  SDL_KMSDRM_DEVICE_INDEX=0 \
  "$LOADER" \
    --library-path "$LIB_PATH" \
    --preload "/usr/lib/libgbm.so.1:/usr/lib/libdrm.so.2" \
    "$BUNDLE_DIR/CGeniusExe" "$@"

EXIT_CODE=$?

# Cleanup this script's variables.
unset GAME_HOME
unset LIB_PATH
unset LOADER

exit "$EXIT_CODE"
exit
fi
cd "$GAME_DIR" || exit 1
mkdir -p games
LOG="${GAME_DIR}/cgenius.log"
[ -e "${GAME_DIR}/nolog" ] && LOG=/dev/null
for GOV in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
    echo performance > "$GOV" 2>/dev/null
done
echo "governor: $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null)" > "$LOG"
echo "stack limit: $(ulimit -s), $(grep -E 'MemFree' /proc/meminfo 2>/dev/null | head -1)" >> "$LOG"
echo "games: $(ls games 2>/dev/null | tr '\n' ' ')" >> "$LOG"
# Sound: the stock sound setup, then the stock card ("default" can be busy).
[ -x /usr/bin/av_config_hp.sh ] && /usr/bin/av_config_hp.sh --set-playback internal >/dev/null 2>&1
amixer cset name='Playback Path' 'HP' >/dev/null 2>&1
AUDIODEV=internal; export AUDIODEV
HOLD=""
for P in $(fuser /dev/snd/pcmC*p 2>/dev/null); do
    case "$P" in *[!0-9]*) continue ;; esac
    HOLD="$HOLD $P($(cat /proc/$P/comm 2>/dev/null))"
done
echo "audio: /tmp/alsa_device.cfg = $(cat /tmp/alsa_device.cfg 2>/dev/null), AUDIODEV=$AUDIODEV, card held by:${HOLD:- nobody}" >> "$LOG"
echo "volume: mixer at $(amixer cget name='Master Playback Volume' 2>/dev/null | sed -n 's/.*: values=//p')" >> "$LOG"
# CG_SCALE=integer|fit|stretch : how the picture fills the screen (default: integer, from the Display menu)
# CG_PROFILE=1 logs frame timing every 120 frames.
# libs/ holds SDL2_image for the Pandora Box DX 1.1 (board K6216), which does not have it. The box's own libraries come first, so every other box uses its own.
HOME="$GAME_DIR" \
LD_LIBRARY_PATH="${LD_LIBRARY_PATH:+$LD_LIBRARY_PATH:}/lib:/usr/lib:$GAME_DIR/libs" \
CG_PROFILE=1 \
    ./"$BIN_NAME" >> "$LOG" 2>&1
EXIT_CODE=$?
echo "${BIN_NAME} exit code: $EXIT_CODE (128 + n: killed by signal n)" >> "$LOG"
exit "$EXIT_CODE"
