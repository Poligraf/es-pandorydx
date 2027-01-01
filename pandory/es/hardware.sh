# hardware.sh: read by ra.sh (". hardware.sh") before a game: what does this box have right now? Asked anew each time, no program is started.
#   HW_SCREENS  how many outputs say "connected"
#   HW_BIG      1 = the picture is larger than 640x480 (HDMI): drawing takes longer
#   HW_SELECT   1 = this box's Select buttons send I and 9 (not the 5 and 6 that its retroarch.cfg waits for)
# The file hardware.txt beside this one has the last word, for boxes this gets wrong: lines like HW_SELECT=1 or HW_SELECT=
# By ArcadeLaoban, shortened.
HW_SCREENS=0; HW_BIG=""; HW_SELECT=""
for HW_F in "${ES_DRM:-/sys/class/drm}"/card0-*/status; do
    HW_L=""; { read -r HW_L < "$HW_F"; } 2>/dev/null; [ "$HW_L" = connected ] && HW_SCREENS=$((HW_SCREENS + 1))
done
HW_L=""; { read -r HW_L < "${HW_MODE:-/tmp/drm_mode.cfg}"; } 2>/dev/null
HW_W="${HW_L%%x*}"; HW_H="${HW_L#*x}"; HW_H="${HW_H%%[!0-9]*}"
case "$HW_W:$HW_H" in *[!0-9:]*|:*|*:) ;; *) [ $((HW_W * HW_H)) -gt 307200 ] && HW_BIG=1 ;; esac
# the keys the cabinet's buttons can send: the last word of the list holds the keys 0 to 31; 5 and 6 are the bits 6 and 7, 9 is 10, I is 23
for HW_F in "${HW_INPUT:-/sys/class/input}"/event*/device/name; do
    HW_L=""; { read -r HW_L < "$HW_F"; } 2>/dev/null; [ "$HW_L" = gpio-keys ] || continue
    HW_L=""; { read -r HW_L < "${HW_F%name}capabilities/key"; } 2>/dev/null; HW_L="${HW_L% }"; HW_L="${HW_L##* }"
    case "$HW_L" in ""|*[!0-9a-f]*) ;; *) [ $((0x$HW_L & 0x800400)) = $((0x800400)) ] && [ $((0x$HW_L & 0xc0)) = 0 ] && HW_SELECT=1 ;; esac
done
HW_F="${ES_DIR:-$CARD/pandory/es}/hardware.txt"
if [ -s "$HW_F" ]; then
    while read -r HW_L || [ -n "$HW_L" ]; do
        HW_L="${HW_L%"$(printf '\r')"}"; case "$HW_L" in HW_SCREENS=[0-9]) HW_SCREENS="${HW_L#*=}" ;; HW_SELECT=|HW_SELECT=1) HW_SELECT="${HW_L#*=}" ;; HW_BIG=|HW_BIG=1) HW_BIG="${HW_L#*=}" ;; esac
    done < "$HW_F"
fi
