#!/bin/sh
# Builds the front end's es_systems.cfg.   usage: sh mksystems.sh <es dir> <card folder> > es_systems.cfg
# Sources: <es dir>/systems.txt, plus header lines at the top of any roms_pandory/scripts/*.sh:
#   #ES-SYSTEM: name ; Full name ; folder ; extensions ; how to start ; options     adds a system (a line in systems.txt with the same name wins)
#   #ES-NAME: Title shown in the Ports list        #ES-HIDE   keep this script out of the Ports list (scripts with #ES-SYSTEM are hidden automatically)
# Also writes <es dir>/systems.merged (what launch.sh reads) and <es dir>/home/.emulationstation/names_auto.txt.
ESD="$1"; CARD="$2"
SCR="$CARD/roms_pandory/scripts"
MERGED="$ESD/systems.merged"
# This part starts as few programs as possible: each costs the box several thousandths of a second.
NL="
"; TAB="$(printf '\t')"
trim() { T="$1"; while :; do case "$T" in " "*|"$TAB"*) T="${T#?}" ;; *" "|*"$TAB"|*"$CR") T="${T%?}" ;; *) return ;; esac; done; }
CR="$(printf '\r')"
HDR="$(grep -H '^#ES-' "$SCR"/*.sh 2>/dev/null)"          # every header line of every script: "path:#ES-..."
NAMES="$NL"                                                # the names systems.txt has
while IFS= read -r L; do case "$L" in *";"*) trim "${L%%;*}"; NAMES="$NAMES$T$NL" ;; esac; done < "$ESD/systems.txt"
{ cat "$ESD/systems.txt"
  while IFS= read -r L; do
      case "$L" in *":#ES-SYSTEM:"*) ;; *) continue ;; esac
      L="${L#*:#ES-SYSTEM:}"; while :; do case "$L" in " "*|"$TAB"*) L="${L#?}" ;; *) break ;; esac; done
      trim "${L%%;*}"
      case "$NAMES" in *"$NL$T$NL"*) ;; *) printf '%s\n' "$L" ;; esac
  done <<EOF
$HDR
EOF
} > "$MERGED.new" && mv "$MERGED.new" "$MERGED"
# Hypseus: one entry per game folder that has a framefile <folder>/<NAME>.txt  (pandory/hypseus/singe/*, pandory/hypseus/vldp/*,
# and RetroPie-style roms_pandory/daphne/*.daphne).  The entry is a small file NAME.daphne holding the folder.
HY="$CARD/pandory/hypseus"; GD="$ESD/games/hypseus"
[ -d "$GD" ] || mkdir -p "$GD"
rm -f "$GD"/*.hyp "$GD"/*.daphne
GAMES=""
for D in "$HY"/singe/*/ "$HY"/vldp/*/ "$CARD"/roms_pandory/daphne/*.daphne/; do
    [ -d "$D" ] || continue; D="${D%/}"; N="${D##*/}"; N="${N%.daphne}"
    [ -f "$D/$N.txt" ] && printf '%s\n' "$D" > "$GD/$N.daphne" && GAMES="$GAMES$N$NL"
done
HIDE=""
# a Scripts launcher with the name of a Hypseus game would list that game twice (Ports and Laserdisc)
if [ -n "$GAMES" ] && grep -q '^ *hypseus *;' "$MERGED"; then
    HIDE="$({ printf '%s' "$GAMES"; echo "//"; for F in "$SCR"/*.sh; do [ -f "$F" ] && echo "${F##*/}"; done; } | awk '
        $0 == "//" { list = 1; next }
        !list { game[tolower($0)] = 1; next }
        { n = $0; sub(/[.]sh$/, "", n); if (tolower(n) in game) printf ",%s", $0 }')"
fi
[ -d "$ESD/home/.emulationstation" ] || mkdir -p "$ESD/home/.emulationstation" 2>/dev/null
LASTN=""; LASTH=""
while IFS= read -r L; do
    case "$L" in *":#ES-"*) ;; *) continue ;; esac
    F="${L%%:#ES-*}"; B="${F##*/}"; L="${L#"$F":}"
    case "$L" in
        "#ES-HIDE"*|"#ES-SYSTEM:"*)   # a script that defines a system is a launcher, not a game
            [ "$B" = "$LASTH" ] || HIDE="$HIDE,$B"; LASTH="$B" ;;
        "#ES-NAME:"*)
            [ "$B" = "$LASTN" ] && continue; LASTN="$B"
            trim "${L#"#ES-NAME:"}"; [ -n "$T" ] && printf '%s\t%s\n' "${B%.sh}" "$T" ;;
    esac
