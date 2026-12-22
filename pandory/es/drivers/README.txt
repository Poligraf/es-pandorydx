USB-Ethernet drivers for the Pandory DX kernel (Linux 4.4.159 armv7), used by net.sh for the scraper.
They are standalone: ES only reads this folder, not pandory/mods.  Loaded in this order if present:
mii libphy usbnet cdc_ether cdc_ncm rndis_host asix ax88179_178a r8152 dm9601 sr9700 mcs7830 rtl8150 smsc95xx
Licence: GPL-2.0 (Linux kernel modules; cdc_ncm is dual BSD/GPL).  Source: the Linux 4.4.159 kernel of the box, drivers/net/usb and drivers/net/phy.
To remove one, delete its .ko; to disable networking altogether create the file pandory/es/nonet.
