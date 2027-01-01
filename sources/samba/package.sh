#!/bin/bash
# package.sh: takes smbd, smbpasswd and only the libraries they need out of the Buildroot build -> dist/share (goes to pandory/es/share). Libraries the console has itself
# (glibc) are left out. Build: README.txt beside this file.
set -e
H=$(cd "$(dirname "$0")" && pwd); T=$H/build/target; D=$H/dist/share; X=/opt/pandorydx/existing_toolchain_gcc_6.3.1_linaro/bin/arm-linux-gnueabihf; BOX=/opt/pandorydx/ports/cfw/firmware/dx-1.4-jamma-k6392-20210720/root
rm -rf "$D"; mkdir -p "$D/lib" "$D/licenses"; cp -L "$T/usr/sbin/smbd" "$T/usr/bin/smbpasswd" "$D/"
where() { find "$T/usr/lib" "$T/lib" -name "$1" \( -type f -o -type l \) | head -n 1; }
TODO="$D/smbd $D/smbpasswd"; DONE=" "
# programs smbd starts itself
for P in samba-dcerpcd rpcd_classic; do F=$(find "$T/usr" -name "$P" -type f | head -n 1); [ -z "$F" ] || echo "also there: ${F#$T}"; done
while [ -n "$TODO" ]; do NEXT=""; for F in $TODO; do for N in $("$X-readelf" -d "$F" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p'); do
    case "$DONE" in *" $N "*) continue ;; esac; DONE="$DONE$N "
    case "$N" in libc.so.6|libm.so.6|libdl.so.2|libpthread.so.0|librt.so.1|libresolv.so.2|libnsl.so.1|libutil.so.1|ld-linux-armhf.so.3) continue ;; esac
    S=$(where "$N"); [ -n "$S" ] || { echo "missing library: $N (for ${F##*/})"; exit 1; }
    cp -L "$S" "$D/lib/$N"; NEXT="$NEXT $D/lib/$N"; done; done; TODO=$NEXT; done
chmod -R u+w "$D"; "$X-strip" "$D/smbd" "$D/smbpasswd" "$D"/lib/*; chmod 755 "$D/smbd" "$D/smbpasswd"
for P in samba4 gnutls nettle gmp libtasn1 libunistring popt zlib libxcrypt e2fsprogs; do F=$(ls -d "$H"/build/build/$P-[0-9]* "$H"/build/build/lib$P-[0-9]* 2>/dev/null | head -n 1); [ -n "$F" ] || continue; for L in COPYING LICENSE COPYING.LESSER COPYINGv3 NOTICE; do [ -f "$F/$L" ] && { cp "$F/$L" "$D/licenses/$P.txt"; break; }; done; done
echo "highest glibc: $(for F in "$D"/smbd "$D"/smbpasswd "$D"/lib/*; do "$X-readelf" -V "$F"; done | grep -o 'GLIBC_2\.[0-9]*' | sort -t. -k2 -n -u | tail -n 1) (the console has 2.26)"; echo "$(ls "$D/lib" | wc -l) libraries, $(du -sk "$D" | cut -f1) KB"
