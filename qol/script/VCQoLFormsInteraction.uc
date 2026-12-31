// ==========================================================================================
// [QoL] UI controller for the punch-out report forms shown on the player's PDA ("Paperwork" tab).
//
// Same as the machine panels' controller, plus what the PDA's own screen does for itself: the mouse moves a
// cursor over the screen, right-click puts the PDA away, and Escape goes back to the PDA's own pages.
// ==========================================================================================
class VCQoLFormsInteraction extends VCMachineUIInteraction;

var VCHandsProp_Clipboard	Prop;
var float					LastInputTime;
var RSWidget				LastClicked;	// widget under the cursor (or focused, for keys) at the last press

function NoteInput()
{
	LastInputTime = class'WorldInfo'.static.GetWorldInfo().RealTimeSeconds;
}

function bool IsEditingText()
{
	return RSWidget_EditBox(Focus) != None && RSWidget_EditBox(Focus).bEditing;
}

function bool InputKey( int ControllerId, name Key, EInputEvent Event, float AmountDepressed = 1.f, bool bGamepad = FALSE )
{
	NoteInput();

	if( Key == 'Pause' )
		return false;

	if( Event == IE_Pressed )
	{
		if( Key == 'LeftMouseButton' )
			LastClicked = GetHighlighted();
		else if( Key == 'Enter' || Key == 'Spacebar' || Key == 'XBoxTypeS_A' )
			LastClicked = Focus;
	}

	if( Event == IE_Pressed && Prop != None )
	{
		if( Key == 'RightMouseButton' )
		{
			Prop.QoLPutAway();
			return true;
		}
		// Escape stops typing first, and closes an open death report form first; only then back to the PDA.
		if( (Key == 'Escape' || Key == 'XBoxTypeS_B') && !IsEditingText() && !Prop.QoLSubFormOpen() )
		{
			Prop.QoLShowPDA();
			return true;
		}
	}

	return super.InputKey( ControllerId, Key, Event, AmountDepressed, bGamepad );
}

function bool InputAxis( int ControllerId, name Key, float Delta, float DeltaTime, bool bGamepad )
{
	local RSGameViewportClient VC;
	local float Sens;

	if( Key == 'MouseX' || Key == 'MouseY' )
	{
		if( SizeX <= 0 || SizeY <= 0 )
			return true;
		Sens = 1.0;
		VC = RSGameViewportClient( class'Engine'.static.GetEngine().GameViewport );
		if( VC != None )
			Sens = VC.CursorSensitivity;
		// Same limits as the PDA's own screen.
		if( Key == 'MouseX' )
			CursorPos.X = FClamp( CursorPos.X + Delta * Sens, 8, SizeX - 8 );
		else
			CursorPos.Y = FClamp( CursorPos.Y - Delta * Sens, 112, SizeY - 112 );
		InputCursorMove( 0, CursorPos );
		return true;
	}

	return super.InputAxis( ControllerId, Key, Delta, DeltaTime, bGamepad );
}

function bool InputChar( int ControllerId, string Unicode )
{
	NoteInput();
	return super.InputChar( ControllerId, Unicode );
}

defaultproperties
{
}
