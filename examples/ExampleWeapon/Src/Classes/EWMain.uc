// How players get it: typing "Mod ExampleWeapon" in the console puts one on the floor in front of them.
class EWMain extends QoLMod;

static function bool Command( PlayerController PC, string Text )
{
	local vector Ahead;

	if( !(Text ~= "ExampleWeapon") )
		return false;
	if( PC.WorldInfo.NetMode == NM_Client )
		PC.ClientMessage( "Only in single player or for the host." );
	else if( PC.Pawn != None )
	{
		Ahead = vector( PC.Pawn.Rotation ) * 60;
		PC.Spawn( class'EWDrop',,, PC.Pawn.Location + Ahead + vect(0,0,20) );
	}
	return true;
}
