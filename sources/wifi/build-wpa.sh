#!/bin/bash
# build-wpa.sh: wpa_supplicant 2.12.2 (wpa.config: only WPA2 with AES) with libnl 3.11.0 and ES's own OpenSSL, for the box. Output: out/wpa_supplicant
set -e
H=$(cd "$(dirname "$0")" && pwd); B=$H/build; T=${PANDORY_SDK:-/opt/pandorydx}/existing_toolchain_gcc_6.3.1_linaro/bin/arm-linux-gnueabihf; O=${SSL:-/opt/pandorydx/ports/es/build/deps/prefix}
F="-O2 -mcpu=cortex-a7 -mfpu=neon-vfpv4 -mfloat-abi=hard -fstack-protector-strong -D_FORTIFY_SOURCE=2 -fPIE"
[ -d "$B/hostap" ] || git clone -q --depth 1 --branch hostap_2_12_2 https://w1.fi/hostap.git "$B/hostap"
if [ ! -f "$B/nl/lib/libnl-genl-3.a" ]; then
    [ -s "$B/libnl.tar.gz" ] || curl -sfL -o "$B/libnl.tar.gz" https://github.com/thom311/libnl/releases/download/libnl3_11_0/libnl-3.11.0.tar.gz
    rm -rf "$B/libnl"; mkdir "$B/libnl"; tar xzf "$B/libnl.tar.gz" -C "$B/libnl" --strip-components 1; cd "$B/libnl"
    ./configure --host=arm-linux-gnueabihf CC="$T-gcc" AR="$T-ar" RANLIB="$T-ranlib" CFLAGS="$F" --disable-shared --enable-static --disable-cli --disable-debug --prefix="$B/nl"
    make -j"$(nproc)"; make install
fi
cd "$B/hostap/wpa_supplicant"; cp "$H/wpa.config" .config; make clean > /dev/null
PKG_CONFIG=false make -j"$(nproc)" CC="$T-gcc" EXTRA_CFLAGS="$F -I$O/include -I$B/nl/include/libnl3" LDFLAGS="-pie -Wl,-z,relro,-z,now -s -L$B/nl/lib -L$O/lib" \
    LIBS="-lnl-genl-3 -lnl-3 -lcrypto -lpthread -ldl -lm" LIBS_c="" wpa_supplicant wpa_cli
mkdir -p "$H/out"; cp wpa_supplicant wpa_cli "$H/out/"; "$T-readelf" -d "$H/out/wpa_supplicant" | grep NEEDED
