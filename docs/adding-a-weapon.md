# Adding a weapon

Copy [`examples/ExampleWeapon`](../examples/ExampleWeapon). It's a welder with three times the reach and its own sounds, and it's complete:

```
ExampleWeapon\
  mod.txt
  Src\Classes\EWWeapon.uc     the weapon in your hands
  Src\Classes\EWDrop.uc       the same weapon lying on the floor
  Src\Classes\EWMain.uc       the console command that gives you one
  Sounds\FireStart.ogg        its sounds
  Sounds\FireLoop.ogg
  Sounds\FireEnd.ogg
```

Build it, copy the result into `Viscera\Mods`, start a level and type `Mod ExampleWeapon` in the console. One drops on the floor in front of you.

```
powershell -ExecutionPolicy Bypass -File make-mod.ps1 -Mod C:\MyMods\ExampleWeapon
```

A new weapon has no `Replace` line in its `mod.txt`. It doesn't change anything of the game's, so it can't get in the way of other mods.

## Making it yours

1. **Rename it.** The folder, and `ExampleWeapon` and `EW` everywhere in the files: class names and package names have to be different from everyone else's.
2. **Pick what to start from.** `extends VCWeap_WeldingLaser_Content` gives you a working tool with hands, animations, beam and heat. Another of the game's tools works the same way.
3. **Change the numbers** in `defaultproperties`:

| | Welder | |
|---|---|---|
| `FireTraceRange(0)`, `WeaponRange` | 500, 300 | How far it reaches. 50 is about a metre |
| `FireInterval(0)` | 0.1 | Seconds between hits |
| `InstantHitDamage(0)` | 1.0 | Per hit. Most items have 20 to 50 health, what's left after melting has 60. Whole numbers only |
| `InstantHitMomentum(0)` | 1000 | How hard it pushes |
| `HeatMax` | 40 | It overheats after this many hits |

4. **Change what it does.** `ProcessInstantHit` runs for every hit: call `super.ProcessInstantHit(...)` and add your own. The
   [lightning gun](../examples/LightningGun/Src/Classes/LGWeapon.uc) does that for its arcs and for melting faster.

## What you get for free

- Picking it up, dropping it when you switch tools, and saving it, both on the floor and in your hands. That comes from `PickupItemClass` in the drop, `ItemDropClass` in
  the weapon, and extending the game's classes.
- It works next to other weapon mods. Picked-up tools are carried one at a time, so taking another one drops this one.

## How players get it

The example uses a console command. Other ways:

- **Lying in every level:** spawn an `EWDrop` in `LevelStarted`. Look first whether there is one already, or every time a save is loaded there's one more.
- **In place of something in the level:** the lightning gun changes `VCDebris.GrabHoldable`, so that picking up a certain prop gives the weapon.

## Its sounds

Put `.ogg` files in `Sounds`. `make-mod.ps1` packs them into `ExampleWeaponSounds.upk`, and `Zap.ogg` can then be loaded as `ExampleWeaponSounds.ZapCue`. A name that ends in `Loop`
repeats. More in [custom sounds, models and textures](custom-content.md).

## Its model

- **On the floor:** set `StaticMesh` in the drop's `StaticMeshComp0`, as in the comment in `EWDrop.uc`. Any model that's already in the game works right away.
- **In your hands:** harder. The model has to be on the skeleton of the tool you started from, bone for bone, or its animations don't fit. Changing the numbers and sounds
  of an existing tool is a much easier first mod.
