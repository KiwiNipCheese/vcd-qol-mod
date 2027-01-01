// ==========================================================================================
// [QoL] The QoL tab in Options: every VCQoLConfig setting, the same ones as in UDKGame.ini [VisceraGame.VCQoLConfig].
// Changes are saved straight away (the panel calls SetOptionValue + SaveOptions on each change). Most are read when a
// level starts, so they apply from the next level; the frame rate cap applies right away. Host settings only matter
// for games you host. Switches stored as bDisable... show as "on" checkboxes (ticked = feature on).
// ==========================================================================================
class VCUISettings_QoL extends RSUISettings_Generic;

var transient QoLNetStats QoLNetObj;	// the stats/networking helper DLL (networking mode)
var transient bool bQoLModsAdded;

function QoLNetStats QoLNet()
{
	if( QoLNetObj == None )
		QoLNetObj = new class'QoLNetStats';
	return QoLNetObj;
}

function bool TransferOptionValue( bool bToSetting, name ID, out RSUISettingInfo inout_Setting )
{
	switch( ID )
	{
	case 'NetworkMode':
		if( bToSetting )
			inout_Setting.SetIntValue( Max( QoLNet().QoLNetSavedMode(), 0 ) );
		else if( QoLNet().QoLNetSavedMode() >= 0 )
			QoLNet().QoLNetSetMode( inout_Setting.GetIntValue() );
		break;
	case 'FrameRateCap':
		if( bToSetting )
			inout_Setting.SetFloatValue( class'VCQoLConfig'.default.FrameRateCap );
		else
			class'VCQoLConfig'.default.FrameRateCap = inout_Setting.GetFloatValue();
		if( !bToSetting )
			QoLApplyFrameCap();
		break;
	case 'SnifferHighlight':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bEnableSnifferHighlight );
		else
			class'VCQoLConfig'.default.bEnableSnifferHighlight = inout_Setting.GetBoolValue();
		break;
	case 'SnifferHighlightMax':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.SnifferHighlightMax > 0 ? float(class'VCQoLConfig'.default.SnifferHighlightMax) : 40.0) );
		else
			class'VCQoLConfig'.default.SnifferHighlightMax = Round( inout_Setting.GetFloatValue() );
		break;
	case 'SnifferMarkers':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bEnableSnifferMarkers );
		else
			class'VCQoLConfig'.default.bEnableSnifferMarkers = inout_Setting.GetBoolValue();
		break;
	case 'IDChipMarkers':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bEnableIDChipMarkers );
		else
			class'VCQoLConfig'.default.bEnableIDChipMarkers = inout_Setting.GetBoolValue();
		break;
	case 'JobsMenu':
		if( bToSetting )
			inout_Setting.SetBoolValue( !class'VCQoLConfig'.default.bDisableJobsMenu );
		else
			class'VCQoLConfig'.default.bDisableJobsMenu = !inout_Setting.GetBoolValue();
		break;
	case 'PDAPaperwork':
		if( bToSetting )
			inout_Setting.SetBoolValue( !class'VCQoLConfig'.default.bDisablePDAPaperwork );
		else
			class'VCQoLConfig'.default.bDisablePDAPaperwork = !inout_Setting.GetBoolValue();
		break;
	case 'ScrollHold':
		if( bToSetting )
			inout_Setting.SetBoolValue( !class'VCQoLConfig'.default.bDisableScrollHoldDistance );
		else
			class'VCQoLConfig'.default.bDisableScrollHoldDistance = !inout_Setting.GetBoolValue();
		break;
	case 'HostCorpses':
		if( bToSetting )
			inout_Setting.SetBoolValue( !class'VCQoLConfig'.default.bDisableHostDrivenCorpses );
		else
			class'VCQoLConfig'.default.bDisableHostDrivenCorpses = !inout_Setting.GetBoolValue();
		break;
	case 'RaisedSendRate':
		if( bToSetting )
			inout_Setting.SetBoolValue( !class'VCQoLConfig'.default.bDisableRaisedSendRate );
		else
			class'VCQoLConfig'.default.bDisableRaisedSendRate = !inout_Setting.GetBoolValue();
		break;
	case 'HostSendRateKB':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.HostSendRateKB > 0 ? float(class'VCQoLConfig'.default.HostSendRateKB) : 500.0) );
		else
			class'VCQoLConfig'.default.HostSendRateKB = Round( inout_Setting.GetFloatValue() );
		break;
	case 'BinLock':
		if( bToSetting )
			inout_Setting.SetBoolValue( !class'VCQoLConfig'.default.bDisableBinLock );
		else
			class'VCQoLConfig'.default.bDisableBinLock = !inout_Setting.GetBoolValue();
		break;
	case 'BinPourAngle':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.BinPourAngle > 0 ? class'VCQoLConfig'.default.BinPourAngle : 70.0) );
		else
			class'VCQoLConfig'.default.BinPourAngle = inout_Setting.GetFloatValue();
		break;
	case 'Crouch':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bEnableCrouch );
		else
			class'VCQoLConfig'.default.bEnableCrouch = inout_Setting.GetBoolValue();
		break;
	case 'GravityBroom':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bEnableGravityBroom );
		else
			class'VCQoLConfig'.default.bEnableGravityBroom = inout_Setting.GetBoolValue();
		break;
	case 'GravityBallMaxItems':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.GravityBallMaxItems > 0 ? float(class'VCQoLConfig'.default.GravityBallMaxItems) : 25.0) );
		else
			class'VCQoLConfig'.default.GravityBallMaxItems = Round( inout_Setting.GetFloatValue() );
		break;
	case 'GravityBallGrabRadius':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.GravityBallGrabRadius > 0 ? class'VCQoLConfig'.default.GravityBallGrabRadius : 80.0) );
		else
			class'VCQoLConfig'.default.GravityBallGrabRadius = inout_Setting.GetFloatValue();
		break;
	case 'GravityBallDistance':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.GravityBallDistance > 0 ? class'VCQoLConfig'.default.GravityBallDistance : 110.0) );
		else
			class'VCQoLConfig'.default.GravityBallDistance = inout_Setting.GetFloatValue();
		break;
	case 'GravityBallFlingSpeed':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.GravityBallFlingSpeed > 0 ? class'VCQoLConfig'.default.GravityBallFlingSpeed : 900.0) );
		else
			class'VCQoLConfig'.default.GravityBallFlingSpeed = inout_Setting.GetFloatValue();
		break;
	case 'SweepToGrab':
		if( bToSetting )
			inout_Setting.SetBoolValue( !class'VCQoLConfig'.default.bDisableSweepToGrab );
		else
			class'VCQoLConfig'.default.bDisableSweepToGrab = !inout_Setting.GetBoolValue();
		break;
	case 'SweepTagSeconds':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.SweepTagSeconds > 0 ? class'VCQoLConfig'.default.SweepTagSeconds : 8.0) );
		else
			class'VCQoLConfig'.default.SweepTagSeconds = inout_Setting.GetFloatValue();
		break;
	case 'SpawnBroom':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bEnableSpawnBroom );
		else
			class'VCQoLConfig'.default.bEnableSpawnBroom = inout_Setting.GetBoolValue();
		break;
	case 'PDAChipScan':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bEnablePDAChipScan );
		else
			class'VCQoLConfig'.default.bEnablePDAChipScan = inout_Setting.GetBoolValue();
		break;
	case 'TeleporterTweaks':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bEnableTeleporterTweaks );
		else
			class'VCQoLConfig'.default.bEnableTeleporterTweaks = inout_Setting.GetBoolValue();
		break;
	case 'TeleporterChargeTime':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.TeleporterChargeTime > 0 ? class'VCQoLConfig'.default.TeleporterChargeTime : 1.5) );
		else
			class'VCQoLConfig'.default.TeleporterChargeTime = inout_Setting.GetFloatValue();
		break;
	case 'TeleporterCooldown':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.TeleporterCooldown > 0 ? class'VCQoLConfig'.default.TeleporterCooldown : 0.5) );
		else
			class'VCQoLConfig'.default.TeleporterCooldown = inout_Setting.GetFloatValue();
		break;
	case 'TeleporterPadScale':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.TeleporterPadScale > 0 ? class'VCQoLConfig'.default.TeleporterPadScale : 1.5) );
		else
			class'VCQoLConfig'.default.TeleporterPadScale = inout_Setting.GetFloatValue();
		break;
	case 'NoTeleporterMalfunctions':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bNoTeleporterMalfunctions );
		else
			class'VCQoLConfig'.default.bNoTeleporterMalfunctions = inout_Setting.GetBoolValue();
		break;
	case 'TeleportWholePad':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bEnableTeleportWholePad );
		else
			class'VCQoLConfig'.default.bEnableTeleportWholePad = inout_Setting.GetBoolValue();
		break;
	case 'TeleporterMaxItems':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.TeleporterMaxItems > 0 ? float(class'VCQoLConfig'.default.TeleporterMaxItems) : 40.0) );
		else
			class'VCQoLConfig'.default.TeleporterMaxItems = Round( inout_Setting.GetFloatValue() );
		break;
	case 'TeleportAllBins':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bEnableTeleportAllBins );
		else
			class'VCQoLConfig'.default.bEnableTeleportAllBins = inout_Setting.GetBoolValue();
		break;
	case 'NoDispenserJams':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bNoDispenserJams );
		else
			class'VCQoLConfig'.default.bNoDispenserJams = inout_Setting.GetBoolValue();
		break;
	case 'MopCapacityScale':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.MopCapacityScale > 0 ? class'VCQoLConfig'.default.MopCapacityScale : 1.0) );
		else
			class'VCQoLConfig'.default.MopCapacityScale = inout_Setting.GetFloatValue();
		break;
	case 'BucketCapacityScale':
		if( bToSetting )
			inout_Setting.SetFloatValue( (class'VCQoLConfig'.default.BucketCapacityScale > 0 ? class'VCQoLConfig'.default.BucketCapacityScale : 1.0) );
		else
			class'VCQoLConfig'.default.BucketCapacityScale = inout_Setting.GetFloatValue();
		break;
	case 'AutoUpright':
		if( bToSetting )
			inout_Setting.SetBoolValue( class'VCQoLConfig'.default.bEnableAutoUpright );
		else
			class'VCQoLConfig'.default.bEnableAutoUpright = inout_Setting.GetBoolValue();
		break;
	default:
		return QoLTransferMod( bToSetting, ID, inout_Setting );
	}
	return true;
}

