Both programs this package changes, as patches:
  pandory-es.patch        EmulationStation (RetroPie 2.12) -> Pandory ES  (patch -p1 in EmulationStation-master)
  dxnative-boothook.patch the stock-menu replacement "pandory" (dxnative commit 75d966b) -> boot hook that starts ES (pandory.es-boot)
  theme-crt.patch         CRT theme (original) -> the default Pandory ES theme in home/.emulationstation/themes/crt  (patch -p1 in the theme folder)

v58: apply pandory-es.patch, then pandory-es-v63.patch (controllers without a configuration, per-game TATE, USB audio).
Makefile.device is the build used for the v63 binary: GCC 6.3.1 from /opt/pandorydx, -DPANDORY_CURL, static
curl 7.88.1 / OpenSSL 1.1.1w / FreeType 2.13.2 in deps/prefix, FFmpeg 4.4 headers, the libraries of mpv.zip.
v64: then apply pandory-es-v64.patch (default emulator in the Select menu, favorites, help, welcome screen, one list per console).
v65: then pandory-es-v65.patch (regressions fixed after v64, larger help text on CRT).
v66: then pandory-es-v66.patch (game options on the hold-Start screen; no Select button needed).
v67: then pandory-es-v67.patch (search and list options in the Start menu).
v68: then pandory-es-v68.patch (downloads wait while the network is starting).
v69: then pandory-es-v69.patch (network problem shown by the scraper).
v71: then pandory-es-v71.patch (menu sounds off at boot, leave at once on exit, 429 message).
v72: then pandory-es-v72.patch (ScreenScraper is the default scraper).
v73: then pandory-es-v73.patch (faster loading, log lines for screen, buttons and sound, scraper stops on errors).
v75: then pandory-es-v75.patch (sound from the first start, no restart while in use, options only on Start). corepick/: core chooser, see mkindex.py.
v76: then pandory-es-v76.patch (START AT BOOT in GAME OPTIONS). startheld/: is a Start button held (es.sh, before the boot game).
v77: then pandory-es-v77.patch (START AT BOOT: turned off from the Start menu, saved however GAME OPTIONS is left).
v78: then pandory-es-v78.patch (PICTURE SHAPE, PICTURE EFFECT, CONTINUE LAST GAME in GAME OPTIONS, ATTRACT MODE).
v79: then pandory-es-v79.patch (USE FOR in GAME OPTIONS, PICTURE SHAPE for ports).
v80: then pandory-es-v80.patch (scraper: videos, account; pads; a WI-FI page that only shows when its files are on the card, which they are not in this package).
     padkeys/: USB pads as the cabinet's buttons, started by es.sh.
v81: then pandory-es-v81.patch (WI-FI, RETROACHIEVEMENTS, NETPLAY, NETWORK AT START, NETWORK FOLDER).
v82: then pandory-es-v82.patch (a key the console reports as held no longer hides the pad).
v83: then pandory-es-v83.patch (SET UP THE CONTROLLER for unknown USB pads, padkeys reads it).
v84: then pandory-es-v84.patch (scraper: pictures, videos or both; keeps favorites and play counts).
v85: then pandory-es-v85.patch (a USB pad that vanishes while it is opened). unplug/: the screen after shut down, by ArcadeLaoban, started by es.sh.
     v86: then pandory-es-v86.patch (keyboard encoders, SAVE AS PLAYER 2).
     v87: then pandory-es-v87.patch (FREE PLAY in GAME OPTIONS).
     v88: pandory-es-v88.patch is for pandory/es/launch.sh, not for the program (the es binary is v87's).
     Build of unplug: arm-linux-gnueabihf-gcc -std=gnu11 -O2 -static -s -o unplug unplug.c
