# How the loader works

Unreal Engine 3 has no way to change a function from outside, so mods used to replace whole script packages, and only one could be installed. The loader
changes the functions in memory instead. The files stay as they are.

## Starting

1. The first level of a session, or the first frame, calls `VCQoLMods.Start` ([`VCQoLMods.uc`](../loader/script/VCQoLMods.uc)).
2. The DLL ([`qolrouter.cpp`](../loader/native/qolrouter.cpp)) reads every `mod.txt` and sorts the mods.
3. For each `Replace` line the script loads the mod's class and asks the DLL to route the function ([`QoLRouter.uc`](../loader/script/QoLRouter.uc)).
4. If a line is refused, that mod's changes are taken out again.
5. Each loaded mod's `Main` class gets its `Started` call.

## The Mods folder

Mods have a folder of their own, `Viscera\Mods`, apart from the game's `UDKGame\Content\Mods`. The installer adds it to `Paths` (sounds, models) and `ScriptPaths`
(code) in the `[Core.System]` section of `UDKEngine.ini`, and of `DefaultEngine.ini`, which the engine rebuilds the first one from.

## Zips

Every `.zip` in the Mods folder gets unpacked ([`modzip.h`](../loader/native/modzip.h)):

1. The whole zip is unpacked and checked in a folder next to `Mods`, not in it. Names with `..`, drives, or anything else that could lead out of the mod's folder are refused.
2. The zip moves to `Mods\Unpacked zips`. This comes before anything else changes, so a zip can never be unpacked again at every start.
3. The mod's folder moves into place. An earlier version makes room for it, and comes back if that fails.

The engine makes its list of packages when it starts, before any script runs, and files that come later aren't on it. So this has to happen first. `UDK.exe` imports
`steam_api64.dll`, and Windows loads that before any of the game's own code runs. Modern networking puts our stand-in there, and it unpacks the mods right then
([`earlyzip.h`](../networking/QoLSteamNet/earlyzip.h)).

Without the stand-in, the loader's DLL unpacks them before reading the `mod.txt` files, and the game starts itself again, once.

A `.zip` dropped on the game's window (`WM_DROPFILES`, in [`qolrouter.cpp`](../loader/native/qolrouter.cpp)) is unpacked at once, unless an earlier version of that mod is there: that one may be in
use, so the new one waits for the next start. Either way the mod works after a restart.

## Routing a function

A script function in this engine is an object with a body: its code, its local variables and the list of objects it refers to. Routing swaps the bodies of two
functions:

```
before     game's GrabHoldable:  original code      mod's GrabHoldable:  mod code (super -> game's)
after      game's GrabHoldable:  mod code           mod's GrabHoldable:  original code
```

The game finds and calls the same function object as always, and gets the mod's code. The mod's `super` call is pointed at the object that now holds the
original. The next mod does the same on top, which is how they stack; undoing goes in reverse order.

Details that matter:

- Parameters stay with their function object. The engine finds `out` parameters by identity, so the moved code is translated to the parameters of the
  function it now lives in.
- The engine drops script classes nobody refers to when it cleans up its memory. Mod classes get the engine's own "keep this" flag. The DLL first checks the flag
  against objects known to have it.
- The DLL finds the engine's tables of objects and names by what they look like in memory. The positions of fields inside objects are fixed, for `UDK.exe` 1.0.8767,
  64-bit. There is no explicit version check: if the tables or the "keep this" flag aren't where they should be, nothing is routed. After a game update,
  check the offsets at the top of the "objects" part before trusting it.

## Script to DLL

This engine can call a DLL from script (`DLLBind`), with limits: a fifth argument arrives broken in 64-bit, and so does text, because its address is
cut to 32 bits. So everything is whole numbers, and text goes four letters at a time.

## Safe start

`loading-mods.txt` is written before the first mod loads, and removed once the game has run for 10 seconds or was closed normally. If it's still there at the next
start, the game crashed: mods stay off for that start and a note says so.

## Building the DLL

`loader\native\build.bat`, with Visual Studio's C++ tools (change the path at the top to your version). The result goes in
`Binaries\Win64\UserCode\QoLRouter.dll`.

The loader's script classes are compiled into the QoL mod's `VisceraGame.u`, together with a few calls to them from the game's own classes: `VCGameBase` and
`VCGameViewportClient` (starting), `VCGameReplicationInfo` (comparing mods between players), `VCPlayerController` (the `Mod` command) and the QoL page.
