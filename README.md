# Viscera Quality-Of-Life

A quality of life mod for **Viscera Cleanup Detail**, mostly for co-op, with a **mod loader** built in.

Out of the box the game still plays like the original. Anything that changes gameplay is off until you turn it on in **Options > QoL**.

## Download

Get the zip from the [releases page](../../releases) or from [Nexus Mods](https://www.nexusmods.com/visceracleanupdetail/mods/6). Don't take the "Source code" files: they don't contain the finished mod.

The mod loader is part of version 1.4, which is a **beta**. Earlier versions don't have it.

## What it does

- **Smoother co-op:** faster network updates, lobbies of up to 16 players, and Steam's modern networking, so joins connect more reliably.
- **Corpses that match:** everyone sees bodies and limbs where the host has them.
- **Bins that behave:** carry them upright and the contents stay put, tip them to pour.
- **Your office, online:** host it for friends and start jobs together from the office computer.
- **Paperwork on your PDA:** fill in the incident and death reports wherever you are.
- **Mods:** add other mods on top, several at a time.
- **Extras you can switch on:** sniffer highlights, crouching, a gravity broom, better teleporters, bigger mops and buckets.

The [full list with every setting](installer/README.txt) is in the readme that comes with the mod.

## Installing

1. Close the game, unzip the download anywhere and run `install.bat`.
2. In co-op, everyone needs the same version and the same mods.

Your saves are backed up every time you install. `uninstall.bat` puts the original game back.

## Adding mods

Drop a mod's `.zip` into `Viscera\Mods`, the `Mods` folder in the game's main folder, and start the game. Or drag the `.zip` onto the game's window while it's running (windowed or borderless), and restart when it suits you. **Options > QoL** lists your mods, with a switch for each and a button that opens the folder.

**Mods are code, and can do anything a program on your PC can. Only install ones you trust.**

## Making mods

A mod can change the game's script functions without replacing its files, and several mods can change the same one.

| Guide | |
|---|---|
| [Making a mod](docs/making-a-mod.md) | From nothing to a working mod in a few minutes |
| [Adding a weapon](docs/adding-a-weapon.md) | A complete example in three small classes, with its own sounds |
| [Custom sounds, models and textures](docs/custom-content.md) | Your own files in a mod |
| [mod.txt](docs/mod-txt.md) | Every line it can have |
| [Rules for changing functions](docs/rules.md) | What can and can't be changed, and what each refusal means |
| [How the loader works](docs/how-it-works.md) | For the curious, and for changing the loader |

Examples to copy from:

- [HelloMod](examples/HelloMod): the smallest useful one.
- [ExampleWeapon](examples/ExampleWeapon): a new weapon with its own sounds.
- [LightningGun](examples/LightningGun): a bigger one, the game's unused lightning gun made usable. The code is here, and the finished mod is on the [releases page](../../releases).

## Something doesn't work?

Try [troubleshooting](docs/troubleshooting.md) first. If that doesn't help, [open an issue](../../issues/new) and say which version you have, which mods are installed, and whether you were hosting or joining.

Version 1.4.1 hasn't been tested much in co-op with mods installed yet.

## Source code

| Folder | |
|---|---|
| `loader` | The mod loader: a small DLL and the script that talks to it |
| `qol` | The mod's own classes: settings, the QoL page, the office game type |
| `networking` | Modern Steam networking for the game, and the connection stats |
| `installer` | The installer and uninstaller |
| `examples`, `tools`, `docs` | For making mods |

Much of the mod is edits inside the game's own classes. Those belong to RuneStorm and aren't included, so this repository alone can't rebuild the full mod.

## Legal

This is an unofficial fan mod. It isn't connected to or endorsed by RuneStorm, who made Viscera Cleanup Detail. You need your own copy of the game.
