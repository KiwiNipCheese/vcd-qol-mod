# Making a mod

You need the game (it comes with its own compiler), the QoL mod with the mod loader installed, and a text editor. The game's language
is UnrealScript (Unreal Engine 3).

## 1. Build the example

Copy [`examples/HelloMod`](../examples/HelloMod) somewhere, close the game, and run this from the `tools` folder:

```
powershell -ExecutionPolicy Bypass -File make-mod.ps1 -Mod C:\MyMods\HelloMod
```

If it can't find the game, add `-GameDir "D:\SteamLibrary\steamapps\common\Viscera"`.

You get `HelloMod\Built\HelloMod`. Copy that folder into `Viscera\Mods`, the `Mods` folder in the game's main folder, and start the game. Pick something up: a message
says what it is. Type `Mod Hello` in the console: the mod answers.

## 2. What's in it

```
HelloMod\
  mod.txt                      what the mod is, and what it changes
  Src\Classes\HelloDebris.uc   the changed function
  Src\Classes\HelloMain.uc     optional: console commands and start-up code
  Sounds\                      optional: your own sounds, as .ogg
  Content\                     optional: your own .upk files (models, textures)
```

One line in `mod.txt` does the work:

```
Replace=VisceraGame.VCDebris.GrabHoldable -> HelloMod.HelloDebris.GrabHoldable
```

*Whenever the game calls `GrabHoldable` on something you can pick up, call mine instead.* And the function itself:

```unrealscript
class HelloDebris extends VCDebris;

simulated function GrabHoldable( Actor Holder )
{
	super.GrabHoldable( Holder );		// what the game does, or the mod loaded before this one
	// ... and then yours
}
```

- `self` is the game's real object, so you can use all of its variables and functions.
- `super` calls the original. If another mod changed the same function, it calls that mod, which calls the original. **Leave it out and
  you replace the function completely, for every mod loaded before yours too.**
- No `HelloDebris` object is ever made. The class is just where the function lives.

## 3. Make your own

1. Copy the folder and give it your mod's name: letters, digits and `_`. That becomes the package's name, so make it one nobody else would
   pick. Two packages with the same name make the game show "Ambiguous package name" prompts at every start.
2. Find the function to change. The game's script source is inside its packages, `UDKGame\Script\VisceraGame.u` above all. A viewer such as
   UE Explorer shows it.
3. Write your class, add the `Replace` line, and build. Compile errors are shown with file and line; the rest is in `Built\make.log`.

Good places to start looking:

| Class | |
|---|---|
| `VCDebris` | Everything you can pick up. Bins, buckets, bodies and tools on the floor extend it |
| `VCWeapon`, `VCWeap_...` | Tools in the player's hands: mop, hands, broom, welder, sniffer |
| `VCSplat` | Blood, soot and other stains |
| `VCPawn`, `VCPlayerController` | The janitor, and the player's input |
| `VCGameBase` | The game itself: starting levels, players joining |

`VisceraGame` holds most of the game, `VisceraGameContent` the finished versions with models and sounds (`VCWeap_WeldingLaser_Content`).

## 4. More than changing functions

**New things.** Your package can also have ordinary new classes: tools, pickups, effects. [Adding a weapon](adding-a-weapon.md) has a complete example. The [rules](rules.md) are only for classes named in
a `Replace` line. A changed function is then where your new thing comes in: the lightning gun changes `GrabHoldable` to put a
new weapon in your hands.

**Your mod's own class.** Name one in `mod.txt` with `Main=MyMod.MyMain`. It extends `QoLMod` and can have any of these:

```unrealscript
static function Started();                                             // once, when the mod is loaded
static function LevelStarted( GameInfo Game );                         // every level, single player or the host
static function bool Command( PlayerController PC, string Text );      // someone typed "Mod <Text>"; return true if it was for you
```

**Keeping data.** You can't add variables to the game's objects. Spawn an actor of your own and keep them there; `LGEquip` in the lightning
gun is one, with a timer.

**Settings.** An `.ini` setting of your own is a `config` variable in a class of your own, not in a class that changes functions.

## 5. Trying it out

- Options > QoL lists your mod. If it wasn't loaded, the reason is there.
- `Viscera\Mods\loader.log` says the same in more detail, and warns about functions you changed without a `Replace` line.
- `LogInternal( "..." )` writes to `UDKGame\Logs\Launch.log`. Look there for `ScriptWarning: Accessed None` too: it names the function
  that used something that didn't exist.
- Test while working on a save you don't mind losing.
- If the game crashes while starting, start it again: mods are off for that one start.

## 6. Sharing it

Zip the folder from `Built`: people drop the `.zip` into `Viscera\Mods` as it is, and a newer one replaces the old version. Use an ordinary `.zip`, not `.rar` or `.7z`. Say which version of the QoL mod you built it with. Don't put
the game's own files in it, and check that you may share any sounds or models that aren't yours.
