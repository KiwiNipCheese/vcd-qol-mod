# Rules for changing functions

These are only for classes named in a `Replace` line. Other classes in your mod can do whatever UnrealScript can.

| Rule | Why, and what to do |
|---|---|
| Your class extends the class it changes | Your code runs on the game's objects, so it has to know them |
| No new variables in it | The game's objects have no room for them. Keep data in an actor or object of your own |
| Same parameters, same result, and `static` stays `static` | The game calls it the way it always did |
| New functions in it are `final` or `static` | The game's objects can't find them by name. A timer needs a function with a name, so put timers in an actor of your own |
| Name the class that really has the function | A function `VCBin` inherits from `VCDebris` is changed in `VCDebris`. To act only on bins, check `VCBin(self) != None` |
| Not functions built into the engine | They aren't script, so there is no script to change. Change a script function that calls them |

**Changing a class that others override.** If `VCBin` has its own version of a function, changing the one in `VCDebris` does nothing for bins, unless
theirs calls `super`. Add a second `Replace` line for `VCBin`.

**`final` functions of the game.** You can't write a function with the same name in your class. Give yours another name, with the same parameters, and call
the original by its own name; the loader sends that call to the original:

```
Replace=VisceraGame.SomeClass.SomeFunction -> MyMod.MyClass.MySomeFunction
```

**Functions in states** are named with their state: `Package.Class.State.Function`.

## Co-op

- The host's game decides what happens. Check `Role == ROLE_Authority` before changing the world, as the game's own code does.
- Everything that changes the world or adds new things needs to be installed by everyone.
- `Everyone=no` is for mods that only change what their own player sees or hears.

## Things that surprise people

- `TakeDamage` takes whole numbers. Half a point of damage is no damage.
- Your code runs for *every* object of that class. Check early whether this is one you care about, and return if it isn't.
- Functions that run every frame run a lot more often at 144 FPS than at 60. Multiply by the time that passed.
- The game loads a mod's sounds and models when something asks for them. `DynamicLoadObject` gives `None` when the name is wrong: check for it.
