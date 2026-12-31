// ==========================================================================================
// Lightning Gun: the game's cut "lighting gun" (only ever a level prop, GP_Objects.LG.S_GP_LightningGun) made usable.
//
// It is the welding laser underneath: same rig, beam, sounds, welding and burning. What's different:
// - Burning: items melt into the same smaller lumps and scorch marks as with the welder, ItemDamage times as fast. The
//   melted lumps themselves (6 s with the welder) go quickly too and leave only the scorch mark.
// - Arcs: every beam hit also strikes up to MaxArcs loose objects within ArcRadius of where the beam lands, drawn as extra
//   beams for the shooter. They burn melted lumps and only push anything else, so nothing is lost that wasn't aimed at.
// - Holding the beam on a bare wall leaves a lightning scar (the game's own weldable scar) instead of a hole and a fire.
// - Blue: beam, arcs, sparks and muzzle flash come from ProgFX_LightningGun.upk (without it the welder's red stays).
// - The grip: a gun nobody has used has none. The first pickup plays LG_FitGrip, which screws the welder's side handle
//   on; the gun keeps it from then on, also when dropped or saved.
// Models, animations and sounds: LGKit_Gun (made from the Blender files).
// ==========================================================================================
class LGWeapon extends VCWeap_WeldingLaser_Content;

const MAX_ARCS = 4;

var() float				ArcRadius;			// uu around the beam's end that arcs reach
var() int				MaxArcs;			// at most MAX_ARCS
var() int				ItemDamage;			// per beam hit (10 a second); the welder does 1
var() int				LumpDamage;			// the same, on melted lumps
var() float				LumpPush;			// of the beam's push, on melted lumps: they stay under the beam
var() int				ArcLumpDamage;		// per arc hit, on melted lumps only
var() float				ArcMomentumScale;	// of the beam's push
var() ParticleSystem	ArcTemplate;		// a beam with a 'LinkBeamEnd' target parameter
var() SoundCue			ArcSound;			// when an arc finds a new object (shooter only)
var() int				ScarHits;			// beam hits on one bare spot before it scars
var() string			BlueFXPackage;		// the blue copy of the welder's effects ("" = keep the welder's)
var() string			SoundPackage;		// firing sounds ("" = keep the welder's)
var() float				ScarSpotRadius;

var   vector					ScarSpot;
var   float						ScarDamage;
var   VCDebris					ArcTargets[MAX_ARCS];
var   ParticleSystemComponent	ArcPSC[MAX_ARCS];
var   float						NextArcPick;

var   class<LGKit>				KitClass;
var   LGKit						Kit;

// This gun's permanent modification.
// 0 = not received yet, 1 = bare, 2 = grip fitted. Set before pickup activation.
var repnotify byte GripState;
var bool bGripAssemblyPlaying;
var AnimSequence GripSequence;
var RSWeaponSAS GripEquipSAS;
var() name FirstPickupSequence;
var() float GripCommitFraction;

replication
{
	if( bNetDirty || bNetInitial )
		GripState;
}

/** Gives Holder a lightning gun in place of the pickup (None = a new, bare one). The grip is set before the gun comes
 * up, so the right animation plays. */
static function LGWeapon EquipOn( Pawn Holder, Actor Pickup )
{
	local LGWeapon Gun;

	Gun = LGWeapon( Holder.CreateInventory( class'LGWeapon', true ) );
	if( Gun == None )
		return None;
	Gun.GripState = (LGDrop(Pickup) != None && LGDrop(Pickup).bGripFitted) ? 2 : 1;
	Gun.bForceNetUpdate = true;
	Holder.InvManager.SetCurrentWeapon( Gun );
	if( Holder.Weapon != Gun && Holder.Weapon != None && Holder.Weapon.IsInState('WeaponPuttingDown') )
	{
		if( !Holder.IsLocallyControlled() )
			Holder.Weapon.ClientWeaponThrown();
		Holder.Weapon.WeaponIsDown();
	}
	return Gun;
}

