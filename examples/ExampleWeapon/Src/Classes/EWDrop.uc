// The weapon lying on the floor. The game's own class does the work: picking it up gives PickupItemClass, putting the weapon away
// drops this again, and it is saved with the level.
class EWDrop extends VCItemDrop_WeldingLaser_Content
	placeable;

defaultproperties
{
   PickupItemClass=Class'ExampleWeapon.EWWeapon'
   ID="ExampleWeapon"

   // Another model:
   // Begin Object Name=StaticMeshComp0
   //    StaticMesh=StaticMesh'GP_Objects.LG.S_GP_LightningGun'
   // End Object
}
