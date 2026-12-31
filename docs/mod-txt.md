# mod.txt

A folder in `Viscera\Mods` is a mod if it has a `mod.txt`. Every line is `Key=Value`; lines starting with `#` or `;` are comments.

```
Name=Lightning gun
Version=0.2
Author=Someone
About=One or two sentences for the QoL page.
Main=VCDLightningGun.LGMain
After=SomeOtherMod
Everyone=yes
Replace=VisceraGame.VCDebris.GrabHoldable -> VCDLightningGun.LGDebris.GrabHoldable
```

| Key | | |
|---|---|---|
| `Name` | optional | What players see. Without it, the folder's name |
| `Version` | optional | Shown next to the name, and compared between players in co-op |
| `Author`, `About` | optional | For the QoL page |
| `Main` | optional | A class of yours that extends `QoLMod`: `Package.Class` |
| `Replace` | any number | `Package.Class.Function -> YourPackage.YourClass.Function` |
| `After` | any number | The **folder name** of a mod that has to load before yours, if it's installed |
| `Everyone` | optional | `no` if only the player who wants the mod needs it. Otherwise players who join get a note when their mods differ from the host's |

A line the loader doesn't understand is mentioned in `loader.log` and skipped. Use plain English letters: others turn into `?`.

## The folder's name

When a mod comes as a `.zip`, the loader names its folder after your script package: the one in `Main`, or else in the first `Replace` line. The names of the zip and of the folder
inside it don't matter. `After` and the player's on/off switches go by that name, so keep it the same between versions. A mod without code goes by its folder in the zip.

## Order

Mods load in alphabetical order of their folder names, except that a mod comes after the ones it names with `After`. When two mods
change the same function, **the one loaded last runs first**, and its `super` call goes to the other.

## All or nothing

If one `Replace` line can't be done, the whole mod is left out, so half a mod never runs. The QoL page and `loader.log` say why.