/** Dropped: the pickup keeps this gun's grip. */
function VCDebris QoLSpawnDrop( vector StartLocation )
{
	local VCDebris Drop;

	Drop = super.QoLSpawnDrop( StartLocation );
	if( LGDrop(Drop) != None )
		LGDrop(Drop).SetGripFitted( GripState == 2 );
	return Drop;
}

simulated function bool PartShown( string PartId )
{
	if( PartId != "LightningGun_Grip" && PartId != "LightningGun_GripBolt" )
		return true;
	return GripState == 2 || bGripAssemblyPlaying;
}

/** The gun's own model before the first-person setup; its parts and animations after it. */
simulated function AttachWeaponTo( SkeletalMeshComponent MeshCpnt, optional Name SocketName )
{
	if( Kit == None )
		Kit = new(self) KitClass;
	Kit.PreAttach( self );
	super.AttachWeaponTo( MeshCpnt, SocketName );
	Kit.PostAttach();
}

simulated event Tick( float DT )
{
	super.Tick( DT );
	if( Kit != None )
		Kit.SyncParts();
}

simulated function AnimSequence FindGripSequence()
{
	local AnimSet A;
	local int i;
	if( GripSequence != None )
		return GripSequence;
	if( KitClass == None || KitClass.default.AnimSetPath == "" )
		return None;
	// Also on the server: deterministic timing without rendering first-person parts.
	A = AnimSet(DynamicLoadObject(KitClass.default.AnimSetPath, class'AnimSet', true));
	if( A != None )
		for( i = 0; i < A.Sequences.Length; i++ )
			if( A.Sequences[i].SequenceName == FirstPickupSequence && A.Sequences[i].SequenceLength > 0 )
			{
				GripSequence = A.Sequences[i];
				return GripSequence;
			}
	return None;
}

simulated function bool ShouldAssembleGrip()
{
	return GripState == 1 && FindGripSequence() != None;
}

simulated function float GetEquipTime()
{
	if( bGripAssemblyPlaying )
		return GripSequence.SequenceLength;
	return super.GetEquipTime();
}

simulated function TimeWeaponEquipping()
{
	bGripAssemblyPlaying = ShouldAssembleGrip();
	super.TimeWeaponEquipping();
	if( Role == ROLE_Authority && bGripAssemblyPlaying )
		SetTimer(GripSequence.SequenceLength * FClamp(KitClass != None ? KitClass.default.FirstPickupCommitFraction : GripCommitFraction, 0.01, 1.0), false, nameof(CommitGrip));
	RefreshGripParts();
}

simulated function PlayWeaponEquip()
{
	if( !bGripAssemblyPlaying )
	{
		super.PlayWeaponEquip();
		return;
	}
	if( Role == ROLE_Authority && RSPawn(Instigator) != None )
		RSPawn(Instigator).PlayWeaponEvent(WeapEvent_Equip);
	if( Instigator == None || !Instigator.IsFirstPerson() )
		return;
	GripEquipSAS = new(self) class'RSWeaponSAS'(EquipSAS);
	GripEquipSAS.WeapAnim = FirstPickupSequence;
	GripEquipSAS.ArmsAnim = '';
	GripEquipSAS.Duration = GripSequence.SequenceLength;
	GripEquipSAS.Events.Length = 0;
	GripEquipSAS.ChainedSAS = None;
	if( Kit != None )
		Kit.AddSounds(GripEquipSAS, FirstPickupSequence);
	PlaySoundAnimSequence(GripEquipSAS, GripSequence.SequenceLength, true);
}

function CommitGrip()
{
	if( GripState != 1 || !bGripAssemblyPlaying || !IsInState('WeaponEquipping') || Instigator == None || Instigator.Health <= 0 )
		return;
	GripState = 2;
	bForceNetUpdate = true;
	RefreshGripParts();
}

function SetGrip( bool bFitted )
{
	ClearTimer(nameof(CommitGrip));
	GripState = bFitted ? 2 : 1;
	bForceNetUpdate = true;
	RefreshGripParts();
}

simulated function RefreshGripParts()
{
	if( Kit != None && Kit.W != None )
		Kit.AttachParts();
}

