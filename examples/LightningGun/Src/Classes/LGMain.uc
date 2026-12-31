// The mod itself. Console (single player or the host): "Mod LightningGun" gives you one, "Mod Grip on" / "Mod Grip off"
// changes the grip of the one in your hands.
class LGMain extends QoLMod;

static function bool Command( PlayerController PC, string Text )
{
	local Inventory Inv;

	if( !(Text ~= "LightningGun" || Text ~= "Grip on" || Text ~= "Grip off") )
		return false;
	if( PC.WorldInfo.NetMode == NM_Client )
		PC.ClientMessage( "[Lightning gun] Only in single player or for the host." );
	else if( PC.Pawn == None || PC.Pawn.InvManager == None )
		PC.ClientMessage( "[Lightning gun] Not now." );
	else if( Text ~= "LightningGun" )
	{
		Inv = PC.Pawn.FindInventoryType( class'LGWeapon' );
		if( Inv != None )
			PC.Pawn.InvManager.SetCurrentWeapon( Weapon(Inv) );
		else
			class'LGWeapon'.static.EquipOn( PC.Pawn, None );
	}
	else if( LGWeapon(PC.Pawn.Weapon) != None )
		LGWeapon(PC.Pawn.Weapon).SetGrip( Text ~= "Grip on" );
	return true;
}

/** Adds the grip to the saved data of the lightning guns P carries (written by VCPawn.SaveHeldWeapons). */
static function SaveGrips( Pawn P, out array<string> DataList )
{
	local LGWeapon Gun;
	local JSonObject Data;
	local int i;

	if( P.InvManager == None )
		return;
	foreach P.InvManager.InventoryActors( class'LGWeapon', Gun )
		for( i = 0; i < DataList.Length; i++ )
		{
			Data = class'JSonObject'.static.DecodeJson( DataList[i] );
			if( Data == None || Data.GetStringValue( "Name" ) != (PathName(Gun) $ "_Drop") )
				continue;
			Data.SetBoolValue( "LGGripFitted", Gun.GripState == 2 );
			DataList[i] = class'JSonObject'.static.EncodeJson( Data );
		}
}