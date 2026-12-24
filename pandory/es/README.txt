PANDORY ES - READ ME FIRST
==========================
A lighter EmulationStation (RetroPie's 2.12) for the Pandory DX, with video
previews. It runs from the stock menu and re-uses the stock emulators.
Start it:  stock menu > Scripts > EmulationStation.   Start > Quit = back.

Everything lives on the card in <card>/pandory/es/ (this folder).
Your ROMs and movies stay where they always were:
   ROMs    roms/  roms_fba2012/  roms_mame2003/  roms_sfc/  roms_pandory/<system>/ ...
   Movies  <card>/movies/<romname>.mp4  (or .mpg .avi .mkv; a picture .png/.jpg also works)
After ANY change below: quit ES and start it again. Nothing needs compiling.


1. WHERE EVERYTHING COMES FROM
------------------------------
What you see              Comes from                               You edit?
------------------------  ---------------------------------------  ---------
The list of systems       systems.txt (+ #ES-SYSTEM: script lines)  yes
The games in a list       the files in that system's folder,        no (copy
                          scanned at every start                    ROMs in)
Game names                gamelist.xml > MAME names (arcade) >      names.txt
                          names.txt / names_auto.txt > name of      if needed
                          the file inside a one-file zip >
                          the file name
Ports list                every script in roms_pandory/scripts/     add a script
Which emulator runs it    the game's own rule > systems.txt >       yes
                          emulators.txt, then choose.txt/choices
RetroArch core options,   <card>/pandory.xml (stock menu's file),   only for
keymaps, rotation, speed  used on the RetroArch path only           RetroArch
Look (theme)              home/.emulationstation/themes/crt         no
ES settings               home/.emulationstation/es_settings.cfg    yes
Pictures / videos         <card>/movies/<name>.png|.jpg|.mp4 ...    copy in

Files made for you at each start (never edit, they are overwritten):
   systems.merged, home/.emulationstation/names_auto.txt, es_systems.cfg,
   choices.txt (written by the in-game option menu).
Start-up speed: es.log has 'es timing' lines (window, systems, ready, slow systems, zips classified).
The zip class cache (home/.emulationstation/zipclass3.txt) is saved right after the first start, so later
starts only look at NEW zips (on up to 4 cores).
Logs (look here when something is wrong): es.log, launch.log, net.log, and
   the emulator's own log (snes9x.log, vice.log, mame.log ...).


2. ADD A PORT  (a game that is one program: OutRun, Simpsons, TMNT ...)
-----------------------------------------------------------------------
Copy its launcher script into roms_pandory/scripts/. It shows in the Ports
list at the next start. Optional first lines in the script:
   #ES-NAME: Nice Title      title in the list
   #ES-HIDE                  keep a helper script out of the list
Picture/video: movies/<scriptname without .sh>.png or .mp4


3. ADD A SYSTEM  (an emulator that plays many games: DOSBox, a new console)
----------------------------------------------------------------------------
Add ONE line to systems.txt (six columns separated by " ; "):

   name ; Full name ; folder on the card ; extensions ; how to start ; options

   how to start:
     retroarch core1 core2          RetroArch; the next core is tried if one crashes
     standalone x.sh %ROM% || retroarch core
                                    the standalone emulator if its script is
                                    installed, otherwise RetroArch
     cmd sh "$CARD/roms_pandory/scripts/x.sh" %ROM%
                                    any program  (%ROM% = full path,
                                    %NAME% = name without extension)
   options (space separated):
     theme=FOLDER   look of the list (default: default)
     platform=arcade  use the real arcade names
     skip=a,b       hide files/folders      videos=yes|no   look for previews

   Example:  dos ; DOS ; roms_pandory/dos ; .zip .conf ; cmd sh "$CARD/roms_pandory/scripts/dosbox.sh" %ROM% ; theme=default

Alternative: put the same line (starting #ES-SYSTEM:) at the top of the
launcher script itself. systems.txt wins if both define the same name.
An empty list is hidden: the system appears once its folder holds games.


4. WHICH EMULATOR RUNS A GAME
-----------------------------
In this order, the first match wins:
 1. a rule for that game in emulators.txt   rom:NAME.zip = ...
 2. the rule of the system in systems.txt
 3. emulators.txt  ext:xxx = ...  (zips in the shared roms/ folder that hold one game)
Then, if the rule offers BOTH standalone and RetroArch:
 a. a line in choose.txt (yours:  snes = retroarch,  c64 = standalone ...)
 b. the choice made in the menu (choices.txt)
 c. otherwise standalone, if installed
Launch menu: when you start a game ES shows its picture and name for 1.5 s.
Just wait = default. HOLD any button = menu: EMULATOR (auto / standalone /
retroarch, only if both are installed) and CORE (auto or one of the cores in
the system's retroarch line, e.g. arcade: mame2003 fbalpha2012 mame2003_plus),
for this game or the whole system. B cancels.
By hand (choose.txt):   arcade core = fbalpha2012     or     kof97.zip core = fbalpha2012
The chosen core is tried first; the others follow if it crashes.


5. SETTINGS
-----------
home/.emulationstation/es_settings.cfg  (delete it to reset):
   ThemeSet            crt | pandory
   PreloadUI           true = build every system's list at start (slower start); default false: built when opened
   LaunchMenu          false = no splash/menu
   LaunchDelay         ms the splash is shown (default 1500; 0 = off)
   LaunchHold          ms you must hold for the menu (default 500)
   SaveGamelistsMode   on exit  (your edits to names are kept)
es.sh switches (environment variables):
   ES_VIDEO_MAX_WIDTH=320   width previews are drawn at (lower = faster)
   ES_VIDEO_THREADS=2       decoder threads 1-4
   ES_EXIT_ON_LAUNCH=1      ES closes while a game runs


6. RETROARCH GAMES AND pandory.xml
----------------------------------
ES does not read pandory.xml itself. For RetroArch games ES starts the stock
launcher, which reads it - so cores, keymaps, rotation, speed and scanlines
work exactly as in the stock menu. Standalone emulators and ports ignore it.


7. HOOKS
--------
hooks/onstart.sh <system> <rom>             runs before a game
hooks/onend.sh   <system> <rom> <exit code>  runs after a game
Plain shell scripts; output goes to es.log. No file = nothing happens.


8. IF SOMETHING IS WRONG
------------------------
 - A system is missing:  is its folder spelled as in systems.txt, and does it
   hold files with the right extension? (es.log: "systems: N from systems.txt")
 - A game does not start: launch.log shows the rule, the command and the
   exit code of the last start.
 - ES crashes: es.log ends with a "*** CRASH" block. Send es.log, launch.log.
 - Names/pictures wrong: names.txt (names), movies/ (pictures, videos).
 - Reset ES settings: delete home/.emulationstation/es_settings.cfg.
 - No network at start (net.log "no lease") is normal without a USB-Ethernet
   adapter; it only matters for the scraper.

More detail: HOW-IT-WORKS.txt.  History: CHANGELOG.txt.
Credits and licences: licenses/ (EmulationStation MIT; CRT theme CC-BY-NC-SA
by Anthony Caccese, after Carbon by Eric Hettervik).

Picture and sound problems
  ES uses the screen's own resolution (checked on a PC at 640x480, 1280x720 and 320x240).
  If something is wrong: create an empty file pandory/es/debug on the card, start the console, wait 2 minutes
  while moving the joystick, then send es.log, launch.log, es-debug.log, es-audio-debug.log and es-input-*.bin
  from pandory/es. Delete the file "debug" afterwards.

TATE mode (turned screen), per game
  On an Arcade or MAME 2010 game press Select > TATE (THIS GAME): OFF, 90 RIGHT or 90 LEFT. The game is turned and the
  stick turns with it (left/right become up/down). Remembered for that game. If it is upside down, choose the other one.
  MAME 2010 needs nothing extra. Arcade TATE needs your own RetroArch (below); with the stock one the game runs unrotated.

RetroArch
  When the RetroArch package is on the card (pandory/retroarch and roms_pandory/scripts/zzzredirect.sh), games run in it.
  Without it they run in the stock RetroArch, as before. pandory/es/launch.log says which one was used.

RetroArch settings
  At start ES copies this box's RetroArch settings into pandory/retroarch when they are missing.

Rom folders
  ES does not create rom folders. ROM-FOLDERS.txt (next to this file) lists the folder and default core for every system: make the ones you
  want, for example roms_pandory/nes or roms_pandory/atarilynx, and copy the games in. A list appears once its folder has a
  game.
  BIOS files (Atari ST: tos.img, Kickstarts ...) go in roms_pandory/bios/, as on Pandory (ES makes that folder).
  Exception: the FBA 2012 and MAME 2003 arcade cores only read neogeo.zip / pgm.zip from the games' own folder, so keep a
  copy there too (FBNeo and Geolith find them in roms_pandory/bios/). Ports are in the Ports list.
  On a game, the launch menu lets you pick another core where a system has several.

USB audio
  Plug in a USB audio adapter, then Start > USB AUDIO. The cabinet is muted and sound plays on the adapter until you choose it
  again or restart. The kernel drivers are GPL-2.0 (pandory/drivers: licence and source notes).

Controls in the menu
  Arrows move, button 1 (A) chooses, button 2 (B) goes back, Start (1) opens the menu, Select (I) is Select.
  Player 2's keys work too. A joystick or gamepad works without setting it up: first stick or d-pad, A/B, Start,
  Select. CONFIGURE INPUT changes that.

mpv (video previews)
  This zip includes mpv 0.35.1 in pandory/mpv and "mpv-launch" in the menu, so nothing has to be installed first.
  If you already have mpv on the card, its files are replaced (including pandory/mpv/conf).