done > "$ESD/home/.emulationstation/names_auto.txt" <<EOF
$HDR
EOF
# Written for old BusyBox awk too: no \t inside regular expressions, no "&" in replacement strings, no ternary inside a concatenation.
# Tabs and carriage returns in the list are turned into spaces first.
tr '\t\r' '  ' < "$MERGED" | awk -F';' -v card="$CARD" -v esd="$ESD" -v hide="$HIDE" '
function trim(s) {
    while (substr(s, 1, 1) == " ") s = substr(s, 2)
    while (length(s) > 0 && substr(s, length(s), 1) == " ") s = substr(s, 1, length(s) - 1)
    return s
}
function esc(s,   r, c, i) {
    r = ""
    for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (c == "&") r = r "&amp;"
        else if (c == "<") r = r "&lt;"
        else if (c == ">") r = r "&gt;"
        else r = r c
    }
    return r
}
BEGIN { print "<?xml version=\"1.0\"?>"; print "<systemList>" }
{
    line = trim($0)
    if (line == "" || substr(line, 1, 1) == "#") next
    name = trim($1); full = trim($2); dir = trim($3); ext = trim($4); opts = trim($6)
    if (name == "" || dir == "") next
    n = split(ext, e, " "); exts = ""
    for (i = 1; i <= n; i++) {
        if (i > 1) exts = exts " "
        exts = exts e[i] " " toupper(e[i])
    }
    plat = ""; zc = ""; skip = ""; th = "default"; vid = ""; into = ""
    m = split(opts, o, " ")
    for (i = 1; i <= m; i++) {
        if (substr(o[i], 1, 9) == "platform=") plat = substr(o[i], 10)
        else if (substr(o[i], 1, 9) == "zipclass=") zc = substr(o[i], 10)
        else if (substr(o[i], 1, 5) == "skip=") skip = substr(o[i], 6)
        else if (substr(o[i], 1, 6) == "theme=") th = substr(o[i], 7)
        else if (substr(o[i], 1, 7) == "videos=") vid = substr(o[i], 8)
        else if (substr(o[i], 1, 5) == "into=") into = substr(o[i], 6)
    }
    if (dir == "roms_pandory/scripts" && hide != "") skip = skip hide
    if (substr(dir, 1, 3) == "es/") p = esd "/" substr(dir, 4)
    else p = card "/" dir
    body = "\t\t<path>" esc(p) "</path>\n\t\t<extension>" esc(exts) "</extension>\n"
    if (zc != "") body = body "\t\t<zipclass>" esc(zc) "</zipclass>\n"
    if (skip != "") body = body "\t\t<skip>" esc(skip) "</skip>\n"
    if (vid != "") body = body "\t\t<videos>" esc(vid) "</videos>\n"
    k++
    nm[k] = name; to[k] = into; dirs[k] = body
    head[k] = "\t\t<name>" esc(name) "</name>\n\t\t<fullname>" esc(full) "</fullname>\n"
    tail[k] = "\t\t<command>sh \"$ES_DIR/launch.sh\" %ROM% %SYSTEM%</command>\n"
    if (plat != "") tail[k] = tail[k] "\t\t<platform>" esc(plat) "</platform>\n"
    tail[k] = tail[k] "\t\t<theme>" esc(th) "</theme>\n"
    if (into == "") own[name] = 1
}
END {
    for (i = 1; i <= k; i++) {
        if (to[i] != "" && own[to[i]]) continue
        printf "\t<system>\n%s%s%s", head[i], dirs[i], tail[i]
        for (j = 1; j <= k; j++)
            if (to[j] == nm[i] && to[j] != "")
                printf "\t\t<also name=\"%s\">\n%s\t\t</also>\n", nm[j], dirs[j]
        print "\t</system>"
    }
    print "</systemList>"
}'
