PANDORY ES - READ ME FIRST
==========================
A lighter EmulationStation (RetroPie's 2.12) for the Pandory DX, with video previews.

Start it:   stock menu > Scripts > EmulationStation
Leave it:   Start > Quit
Help:       Start > HELP (a short version of this file, inside ES)

CONTENTS
  1. Add your games
  2. Change the emulator (core) for a game or a system
  3. BIOS files
  4. Controls, TATE, USB audio
  5. If something is wrong
  6. LIST OF ALL SYSTEMS: folder and default emulator
  7. For tinkerers


1. ADD YOUR GAMES
-----------------
  a. Find your system in section 6. It tells you the folder name.
  b. Create that folder on the card. ES does not create ROM folders for you.
  c. Copy your games into it.
  d. Quit ES and start it again. The system now shows in the list.

  Example: Atari Lynx games go in   roms_pandory/atarilynx/

  A system only shows when its folder holds at least one game with a matching file type.

  ONE LIST PER CONSOLE. NES, Super Nintendo, Mega Drive and Arcade can have their games in more
  than one folder (section 6 A). ES shows them together. If the same file name is in two of the
  folders, only one of them is listed.

  FAVORITES and LAST PLAYED are lists of their own, next to the consoles. To add a favorite:
  start the game, HOLD START until GAME OPTIONS opens, choose ADD TO FAVORITES (section 2).
  Both lists show even while they are empty.


2. CHANGE THE EMULATOR (CORE) FOR A GAME OR A SYSTEM
----------------------------------------------------
  Yes, you are allowed to change it. Every system has a DEFAULT (section 6). You can pick another
  one where section 6 shows an "or:" line.

  GAME OPTIONS (no Select button needed)
  a. Choose a game and press button 1, then HOLD START (1) until the menu opens.
  b. The menu has:
       TATE (THIS GAME)       arcade games only (section 4)
       PICTURE SHAPE          AUTO, KEEP or STRETCH (section 4)
       PICTURE EFFECT         OFF, SMOOTH or SCANLINES (section 4)
       CONTINUE LAST GAME     on = the game goes on where you quit it (section 4)
       FREE PLAY              arcade games in RetroArch, MAME 2010 and Geolith. on = Start also puts in the coin.
                              off = a coin button (Select) is needed, for cabinets that have one
       ADD TO FAVORITES       or REMOVE; goes back to the list without starting the game
       START AT BOOT          on = this game starts when you switch the console on (see below)
       EMULATOR               AUTO, or one of the emulators installed for this system
                              (only when there are two or more: FCEUX, NESTOPIA, RETROARCH ...)
       CORE                   AUTO or one of the RetroArch cores (only when there are two or more)
       USE FOR                THIS GAME, WHOLE SYSTEM (every game of this list), or WHOLE EMULATOR (every
                              game this emulator plays; only for the three picture settings
                              and FREE PLAY)
  c. START plays the game with these settings. CANCEL or button 2 (B) goes back.
  A name behind a line, as in PICTURE SHAPE (RETROARCH), means: only that emulator can do it.

  START A GAME WHEN THE CONSOLE IS SWITCHED ON (START AT BOOT)
  Open GAME OPTIONS of the game or port, set START AT BOOT to on, then leave the menu. From the next
  time you switch on, that game starts in place of ES, with the emulator, core and TATE you chose
  for it. When you quit the game, ES opens.
  - One game at a time: switching it on for another game replaces the first one.
  - OFF AGAIN: quit the game, press START in ES and choose TURN OFF START AT BOOT. (That line is only
    there while a game is set.) Or switch it off in GAME OPTIONS of that game.
  - The switch counts as soon as you leave GAME OPTIONS: with START, CANCEL or button 2.
  - HOLD START (1) while you switch on, until ES opens: ES starts without the game. Use this when
    a game hangs or has no way to quit.
  - ES itself must start at boot for this (the -boot package, BOOT.txt). Without it, the game
    starts the first time you open EmulationStation after switching on.
  - It is saved in bootgame.txt, next to this file. Deleting that file also turns it off.

  FINDING A GAME (no Select button needed)
  In a game list press START. The first entry is SEARCH <system>: an on-screen keyboard.
  Any part of a name matches ("cad" finds Cadillacs and Dinosaurs); the list shows only the
  matches. Button 1 types, button 2 deletes, DONE or START closes. Delete the text to see
  every game again. Each system keeps its own search.
  LIST OPTIONS, below it: jump to a letter, sort, edit or scrape one game.
  Buttons 4 and 5 move 10 games up and down.

  On a cabinet that has a Select key, Select on a game also offers DEFAULT EMULATOR, TATE and
  favorites without starting anything.

  To go back to the default: open the same menu and set AUTO.
  (If you chose it for one game AND for the system, the game's own choice wins.)

  If the screen says there is only one emulator, there is nothing to change.

  Your choices are saved in choices.txt, next to this file.

  By computer instead: add a line to choose.txt (same folder as this file).
       atarilynx core = mednafen_lynx      every Atari Lynx game
       arcade core = fbalpha2012           the Arcade lists
       kof97.zip core = fbalpha2012        one game only
       c64 = retroarch                     RetroArch instead of the own program
       nes = fceux                         a standalone emulator by name
  If the chosen core cannot start the game, ES tries the others.

  WHAT AUTO DOES
  1. The core that ran this game before is used again.
  2. Arcade zips: ES compares the files in the zip with what each core needs, and takes a core
     that finds them all. The CORE list shows only the cores that know the game.
  3. Other games: the first core named for the system in section 6.
  Another core is only tried when a game did not start (three cores at most), never after you
  played and quit. A core that failed is remembered and tried last from then on.
  ES keeps this in cores.txt, next to this file. Delete cores.txt to make it forget.

  "(own program)" in section 6 means a separate emulator, not a RetroArch core. If it is not
  installed, the first RetroArch core of the "or:" line is used.

  STANDALONE EMULATORS. An installed one is offered in GAME OPTIONS. Where it is not the default,
  choose it there (USE FOR: WHOLE SYSTEM = use it for every game of the list):
       NES            fceux, nestopia          (RetroArch is the default)
       Mega Drive, Master System, Game Gear, SG-1000, Sega CD
                      genesis                  (RetroArch is the default)
       Super Nintendo snes9x        Commodore 64   vice         MAME 2010   mame
       Amiga          amiberry      Atari ST       hatari       DOS         dosbox
  A new emulator (PC Engine, Game Boy, GBA ...) needs no ES update: put this line near the top of
  its script in roms_pandory/scripts/ and it is offered for those systems (names: section 6):
       #ES-EMULATOR: gb, gbc, gba
  The script gets the game's full path as its first argument. To make it the default, add
  "gb = <script name without .sh>" to choose.txt.


3. BIOS FILES
-------------
  Put BIOS files in   roms_pandory/bios/   (ES creates this folder).
  Examples: tos.img (Atari ST), lynxboot.img (Atari Lynx), Amiga Kickstarts.

  ONE EXCEPTION: the FBA 2012 and MAME 2003 arcade cores only find neogeo.zip and pgm.zip in the
  same folder as the games. Keep a copy there too.

  Doom: an add-on WAD also needs its base game WAD (doom.wad, doom2.wad ...) in roms_pandory/doom/.


4. CONTROLS, TATE, USB AUDIO
----------------------------
Controls in the menu
  Arrows move, button 1 (A) chooses, button 2 (B) goes back, Start (1) opens the menu. Holding
  Start while a game is starting opens its options (section 2). Player 2's keys work too. A joystick or gamepad works without setting it up:
  first stick or d-pad, A/B, Start, Select. CONFIGURE INPUT changes that. A controller with many buttons (adapters for old consoles) is asked for
  its buttons at the first press (SET UP THE CONTROLLER, button 2 of the cabinet cancels); the same setup counts in every game.
  Another controller on the same adapter: hold one of its buttons for a second. For the second half of a board for two players: the same, then
  SAVE AS PLAYER 2. Keyboard encoders (I-PAC ...) work without setup: Ctrl = button 1, Alt = button 2, in games MAME's keys for both players.

USB pads in games (no joystick and buttons needed on the cabinet)
  Choose the game WITH the pad: it is player 1, a second pad player 2. It presses the cabinet's buttons, so it works in every
  game and port:  cross or left stick = joystick,  A B X Y LB RB = buttons 1 to 6,  Start = Start,  Back = Select.
  MENU: the middle button (Xbox, Home), or Back + Start together: RetroArch, MAME, the other emulators and many ports.
  QUIT THE GAME: hold Back and press button 4 (Y). If the game does not end, keep both held for a second: that ends every game,
  except in the ports of pads.txt.
  The cabinet's own buttons do the same in the emulators outside RetroArch: Select + Start = menu, Select + button 4 = quit. In RetroArch
  they stay Start 1 + Start 2 = menu and hold Start + button 4 = quit, because Select is the coin there.
  Choose the game with the cabinet's buttons and the pads stay pads (players 3 and 4 in the games that have them).
  Xbox 360, Xbox One, Xbox Series and other XInput pads (8BitDo ...) on a USB cable. Not: Bluetooth, the wireless adapter of
  Xbox One and Series. pads.txt (next to this file) lists ports that read a pad themselves and get it untouched.

Scraper: names, pictures and preview videos from the internet (Start > SCRAPER)
  Needs the network (next part). SCRAPE NOW, then START. About 10 seconds and 3 MB a game; you can stop and go on another day.
  DOWNLOAD: pictures and videos, only pictures, or only videos. Videos go to movies/, named like the game. Games and videos you have are never changed.
  SCREENSCRAPER ACCOUNT: your own name and password from screenscraper.fr. Not needed; members get more downloads a day.
  They are kept locked to this console. Games that ScreenScraper does not know by their file name are skipped.

Network: USB Ethernet or Wi-Fi
  USB ETHERNET: plug the adapter in, then Start > START NETWORK (USB ETHERNET). The better choice where a cable reaches.
  WI-FI: plug a USB stick in, then Start > WI-FI > LOOK FOR NETWORKS, choose yours and type its password. YES, KEEP IT saves the
  login locked to this console; the password itself is never written to the card.
  - Sticks by chip. Drivers from Linux:  RTL8188CUS, RTL8192CU, MT7601U, RT2870, RT3070, RT5370, RT5572.
    EXPERIMENTAL, the maker's own drivers:  RTL8811CU / 8821CU, RTL8811AU / 8821AU, RTL8812AU, RTL8812BU / 8822BU, RTL8188EU,
    RTL8188FU, RTL8192EU. Examples: TP-Link Archer T2U, T3U, T4U, TL-WN725N, TL-WN823N (the maker may change the chip).
    Only two were tried on a console: an RTL8192CU (D-Link DWA-131 B1, slow) and an RTL8821CU (fast). Please report others.
  - Not: Wi-Fi 6 sticks, Bluetooth, and sticks that first show up as a CD drive. Two sticks plugged in: the first one found is used.
  - The router must use WPA2 with AES, without TKIP. Networks with WPA3 only, without a password or with a company login are not used.
  - A firewall is always active on Wi-Fi: nobody can connect to the console, unless you open one of the two doors below.
  - Wi-Fi goes off when a game starts. WI-FI IN GAMES: ON leaves it on; RETROACHIEVEMENTS and NETPLAY do that by themselves.
  NETWORK AT START: switches USB Ethernet or Wi-Fi (kept login) on by itself, some seconds after ES is up.

RetroAchievements (Start > RETROACHIEVEMENTS)
  Needs your own RetroArch (section 7g), the network and a free account from retroachievements.org. Type name and password once:
  the password goes to the site and is then forgotten; what is kept (locked to this console) is the key the site gives for it.
  From then on achievements are on for every game that runs in RetroArch while the network is there. Without a network the game
  starts as usual. Hardcore mode is off, because it forbids rewind and saved states. The same menu turns it off or logs out.
  Do not use "Save Current Configuration" in RetroArch's own menu meanwhile: it would write that key to the card in plain text.

Netplay (Start > NETPLAY)
  Play a RetroArch game with somebody else. Both need the same game file and the same core in the same version.
  INTERNET (RELAY): through RetroArch's own server; nothing is opened on your console or router. Your game is shown in the public
  list.   HOME NETWORK: the players are in the same network; the firewall lets them in while the game runs.
  Then start the game, press Start 1 + Start 2 for RetroArch's menu, go back once (button 1), choose Netplay: one player chooses Host > Start
  Netplay Host, the other one Refresh Netplay Host List and then the game. Light games (NES, SNES, Mega Drive) have the best chance to
  run well: netplay works the console harder.

Network folder (Start > NETWORK FOLDER)
  Opens the card on your PC over the network, to copy games. Switch the network on first, then choose SHARE THE CARD. The screen
  shows an address, a name and a password. The password stays the same until you choose NEW PASSWORD.

  WINDOWS 10 AND 11
    1. PC and console must be in the same home network (same router).
    2. Open the File Explorer (Windows key + E). Click into the address line at the top, type the address from the console's
       screen with two backslashes in front, and press Enter. Example:   \\192.168.1.20\card
    3. Windows asks for a name and a password. Type both as on the console's screen. If Windows suggests your own name, choose
       "More choices" > "Use a different account" first. Tick "Remember my credentials" if you like.
    4. The card opens like a USB stick. Copy games into their folders (section 6 lists them), then in ES choose
       Start > QUIT > RESTART EMULATIONSTATION to see them.
    As a drive letter: right-click "This PC" > "Map network drive", type the same address, tick "Connect using different
    credentials". The address can change after a restart of the console or router; then use the new one.
    The console does not show up by itself under "Network". That is normal: type the address.
    If it does not work:
    - "Windows cannot access": is NETWORK FOLDER still ON? It ends when a game starts. Is the address the one on the screen now?
      A PC on a guest Wi-Fi or in a VPN does not reach the console.
    - The password is refused again and again: Windows may remember an old one. Start > "Credential Manager" > "Windows
      Credentials" > remove the entry with the console's address, then try again.
    - Windows 7 and 8 can not open it: they do not know the encryption it asks for (SMB 3).
  MAC: Finder > Go > Connect to Server, type  smb://192.168.1.20/card  .   LINUX: the same address in the file manager.

  - Only from your own network, only with the password, always encrypted.
  - It ends when a game starts or ES ends. Copying is slower than in a card reader: use it for some games, not for a whole collection.
  - Before you switch the console off, wait until the copying is finished.
  - Your saved logins on the card are hidden from it. Everything else can be changed or deleted from the PC, so keep the password to yourself.

TATE mode (turned screen), per game
  On an Arcade or MAME 2010 game: start it, hold Start, set TATE (THIS GAME) to 90 RIGHT or 90 LEFT, then START. The
  game is turned and the stick turns with it (left/right become up/down). Remembered for that
  game. If it is upside down, choose the other one. OFF is the normal upright picture. MAME 2010
  needs nothing extra. Arcade TATE needs your own RetroArch (section 7g); with the stock one the
  game runs unrotated. RetroArch's own menu (hold Start + 2) is not turned with the game: it
  stays upright for a normal screen, and the stick works in it as usual. Button remaps saved
  in that menu during a TATE game are not kept: save them with TATE off.

PICTURE SHAPE, per game or for a whole system
  GAME OPTIONS > PICTURE SHAPE:
    AUTO      as before: console and handheld games fill a 4:3 screen, vertical arcade games stay tall.
    KEEP      the game's own shape. A Game Boy or GBA game is not pulled wide any more.
    STRETCH   the picture fills the whole screen, also a vertical arcade game and also on a wide screen.
  Set it back to AUTO to turn it off. USE FOR says what it counts for: this game, the whole system or
  every game of the emulator. A game's own setting wins, then the system's, then the emulator's.
  Ports have it too when they can do it (shapes.txt lists them).

PICTURE EFFECT
    OFF       sharp pixels, as before.
    SMOOTH    soft pixels.
    SCANLINES dark lines like an old monitor. Not on a TV setting (384x224): a CRT has real ones.

CONTINUE LAST GAME
  On: quit the game (hold Start + button 4) and it goes on at that point the next time.
  - Switching the console off at the power does not save this point: quit the game first.
  - Off again: the game starts from the beginning, and the saved point is not used any more.
  - Every core has its own saved point. Not every core can do it (launch.log says so).
  - If a game does not start with its saved point, ES starts it from the beginning by itself.
  - It does not touch your own quicksaves (Start + button 1 / button 2).

  These three need your own RetroArch (section 7g). MAME 2010 has PICTURE SHAPE only.
  By computer: lines in choose.txt, for a game file or a system:
       gb shape = keep            gba effect = smooth            sonic.md continue = on

ATTRACT MODE (game videos while nobody plays)
  Start > ATTRACT MODE: OFF, or after 1, 2, 5, 10 or 20 minutes without a button. It shows the videos
  of your games (folder movies/, named like the game file), another one every 30 seconds, no sound.
  START plays the game that is shown, left and right show another one, button 1 goes to it in its
  list, every other button goes back to where you were.
  It does not make starting ES slower. More settings: UI SETTINGS > SCREENSAVER SETTINGS.

USB audio
  Plug in a USB audio adapter, then Start > USB AUDIO. The cabinet is muted and sound plays on
  the adapter until you choose it again or restart. The kernel drivers are GPL-2.0
  (pandory/drivers: licence and source notes).


5. IF SOMETHING IS WRONG
------------------------
 - "Last played: yes": the console has no clock, so ES cannot say how long ago. The Last
   Played list still has the right order.
 - A system is missing:  is its folder spelled as in section 6, and does it
   hold files with the right extension? (es.log: "systems: N from systems.txt")
 - A game does not start: launch.log shows the rule, the command and the
   exit code of the last start.
 - ES crashes: es.log ends with a "*** CRASH" block. Send pandory-report.txt.
 - Names/pictures wrong: names.txt (names), movies/ (pictures, videos).
 - Reset ES settings: delete home/.emulationstation/es_settings.cfg.
 - No network at start (net.log "no lease") is normal without a USB-Ethernet
   adapter; it only matters for the scraper, achievements, netplay and the network folder.
 - Wi-Fi connects but nothing loads: es/wifi/last.log shows where it stops. It holds no password.

Picture and sound problems
  ES uses the screen's own resolution (checked on a PC at 640x480, 1280x720 and 320x240). If
  something is wrong, or buttons or sound do not work on your console:
    1. Start ES, move the joystick in every direction and press every button once.
    2. Wait 1 minute (or choose Start > SAVE LOG FOR SUPPORT and wait 10 seconds). If a game is
       the problem, start that game first and come back to ES.
    3. Switch off, put the card in a PC and send pandory/es/pandory-report.txt with a line on
       what went wrong and which console you have.
  The file holds the screen, buttons, sound, USB, network, settings and the last logs, and the
  names of the last games played. No passwords; serial and network card numbers are hidden.
  If we ask for more: create an empty file pandory/es/debug, start the console, wait 2 minutes
  while moving the joystick, then send es-debug.log, es-audio-debug.log and es-input-*.bin too,
  and delete the file "debug" afterwards.


6. LIST OF ALL SYSTEMS: FOLDER AND DEFAULT EMULATOR
---------------------------------------------------
"or:" = what else you can choose (section 2). Without an "or:" line there is only the default.
Ports are not listed here: they are in the Ports list in ES.

A) Consoles with one list and several folders (use whichever folder you like)

ARCADE                      default mame2003
    folders: roms (.zip)    roms_pandory/arcade (.zip .7z)
    or:    fbalpha2012, mame2003_plus, fbneo, mame2000, mame2003_midway, fbalpha2012_cps1,
           fbalpha2012_cps2, fbalpha2012_cps3, fbalpha2012_neogeo

NES / FAMICOM               default fceumm
    folders: roms (.zip)    roms_fc, roms_pandory/nes (.nes .fds .unf .unif .zip)
    or:    nestopia, quicknes

SUPER NINTENDO
    folders: roms (.zip)                             default snes9x (own program)
             roms_sfc (.sfc .smc .swc .fig .zip)          default snes9x (own program)
             roms_pandory/snes (.sfc .smc .swc .fig .zip) default snes9x2002
    or:    snes9x2002, snes9x2005, snes9x2010, snes9x, snes9x2005_plus, chimerasnes

MEGA DRIVE / GENESIS
    folders: roms (.zip)                                      default genesisplusgx
             roms_md (.md .gen .smd .bin .sms .gg .zip)       default genesisplusgx
             roms_pandory/megadrive (.md .gen .smd .bin .zip) default genesisplusgx
             roms_pandory/genesis (.md .gen .smd .bin .zip)   default picodrive
    or:    genesisplusgx, picodrive, genesis_plus_gx_wide, clownmdemu

B) Other folders in the top level of the card

