// The gun's own model, parts and animations on the welder's first-person rig: a base model (the hands), extra meshes that
// share its skeleton, and an AnimSet whose animations replace the welder's. Sounds play at the frames marked in Blender.
// The data is in LGKit_Gun.
class LGKit extends Object;

struct LGPart
{
	var string	Id;
	var string	Slot;
	var string	MeshPath;
	var string	Mat0, Mat1, Mat2;
};
struct LGAnim
{
	var name	Seq;		// animation (Blender action) name
	var string	Kind;		// "Fidget" or "Replace"
	var string	Requires;	// Fidget: upgrade Id needed ("" = always)
	var float	Chance;		// Fidget: chance to play instead of an idle, once the cooldown is over
	var float	Cooldown;	// Fidget: seconds before it can play again (plus up to the same again at random)
};
struct LGAnimSound
{
	var name	Seq;
	var float	Time;		// fraction of the animation (0 = first frame, 1 = last)
	var string	Cue;		// SoundCue path in the game's packages
};

var string					Tool;			// shown in messages
var string					BaseMesh;		// the mod's base model ("" = keep the stock one)
var string					AnimSetPath;	// the mod's AnimSet ("" = none)
var float					FirstPickupCommitFraction;	// from LG_FitGrip's GRIP_FITTED marker
var array<LGPart>			Parts;
var array<LGAnim>			Anims;
var array<LGAnimSound>	Sounds;
var LinearColor				HeatInner, HeatOuter;	// glow of parts with a glow mask, at full heat

var LGWeapon				W;
var bool					bBaseOn;		// the mod's base model is on, so parts go on it
var array<UDKSkeletalMeshComponent>	Comps;
var AnimSet					Set;
var bool					bAnimsReady;

/** Before the weapon's first-person setup: swap in the mod's base model. */
function PreAttach( LGWeapon Weapon )
{
	local SkeletalMesh M;

	W = Weapon;
	if( W.WorldInfo.NetMode == NM_DedicatedServer || W.FPMesh == None || BaseMesh == "" )
		return;
	// Only replaces the stock model: character skins that bring their own hands keep priority.
	if( W.FPMesh.SkeletalMesh != W.default.FPMesh.SkeletalMesh && !bBaseOn )
		return;
	M = SkeletalMesh( DynamicLoadObject( BaseMesh, class'SkeletalMesh', true ) );
	if( M != None )
	{
		// Meshes made by the mod's tools have no sockets: take the stock model's (same skeleton), or effects the
		// weapon attaches to a socket (the welder's beam on MuzzleFlashSocket) have nowhere to go.
		if( M.Sockets.Length == 0 && W.default.FPMesh.SkeletalMesh != None )
			M.Sockets = W.default.FPMesh.SkeletalMesh.Sockets;
		if( W.FPMesh.SkeletalMesh != M )
			W.FPMesh.SetSkeletalMesh( M );
		bBaseOn = true;
	}
}

/** After the weapon's first-person setup: parts and animations. */
function PostAttach()
{
	if( W == None || W.FPMesh == None || W.WorldInfo.NetMode == NM_DedicatedServer )
		return;
	if( bBaseOn )
		AttachParts();
	SetupAnims();
}

