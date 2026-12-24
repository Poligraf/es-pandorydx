#!/bin/sh
# Builds the front end's es_systems.cfg.   usage: sh mksystems.sh <es dir> <card folder> > es_systems.cfg
# Sources: <es dir>/systems.txt, plus header lines at the top of any roms_pandory/scripts/*.sh:
#   #ES-SYSTEM: name ; Full name ; folder ; extensions ; how to start ; options     adds a system (a line in systems.txt with the same name wins)
#   #ES-NAME: Title shown in the Ports list        #ES-HIDE   keep this script out of the Ports list (scripts with #ES-SYSTEM are hidden automatically)
# Also writes <es dir>/systems.merged (what launch.sh reads) and <es dir>/home/.emulationstation/names_auto.txt.
ESD="$1"; CARD="$2"
SCR="$CARD/roms_pandory/scripts"
MERGED="$ESD/systems.merged"
{ cat "$ESD/systems.txt"
  for F in "$SCR"/*.sh; do
      [ -f "$F" ] || continue
      sed -n 's/^#ES-SYSTEM:[ \t]*//p' "$F" | while IFS= read -r L; do
          N="$(echo "${L%%;*}" | sed 's/^ *//; s/ *$//')"
          grep -q "^[ ]*$N[ ]*;" "$ESD/systems.txt" || echo "$L"
      done
  done; } > "$MERGED"
# Hypseus: one entry per game folder that has a framefile <folder>/<NAME>.txt  (pandory/hypseus/singe/*, pandory/hypseus/vldp/*,
# and RetroPie-style roms_pandory/daphne/*.daphne).  The entry is a small file NAME.daphne holding the folder; rebuilt at every start.
HY="$CARD/pandory/hypseus"; GD="$ESD/games/hypseus"
mkdir -p "$GD"
for F in "$GD"/*.hyp "$GD"/*.daphne; do [ -f "$F" ] && rm -f "$F"; done
for D in "$HY"/singe/*/ "$HY"/vldp/*/ "$CARD"/roms_pandory/daphne/*.daphne/; do
    [ -d "$D" ] || continue; D="${D%/}"; N="$(basename "$D")"; N="${N%.daphne}"
    [ -f "$D/$N.txt" ] && printf '%s\n' "$D" > "$GD/$N.daphne"
done
HIDE=""
# a Scripts launcher with the name of a Hypseus game would list that game twice (Ports and Laserdisc)
if grep -q '^ *hypseus *;' "$MERGED"; then
    for F in "$SCR"/*.sh; do
        [ -f "$F" ] || continue; B="$(basename "$F")"; LB="$(echo "${B%.sh}" | tr 'A-Z' 'a-z')"
        for G in "$GD"/*.daphne; do
            [ -f "$G" ] || continue; N="$(basename "$G" .daphne | tr 'A-Z' 'a-z')"
            [ "$N" = "$LB" ] && HIDE="$HIDE,$B"
        done
    done
fi
mkdir -p "$ESD/home/.emulationstation" 2>/dev/null
: > "$ESD/home/.emulationstation/names_auto.txt"
for F in "$SCR"/*.sh; do
    [ -f "$F" ] || continue
    B="$(basename "$F")"
    grep -q '^#ES-HIDE\|^#ES-SYSTEM:' "$F" && HIDE="$HIDE,$B"   # a script that defines a system is a launcher, not a game
    T="$(sed -n 's/^#ES-NAME:[ \t]*//p' "$F" | head -n 1 | sed 's/[ \t\r]*$//')"
    [ -n "$T" ] && printf '%s\t%s\n' "${B%.sh}" "$T" >> "$ESD/home/.emulationstation/names_auto.txt"
done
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