SYSTEM                      FOLDER             DEFAULT emulator
-------------------------   ----------------   ------------------------

Other consoles              roms               picked by file type
    files: .zip

Arcade (FBA 2012)           roms_fba2012       fbalpha2012
    or:    mame2003, mame2003_plus, fbneo, mame2000, mame2003_midway, fbalpha2012_cps1,
           fbalpha2012_cps2, fbalpha2012_cps3, fbalpha2012_neogeo
    files: .zip

Arcade (MAME 2003)          roms_mame2003      mame2003
    or:    fbalpha2012, mame2003_plus, fbneo, mame2000, mame2003_midway, fbalpha2012_cps1,
           fbalpha2012_cps2, fbalpha2012_cps3, fbalpha2012_neogeo
    files: .zip

Arcade (MAME 2010)          roms/mame2010      MAME 2010 (own program)
    files: .zip

C) Folders inside roms_pandory/   (for example roms_pandory/atarilynx), sorted by system name

SYSTEM                      FOLDER             DEFAULT emulator
-------------------------   ----------------   ------------------------

Amiga                       amiga              puae
    files: .adf .adz .dms .ipf .lha .uae .zip

Amiga 1200                  amiga1200          puae
    files: .adf .adz .dms .ipf .lha .uae .hdf .zip