/** Attach the wanted upgrade parts (replaces any attached before). */
function AttachParts()
{
	local UDKSkeletalMeshComponent C;
	local SkeletalMesh M;
	local Actor Holder;
	local int i;

	ClearParts();
	if( !bBaseOn )
		return;
	Holder = (W.FPMesh.Owner != None) ? W.FPMesh.Owner : W;
	for( i = 0; i < Parts.Length; i++ )
	{
		if( !W.PartShown( Parts[i].Id ) )
			continue;
		M = SkeletalMesh( DynamicLoadObject( Parts[i].MeshPath, class'SkeletalMesh', true ) );
		if( M == None )
			continue;
		// A copy of the first-person mesh component keeps its FOV, lighting, draw layer and visibility settings.
		C = new(W) class'UDKSkeletalMeshComponent'( W.FPMesh );
		C.SetAnimTreeTemplate( None );
		C.AnimSets.Length = 0;
		C.SetSkeletalMesh( M );
		C.SetPhysicsAsset( None );
		C.SetParentAnimComponent( W.FPMesh );
		// Take only the bones from the tool, and place the part like the tool places itself (same actor, same
		// translation/rotation/scale, kept in sync by SyncParts). By default the engine takes the part's placement
		// from the tool (bTransformFromAnimParent), which turned the mop's parts 90 degrees: the mop is the one tool
		// whose turn sits on its component (Rotation Yaw=-16384) instead of in its mesh (RotOrigin).
		C.bTransformFromAnimParent = 0;
		C.SetTranslation( W.FPMesh.Translation );
		C.SetRotation( W.FPMesh.Rotation );
		C.SetScale( W.FPMesh.Scale );
		C.SetScale3D( W.FPMesh.Scale3D );
		C.SetTraceBlocking( false, false );
		C.SetActorCollision( false, false );
		C.SetBlockRigidBody( false );
		C.CastShadow = false;
		if( Parts[i].Mat0 != "" )
			C.SetMaterial( 0, TexturedMaterial(Parts[i].Mat0) );
		if( Parts[i].Mat1 != "" )
			C.SetMaterial( 1, TexturedMaterial(Parts[i].Mat1) );
		if( Parts[i].Mat2 != "" )
			C.SetMaterial( 2, TexturedMaterial(Parts[i].Mat2) );
		Holder.AttachComponent( C );
		Comps.AddItem( C );
	}
	SyncParts();
}

/** A copy of the tool's body material (slot 1, made for animated meshes) showing other textures: diffuse, normal, specular
 * and, optionally, what glows with heat (green). The tool's own glow mask is painted for the tool's own model: left in, it
 * lit up random areas of another one. So without a mask nothing glows. */
function MaterialInterface TexturedMaterial( string Spec )
{
	local MaterialInstanceConstant MIC;
	local LinearColor NoGlow;
	local array<string> Tex;
	local Texture T;
	local name Params[3];
	local int k;

	Params[0] = 'Tex_Diffuse';
	Params[1] = 'Tex_Normal';
	Params[2] = 'Tex_Specular';
	ParseStringIntoArray( Spec, Tex, "|", false );
	MIC = new(W) class'MaterialInstanceConstant';
	MIC.SetParent( W.FPMesh.GetMaterial(1) );
	MIC.SetScalarParameterValue( 'Blood', 0.0 );
	T = None;
	if( Tex.Length > 3 )
		T = Texture( DynamicLoadObject( Tex[3], class'Texture2D', true ) );
	if( T == None )
		T = Texture( DynamicLoadObject( "EngineResources.Black", class'Texture2D', true ) );
	MIC.SetTextureParameterValue( 'Tex_Mask', T );
	// the mask's red always glows (the welder's core): only its heat part is wanted here
	MIC.SetVectorParameterValue( 'Color_CoreGlow', NoGlow );
	MIC.SetVectorParameterValue( 'Color_CoreGlowInner', NoGlow );
	MIC.SetVectorParameterValue( 'Color_CoreGlowLines', NoGlow );
	MIC.SetVectorParameterValue( 'Color_HeatGlowInner', HeatInner );
	MIC.SetVectorParameterValue( 'Color_HeatGlowOuter', HeatOuter );
	for( k = 0; k < 3 && k < Tex.Length; k++ )
	{
		if( Tex[k] == "" )
			continue;
		T = Texture( DynamicLoadObject( Tex[k], class'Texture2D', true ) );
		if( T != None )
			MIC.SetTextureParameterValue( Params[k], T );
	}
	return MIC;
}

function ClearParts()
{
	local int i;

	for( i = 0; i < Comps.Length; i++ )
		if( Comps[i] != None && Comps[i].Owner != None )
			Comps[i].Owner.DetachComponent( Comps[i] );
	Comps.Length = 0;
}

