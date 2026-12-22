#!/bin/sh
#ES-HIDE
# Pandory ES: start at boot.  Run once from the stock menu (Scripts > ES_boot_install).  Undo: Scripts > ES_boot_remove.
# Order: 1 back up the card's pandory executable as pandory/pandory.esbackup and check the copy, 2 only then replace it with
# pandory/pandory.es-boot (the same launcher plus a hook that runs pandory/boot.sh once per boot), 3 write boot.sh.
# Any failed step stops here; nothing is replaced before the backup is verified.  Log: pandory/es/boot-install.log
CARD=""
for C in $ES_CARD /media/usb0 /media/sdcard /mnt/sdcard /media/mmcblk1p1; do
    if [ -f "$C/pandory/pandory.es-boot" ]; then CARD="$C"; break; fi
done
[ -n "$CARD" ] || { echo "ERROR: pandory/pandory.es-boot not found on the card" >&2; exit 1; }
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
stop() { say "STOPPED: $*"; say "Nothing was replaced."; exit 1; }
say "== $(date 2>/dev/null) install, card $CARD"
[ -x "$P/es/es" ] && [ -f "$CARD/roms_pandory/scripts/EmulationStation.sh" ] || stop "Pandory ES is not installed on this card (pandory/es/es)"
[ -s "$P/pandory" ] || stop "pandory/pandory not found"
[ -s "$P/pandory.es-boot" ] || stop "pandory/pandory.es-boot is empty"
say "   card: $(df -k "$P" 2>&1 | tail -n 1)"
FREE="$(df -k "$P" 2>/dev/null | tail -n 1 | awk '{print $4}')"; NEED=$(( ($(wc -c < "$P/pandory") + $(wc -c < "$P/pandory.es-boot")) / 1024 + 64 ))
case "$FREE" in ""|*[!0-9]*) say "   free space: unknown" ;; *) say "   free space: $FREE KB, needed about $NEED KB"; [ "$FREE" -ge "$NEED" ] || stop "the card has only $FREE KB free, about $NEED KB are needed" ;; esac

# 1. backup of the card's own executable
if [ -s "$P/pandory.esbackup" ]; then
    cmp -s "$P/pandory.esbackup" "$P/pandory.es-boot" && stop "pandory.esbackup is the boot version itself: put the original pandory file back first"
    say "1. backup pandory.esbackup exists already: kept, not touched"
else
    cmp -s "$P/pandory" "$P/pandory.es-boot" && stop "pandory/pandory already is the boot version and there is no pandory.esbackup: put the original pandory file back first"
    copyfile "$P/pandory" "$P/pandory.esbackup.tmp" || { rm -f "$P/pandory.esbackup.tmp"; stop "could not make a correct backup copy of pandory (details above; log: pandory/es/boot-install.log)"; }
    mv "$P/pandory.esbackup.tmp" "$P/pandory.esbackup" && sync 2>/dev/null
    cmp -s "$P/pandory" "$P/pandory.esbackup" || stop "the backup pandory.esbackup could not be verified"
    say "1. backup made and verified: pandory.esbackup ($(wc -c < "$P/pandory.esbackup") bytes)"
fi

# an older boot.sh of the user is kept too
if [ -f "$P/boot.sh" ] && ! grep -q 'Pandory ES boot hook' "$P/boot.sh"; then
    if [ -f "$P/boot.sh.esbackup" ]; then say "   boot.sh.esbackup exists already: kept"
    else copyfile "$P/boot.sh" "$P/boot.sh.esbackup" || stop "could not back up the existing boot.sh"
         say "   your own boot.sh was saved as boot.sh.esbackup"; fi
fi

# 2. replace the executable (copy beside it, check, then rename over it)
if cmp -s "$P/pandory" "$P/pandory.es-boot"; then
    say "2. pandory is the boot version already"
else
    copyfile "$P/pandory.es-boot" "$P/pandory.es-new.tmp" || { rm -f "$P/pandory.es-new.tmp"; stop "could not copy the boot version"; }
    chmod 755 "$P/pandory.es-new.tmp"
    mv -f "$P/pandory.es-new.tmp" "$P/pandory"; sync 2>/dev/null
    if ! cmp -s "$P/pandory.es-boot" "$P/pandory"; then
        say "WARNING: the new pandory did not verify: putting the original back"
        copyfile "$P/pandory.esbackup" "$P/pandory"; chmod 755 "$P/pandory"
        cmp -s "$P/pandory.esbackup" "$P/pandory" && stop "restored the original pandory" || { say "COULD NOT RESTORE: copy pandory.esbackup over pandory on a computer"; exit 1; }
    fi
    say "2. pandory replaced by the boot version"
fi
chmod 755 "$P/pandory" 2>/dev/null

# 3. the hook script
cat > "$P/boot.sh" <<'EOF'
#!/bin/bash
# Pandory ES boot hook (written by ES_boot_install.sh; ES_boot_remove.sh takes it out again).
# Runs once per boot before the stock menu, in the folder pandory/.  Start > Quit in ES goes on to the stock menu.
# To boot into the stock menu again: delete this file, or create an empty file pandory/es/noboot.
[ -f es/noboot ] && exit 0
S="$(pwd)/../roms_pandory/scripts/EmulationStation.sh"
[ -f "$S" ] && sh "$S"
exit 0
EOF
chmod 755 "$P/boot.sh"; sync 2>/dev/null
say "3. boot.sh written"
say "DONE. Restart the console: Pandory ES starts at boot."
say "Undo: Scripts > ES_boot_remove, or on a computer rename pandory.esbackup to pandory and delete boot.sh."