Amstrad CPC                 amstradcpc         cap32
    or:    crocods
    files: .dsk .sna .tap .cdt .cpr .kcr .m3u .zip

Arcade (discrete logic)     dice               dice
    files: .zip .dmy

Arcadia 2001                arcadia            amiarcadia
    files: .bin .tvc .zip

Arduboy                     arduboy            ardens
    or:    arduous
    files: .hex .arduboy .zip

Atari 2600                  atari2600          stella2014
    files: .a26 .bin .zip

Atari 5200                  atari5200          a5200
    files: .a52 .bin .zip

Atari 7800                  atari7800          prosystem
    files: .a78 .bin .zip

Atari 800                   atari800           atari800
    files: .atr .xex .bin .car .rom .zip

Atari Jaguar                atarijaguar        virtualjaguar
    files: .j64 .jag .rom .abs .cof .zip

Atari Lynx                  atarilynx          handy
    or:    mednafen_lynx, gearlynx
    files: .lnx .lyx .o .zip

Atari ST                    atarist            hatari
    files: .st .stx .msa .dim .ipf .zip

Capcom Play System          cps1               fbalpha2012_cps1
    or:    fbalpha2012, fbneo, mame2003
    files: .zip

Capcom Play System II       cps2               fbalpha2012_cps2
    or:    fbalpha2012, fbneo, mame2003
    files: .zip

