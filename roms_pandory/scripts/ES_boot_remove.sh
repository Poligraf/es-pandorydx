#!/bin/sh
#ES-HIDE
# Pandory ES: undo "start at boot". Puts the card's original pandory executable (pandory.esbackup) back and removes the hook.
CARD=""
for C in $ES_CARD /media/usb0 /media/sdcard /mnt/sdcard /media/mmcblk1p1; do
    if [ -f "$C/pandory/pandory.esbackup" ]; then CARD="$C"; break; fi
done
[ -n "$CARD" ] || { echo "ERROR: no pandory/pandory.esbackup on the card: nothing to put back" >&2; exit 1; }
P="$CARD/pandory"; LOG="$P/es/boot-install.log"; mkdir -p "$P/es" 2>/dev/null
say() { echo "$*"; echo "$*" >> "$LOG"; }

# copy with cat (cp may be missing or different in the script environment), then busybox cp; true only when the copy is identical.
# What went wrong is written to the log.
copyfile() {   # <from> <to>
    rm -f "$2"
    cat "$1" > "$2" 2>> "$LOG"; RC1=$?
    if ! cmp -s "$1" "$2"; then
        say "   copy with cat: exit $RC1, size $(wc -c < "$2" 2>/dev/null) of $(wc -c < "$1" 2>/dev/null) bytes; trying busybox cp"
        rm -f "$2"; busybox cp "$1" "$2" 2>> "$LOG"; RC2=$?
        cmp -s "$1" "$2" || { say "   busybox cp: exit $RC2, size $(wc -c < "$2" 2>/dev/null) bytes"; return 1; }
    fi
    sync 2>/dev/null
    cmp -s "$1" "$2"
}
say "== $(date 2>/dev/null) remove, card $CARD"
[ -s "$P/pandory.esbackup" ] || { say "STOPPED: pandory.esbackup is empty"; exit 1; }
if cmp -s "$P/pandory.esbackup" "$P/pandory"; then
    say "pandory is the original already"
else
    copyfile "$P/pandory.esbackup" "$P/pandory.es-new.tmp" || { rm -f "$P/pandory.es-new.tmp"; say "STOPPED: could not copy the backup; nothing changed"; exit 1; }
    chmod 755 "$P/pandory.es-new.tmp"
    mv -f "$P/pandory.es-new.tmp" "$P/pandory"; sync 2>/dev/null
    cmp -s "$P/pandory.esbackup" "$P/pandory" || { say "COULD NOT RESTORE: copy pandory.esbackup over pandory on a computer"; exit 1; }
    say "original pandory put back"
fi
if [ -f "$P/boot.sh" ] && grep -q 'Pandory ES boot hook' "$P/boot.sh"; then
    rm -f "$P/boot.sh"
    if [ -f "$P/boot.sh.esbackup" ]; then mv "$P/boot.sh.esbackup" "$P/boot.sh"; say "your own boot.sh put back"; else say "boot.sh removed"; fi
fi
sync 2>/dev/null
say "DONE. The stock menu starts at boot again. (pandory.esbackup is kept.)"