/** A switch for every installed mod (VCQoLMods), at the top of the page. */
function QoLAddMods()
{
	local RSUISettingInfo_Check C;
	local RSUISettingInfo_MenuButton B;
	local CategoryKeyStruct Cat;
	local int i;
	local string S;

	if( bQoLModsAdded )
		return;
	bQoLModsAdded = true;
	for( i = 0; i < class'VCQoLMods'.default.Mods.Length; i++ )
	{
		C = new(self) class'RSUISettingInfo_Check';
		C.ID = name("QoLMod_" $ i);
		C.MenuIDs.AddItem( 'Options_QoL' );
		C.Category = 'QoLMods';
		C.Weight = 5000 - i;
		C.DisplayName = class'VCQoLMods'.default.Mods[i].Title @ class'VCQoLMods'.default.Mods[i].Version;
		if( class'VCQoLMods'.default.Mods[i].Problem != "" && class'VCQoLMods'.static.IsOn( class'VCQoLMods'.default.Mods[i].Id ) )
			C.DisplayName @= "(not working)";
		S = class'VCQoLMods'.default.Mods[i].About;
		if( class'VCQoLMods'.default.Mods[i].Author != "" )
			S @= "By" @ class'VCQoLMods'.default.Mods[i].Author $ ".";
		if( class'VCQoLMods'.default.Mods[i].Problem != "" )
			S @= class'VCQoLMods'.default.Mods[i].Problem;
		if( class'VCQoLMods'.static.SharedWith( i ) != "" )
			S @= "Changes some of the same things as" @ class'VCQoLMods'.static.SharedWith( i ) $ ".";
		if( class'VCQoLMods'.default.Mods[i].bEveryone )
			S @= "Every player needs it.";
		C.Description = S @ "Applies when the game restarts.";
		UISettings.AddItem( C );
	}
	B = new(self) class'RSUISettingInfo_MenuButton';		// VCUI_QoLSettingsPanel handles the click
	B.ID = 'QoLOpenMods';
	B.MenuIDs.AddItem( 'Options_QoL' );
	B.Category = 'QoLMods';
	B.Weight = 6000;
	B.DisplayName = "Mods folder";
	B.Description = "Opens the folder your mods are in. To add a mod, put its .zip there, or drag the .zip onto the game's window.";
	UISettings.AddItem( B );
	Cat.Tag = 'QoLMods';
	Cat.DisplayName = "Mods";
	Cat.MenuIDs.AddItem( 'Options_QoL' );
	UICategories.InsertItem( 0, Cat );
}

