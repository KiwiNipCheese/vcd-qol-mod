// Replaces VCPawn.SaveHeldWeapons (mod.txt): a lightning gun in someone's hands is saved with its grip.
class LGPawn extends VCPawn;

function SaveHeldWeapons( out array<string> DataList )
{
	super.SaveHeldWeapons( DataList );
	class'LGMain'.static.SaveGrips( self, DataList );
}