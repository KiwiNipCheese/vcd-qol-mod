// The weapon in the player's hands. It extends the game's welder, so it has the welder's model, animations, beam and heat;
// only what is different is here.
class EWWeapon extends VCWeap_WeldingLaser_Content;

/** A sound of this mod: Sounds\<File>.ogg. None if the package isn't there, and then the welder's sound stays. */
static function SoundCue MySound( string File )
{
	return SoundCue( DynamicLoadObject( "ExampleWeaponSounds." $ File $ "Cue", class'SoundCue', true ) );
}

simulated function PostBeginPlay()
{
	super.PostBeginPlay();

	if( MySound( "FireStart" ) != None )
		StartFiringSound = MySound( "FireStart" );
	if( MySound( "FireLoop" ) != None )
		FiringLoopSound = MySound( "FireLoop" );
	// the sound for letting go belongs to that animation
	if( MySound( "FireEnd" ) != None && FireEndSAS[0].Events.Length > 0 )
		FireEndSAS[0].Events[0].Sound = MySound( "FireEnd" );
}

defaultproperties
{
   // what lies on the floor when it's dropped
   ItemDropClass=Class'ExampleWeapon.EWDrop'

   // the welder reaches 500, does 1 damage a hit, 10 hits a second, and overheats at 40
   FireTraceRange(0)=1500.0
   WeaponRange=1500.0
   InstantHitDamage(0)=2.0
   HeatMax=60.0
}
