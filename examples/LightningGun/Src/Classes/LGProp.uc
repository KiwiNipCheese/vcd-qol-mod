// What other players see: the lightning gun's own model (LGHeldModel) on the welder's prop, with blue effects.
class LGProp extends VCWeapProp_WeldingLaser_Content;

simulated function AttachTo( RSPawn OwnerPawn )
{
	local ParticleSystem PS;
	local int i;

	super.AttachTo( OwnerPawn );		// creates the muzzle flashes from the weapon class's (red) templates

	if( WorldInfo.NetMode == NM_DedicatedServer )
		return;
	PS = class'LGWeapon'.static.BlueFX( "P_WP_WeldingLaser_Beam01" );
	if( PS != None )
		LaserBeamPSC.SetTemplate( PS );
	PS = class'LGWeapon'.static.BlueFX( "P_GP_Laser_EndEffect2" );
	if( PS != None )
		LaserEndPSC.SetTemplate( PS );
	PS = class'LGWeapon'.static.BlueFX( "P_GP_LaserMuzzleEffect01" );
	if( PS != None )
		for( i = 0; i < MuzzleFlashPSC.Length; i++ )
			if( MuzzleFlashPSC[i] != None )
				MuzzleFlashPSC[i].SetTemplate( PS );
	class'LGHeldModel'.static.Fit( self );
}

simulated function AttachBeamLight()
{
	if( BeamLightActor == None )
		BeamLightActor = Spawn( class'LGBeamLight', self,, Location );
	super.AttachBeamLight();
}

defaultproperties
{
}