Capcom Play System III      cps3               fbalpha2012_cps3
    or:    fbalpha2012, fbneo
    files: .zip

Cave Story                  cavestory          nxengine
    files: .exe

ChaiLove                    chailove           chailove
    files: .chai .chailove .zip

Channel F                   channelf           freechaf
    files: .chf .bin .zip

CHIP-8                      chip8              jaxe
    files: .ch8 .sc8 .xo8 .zip

ColecoVision                coleco             gearcoleco
    or:    jollycv, bluemsx
    files: .col .cv .rom .bin .zip

Commodore 128               c128               vice_x128
    files: .d64 .d71 .d81 .t64 .prg .crt .tap .zip

Commodore 64                c64                vice (own program)
    or:    RetroArch: frodo
    files: .d64 .t64 .prg .crt .tap .x64 .zip

CreatiVision / My Vision    creativision       jollycv
    files: .myv .rom .bin .zip

Dinothawr                   dinothawr          dinothawr
    files: .game

DirkSimple (laserdisc)      dirksimple         dirksimple
    files: .dirksimple .ogv .zip

Doom                        doom               prboom
    files: .wad .iwad .pwad .zip

DOS                         dos                dosbox_svn
    files: .exe .com .bat .conf .cue .iso .zip

Dreamcast VMU               vmu                vemulator
    files: .vms .dci .bin .zip

