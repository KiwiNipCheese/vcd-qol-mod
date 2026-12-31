// The lightning gun lying around: grabbing it equips it, switching tools drops it as this again. Same model, ID and burnt
// remains as the game's own prop, so the punch-out still counts it where the game does. The incinerator takes it.
class LGDrop extends VCItemDrop_WeldingLaser_Content
	placeable;

var repnotify bool bGripFitted;
var SkeletalMeshComponent GripVisual;

replication
{
	if( bNetDirty || bNetInitial )
		bGripFitted;
}

/** The welder's pickup code, with the grip handed over before the gun comes up. */
function SwitchToItemWeapon()
{
	ClearTimer( nameof(AdjustHoldMovement) );
	if( Role < ROLE_Authority || IsTimerActive(nameof(DestroyTimer)) || LastHolder == None || VCWeap_Hands(LastHolder.Weapon) == None )
		return;
	if( LastHolder.Weapon.IsInState('WeaponFiring') )
		LastHolder.Weapon.GotoState('Active');
	if( class'LGWeapon'.static.EquipOn( LastHolder, self ) != None )
		Die();
}

function SetGripFitted(bool bFitted)
{
	bGripFitted = bFitted;
	bForceNetUpdate = true;
	UpdateGripVisual();
}

simulated function PostBeginPlay()
{
	super.PostBeginPlay();
	UpdateGripVisual();
}

simulated function UpdateGripVisual()
{
	GripVisual = class'LGGripVisual'.static.Update(self, GripVisual, bGripFitted);
}

simulated event ReplicatedEvent(name VarName)
{
	if( VarName == 'bGripFitted' )
		UpdateGripVisual();
	else
		super.ReplicatedEvent(VarName);
}

function string GenericSerialize(optional out JSonObject ObjectData, optional out array<string> DataList)
{
	local string S;
	S = super.GenericSerialize(ObjectData, DataList);
	if( ObjectData == None || S == "" )
		return S;
	ObjectData.SetBoolValue("LGGripFitted", bGripFitted);
	return class'JSonObject'.static.EncodeJson(ObjectData);
}

function Deserialize(JSonObject Data)
{
	super.Deserialize(Data);
	if( !bDeleteMe )
		SetGripFitted(Data.GetBoolValue("LGGripFitted"));
}

simulated event Destroyed()
{
	if( GripVisual != None )
		DetachComponent(GripVisual);
	super.Destroyed();
}

simulated function bool DontEatBy( Actor Eater )
{
	return false;
}

defaultproperties
{
   Begin Object Name=StaticMeshComp0
      StaticMesh=StaticMesh'GP_Objects.LG.S_GP_LightningGun'
   End Object
   PickupItemClass=Class'VCDLightningGun.LGWeapon'
   ID="LightningGun"
   ImpactGroup="LightningGun"
   bCountAsMess=True
   bAttachBurntEffect=True
   Health=20.0
   ImpactSound=SoundCue'GP_Tools2.Welder.A_VC_WeldingLaser_Impact_Cue'
   PickupSound=SoundCue'GP_Tools2.Welder.A_VC_WeldingLaser_Pullout_Cue'
   BurntOfferings.Empty
   BurntOfferings(0)=(Class=Class'VisceraGame.VCDebris_BurntRubbish_Bucket',Template=None,Offset=(X=0.0,Y=0.0,Z=0.0),Rotation=(Pitch=0,Yaw=0,Roll=0),RotationMode=SRM_Random)
}
