VISCERA CLEANUP DETAIL - QoL MOD  v1.4.1 BETA  (2026-12-31)
===========================================================

BETA: new and not much played yet, least of all online. If you just want it to work, use 1.3.1.

 This is a quality-of-life mod for Viscera Cleanup Detail, mostly about making co-op
smoother: physics and corpses that look the same for everyone, faster network updates, and a handful of
small conveniences. It's a big thank-you to RuneStorm for a game I can't stop coming back to.

Out of the box the game still plays exactly like the original. Anything that changes gameplay is
included as an option switched off so you can turn on what you like.


WHAT'S NEW IN 1.4.1 BETA
------------------------
- Mods in .zip files no longer make the game restart: put the .zip in the Mods folder, start the game, and it's there.
  (Without modern networking installed, the game still restarts itself once.)
- Drag a mod's .zip onto the game's window to add it. On the main menu it offers to restart; in a level it waits until you
  do. Works in windowed and borderless mode.
- Options > QoL has a button that opens the Mods folder.
- Messages in the corner now go away when the Steam Workshop is switched off.
- Everyone in a session needs 1.4.1 beta, and the same mods.

WHAT'S NEW IN 1.4.0 BETA
------------------------
- Mod loader: other mods can now be added on top of this one. Drop a mod's .zip into the Mods folder in the game's
  main folder (...\steamapps\common\Viscera\Mods) and start the game: it unzips the mod and restarts itself once.
  Options > QoL lists your mods, with a switch for each.
  If the game crashes while loading them, it starts without them the next time and says so.
  Mods can run any code on your PC: only install ones you trust.
- Walking no longer randomly slows down at high frame rates. Above about 160 FPS (80 with a gamepad), or when the frame
  rate jumps around, you kept dropping to walking speed. (Thanks to the player who tracked it down.)
- Loading a save no longer gives you a second one of the tool you were holding. This was a bug in the original game: with
  a welder, broom or shovel in your hands, some saves brought it back twice.
- The installer no longer stops when Steam's library list has a drive that isn't connected, and it finds libraries in
  folders with accented letters.
- Everyone in a session needs 1.4.0 beta.

WHAT'S NEW IN 1.3.1
-------------------
- Modern networking is now standard: install.bat installs it (or updates it) along with the mod. To play with
  the old networking, pick it in Options > QoL > Networking; disable-modern-networking.bat removes it entirely.
- The office computer comes back. If it got burned or thrown away, it was gone from your office for good (and
  the JOBS menu with it). Now it's back on the desk the next time the office loads.
- Everyone in a session needs 1.3.1.