Elektronika BK              bk                 bk
    files: .bin .zip

Enterprise / TVC            ep128              ep128emu_core
    files: .img .dsk .tap .trn .128 .bas .cas .cdt .tzx .zip

Flashback                   flashback          reminiscence
    files: .map .zip

Game & Watch                gameandwatch       gw
    files: .mgw .zip

Game Boy                    gb                 gambatte
    or:    gearboy, sameboy, mgba
    files: .gb .zip

Game Boy (2 players)        gblink             tgbdual
    files: .gb .gbc .zip

Game Boy Advance            gba                mgba
    or:    gpsp, vba_next
    files: .gba .zip

Game Boy Color              gbc                gambatte
    or:    gearboy, sameboy, mgba
    files: .gbc .gb .zip

Game Gear                   gamegear           genesisplusgx
    or:    gearsystem, smsplus, picodrive
    files: .gg .zip

Game Music                  gme                gme
    files: .ay .gbs .gym .hes .kss .nsf .nsfe .sap .spc .vgm .vgz .zip

Intellivision               intellivision      freeintv
    files: .int .bin .rom .zip

Jump 'n Bump                jumpnbump          jumpnbump
    files: .dat .zip

Karaoke (CD+G)              cdg                pocketcdg
    files: .cdg

LowRes NX                   lowresnx           lowresnx
    files: .nx .zip