simulated event ReplicatedEvent(name VarName)
{
	if( VarName == 'GripState' )
	{
		// Inventory can become current before its initial state arrives on a client.
		if( GripState == 1 && IsInState('WeaponEquipping') && !bGripAssemblyPlaying && ShouldAssembleGrip() )
			TimeWeaponEquipping();
		else
			RefreshGripParts();
	}
	else
		super.ReplicatedEvent(VarName);
}

simulated state WeaponEquipping
{
	simulated function WeaponEquipped()
	{
		// A marker on the final frame shares the equip timer's deadline. Commit
		// before EndState clears timers, regardless of the timer iteration order.
		if( Role == ROLE_Authority && bGripAssemblyPlaying )
			CommitGrip();
		super.WeaponEquipped();
	}

	simulated event EndState(name NextStateName)
	{
		ClearTimer(nameof(CommitGrip));
		bGripAssemblyPlaying = false;
		super.EndState(NextStateName);
		RefreshGripParts();
	}
}

/*==========================================================================================
                     End of Variables
 ==========================================================================================*/

simulated function PostBeginPlay()
{
	super.PostBeginPlay();
	if( Role == ROLE_Authority && GripState == 0 )
		GripState = 1;
	UseBlueFX();
	UseOwnSounds();
}

/** The gun's own firing sounds (their own package); without the package the welder's stay. */
simulated function UseOwnSounds()
{
	local SoundCue C;
	local int i;

	if( SoundPackage == "" )
		return;
	C = SoundCue( DynamicLoadObject( SoundPackage $ ".A_LG_FireStartCue", class'SoundCue', true ) );
	if( C != None )
		StartFiringSound = C;
	C = SoundCue( DynamicLoadObject( SoundPackage $ ".A_LG_FireLoopCue", class'SoundCue', true ) );
	if( C != None )
		FiringLoopSound = C;
	C = SoundCue( DynamicLoadObject( SoundPackage $ ".A_LG_FireEndCue", class'SoundCue', true ) );
	if( C != None )
		for( i = 0; i < FireEndSAS.Length; i++ )
			if( FireEndSAS[i] != None && FireEndSAS[i].Events.Length > 0 )
				FireEndSAS[i].Events[0].Sound = C;
}

/** One of the welder's effects from the blue copy, or None when the package isn't installed. */
static function ParticleSystem BlueFX( string FXName )
{
	if( default.BlueFXPackage == "" )
		return None;
	return ParticleSystem( DynamicLoadObject( default.BlueFXPackage $ ".Particles." $ FXName, class'ParticleSystem', true ) );
}

/** Beam, arcs, impact and muzzle flash in blue (before the effects are attached; templates are per weapon). */
simulated function UseBlueFX()
{
	local ParticleSystem PS;
	local int i;

	if( WorldInfo.NetMode == NM_DedicatedServer )
		return;
	PS = BlueFX( "P_WP_WeldingLaser_Beam01" );
	if( PS != None )
	{
		LaserBeamPSC.SetTemplate( PS );
		ArcTemplate = PS;
	}
	PS = BlueFX( "P_GP_Laser_EndEffect2" );
	if( PS != None )
		LaserEndPSC.SetTemplate( PS );
	PS = BlueFX( "P_GP_LaserMuzzleEffect01" );
	if( PS != None )
		for( i = 0; i < FirstPersonMuzzleFlashTemplate.Length; i++ )
			if( FirstPersonMuzzleFlashTemplate[i] != None )
			{
				FirstPersonMuzzleFlashTemplate[i] = PS;
				if( i < MuzzleFlashPSC.Length && MuzzleFlashPSC[i] != None )
					MuzzleFlashPSC[i].SetTemplate( PS );
			}
}

