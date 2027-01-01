#!/bin/sh
# share.sh: the card as a network folder for a PC in the same network (Start menu of ES: NETWORK FOLDER). Samba, files in share/.
#   share.sh start   stdin: the password (ES makes it up and shows it)      share.sh stop
# /tmp/es-share/state, one line for the menu: OK <address> | ERROR <text> | OFF
# Safety: only with the name and password, only SMB3 and encrypted, only for computers of the own network, never over the internet; off when a game starts and
# when ES ends. Key files can not be seen. All settings and the password's check sum live in memory only.
ES_DIR="${ES_DIR:-$(cd "$(dirname "$0")" && pwd)}"; CARD="${CARD:-$(cd "$ES_DIR/../.." && pwd)}"; D="$ES_DIR/share"; R="${SHARE_RUN:-/tmp/es-share}"
DOORS="${SHARE_DOORS:-/sys/module/wifiguard/parameters/doors}"; umask 077; export LD_LIBRARY_PATH="$D/lib"
state() { echo "$*" > "$R/state.new" && mv "$R/state.new" "$R/state"; }
door() { [ -e "$DOORS" ] && echo "$1" > "$DOORS"; }      # the Wi-Fi firewall's; Ethernet has none
stop() {
    door 0
    [ -s "$R/smbd.pid" ] && read -r P < "$R/smbd.pid" && case "$P" in ""|*[!0-9]*|0|1) false ;; esac && { kill -- "-$P" 2>/dev/null || kill "$P" 2>/dev/null; N=0; while kill -0 "$P" 2>/dev/null && [ "$N" -lt 5 ]; do sleep 1; N=$((N + 1)); done; kill -9 "$P" 2>/dev/null; }
    killall smbd 2>/dev/null; rm -rf "${R:?}"
}
fail() { stop; mkdir -p "$R"; state "ERROR $*"; exit 1; }
case "$1" in
    stop) stop ;;
    start)
        stop; mkdir "$R" || exit 1; mkdir "$R/p"; IFS= read -r PW; exec < /dev/null
        [ "${#PW}" -ge 8 ] || fail "NO PASSWORD"
        # the address and network of the interface with the way out
        IF="$(route -n 2>/dev/null | awk '$1 == "0.0.0.0" { print $8; exit }')"; L="$(ifconfig "${IF:-none}" 2>/dev/null | grep 'inet addr')"
        IP="$(echo "$L" | sed -n 's/.*inet addr:\([0-9.]*\).*/\1/p')"; MASK="$(echo "$L" | sed -n 's/.*Mask:\([0-9.]*\).*/\1/p')"
        [ -n "$IP" ] && [ -n "$MASK" ] || fail "NO NETWORK: SWITCH ON WI-FI OR USB ETHERNET FIRST"
        cat > "$R/smb.conf" <<X
[global]
server role = standalone server
server string = arcade
workgroup = WORKGROUP
netbios name = ARCADE
dns hostname = arcade
name resolve order = bcast
hostname lookups = no
interfaces = $IP/$MASK
bind interfaces only = yes
hosts allow = $IP/$MASK
hosts deny = ALL
smb ports = 445
disable netbios = yes
server min protocol = SMB3_00
server smb encrypt = required
ntlm auth = ntlmv2-only
restrict anonymous = 2
map to guest = never
passdb backend = smbpasswd:$R/p/smbpasswd
username map = $R/map
private dir = $R/p
lock directory = $R/p
state directory = $R/p
cache directory = $R/p
pid directory = $R
ncalrpc dir = $R/p/rpc
log file = $R/log
max log size = 100
log level = 1
max smbd processes = 12
load printers = no
printcap name = /dev/null
disable spoolss = yes
dns proxy = no
use sendfile = no
[card]
path = $CARD
valid users = root
read only = no
follow symlinks = no
store dos attributes = no
map archive = no
ea support = no
veto files = /*.key/*.key.*/hostkey*/authorized_keys*/id_*/
X
        echo "root = arcade" > "$R/map"
        printf '%s\n%s\n' "$PW" "$PW" | "$D/smbpasswd" -c "$R/smb.conf" -a -s root > "$R/out" 2>&1 || fail "THE PASSWORD COULD NOT BE SET"
        PW=""
        "$D/smbd" -D -s "$R/smb.conf" >> "$R/out" 2>&1 || fail "THE SHARING PROGRAM DID NOT START"
        N=0; until awk '$4 == "0A" && $2 ~ /:01BD$/ { f = 1 } END { exit !f }' /proc/net/tcp; do N=$((N + 1)); [ "$N" -gt 10 ] && fail "THE SHARING PROGRAM DID NOT START"; sleep 1; done
        door 2; state "OK $IP" ;;
    *) echo "share.sh start | stop" >&2; exit 2 ;;
esac