Lutro                       lutro              lutro
    files: .lutro .love .zip

Macintosh                   macintosh          minivmac
    files: .dsk .img .hvf .cmd .zip

Master System               mastersystem       genesisplusgx
    or:    gearsystem, smsplus, picodrive
    files: .sms .zip

Mega Duck                   megaduck           sameduck
    files: .bin .zip

MicroW8                     microw8            uw8
    files: .uw8 .wasm .zip

MSX                         msx                bluemsx
    or:    fmsx
    files: .rom .mx1 .mx2 .dsk .cas .m3u .zip

Neo Geo                     neogeo             fbalpha2012_neogeo
    or:    fbneo, fbalpha2012, mame2003
    files: .zip

Neo Geo (.neo)              neogeo_neo         geolith
    files: .neo .zip

Neo Geo CD                  neogeocd           neocd
    files: .cue .chd

Neo Geo Pocket              ngp                mednafen_ngp
    or:    race
    files: .ngp .ngc .ngpc .npc .zip

Nintendo DS                 nds                desmume2015
    files: .nds .zip

Oberon                      oberon             oberon
    files: .dsk .zip

Odyssey 2 / Videopac        odyssey2           o2em
    files: .bin .zip

OutRun (Cannonball)         outrun             cannonball
    files: .game