simulated function ProcessInstantHit( byte FiringMode, ImpactInfo Impact, optional int NumHits )
{
	BareDamage = 0;		// the welder's own hole + fire needs 8 hits in a row on one spot: never let it count up

	// Only loose objects burn faster: people, sentry guns and the rest take what the welder does.
	if( IsLump( VCDebris(Impact.HitActor) ) )
	{
		InstantHitDamage[FiringMode] = LumpDamage;
		InstantHitMomentum[FiringMode] *= LumpPush;
	}
	else if( VCDebris(Impact.HitActor) != None )
		InstantHitDamage[FiringMode] = ItemDamage;
	super.ProcessInstantHit( FiringMode, Impact, NumHits );
	InstantHitDamage[FiringMode] = default.InstantHitDamage[FiringMode];
	InstantHitMomentum[FiringMode] = default.InstantHitMomentum[FiringMode];

	if( Role < ROLE_Authority || Impact.HitActor == None || Pawn(Impact.HitActor) != None )
		return;
	if( bCausingDamage && Impact.HitActor.bWorldGeometry )
		ScarHit( Impact );
	ArcDamage( FiringMode, Impact, Max(NumHits, 1) );
}

/** The beam held on one bare spot leaves a lightning scar (weldable, like the ones the game places). */
function ScarHit( ImpactInfo Impact )
{
	if( VSize(Impact.HitLocation - ScarSpot) >= ScarSpotRadius )
	{
		ScarSpot = Impact.HitLocation;
		ScarDamage = 0;
		return;
	}
	ScarDamage += 1.0;
	if( ScarDamage < ScarHits )
		return;
	Spawn( class'VCSplat_LightningScar',,, Impact.HitLocation - Impact.RayDir * 4, rotator(-Impact.HitNormal) + rot(0,0,1) * Rand(65536) );
	ScarSpot = vect(0,0,0);
	ScarDamage = 0;
}

/** Loose objects the arcs can strike from Loc (not the one the beam hit, held ones or dropped tools). */
simulated function bool ArcCandidate( VCDebris D, Actor HitActor )
{
	return D != None && !D.bDeleteMe && D != HitActor && !D.bHeld && VCItemDrop_WeldingLaser(D) == None;
}

/** What's left of an object after melting. */
static final function bool IsLump( VCDebris D )
{
	return VCDebris_BurntRubbish(D) != None || VCDebris_BurntViscera(D) != None || (D != None && D.GetDebrisType() == DST_Burned);
}

/** Server: the arcs' damage and push. */
function ArcDamage( byte FiringMode, ImpactInfo Impact, int NumHits )
{
	local VCDebris D;
	local float Mass, Momentum;
	local int n;

	foreach VisibleCollidingActors( class'VCDebris', D, ArcRadius, Impact.HitLocation + Impact.HitNormal * 4, true )
	{
		if( !ArcCandidate( D, Impact.HitActor ) )
			continue;
		Mass = 0;
		if( D.Mesh != None && D.Mesh.GetRootBodyInstance() != None )
			Mass = D.Mesh.GetRootBodyInstance().GetBodyMass();
		Momentum = InstantHitMomentum[FiringMode] * ArcMomentumScale;
		if( Mass < 0.2 )
			Momentum *= Mass / 0.2;
		D.TakeDamage( IsLump( D ) ? ArcLumpDamage * NumHits : 0, Instigator != None ? Instigator.Controller : None,
					D.Location, Momentum * Normal(D.Location - Impact.HitLocation) * NumHits,
					InstantHitDamageTypes[FiringMode],, self );
		if( ++n >= Min(MaxArcs, MAX_ARCS) )
			break;
	}
}

simulated function UpdateBeamEffects( vector FlashLocation, rotator HitRotation, Actor HitActor )
{
	super.UpdateBeamEffects( FlashLocation, HitRotation, HitActor );
	UpdateArcs( FlashLocation, HitActor );
}

