// ==========================================================================================
// What others see in the hands of someone with the lightning gun (and you, in third person): the gun itself, where the
// welder's model would be. By SwiftPawn35 (from the add-on "Lightning gun model" 1.0), built in with their permission.
//
// The welder stays underneath, hidden, because the beam and the flashes hang on it. Only what this player sees: nothing is
// replicated. One of these looks after all the guns in a level. LGProp calls Fit().
// ==========================================================================================
class LGHeldModel extends Actor
	notplaceable;

// From the hand socket to the gun's model. Worked out from the meshes themselves: the first-person gun is the level's gun at
// 0.8 scale on the welder's first-person rig, and that welder is vertex for vertex the third-person one.
const GUN_SCALE	= 0.76;
const TIP		= 3.0;			// its barrel is this much longer than the welder's

struct GunInfo
{
	var RSWeaponProp			Prop;
	var SkeletalMeshComponent	Was, Hand;		// the welder, and what holds it
	var StaticMeshComponent		Gun;
	var SkeletalMeshComponent	Grip;
};
var array<GunInfo>	Guns;
var StaticMesh		GunMesh;
var SkeletalMesh	GripMesh;
var bool			bLooked;

// Dresses a gun that has just been put in someone's hands.
static function Fit(RSWeaponProp Prop)
{
	if( Prop != None && Prop.WorldInfo.NetMode != NM_DedicatedServer )
		Dress(Prop);
}

static final function Dress(RSWeaponProp Prop)
{
	local LGHeldModel G;

	foreach Prop.WorldInfo.DynamicActors(class'LGHeldModel', G)
		break;
	if( G == None )
		G = Prop.WorldInfo.Spawn(class'LGHeldModel');
	if( G != None )
		G.PutOn(Prop);
}

event Tick(float DeltaTime)
{
	if( WorldInfo.NetMode != NM_DedicatedServer )
		Update();
}

final function Update()
{
	local int i;
	local bool bHide;

	for( i = Guns.Length - 1; i >= 0; i-- )
	{
		if( Guns[i].Prop == None || Guns[i].Prop.bDeleteMe || Guns[i].Prop.Mesh != Guns[i].Was || Guns[i].Prop.OwnerMesh != Guns[i].Hand || !Guns[i].Was.bAttached )
		{
			TakeOff(i);
			continue;
		}
		// In first person you have the other model in your hands.
		bHide = Guns[i].Hand.bOwnerNoSee;
		Sync(Guns[i].Gun, Guns[i].Hand, bHide);
		if( Guns[i].Grip != None )
		{
			Sync(Guns[i].Grip, Guns[i].Hand, bHide);
			if( !HasGrip(Guns[i].Prop) )
				Guns[i].Grip.SetHidden(true);
		}
	}
}

// The holder and the host know whether the grip has been screwed on yet. Everyone else just sees it on.
final function bool HasGrip(RSWeaponProp Prop)
{
	local LGWeapon W;

	W = LGWeapon(Prop.Weapon);
	if( W == None && Prop.Instigator != None )
		W = LGWeapon(Prop.Instigator.Weapon);
	return W == None || W.GripState != 1;
}

final function Sync(PrimitiveComponent C, SkeletalMeshComponent Hand, bool bHide)
{
	if( C.bOwnerNoSee != bHide )
		C.SetOwnerNoSee(bHide);
	if( C.bOnlyOwnerSee != Hand.bOnlyOwnerSee )
		C.SetOnlyOwnerSee(Hand.bOnlyOwnerSee);
	if( C.HiddenGame != Hand.HiddenGame )
		C.SetHidden(Hand.HiddenGame);
}

final function PutOn(RSWeaponProp Prop)
{
	local StaticMeshComponent Gun;
	local SkeletalMeshComponent Grip, Hand;
	local VCWeapProp_WeldingLaser Welder;
	local int i;

	Hand = Prop.OwnerMesh;
	// Another model than the welder's: a newer version of that mod brings its own.
	if( Hand == None || Prop.Mesh == None || !Prop.Mesh.bAttached || Prop.Mesh.SkeletalMesh == None || Prop.Mesh.SkeletalMesh.Name != 'SK_GP_WeldingLaser_3rd' )
		return;
	// Dressed already.
	if( Prop.Mesh.HiddenGame )
		return;
	if( !bLooked )
	{
		bLooked = true;
		GunMesh = StaticMesh(DynamicLoadObject("GP_Objects.LG.S_GP_LightningGun", class'StaticMesh', true));
		GripMesh = SkeletalMesh(DynamicLoadObject("ProgLightningGun_GripWorld.Tool.Part", class'SkeletalMesh', true));
	}
	if( GunMesh == None )
		return;

	Gun = new(Prop) class'StaticMeshComponent';
	Gun.SetStaticMesh(GunMesh);
	Place(Gun, Hand, Prop.AttachmentSocket);
	if( GripMesh != None )
	{
		Grip = new(Prop) class'SkeletalMeshComponent';
		Grip.SetSkeletalMesh(GripMesh);
		Grip.bForceRefpose = 1;
		Place(Grip, Hand, Prop.AttachmentSocket);
	}

	// The beam and the flash still hang on the welder, so that has to keep moving along.
	Prop.Mesh.bUpdateSkelWhenNotRendered = true;
	Prop.Mesh.SetHidden(true);
	Welder = VCWeapProp_WeldingLaser(Prop);
	if( Welder != None && Welder.LaserBeamPSC != None )
		Welder.LaserBeamPSC.SetTranslation(vect(1,0,0) * TIP);
	for( i = 0; i < Prop.MuzzleFlashPSC.Length; i++ )
	{
		if( Prop.MuzzleFlashPSC[i] != None )
			Prop.MuzzleFlashPSC[i].SetTranslation(vect(1,0,0) * TIP);
	}

	i = Guns.Length;
	Guns.Length = i + 1;
	Guns[i].Prop = Prop;
	Guns[i].Was = Prop.Mesh;
	Guns[i].Hand = Hand;
	Guns[i].Gun = Gun;
	Guns[i].Grip = Grip;
}

final function Place(PrimitiveComponent C, SkeletalMeshComponent Hand, name Socket)
{
	C.SetTranslation(vect(19.967, -0.032, 4.864));
	C.SetRotation(rot(1409, 0, 30));
	C.SetScale(GUN_SCALE);
	C.SetTraceBlocking(false, false);
	C.SetActorCollision(false, false);
	C.SetBlockRigidBody(false);
	C.SetShadowParent(Hand);
	C.SetLightEnvironment(Hand.LightEnvironment);
	C.SetOwnerNoSee(Hand.bOwnerNoSee);
	Hand.AttachComponentToSocket(C, Socket);
}

final function TakeOff(int i)
{
	if( Guns[i].Hand != None )
	{
		if( Guns[i].Gun != None )
			Guns[i].Hand.DetachComponent(Guns[i].Gun);
		if( Guns[i].Grip != None )
			Guns[i].Hand.DetachComponent(Guns[i].Grip);
	}
	if( Guns[i].Was != None && Guns[i].Was.bAttached )
		Guns[i].Was.SetHidden(false);
	Guns.Remove(i, 1);
}

event Destroyed()
{
	while( Guns.Length > 0 )
		TakeOff(Guns.Length - 1);
	super.Destroyed();
}

defaultproperties
{
	RemoteRole=ROLE_None
	TickGroup=TG_PostAsyncWork
}