Palm OS                     palm               mu
    files: .prc .pqa .img .pdb .zip

PC 386                      pc386              my386
    files: .img .iso .m3u .zip

PC Engine                   pce                mednafen_pce_fast
    or:    mednafen_supergrafx, geargrafx
    files: .pce .sgx .cue .zip

PC-88                       pc88               quasi88
    files: .d88 .m3u .zip

PC-98                       pc98               nekop2
    files: .d98 .fdi .fdd .hdi .hdm .d88 .xdf .zip

Philips P2000T              p2000t             m2000
    files: .cas .zip

PICO-8                      pico8              retro8
    files: .p8 .png .zip

PlayStation                 psx                pcsx_rearmed
    files: .cue .chd .pbp .m3u .iso .img

Pokemon Mini                pokemini           pokemini
    files: .min .zip

PuzzleScript                puzzlescript       puzzlescript
    files: .pz .pzp .zip

Quake                       quake              tyrquake
    files: .pak

Rick Dangerous              rickdangerous      xrick
    files: .zip

SAM Coupe                   samcoupe           simcp
    files: .dsk .mgt .sad .zip

ScummVM                     scummvm            scummvm
    files: .scummvm

Sega 32X                    32x                picodrive
    files: .32x .bin .zip

Sega CD                     segacd             genesisplusgx
    or:    picodrive, genesis_plus_gx_wide, clownmdemu
    files: .cue .chd .iso .m3u

Sega SG-1000                sg1000             genesisplusgx
    or:    gearsystem, bluemsx, picodrive
    files: .sg .zip

Sharp X1                    x1                 x1
    files: .dx1 .2d .2hd .d88 .zip

Sharp X68000                x68000             px68k
    files: .dim .xdf .hdm .d88 .hdf .m3u .zip

Sinclair ZX81               zx81               81
    files: .p .tzx .t81 .zip

Super Cassette Vision       scv                emuscv
    files: .cart .bin .rom .zip

SuperGrafx                  supergrafx         mednafen_supergrafx
    or:    geargrafx
    files: .pce .sgx .cue .chd .zip

Tamagotchi                  tamagotchi         tamalibretro
    files: .bin .b .zip

Thomson MO/TO               thomson            theodore
    files: .fd .sap .k7 .m7 .m5 .rom .zip

TI-83                       ti83               numero
    files: .8xp .8xk .8xg .zip

TIC-80                      tic80              tic80
    files: .tic .zip

Tomb Raider                 tombraider         openlara
    files: .phd .psx .tr2 .sat

Uzebox                      uzebox             uzem
    files: .uze .zip

VaporSpec                   vaporspec          vaporspec
    files: .vaporbin .zip

Vectrex                     vectrex            vecx
    files: .vec .bin .zip

Virtual Boy                 vb                 mednafen_vb
    files: .vb .vboy .zip

WASM-4                      wasm4              wasm4
    files: .wasm .zip

Watara Supervision          supervision        potator
    files: .sv .bin .zip

Wolfenstein 3D              wolf3d             ecwolf
    files: .wl6 .wl1 .sod .sdm .n3d .pk3 .zip

WonderSwan                  wonderswan         mednafen_wswan
    files: .ws .wsc .pc2 .zip

Z-Machine                   zmachine           mojozork
    files: .z1 .z3 .dat .zip

ZX Spectrum                 zxspectrum         fuse
    files: .tzx .tap .z80 .rzx .scl .trd .dsk .sna .szx .zip


7. FOR TINKERERS
----------------
You do not need this to play. After any change: quit ES and start it again.