WHAT'S NEW IN 1.3.0
-------------------
- Options > QoL > Networking: switch between Modern, Old + Steam relay and Old (the original game's) from inside the
  game. Picking a different one offers to restart the game, and it comes back with the new networking. Needs modern
  networking installed (enable-modern-networking.bat). Everyone in a session needs the same choice.
- "Old + Steam relay" does what enable-steam-relay.bat does, without patching UDK.exe, so that patch is no longer
  needed (it still works).
- Everyone in a session needs 1.3.0.

WHAT'S NEW IN 1.2.3
-------------------
- A QoL tab in Options (next to Preferences): every QoL setting with a description, as checkboxes and sliders,
  grouped into your own settings, host fixes and extras, and host gameplay changes. Changes save straight away; most
  apply from the next level, the frame rate cap right away. The ini file still works the same.
- The Options tabs are laid out 3 + 2 to make room for it.
- Everyone in a session needs 1.2.3.

WHAT'S NEW IN 1.2.2
-------------------
- FrameRateCap (in your QoL settings, off by default): the game caps itself at 62 FPS; set e.g. FrameRateCap=140
  on a 144 Hz or faster screen. It's smoother, and carried bins hold noticeably steadier. It helps most on whoever
  hosts, since the host runs the physics. Don't go much above 150: ragdolls get floaty, because the game was
  tuned around 60.
- Everything from 1.2.1 below. Everyone in a session needs 1.2.2.

WHAT'S NEW IN 1.2.1
-------------------
Fixes from a full review of the mod's code:
- Starting a job from the office computer (JOBS) or "Open this office to friends" now saves your office first, like
  leaving through the door. Before, it didn't, so office changes since the last save were lost.
- Friends' games in the Join list no longer blink out every few seconds.
- The gravity broom can't get stuck swinging when right-clicked while it's still being raised.
- Sniffer highlights go away when you put the sniffer down.
- The PDA's Paperwork tab is gone in the office (it was editing your last filed report).
- Brooms, shovels and welders no longer vanish when dropped against a wall.
- The connecting panel no longer says "connected" straight away when rejoining the same host, and LAN/IP joins
  don't show Steam's stages. Retrying with a password uses the friend's current game.
- Host settings now come from the host for everyone: teleporter charge time, how full mops look (MopCapacityScale),
  and the bin lock for bodies in carried bins.
- Smaller: the scroll-wheel hold distance resets on every drop; START JOB ignores extra clicks once leaving; the
  office is hosted on LAN when Steam isn't logged in; the host menu no longer reopens on Office (co-op).
- Everyone in a session needs 1.2.1.

WHAT'S NEW IN 1.2.0
-------------------
- An "Office (co-op)" button on the main menu (under Office): it opens the online host menu with the
  Office (co-op) game type already picked.
- With that game type, the host menu's level list shows just your office, and hosting opens it directly. No
  more loading some other level for a second first.
- The mod now includes the menus package (VisceraUI.u). Apart from these two changes it's identical to the
  original, and it's backed up and restored like the others.
- Everyone in a session needs 1.2.0: the script packages changed, and different builds can't join each other.

WHAT'S NEW IN 1.1.1
-------------------
- Fixes 1.1 crashing the game at startup when modern networking is on. If you installed 1.1, install this
  over it (install.bat replaces the broken file by itself).
- Modern networking (optional, see below) starts Steam's relay network as soon as the game starts, instead of
  on the first join, so the first connection doesn't wait the ~5 seconds Steam needs to set it up.
- Installing over 1.0 or 1.1 updates modern networking too, if you had it on. Everyone in a session should be
  on 1.1.1: if you play with someone on an older version, update them as well.
- QoLSteamNet.log now also says when the relay network is ready and which channels the game uses, which helps
  if a join goes wrong.


INSTALLING
----------
1. Close the game (duh)
2. Unzip this folder anywhere and double-click install.bat.
   It finds the game through Steam. If it can't, give it the game folder from a command prompt:
       install.bat "D:\SteamLibrary\steamapps\common\Viscera"
3. Done, For co-op, everyone in the session needs the mod installed, and the same version of it.
   Modern networking (see below) is installed with it.

The installer backs up every file before touching it (as <file>.qol-backup). What it changes:
- UDKGame\Script\VisceraGame.u, VisceraGameContent.u and VisceraUI.u (the game's script packages; the last
  one is the menus)
- UDKEngine.ini / DefaultEngine.ini: network rates, and the Mods folder
- UDKGame.ini / DefaultGame.ini: lobby size (16) and a settings section
- Binaries\Win64\UserCode\QoLNetStats.dll: a small new file the tab screen and the connecting panel read their
  stats through (it only reports anything with modern networking enabled)
- Binaries\Win64\UserCode\QoLRouter.dll: the mod loader's own small file, and a Mods folder in the game's main folder
- VCProviders.ini / Localization\INT\VCProviders.int: the "Office (co-op)" game type in the host game menu

Your save games, your office included, are also copied to Saves\QoL-backups\<date and time>\ every time
you install (the last 10 are kept). To bring one back, close the game and copy its files into Saves.

UNINSTALLING
------------
Close the game and double-click uninstall.bat. It puts back everything it backed up.
Steam's "Verify integrity of game files" also restores the original game.

IF THE GAME UPDATES
-------------------
This version is built for the current Steam release of the game (May 2025). If the game gets an update,
the installer will notice the files have changed and politely refuse, without changing anything.
If Steam re-downloads the game's files, the mod is simply removed; just run install.bat again.


SETTINGS
--------
Everything can be switched on or off in the game: Options > QoL. Or in UDKGame\Config\UDKGame.ini, in the
[VisceraGame.VCQoLConfig] section, where every setting has a short comment explaining it (edit it with the game
closed).
- Settings that affect gameplay are taken from whoever hosts. The rest are your own.
- bDisable... settings are on unless you set them to True; bEnable... settings are off unless you set them to True.
- (On some PCs the game keeps its settings in Documents\My Games\Viscera\UDKGame\Config instead;
  the installer handles both and tells you which one it used.)


INCLUDED AND ON
===============

Smoother co-op
- Faster network updates: the host can send each player up to 500 KB/s (HostSendRateKB), so moving
  objects, corpses and bins keep up much better online. That's a ceiling; real use is usually well
  under 100 KB/s. If the host's internet is on the slow side, lowering it to around 150 helps.
- Lobbies hold up to 16 players. (The engine slows every connection right down for lobbies bigger than
  16, so this keeps the faster rate.) Bigger lobbies ask more of the host's PC and upload.
- The tab screen shows ping in milliseconds and the host's send rate for each player.
- Friends' games list: friends no longer flicker off and on while the list refreshes, and joining a friend
  connects to the game they're hosting right now. (Before, a friend who had restarted hosting could cost you
  a 15-second timeout or two trying their old game, and friends who'd stopped hosting stayed listed.)

Corpses and physics
- Corpses and body parts look the same for everyone: joining players see each limb exactly where the
  host has it, instead of their own copy of the ragdoll doing something different.
- Joining a game already in progress shows corpses lying as they do for the host.
- A corpse you carry matches what everyone else sees (bDisableHostDrivenCorpses for the snappier local feel).
- Medkit and janitor trunk lids stay in sync for joining players.

Bins, buckets and the janitor trunk
- Carry them upright and their contents stay put; tip past about 70 degrees to pour (bDisableBinLock,
  BinPourAngle).
- Full bins behave nicely when bumped into walls, and corpses inside stay inside.
- Items carried in from the office trunk move with their bin for joining players too.

Office computer
- A new JOBS folder: start any level right from the office computer, with the level's picture,
  description and your best result. Solo or hosting online, your choice; in co-op the host picks the
  job for everyone (bDisableJobsMenu).
- "Open this office to friends" (in JOBS): the office from the main menu is just yours, so this reopens
  it as an online game you host. Friends join you there through the Join list or a Steam invite, and
  when you start a job everyone goes together. (Hidden if you've set Lock Punchout Machine to Secure Office.)

- "Office (co-op)" on the main menu, and as a game type in the host game menu (next to Cleanup and
  Speedrun): host your office online with all the usual host settings (online or LAN, private or public,
  server name, punch-out lock). The level list shows your office, and it opens straight away.

Playing together, start to finish
- Host: click "Office (co-op)" on the main menu and host. Or click Office, then on the
  computer JOBS > "Open this office to friends" (or switch JOBS to "Host online co-op" and start a job).
- Friends: join the host from the game's Join list or a Steam invite.
- After each job, punching out brings everyone back to the host's office to pick the next one.
- The mouse wheel scrolls the computer's lists while you look at the screen.

Holding things
- While holding something, the mouse wheel moves it further away or closer (bDisableScrollHoldDistance).
  With empty hands, the wheel switches tools as usual.

Punch-out paperwork
- A "Paperwork" tab on your PDA with the incident and death report forms, so you can fill them in
  wherever you are. Entries are shared with everyone and show up at the punch machine (bDisablePDAPaperwork).
- Report entries and long PDA notes now reach the other players reliably and quickly.
- Number fields select their value when you click them, so you can just type the new count.

Little fixes
- Dedicated servers save smoothly without pausing.


INCLUDED, OFF UNTIL YOU TURN THEM ON (gameplay options)
=======================================================

Sniffer (client)
- bEnableSnifferHighlight: detected objects glow and show through walls.
- bEnableSnifferMarkers: little squares on detected blood, plus a pointer to the nearest mess.
- bEnableIDChipMarkers: markers on employee ID chips that still need filing at the punch machine.

Movement (host)
- bEnableCrouch: press C to crouch (lower view, fits under things, slower walk). Other players still see
  you standing, as the janitor has no crouch animation.

Gravity broom (host)
- bEnableGravityBroom: sweep some mess, then right-click to gather it into a floating ball. Right-click
  again to drop it (over a bin or the incinerator!), or left-click to fling it.
- bEnableSpawnBroom: everyone starts each level with a broom as well as the mop.

Teleporters (host)
- bEnableTeleporterTweaks: quicker charge and cooldown, and a bigger pad.
- bEnableTeleportWholePad: everything on the pad goes through in one trip.
- bEnableTeleportAllBins: any bin or bucket brings its contents along, not just quantum bins.
- bNoTeleporterMalfunctions: no surprise duplicates.

Cleaning (host)
- MopCapacityScale / BucketCapacityScale: e.g. 2.0 for a mop and bucket that hold twice as much.
- bNoDispenserJams: dispensers never jam.
- bEnablePDAChipScan: a PDA button that files the ID chips near you, without a trip to the punch machine.


MODERN STEAM NETWORKING (installed with the mod)
================================================
The game connects players with Steam's 2013 peer-to-peer system, with its relay fallback switched off.
That's why joins wait through a 15-second timeout and why some pairs of players never connect.
Modern networking moves the game's connections onto Steam's modern networking (the system current games use,
routed through Valve's relay network). install.bat sets it up; Options > QoL > Networking switches between it,
Old + Steam relay and Old (the original game's). disable-modern-networking.bat removes it completely, and
enable-modern-networking.bat puts it back.

- How: it puts a small library in front of the game's own Steam library (Binaries\Win64\steam_api64.dll; the
  original is kept as steam_api64_o.dll, and uninstall.bat restores it). Everything else still goes to the
  original. Nothing in the game's files is patched.
- Every player in a session needs it: the old and new systems can't talk to each other.
- After starting the game, Binaries\Win64\QoLSteamNet.log should say "SteamNetworkingMessages002 acquired".
  If it can't get the modern system, it falls back to the original networking by itself.
- A file named QoLSteamNet.off in Binaries\Win64 switches it off without removing it.
- With it on, the tab screen gets a Connection column (each player's link to the host: "relay" or "direct" and
  a quality %, with ping measured by Steam), and joining shows a progress panel: who you're connecting to, for
  how long, and whether Steam is still finding a route or is connected and waiting for the level. Without it,
  the panel still shows the elapsed time and says when Steam's old system is retrying.
- With this on, the Steam relay patch below isn't needed.
- Some antivirus tools dislike programs that replace a game's Steam library. Steam's "Verify integrity"
  or a game update undoes it.

OPTIONAL, EXPERIMENTAL: STEAM RELAY
===================================
The game tells Steam never to relay connections through Steam's servers. So players whose routers
can't link directly to each other never connect, and many others wait through a 15-second timeout first.
enable-steam-relay.bat allows the relay (disable-steam-relay.bat puts it back).

- It changes 2 bytes in two places in Binaries\Win64\UDK.exe (the game's executable), after checking it's
  the expected version. The original is kept as UDK.exe.qol-backup, and uninstall.bat restores it too.
- Both players should have it.
- Downsides: relayed connections have more lag (they go through Steam's servers, which is why the
  original developers turned it off). Players who can connect directly are unaffected. Some antivirus
  tools dislike modified executables, as the patch breaks its digital signature. Steam's "Verify
  integrity" or a game update undoes it.
- Only the 64-bit game is patched (the one Steam starts on 64-bit Windows).


GOOD TO KNOW
------------
- Performance: besides FrameRateCap, starting the game with -d3d11 (Steam > Properties > Launch Options) uses
  DirectX 11, which runs noticeably faster on modern graphics cards. It has some drawing glitches though: hands
  and tools can show behind fences and similar objects, and some shadows look off. Remove it to go back.
- Existing settings keep their values.
 
