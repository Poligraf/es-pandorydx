Samba 4.24.3 for the NETWORK FOLDER of Pandory ES (share.sh). Source and recipe: Buildroot (ports/mpv/src) with samba.defconfig:
  make O=<here>/build BR2_DEFCONFIG=<here>/samba.defconfig defconfig; make O=<here>/build samba4; bash package.sh
tc/ = a copy of the toolchain without the console's libraries in arm-linux-gnueabihf/lib (its libuuid.so needs glibc 2.25 and was linked by mistake).
