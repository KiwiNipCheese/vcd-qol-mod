// ==========================================================================================
// [QoL] The QoL page in Options: the Preferences page's look (it inherits all its control templates), showing only
// the QoL settings (VCUISettings_QoL).
// Networking: picking a mode other than the one this game is running with asks to restart; Yes saves the mode, starts
// the helper DLL's waiter (it restarts the game once it has quit) and quits.
// ==========================================================================================
class VCUI_QoLSettingsPanel extends VCUI_PreferencesSettingsPanel;

var transient int QoLPendingNetMode;

function array<RSUISettings> GetSettingStoresFor(name MenuID, optional string SettingsGroup)
{
	local array<RSUISettings> Stores;

	Stores[0] = class'VCUISettings_QoL'.static.GetInstance();
	return Stores;
}

// Runs when a control changes, before its value is saved.
function SettingValueChanged(RSUISettingInfo Setting)
{
	local QoLNetStats Net;
	local int Running;

	super.SettingValueChanged(Setting);
	if( Setting.ID != 'NetworkMode' )
		return;

	Net = new class'QoLNetStats';
	Running = Net.QoLNetMode();
	if( Running < 0 )
	{
		class'VCUI_ConfirmDialog'.static.OpenDialog( self, QoLNetDialogDone, 'QoLNetMissing',
			"Switching networking needs the mod's modern networking library.\nClose the game and run enable-modern-networking.bat from the mod's folder first." );
		return;
	}
	QoLPendingNetMode = Setting.GetIntValue();
	if( QoLPendingNetMode == Running )
		return;		// back to what's running: nothing to restart for
	class'VCUI_ConfirmDialog'.static.OpenDialog( self, QoLNetDialogDone, 'QoLNetRestart',
		"Networking changes when the game restarts.\nEveryone you play with needs the same setting.\n\nRestart the game now?" );
}

/** The game's own version opens a menu; this button opens a folder. */
function bool ClickButtonWidget( RSWidget Widget, name Key )
{
	local QoLRouter R;

	if( Widget.ID != 'QoLOpenMods' )
		return super.ClickButtonWidget( Widget, Key );
	R = new class'QoLRouter';
	if( R.QoLOpenMods() != 1 )
		class'VCUI_ConfirmDialog'.static.OpenDialog( self, QoLNetDialogDone, 'QoLNoFolder', "The Mods folder couldn't be opened.\nIt's called Mods, in the game's main folder." );
	return true;
}

function QoLNetDialogDone( RSWidget Widget, name ResultID, name QueryID )
{
	local QoLNetStats Net;

	if( QueryID != 'QoLNetRestart' || ResultID != 'Yes' )
		return;		// No: the choice is saved and applies the next time the game starts
	Net = new class'QoLNetStats';
	Net.QoLNetSetMode( QoLPendingNetMode );		// (the settings store saves it too; this makes sure it's on disk first)
	if( Net.QoLRestartGame() == 1 )
		GetViewportClient().ConsoleCommand( "quit" );
	else
		class'VCUI_ConfirmDialog'.static.OpenDialog( self, QoLNetDialogDone, 'QoLNetNoRestart',
			"The game couldn't restart itself. The new networking setting is saved:\nit applies the next time you start the game." );
}

defaultproperties
{
   SettingsMenuID="Options_QoL"
}
