# Custom sounds, models and textures

The game keeps these in packages, `.upk` files. You make one with the Unreal editor that comes with the game, put it in your mod's
`Content` folder, and load what's in it by name.

## Sounds: the easy way

Put `.ogg` files (Ogg Vorbis; Audacity: File > Export) in your mod's `Sounds` folder. `make-mod.ps1` packs them into `MyModSounds.upk`, no editor needed:

- `Zap.ogg` becomes `MyModSounds.ZapCue`.
- A name ending in `Loop` repeats until the game stops it: `FireLoop.ogg`, `MyModSounds.FireLoopCue`.
- Volume and distances are the welder's. For others, run `tools/pack-sounds.ps1` yourself, with `-Volume`, `-FullVolumeRadius` and `-SilentRadius`.

See [`examples/ExampleWeapon`](../examples/ExampleWeapon) for sounds in use.

## Making a package in the editor

For models, textures and anything else. These steps are how the editor is meant to work; we haven't tried every kind of file ourselves.

1. Start the editor: a shortcut to `Binaries\Win64\UDK.exe` with ` editor` after the path.
2. In the Content Browser, choose Import and pick your file.
3. Give it a **new package name** and an object name. Start the package's name with your mod's name (`MyModSounds`): it has to be different from every
   other package in the game and in other people's mods. Never save over one of the game's packages.
4. Save the package into your mod's `Content` folder. Its file name is the package name: `MyModSounds.upk`.

`make-mod.ps1` copies everything in `Content` next to your compiled code.

| File | Notes |
|---|---|
| Sounds | WAV, 16-bit. Make a SoundCue from the sound: that's what the game plays, with volume, distance and looping |
| Textures | TGA or PNG, with sides of 256, 512, 1024... |
| Models that don't bend | FBX. This is a 2013 engine, so newer FBX files may need exporting in an older version |
| Models with bones (tools in the hand, bodies) | The skeleton has to be the game's own, bone for bone. In our tests FBX changed it; the older PSK format kept it |

## Using it

```unrealscript
var SoundCue Zap;

Zap = SoundCue( DynamicLoadObject( "MyModSounds.ZapCue", class'SoundCue', true ) );
if( Zap != None )
	PlaySound( Zap );
```

The same goes for `class'StaticMesh'`, `class'SkeletalMesh'`, `class'Texture2D'`, `class'AnimSet'` and `class'ParticleSystem'`. The name is
`Package.Object`, or `Package.Group.Object` if you put it in a group. In the Content Browser, right-click an object to copy its full name.

The game's own sounds and models can be used the same way, without copying them:

```unrealscript
SoundCue( DynamicLoadObject( "GP_Tools2.Welder.A_VC_WeldingLaser_FireStart_Cue", class'SoundCue', true ) )
```

## Replacing a sound or model of the game

Don't replace the game's package. Change the script that uses it, so it uses yours. For a tool, a new weapon class with your sounds in it, or
a changed function that sets them. `LGWeapon.UseOwnSounds` in the [lightning gun](../examples/LightningGun/Src/Classes/LGWeapon.uc) does this for firing
sounds, and leaves the original in place if the package is missing.

## Firing sounds that loop

- The loop needs a **Looping** node in its SoundCue, or it plays once and stops.
- Its end has to run smoothly into its beginning, or it ticks every time around.
- Give start, loop and end the same volume in their cues. The welder's use 0.6, a full-volume radius of 512, and fade out at 1200.

## Sharing

Only share files you made or have permission to share. "I found it on YouTube" isn't permission. Don't put the game's own packages in your mod:
everyone who plays it already has them.
