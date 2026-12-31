// A cosmetic fitted grip. The pickup's existing mesh remains its physics root.
class LGGripVisual extends Object;

static function SkeletalMeshComponent Update(Actor A, SkeletalMeshComponent Existing, bool bFitted)
{
	local SkeletalMesh M;
	local SkeletalMeshComponent C;
	local VCDebris D;
	if( A == None || A.WorldInfo.NetMode == NM_DedicatedServer )
		return None;
	if( !bFitted )
	{
		if( Existing != None )
			A.DetachComponent(Existing);
		return None;
	}
	if( Existing != None )
		return Existing;
	M = SkeletalMesh(DynamicLoadObject("ProgLightningGun_GripWorld.Tool.Part", class'SkeletalMesh', true));
	if( M == None )
		return None;
	C = new(A) class'SkeletalMeshComponent';
	C.SetSkeletalMesh(M);
	C.bForceRefpose = 1;
	C.bUpdateSkelWhenNotRendered = false;
	C.SetTraceBlocking(false, false);
	C.SetActorCollision(false, false);
	C.SetBlockRigidBody(false);
	D = VCDebris(A);
	if( D != None )
	{
		C.SetLightEnvironment(D.MyLightEnvironment);
		if( D.Mesh != None )
		{
			C.SetTranslation(D.Mesh.Translation);
			C.SetRotation(D.Mesh.Rotation);
			C.SetScale(D.Mesh.Scale);
			C.SetScale3D(D.Mesh.Scale3D);
		}
	}
	A.AttachComponent(C);
	return C;
}
