Sources of the programs and drivers in the release zip that are not in pandory/es/patches:
  wifi/    the Wi-Fi drivers, firewall, login programs and their tests. Order: build.sh, build-8821cu.sh, build-more.sh, build-wpa.sh, build-key.sh, package.sh ES_DIR
           (EXTRA=1 package.sh adds the experimental drivers). The scripts fetch the kernel and the makers' drivers at fixed versions.
           Experimental drivers come from morrownr/8821cu-20210916, 8821au-20210708, 8812au-20210820, 88x2bu-20210702, aircrack-ng/rtl8188eus, kelebek333/rtl8188fu, Mange/rtl8192eu-linux-driver.
  samba/   Samba 4.24.3 for NETWORK FOLDER (Buildroot).