function GetOptionsForUI( name MenuID, name Category, out array<RSUISettingInfo> out_OptionList )
{
	QoLAddMods();
	super.GetOptionsForUI( MenuID, Category, out_OptionList );
}

function GetCategoriesForUI( name MenuID, out array<name> OutCategories, out array<string> OutCategoryNames )
{
	QoLAddMods();
	super.GetCategoriesForUI( MenuID, OutCategories, OutCategoryNames );
}

function bool QoLTransferMod( bool bToSetting, name ID, out RSUISettingInfo inout_Setting )
{
	local int i;

	if( ID == 'QoLOpenMods' )
	{
		if( bToSetting )
			inout_Setting.SetStringValue( "Open" );
		return true;
	}
	for( i = 0; i < class'VCQoLMods'.default.Mods.Length; i++ )
		if( ID == name("QoLMod_" $ i) )
		{
			if( bToSetting )
				inout_Setting.SetBoolValue( class'VCQoLMods'.static.IsOn( class'VCQoLMods'.default.Mods[i].Id ) );
			else
				class'VCQoLMods'.static.SetOn( class'VCQoLMods'.default.Mods[i].Id, inout_Setting.GetBoolValue() );
			return true;
		}
	return false;
}

/** The frame rate cap applies at once: the engine's MaxSmoothedFrameRate, or the game's own (the engine ini) for 0. */
function QoLApplyFrameCap()
{
	local Engine E;
	local float Cap;

	E = class'Engine'.static.GetEngine();
	if( E == None )
		return;
	Cap = class'VCQoLConfig'.static.FrameCap();
	E.MaxSmoothedFrameRate = (Cap > 0) ? Cap : class'GameEngine'.default.MaxSmoothedFrameRate;
}

