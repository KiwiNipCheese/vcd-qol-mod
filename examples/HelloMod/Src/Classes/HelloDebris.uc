// Changes VCDebris.GrabHoldable (see the Replace line in mod.txt). VCDebris is everything you can pick up.
class HelloDebris extends VCDebris;

simulated function GrabHoldable( Actor Holder )
{
	local PlayerController PC;

	super.GrabHoldable( Holder );		// what the game does, or the mod loaded before this one

	if( Pawn(Holder) == None )
		return;
	PC = PlayerController( Pawn(Holder).Controller );
	if( PC != None && PC.IsLocalPlayerController() )
	{
		PC.ClientMessage( "You picked up" @ Name );
		LogInternal( "[HelloMod] picked up" @ Name );		// also in UDKGame\Logs\Launch.log
	}
}
