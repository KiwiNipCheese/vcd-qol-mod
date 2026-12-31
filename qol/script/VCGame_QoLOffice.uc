// ==========================================================================================
// [QoL] "Office (co-op)" game type in the host game menu: host your own office online with the usual host settings.
// The menu can't open the office itself (it leaves offices out of its level list and opens maps without a save), so it
// opens the picked level with this game type, and this moves straight on to your office with its save and the normal
// game type. The travel is relative, like the punch-out's, so the host options (?listen, online/LAN, private, server
// name, punch-out lock...) carry over.
// ==========================================================================================
class VCGame_QoLOffice extends VCGame;

event PostBeginPlay()
{
	super.PostBeginPlay();
	SetTimer( 0.05, false, nameof(QoLGoToOffice) );
}

function QoLGoToOffice()
{
	local array<UDKUIResourceDataProvider> L;
	local VCUIDataProvider_MapInfo M, Office;
	local VCGameViewportClient VC;
	local string URL;
	local int i;

	// the office and its save (the main office if there are several)
	class'RSUIDataStore_GameResources'.static.GetAllResourceDataProviders( class'VCUIDataProvider_MapInfo', L );
	for( i = 0; i < L.Length; i++ )
	{
		M = VCUIDataProvider_MapInfo( L[i] );
		if( M != None && M.bIsOffice && M.MapSaveFile != "" && (Office == None || M.MapName ~= "VC_JanitorOffice") )
			Office = M;
	}
	URL = (Office != None) ? Office.MapName $ "?Game=VisceraGame.VCGame?VisitingOffice?SaveGameState=" $ Office.MapSaveFile
		: "VC_JanitorOffice?Game=VisceraGame.VCGame?VisitingOffice?SaveGameState=OfficeData.sav";
	LogInternal( "[QoL] Office (co-op) game type: moving on to " $ URL );
	// as the main menu's Office button does before opening the office
	VC = VCGameViewportClient( class'Engine'.static.GetEngine().GameViewport );
	if( VC != None && VC.TrophyHandler != None )
		VC.TrophyHandler.PreOfficeVisit();
	bUseSeamlessTravel = false;		// a full load, as for jobs started from the office computer
	WorldInfo.ServerTravel( URL, false );
}

defaultproperties
{
}