function SaveOptions()
{
	class'VCQoLConfig'.static.StaticSaveConfig();
}

defaultproperties
{
   Begin Object Class=RSUISettingInfo_List Name=QoLSetting_NetworkMode
      Items.Empty
      Items(0)=(DisplayText="Modern",TextData="0",ObjectData=None)
      Items(1)=(DisplayText="Old + Steam relay",TextData="1",ObjectData=None)
      Items(2)=(DisplayText="Old (original game)",TextData="2",ObjectData=None)
      Id="NetworkMode"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLYours"
      DisplayName="Networking"
      Description="Modern: Steam's current networking (fast joins, works behind any router). Old + relay: the original networking, with Steam's relay allowed. Old: the original game's. Everyone in a session needs the same. Needs the modern networking library (enable-modern-networking.bat); applies when the game restarts."
      Weight=1000.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_FrameRateCap
      Min=0.0
      Max=240.0
      Increment=10.0
      bInt=True
      DecimalCount=0
      DisplayFormatting="%v FPS"
      Id="FrameRateCap"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLYours"
      DisplayName="Frame rate cap"
      Description="The game caps itself at 62 FPS. 140 is smooth and keeps carried bins steadier. Above about 150 ragdolls get floaty. 0 = the game's own 62. Applies right away."
      Weight=990.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_SnifferHighlight
      Id="SnifferHighlight"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLYours"
      DisplayName="Sniffer: highlight what it finds"
      Description="Detected objects glow and show through walls (green: viscera mode, cyan: object mode)."
      Weight=980.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_SnifferHighlightMax
      Min=10.0
      Max=100.0
      Increment=5.0
      bInt=True
      DecimalCount=0
      DisplayFormatting="%v"
      Id="SnifferHighlightMax"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLYours"
      DisplayName="Sniffer: most highlights at once"
      Description="How many detected objects glow at the same time."
      Weight=970.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_SnifferMarkers
      Id="SnifferMarkers"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLYours"
      DisplayName="Sniffer: mess markers"
      Description="Squares on detected blood and decals, plus a pointer and distance to the nearest mess."
      Weight=960.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_IDChipMarkers
      Id="IDChipMarkers"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLYours"
      DisplayName="Sniffer: ID chip markers"
      Description="Amber markers on employee ID chips not yet filed at the punch machine."
      Weight=950.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_JobsMenu
      Id="JobsMenu"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLYours"
      DisplayName="Office computer: JOBS folder"
      Description="Start any level from the office computer."
      Weight=940.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_PDAPaperwork
      Id="PDAPaperwork"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLYours"
      DisplayName="PDA: Paperwork tab"
      Description="The punch-out report forms on your PDA during a job."
      Weight=930.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_ScrollHold
      Id="ScrollHold"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLYours"
      DisplayName="Mouse wheel moves held objects"
      Description="Wheel up pushes a held object away, wheel down pulls it closer."
      Weight=920.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_HostCorpses
      Id="HostCorpses"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLYours"
      DisplayName="Held corpses follow the host"
      Description="A corpse in your hands matches what everyone sees (lags by your ping). Off: simulated on your screen, snappier but can differ."
      Weight=910.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_RaisedSendRate
      Id="RaisedSendRate"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostFixes"
      DisplayName="Faster network updates"
      Description="Lets the host send each player much more than the original ~10 KB/s, so objects move smoothly for everyone."
      Weight=900.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_HostSendRateKB
      Min=50.0
      Max=1000.0
      Increment=50.0
      bInt=True
      DecimalCount=0
      DisplayFormatting="%v KB/s"
      Id="HostSendRateKB"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostFixes"
      DisplayName="Network: host send rate"
      Description="How fast the host may send each player data. Lower it if the host's upload struggles with several players."
      Weight=890.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_BinLock
      Id="BinLock"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostFixes"
      DisplayName="Carried bins hold their contents"
      Description="Items in a carried bin or bucket stay put until it's tipped."
      Weight=880.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_BinPourAngle
      Min=20.0
      Max=170.0
      Increment=5.0
      bInt=True
      DecimalCount=0
      DisplayFormatting="%v degrees"
      Id="BinPourAngle"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostFixes"
      DisplayName="Bins: tip angle"
      Description="How far a carried bin has to tilt before its contents come loose."
      Weight=870.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_Crouch
      Id="Crouch"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Crouching"
      Description="The crouch key crouches. Others see you standing (no crouch animation), and you may fit places the designers didn't expect."
      Weight=860.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_GravityBroom
      Id="GravityBroom"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Gravity broom"
      Description="Broom right-click gathers small mess into a floating ball; right-click drops it, left-click flings it."
      Weight=850.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_GravityBallMaxItems
      Min=5.0
      Max=60.0
      Increment=5.0
      bInt=True
      DecimalCount=0
      DisplayFormatting="%v"
      Id="GravityBallMaxItems"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Gravity ball: most items"
      Description="How many items the ball holds."
      Weight=840.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_GravityBallGrabRadius
      Min=40.0
      Max=200.0
      Increment=10.0
      bInt=True
      DecimalCount=0
      DisplayFormatting="%v"
      Id="GravityBallGrabRadius"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Gravity ball: gather radius"
      Description="How far around the aim point items are gathered."
      Weight=830.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_GravityBallDistance
      Min=60.0
      Max=250.0
      Increment=10.0
      bInt=True
      DecimalCount=0
      DisplayFormatting="%v"
      Id="GravityBallDistance"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Gravity ball: distance"
      Description="How far in front of you the ball floats."
      Weight=820.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_GravityBallFlingSpeed
      Min=300.0
      Max=2000.0
      Increment=100.0
      bInt=True
      DecimalCount=0
      DisplayFormatting="%v"
      Id="GravityBallFlingSpeed"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Gravity ball: fling speed"
      Description="How hard left-click flings the ball."
      Weight=810.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_SweepToGrab
      Id="SweepToGrab"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Gravity ball: swept items only"
      Description="Only items your broom swept recently can be gathered. Off: anything nearby."
      Weight=800.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_SweepTagSeconds
      Min=2.0
      Max=60.0
      Increment=1.0
      bInt=True
      DecimalCount=0
      DisplayFormatting="%v s"
      Id="SweepTagSeconds"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Gravity ball: swept for"
      Description="How long a swept item stays gatherable."
      Weight=790.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_SpawnBroom
      Id="SpawnBroom"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Start with a broom"
      Description="Players start each level with a broom as well as the mop (not in the office)."
      Weight=780.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_PDAChipScan
      Id="PDAChipScan"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="PDA: scan ID chips"
      Description="A PDA button files the deaths of ID chips within about 3 m, without the punch machine."
      Weight=770.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_TeleporterTweaks
      Id="TeleporterTweaks"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Teleporters: faster and bigger"
      Description="Faster charge and cooldown and a bigger pad (the three settings below)."
      Weight=760.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_TeleporterChargeTime
      Min=0.5
      Max=5.0
      Increment=0.5
      DecimalCount=1
      DisplayFormatting="%v s"
      Id="TeleporterChargeTime"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Teleporters: charge time"
      Description="Originally 5 s."
      Weight=750.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_TeleporterCooldown
      Min=0.25
      Max=2.5
      Increment=0.25
      DecimalCount=2
      DisplayFormatting="%v s"
      Id="TeleporterCooldown"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Teleporters: cooldown"
      Description="Originally 2.5 s."
      Weight=740.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_TeleporterPadScale
      Min=1.0
      Max=3.0
      Increment=0.1
      DecimalCount=1
      DisplayFormatting="%vx"
      Id="TeleporterPadScale"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Teleporters: pad size"
      Description="Pad size multiplier."
      Weight=730.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_NoTeleporterMalfunctions
      Id="NoTeleporterMalfunctions"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Teleporters: no malfunctions"
      Description="Originally 1 send in 10 duplicates an object instead (and kills a player standing on the pad)."
      Weight=720.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_TeleportWholePad
      Id="TeleportWholePad"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Teleporters: send the whole pad"
      Description="Everything on the pad goes at once instead of one object per send."
      Weight=710.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_TeleporterMaxItems
      Min=5.0
      Max=100.0
      Increment=5.0
      bInt=True
      DecimalCount=0
      DisplayFormatting="%v"
      Id="TeleporterMaxItems"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Teleporters: most objects per send"
      Description="Bin contents don't count."
      Weight=700.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_TeleportAllBins
      Id="TeleportAllBins"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Teleporters: any bin keeps its contents"
      Description="Any bin or bucket takes its contents along, not just quantum bins."
      Weight=690.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_NoDispenserJams
      Id="NoDispenserJams"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="No dispenser jams"
      Description="Dispensers never jam and spit out body parts."
      Weight=680.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_MopCapacityScale
      Min=1.0
      Max=5.0
      Increment=0.5
      DecimalCount=1
      DisplayFormatting="%vx"
      Id="MopCapacityScale"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Mop capacity"
      Description="How much mess a mop holds before rinsing (1x = original)."
      Weight=670.0
   End Object
   Begin Object Class=RSUISettingInfo_Slider Name=QoLSetting_BucketCapacityScale
      Min=1.0
      Max=5.0
      Increment=0.5
      DecimalCount=1
      DisplayFormatting="%vx"
      Id="BucketCapacityScale"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Bucket capacity"
      Description="How much filth a bucket of water takes (1x = original)."
      Weight=660.0
   End Object
   Begin Object Class=RSUISettingInfo_Check Name=QoLSetting_AutoUpright
      Id="AutoUpright"
      MenuIDs.Empty
      MenuIDs(0)="Options_QoL"
      Category="QoLHostGameplay"
      DisplayName="Bins roll upright (experimental)"
      Description="An empty bin or bucket lying on its side tries to roll back upright."
      Weight=650.0
   End Object
   UISettings.Empty
   UISettings(0)=QoLSetting_NetworkMode
   UISettings(1)=QoLSetting_FrameRateCap
   UISettings(2)=QoLSetting_SnifferHighlight
   UISettings(3)=QoLSetting_SnifferHighlightMax
   UISettings(4)=QoLSetting_SnifferMarkers
   UISettings(5)=QoLSetting_IDChipMarkers
   UISettings(6)=QoLSetting_JobsMenu
   UISettings(7)=QoLSetting_PDAPaperwork
   UISettings(8)=QoLSetting_ScrollHold
   UISettings(9)=QoLSetting_HostCorpses
   UISettings(10)=QoLSetting_RaisedSendRate
   UISettings(11)=QoLSetting_HostSendRateKB
   UISettings(12)=QoLSetting_BinLock
   UISettings(13)=QoLSetting_BinPourAngle
   UISettings(14)=QoLSetting_Crouch
   UISettings(15)=QoLSetting_GravityBroom
   UISettings(16)=QoLSetting_GravityBallMaxItems
   UISettings(17)=QoLSetting_GravityBallGrabRadius
   UISettings(18)=QoLSetting_GravityBallDistance
   UISettings(19)=QoLSetting_GravityBallFlingSpeed
   UISettings(20)=QoLSetting_SweepToGrab
   UISettings(21)=QoLSetting_SweepTagSeconds
   UISettings(22)=QoLSetting_SpawnBroom
   UISettings(23)=QoLSetting_PDAChipScan
   UISettings(24)=QoLSetting_TeleporterTweaks
   UISettings(25)=QoLSetting_TeleporterChargeTime
   UISettings(26)=QoLSetting_TeleporterCooldown
   UISettings(27)=QoLSetting_TeleporterPadScale
   UISettings(28)=QoLSetting_NoTeleporterMalfunctions
   UISettings(29)=QoLSetting_TeleportWholePad
   UISettings(30)=QoLSetting_TeleporterMaxItems
   UISettings(31)=QoLSetting_TeleportAllBins
   UISettings(32)=QoLSetting_NoDispenserJams
   UISettings(33)=QoLSetting_MopCapacityScale
   UISettings(34)=QoLSetting_BucketCapacityScale
   UISettings(35)=QoLSetting_AutoUpright
   UICategories.Empty
   UICategories(0)=(Tag="QoLYours",DisplayName="Your own settings",MenuIDs=("Options_QoL"))
   UICategories(1)=(Tag="QoLHostFixes",DisplayName="Host: fixes and extras (when you host)",MenuIDs=("Options_QoL"))
   UICategories(2)=(Tag="QoLHostGameplay",DisplayName="Host: gameplay changes (off = the original game)",MenuIDs=("Options_QoL"))
}