/** Parts copy the tool's placement, visibility, field of view, lighting and draw layer (all change at runtime). */
function SyncParts()
{
	local int i;

	for( i = 0; i < Comps.Length; i++ )
	{
		if( Comps[i] == None )
			continue;
		if( Comps[i].Translation != W.FPMesh.Translation )
			Comps[i].SetTranslation( W.FPMesh.Translation );
		if( Comps[i].Rotation != W.FPMesh.Rotation )
			Comps[i].SetRotation( W.FPMesh.Rotation );
		if( Comps[i].Scale != W.FPMesh.Scale )
			Comps[i].SetScale( W.FPMesh.Scale );
		if( Comps[i].Scale3D != W.FPMesh.Scale3D )
			Comps[i].SetScale3D( W.FPMesh.Scale3D );
		if( Comps[i].HiddenGame != W.FPMesh.HiddenGame )
			Comps[i].SetHidden( W.FPMesh.HiddenGame );
		if( Comps[i].FOV != W.FPMesh.FOV )
			Comps[i].SetFOV( W.FPMesh.FOV );
		if( Comps[i].LightEnvironment != W.FPMesh.LightEnvironment )
			Comps[i].SetLightEnvironment( W.FPMesh.LightEnvironment );
		if( Comps[i].DepthPriorityGroup != W.FPMesh.DepthPriorityGroup )
			Comps[i].SetDepthPriorityGroup( W.FPMesh.DepthPriorityGroup );
	}
}

/** Add the mod's AnimSet to the tool, make the fidgets' sequences, and put the sounds on replaced animations. */
function SetupAnims()
{
	local int i;

	if( AnimSetPath == "" )
		return;
	if( Set == None )
		Set = AnimSet( DynamicLoadObject( AnimSetPath, class'AnimSet', true ) );
	if( Set == None )
		return;
	if( W.FPMesh.AnimSets.Find( Set ) == INDEX_NONE )
	{
		W.FPMesh.AnimSets.AddItem( Set );	// last in the list wins, so same-named animations replace the game's
		W.FPMesh.UpdateAnimations();
	}
	if( bAnimsReady )
		return;
	bAnimsReady = true;
	for( i = 0; i < Anims.Length; i++ )
		if( W.FPMesh.FindAnimSequence( Anims[i].Seq ) != None )
			ReplaceSounds( Anims[i].Seq );
}

/** The sounds marked in Blender for animation Seq, as events of S. */
function AddSounds( RSWeaponSAS S, name Seq )
{
	local SASEvent E;
	local SoundCue Cue;
	local int i;

	for( i = 0; i < Sounds.Length; i++ )
	{
		if( Sounds[i].Seq != Seq )
			continue;
		Cue = SoundCue( DynamicLoadObject( Sounds[i].Cue, class'SoundCue', true ) );
		if( Cue == None )
			continue;
		E.Sound = Cue;
		E.Time = Sounds[i].Time;
		S.Events.AddItem( E );
	}
}

/** A replaced game animation: its game sounds stay out of sync with the new motion, so use the Blender ones. */
function ReplaceSounds( name Seq )
{
	local array<RSWeaponSAS> L;
	local int i;

	L = W.FireSAS;
	for( i = 0; i < W.IdleSAS.Length; i++ )
		L.AddItem( W.IdleSAS[i] );
	L.AddItem( W.EquipSAS );
	L.AddItem( W.PutDownSAS );
	for( i = 0; i < L.Length; i++ )
	{
		if( L[i] == None || L[i].WeapAnim != Seq )
			continue;
		if( Sounds.Find( 'Seq', Seq ) == INDEX_NONE )
			continue;	// no sounds marked: keep the game's
		L[i].Events.Length = 0;
		AddSounds( L[i], Seq );
	}
}

defaultproperties
{
   FirstPickupCommitFraction=0.8
   HeatInner=(R=0.4,G=1.6,B=4.0,A=1.0)
   HeatOuter=(R=0.0,G=0.4,B=4.0,A=1.0)
}
