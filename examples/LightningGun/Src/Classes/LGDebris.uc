// Replaces VCDebris.GrabHoldable (mod.txt): grabbing the level's lightning gun prop equips it.
class LGDebris extends VCDebris;

simulated function GrabHoldable( Actor Holder )
{
	super.GrabHoldable( Holder );
	class'LGEquip'.static.Grabbed( self, Holder );
}