/** Shooter's view: the arcs as extra beams from where the beam lands to the objects they strike. */
simulated function UpdateArcs( vector Loc, Actor HitActor )
{
	local VCDebris D;
	local int i, n;
	local bool bNew;

	if( WorldInfo.NetMode == NM_DedicatedServer || ArcTemplate == None )
		return;
	if( HitActor == None )
	{
		ClearArcs();
		return;
	}
	if( WorldInfo.TimeSeconds >= NextArcPick )
	{
		NextArcPick = WorldInfo.TimeSeconds + 0.1 + FRand() * 0.1;		// re-pick often: the arcs flicker between objects
		n = 0;
		foreach VisibleCollidingActors( class'VCDebris', D, ArcRadius, Loc, true )
		{
			if( !ArcCandidate( D, HitActor ) )
				continue;
			if( ArcTargets[n] != D )
				bNew = true;
			ArcTargets[n] = D;
			if( ++n >= Min(MaxArcs, MAX_ARCS) )
				break;
		}
		for( i = n; i < MAX_ARCS; i++ )
			ArcTargets[i] = None;
		if( bNew && ArcSound != None )
			PlaySound( ArcSound, true,,, Loc );
	}
	for( i = 0; i < MAX_ARCS; i++ )
	{
		if( ArcTargets[i] == None || ArcTargets[i].bDeleteMe )
		{
			StopArc( i );
			continue;
		}
		if( ArcPSC[i] == None )
			ArcPSC[i] = WorldInfo.MyEmitterPool.SpawnEmitter( ArcTemplate, Loc );
		if( ArcPSC[i] == None )
			continue;
		ArcPSC[i].SetTranslation( Loc );
		ArcPSC[i].SetVectorParameter( 'LinkBeamEnd', ArcTargets[i].Location + VRand() * 6.0 );
	}
}

simulated function StopArc( int i )
{
	if( ArcPSC[i] != None )
		ArcPSC[i].DeactivateSystem();		// the pool takes it back once it has faded
	ArcPSC[i] = None;
	ArcTargets[i] = None;
}

simulated function ClearArcs()
{
	local int i;

	for( i = 0; i < MAX_ARCS; i++ )
		StopArc( i );
}

simulated function StopFirstPersonFireEffects( byte FireModeNum )
{
	super.StopFirstPersonFireEffects( FireModeNum );
	ClearArcs();
}

simulated function DetachMuzzleFlashes()
{
	super.DetachMuzzleFlashes();
	ClearArcs();
}

simulated event Destroyed()
{
	ClearArcs();
	if( Kit != None )
		Kit.ClearParts();
	super.Destroyed();
}

defaultproperties
{
   // The welder spins its front end (b_gun_end) with every shot; here that bone carries the bulbs and the conduit.
   SpinnerFireImpulse=0.0
   FirstPickupSequence=LG_FitGrip
   GripCommitFraction=0.8
   Begin Object Name=MFLight1
      TimeShift.Empty
      TimeShift(0)=(StartTime=0.0,Radius=160.0,Brightness=6.0,LightColor=(B=255,G=40,R=0,A=255))
      TimeShift(1)=(StartTime=0.06,Radius=256.0,Brightness=8.0,LightColor=(B=255,G=96,R=16,A=255))
      TimeShift(2)=(StartTime=0.12,Radius=192.0,Brightness=6.0,LightColor=(B=255,G=40,R=0,A=255))
      TimeShift(3)=(StartTime=0.25,Radius=64.0,Brightness=0.0,LightColor=(B=255,G=0,R=0,A=255))
      LightColor=(B=255,G=40,R=0,A=255)
   End Object
   BlueFXPackage="ProgFX_LightningGun"
   SoundPackage="ProgSounds_LightningGun"
   ThirdPersonPropClass=Class'VCDLightningGun.LGProp'
   ArcRadius=160.0
   MaxArcs=3
   ItemDamage=3
   LumpDamage=6
   LumpPush=0.2
   ArcLumpDamage=3
   ArcMomentumScale=0.5
   ArcTemplate=ParticleSystem'FX_Tools.Particles.P_WP_WeldingLaser_Beam01'
   ArcSound=SoundCue'GP_Tools2.Welder.A_VC_WeldingLaser_Impact_Cue'
   ScarHits=10
   ScarSpotRadius=24.0
   KitClass=Class'VCDLightningGun.LGKit_Gun'
   ItemDropClass=Class'VCDLightningGun.LGDrop'
}
