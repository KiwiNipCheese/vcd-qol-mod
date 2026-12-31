// Swaps the level's lightning gun prop for the gun, a moment after it was picked up (like the welder's pickup). An actor of
// its own because the prop is one of the game's objects, which can't get new functions or timers from a mod.
class LGEquip extends Info;

var VCDebris Prop;

static function Grabbed( VCDebris D, Actor Holder )
{
	local LGEquip E;

	if( D.Role < ROLE_Authority || D.ID != 'LightningGun' || VCDebrisPlaced_Deco(D) == None || Pawn(Holder) == None
		|| Pawn(Holder).InvManager == None || Pawn(Holder).FindInventoryType( class'LGWeapon' ) != None )
		return;
	E = D.Spawn( class'LGEquip' );
	if( E == None )
		return;
	E.Prop = D;
	E.SetTimer( 0.25, false, nameof(Equip) );
}

function Equip()
{
	if( Prop != None && !Prop.bDeleteMe && Prop.bHeld && Prop.LastHolder != None && VCWeap_Hands(Prop.LastHolder.Weapon) != None )
	{
		if( Prop.LastHolder.Weapon.IsInState('WeaponFiring') )
			Prop.LastHolder.Weapon.GotoState('Active');
		if( class'LGWeapon'.static.EquipOn( Prop.LastHolder, Prop ) != None )
			Prop.Die();
	}
	Destroy();
}