# Lightning gun

The game has a lightning gun lying around in Cryogenesis that was never usable. This mod makes it a tool: it melts things faster than the laser
welder, and burns away what's left of them.

Only the code is here. The models, animations, effects and sounds come with the finished mod, so this folder shows how it's done but won't play by itself.

| | |
|---|---|
| `LGDebris`, `LGPawn` | The two changed game functions, one line each: grabbing the prop, and saving what's in your hands |
| `LGEquip` | An actor with a timer, because classes that change functions can't have one |
| `LGWeapon` | The gun itself, a new weapon based on the welder: damage, arcs, own sounds, fitting the grip |
| `LGDrop` | The gun on the floor; saves and loads whether it has its grip |
| `LGProp`, `LGBeamLight` | What other players see |
| `LGKit`, `LGKit_Gun`, `LGGripVisual` | Its parts, materials and animations |
| `LGMain` | Console commands: `Mod LightningGun`, `Mod Grip on`, `Mod Grip off` |
