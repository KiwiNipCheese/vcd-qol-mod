# Something doesn't work

## Playing with mods

**The mod isn't in Options > QoL.** Its `mod.txt` has to be at `Viscera\Mods\TheMod\mod.txt` (not in `UDKGame\Content\Mods`, which is the game's own). One extra folder in between, as Windows' "Extract All" makes, is fine; two aren't.

**A `.zip` stays where it is and shows as "not working".** The reason is next to it: usually a download that didn't finish, or a file that isn't a mod for this loader. `.rar` and `.7z`
files have to be unpacked by you.

**The game restarts by itself.** That's normal once after adding a new `.zip`, if modern networking isn't installed or you have version 1.4.0. The game only looks for files when it starts.

**Dragging a `.zip` onto the game does nothing.** It doesn't work in full screen: use windowed or borderless mode, or put the file in `Viscera\Mods` yourself. It also doesn't work if the game runs as administrator.

**"It's there twice".** The same mod is in two folders. Delete one.

**It's listed, but not loaded.** The reason is next to it, and in `Viscera\Mods\loader.log`. "Doesn't work with this version" means it
was made for another version of the game or of the QoL mod.

**"MODS ARE OFF" when starting.** The game crashed while loading mods last time, so it leaves them off once. Restart to try again. If it crashes again,
take out the mod you added last.

**"Ambiguous package name" prompts at every start.** Two mods, or a mod and something else, have a file with the same name. `loader.log` lists the
mods; look for the file named in the prompt in both folders.

**Joining players get a note about mods.** Theirs differ from the host's. Everyone needs the same ones, in the same versions.

**Things are missing from a save.** Objects that came from a mod are gone if you load the save without that mod.

**The installer says the game doesn't match.** The game was updated, or another mod replaced its script files. Steam's "Verify integrity of game files" puts
the originals back; then install again.

## Making mods

| Message | Meaning |
|---|---|
| `can't load X` | No such package or class. Check the spelling in `mod.txt`, and that the `.u` file is in the mod's folder |
| `parameter 2 is Int A, but the game's is Float A` | The parameters have to be exactly the game's |
| `X is a new function: make it final or static...` | See [the rules](rules.md) |
| `a function can't replace itself` | Both sides of the `Replace` line are the same |
| `NOTE: X has no Replace line in mod.txt, so the game doesn't use it` | You wrote the function, but didn't tell the loader about it |
| `the game skipped the mod, because it wanted to renew its settings file first` (from `make-mod.ps1`) | Start the game once, quit, build again |

**It loads but nothing happens.** The function may be overridden in the class of the object you're looking at (see [the rules](rules.md)), or the game never calls it
there. Put a `LogInternal` at the top and look in `UDKGame\Logs\Launch.log`.
