// The gun's parts, animations and sounds.
class LGKit_Gun extends LGKit;

defaultproperties
{
   Tool="LightningGun"
   BaseMesh="ProgLightningGun_LightningGun_Hands.Tool.Part"
   AnimSetPath="ProgAnims_LightningGun.K_ProgLightningGun"
   Parts(0)=(Id="LightningGun_Grip",Slot="LightningGrip",MeshPath="ProgLightningGun_LightningGun_Grip.Tool.Part",Mat0="",Mat1="GP_Tools2.Welder.T_GP_Laser_D|GP_Tools2.Welder.T_GP_Laser_N|GP_Tools2.Welder.T_GP_Laser_S",Mat2="")
   Parts(1)=(Id="LightningGun_GripBolt",Slot="LightningGrip",MeshPath="ProgLightningGun_LightningGun_GripBolt.Tool.Part",Mat0="",Mat1="GP_Tools2.Welder.T_GP_Laser_D|GP_Tools2.Welder.T_GP_Laser_N|GP_Tools2.Welder.T_GP_Laser_S",Mat2="")
   Parts(2)=(Id="LightningGun_LG_Glass",Slot="Body",MeshPath="ProgLightningGun_LightningGun_LG_Glass.Tool.Part",Mat0="GP_Objects.LG.T_GP_LG_Glass_D|Env_All.Textures.T_Env_All_Base_N|GP_Objects.LG.T_GP_LG_Glass_D|GP_Objects.LG.T_GP_LG_Glass_MSk",Mat1="",Mat2="")
   Parts(3)=(Id="LightningGun_LG_Gun",Slot="Body",MeshPath="ProgLightningGun_LightningGun_LG_Gun.Tool.Part",Mat0="GP_Objects.LG.T_GP_LG_Gun_D|GP_Objects.LG.T_GP_LG_Gun_N|GP_Objects.LG.T_GP_LG_Gun_D",Mat1="",Mat2="")
   Anims(0)=(Seq=FireEnd,Kind="Replace",Requires="",Chance=0.350,Cooldown=15.0)
   Anims(1)=(Seq=FireLoop,Kind="Replace",Requires="",Chance=0.350,Cooldown=15.0)
   Anims(2)=(Seq=FireStart,Kind="Replace",Requires="",Chance=0.350,Cooldown=15.0)
   Anims(3)=(Seq=Idle,Kind="Replace",Requires="",Chance=0.350,Cooldown=15.0)
   Anims(4)=(Seq=LG_FitGrip,Kind="Replace",Requires="",Chance=0.350,Cooldown=15.0)
   FirstPickupCommitFraction=0.821306
   Anims(5)=(Seq=Pullout,Kind="Replace",Requires="",Chance=0.350,Cooldown=15.0)
   Anims(6)=(Seq=Putaway,Kind="Replace",Requires="",Chance=0.350,Cooldown=15.0)
   Sounds(0)=(Seq=LG_FitGrip,Time=0.5430,Cue="GP_Tools2.Broom.A_GP_Broom_GrabCue")
   Sounds(1)=(Seq=LG_FitGrip,Time=0.6632,Cue="GP_Objects.SoundCues.A_VC_SurgeryTool01_Impact_Cue")
   Sounds(2)=(Seq=LG_FitGrip,Time=0.6735,Cue="ProgSounds_LightningGun.A_LG_RatchetCue")
   Sounds(3)=(Seq=LG_FitGrip,Time=0.7320,Cue="ProgSounds_LightningGun.A_LG_RatchetCue")
   Sounds(4)=(Seq=LG_FitGrip,Time=0.7766,Cue="ProgSounds_LightningGun.A_LG_RatchetSlowCue")
}