7a. Where everything comes from
-------------------------------
What you see              Comes from                               You edit?
------------------------  ---------------------------------------  ---------
The HELP screens         help.txt                                   yes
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
Start-up speed: es.log has 'es timing' lines (window, systems, ready, slow systems, zips
classified).
The zip class cache (home/.emulationstation/zipclass3.txt) is saved right after the first start, so
later
starts only look at NEW zips (on up to 4 cores).
Logs (look here when something is wrong): es.log, launch.log, net.log, and
   the emulator's own log (snes9x.log, vice.log, mame.log ...).

7b. Add a port (a game that is one program)
-------------------------------------------
Copy its launcher script into roms_pandory/scripts/. It shows in the Ports
list at the next start. Optional first lines in the script:
   #ES-NAME: Nice Title      title in the list
   #ES-HIDE                  keep a helper script out of the list
Picture/video: movies/<scriptname without .sh>.png or .mp4

7c. Add a system
----------------
Add ONE line to systems.txt (six columns separated by " ; "):

   name ; Full name ; folder on the card ; extensions ; how to start ; options

   how to start:
     retroarch core1 core2          RetroArch; another core only if the game does not start
     standalone x.sh %ROM% || retroarch core
                                    the standalone emulator if its script is
                                    installed, otherwise RetroArch
     cmd sh "$CARD/roms_pandory/scripts/x.sh" %ROM%
                                    any program  (%ROM% = full path,
                                    %NAME% = name without extension)
   options (space separated):
     theme=FOLDER   look of the list (default: default)
     platform=arcade  use the real arcade names
     into=NAME      show this folder's games in the list NAME instead of a list of its own
     emulators=a,b  standalone emulators (scripts a.sh, b.sh) offered besides the rule
     skip=a,b       hide files/folders      videos=yes|no   look for previews

   Example:  dos ; DOS ; roms_pandory/dos ; .zip .conf ; cmd sh
   "$CARD/roms_pandory/scripts/dosbox.sh" %ROM% ; theme=default

Alternative: put the same line (starting #ES-SYSTEM:) at the top of the
launcher script itself. systems.txt wins if both define the same name.
An empty list is hidden: the system appears once its folder holds games.

7d. Which emulator runs a game
------------------------------
In this order, the first match wins:
 1. a rule for that game in emulators.txt   rom:NAME.zip = ...
 2. the rule of the system in systems.txt
 3. emulators.txt  ext:xxx = ...  (zips in the shared roms/ folder that hold one game)
Then, if a standalone emulator is installed for the system (the rule's, emulators=a,b in
systems.txt, or a script with #ES-EMULATOR):
 a. a line in choose.txt (yours:  snes = retroarch,  c64 = standalone ...)
 b. the choice made in the menu (choices.txt)
 c. otherwise the rule: its standalone emulator if installed, else RetroArch

7e. Settings file
-----------------
home/.emulationstation/es_settings.cfg  (delete it to reset):
   ThemeSet            crt | pandory
   PreloadUI           true = build every system's list at start (slower start); default false:
   built when opened
   LaunchMenu          false = no splash/menu
   LaunchDelay         ms the splash is shown (default 1500; 0 = off)
   LaunchHold          ms you must hold for the menu (default 500)
   SaveGamelistsMode   on exit  (your edits to names are kept)
es.sh switches (environment variables):
   ES_VIDEO_MAX_WIDTH=320   width previews are drawn at (lower = faster)
   ES_VIDEO_THREADS=2       decoder threads 1-4
   ES_EXIT_ON_LAUNCH=1      ES closes while a game runs

7f. Hooks
---------
hooks/onstart.sh <system> <rom>             runs before a game
hooks/onend.sh   <system> <rom> <exit code>  runs after a game
Plain shell scripts; output goes to es.log. No file = nothing happens.

7g. RetroArch
-------------
  When your RetroArch package is on the card (pandory/retroarch and
  roms_pandory/scripts/zzzredirect.sh),
  games run in it. Without it they run in the stock RetroArch, which reads <card>/pandory.xml as the
  stock menu does. pandory/es/launch.log says which one was used.
  A core named for a game in pandory.xml is tried first; a choice from the launch menu goes before
  it.
  At start ES copies this box's RetroArch settings into pandory/retroarch when they are missing.

mpv (video previews)
  This zip includes mpv 0.35.1 in pandory/mpv and "mpv-launch" in the menu, so nothing has to be
  installed first. If you already have mpv on the card, its files are
  replaced (including pandory/mpv/conf).

More detail: HOW-IT-WORKS.txt.  History: CHANGELOG.txt.
Credits and licences: licenses/ (EmulationStation MIT; CRT theme CC-BY-NC-SA
by Anthony Caccese, after Carbon by Eric Hettervik).
