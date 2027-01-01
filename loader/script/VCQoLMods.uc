// ==========================================================================================
// [QoL] The mod loader. A mod is a folder in Viscera\Mods with a mod.txt and its packages. When the game starts,
// every mod's functions are put in place of the game's (QoLRouter), in folder order or after the mods it names.
//
// A mod that can't put all of its functions in place isn't loaded at all; the reason shows on the QoL page.
// Safe start: if the game crashed while loading mods last time, this start leaves them all off and says so.
// A mod dropped in as a .zip is unzipped before the game starts (earlyzip.h). Without modern networking it happens here, and the game
// then restarts itself once: it only looks for files when it starts.
// Turned off by a player: VCQoLConfig.ModsOff (the switches on the QoL page), read when the game starts.
// ==========================================================================================
class VCQoLMods extends Object
	config(Game)
	abstract;

struct QoLModInfo
{
	var string	Id;				// its folder's name
	var string	Title;
	var string	Version;
	var string	Author;
	var string	About;
	var string	Problem;		// "" = fine, otherwise why (part of) it isn't working
	var bool	bLoaded;
	var bool	bEveryone;		// every player in a session needs it
	var string	MainName;		// its QoLMod class, if it has one
	var array<string>	Changes;	// the game functions it changes
};

// Config only because static functions may change just those; never saved. Kept on the class, so it lasts as long as the
// game runs.
var config bool							bStarted;
var config bool							bSafeStart;
var config bool							bUnpacked;		// mods were unzipped at this start: the first frame restarts the game (VCGameViewportClient.Tick)
var config array<QoLModInfo>			Mods;

/** Loads the mods, the first time it's called. */
static function Start()
{
	local QoLRouter R;
	local int i, n;

	if( default.bStarted )
		return;
	default.bStarted = true;
	default.bSafeStart = false;
	default.Mods.Length = 0;

	R = new class'QoLRouter';
	n = R.QoLModScan();
	default.bUnpacked = R.QoLModUnpacked() > 0;
	if( n <= 0 )
		return;
	if( R.QoLModSafe( 0 ) == 1 )
		default.bSafeStart = true;
	else
		R.QoLModSafe( 1 );
	default.Mods.Length = n;
	for( i = 0; i < n; i++ )
		LoadMod( R, i );
	R.QoLModLint();
	for( i = 0; i < n; i++ )
		if( MainOf( i ) != None )
			MainOf( i ).static.Started();
	LogInternal( "[QoL] Mods:" @ (Signature( true ) == "" ? "none loaded" : Signature( true )) );
}

/** Starts the game again. False if that isn't possible. */
static function bool Restart( GameViewportClient VC )
{
	local QoLNetStats Net;

	Net = new class'QoLNetStats';
	if( Net.QoLRestartGame() != 1 )
		return false;
	LogInternal( "[QoL] New mods were unzipped: restarting the game" );
	VC.ConsoleCommand( "quit" );
	return true;
}

static function LoadMod( QoLRouter R, int i )
{
	local QoLModInfo M;
	local int k, n;
	local string Target, Why;

	M.Id = R.ModText( i, 0 );
	M.Title = R.ModText( i, 1 );
	M.Version = R.ModText( i, 2 );
	M.Author = R.ModText( i, 3 );
	M.About = R.ModText( i, 4 );
	M.MainName = R.ModText( i, 5 );
	M.bEveryone = R.QoLModNumber( i, 1 ) != 0;

	if( default.bSafeStart )
		M.Problem = "Off this time: the game crashed while loading mods.";
	else if( R.ModText( i, 6 ) != "" )
		M.Problem = R.ModText( i, 6 );
	else if( !IsOn( M.Id ) )
		M.Problem = "Turned off.";
	else
	{
		if( M.MainName != "" && (!R.KeepClass( M.MainName ) || class<QoLMod>(DynamicLoadObject( M.MainName, class'Class', true )) == None) )
			M.Problem = "can't load" @ M.MainName $ ".";
		n = R.QoLModNumber( i, 0 );
		for( k = 0; k < n && M.Problem == ""; k++ )
		{
			Target = R.ModText( i, 100 + 2 * k );
			if( R.Route( Target, R.ModText( i, 101 + 2 * k ), Why ) != 0 )
				M.Changes.AddItem( Target );
			else
				M.Problem = Target $ ":" @ Why $ ".";
		}
		// Half a mod is worse than none. Its changes are the newest ones, so taking them out leaves the other mods alone.
		M.bLoaded = M.Problem == "";
		if( !M.bLoaded )
		{
			R.QoLUnrouteLast( M.Changes.Length );
			M.Changes.Length = 0;
			M.Problem = "Doesn't work with this version:" @ M.Problem;
		}
	}
	default.Mods[i] = M;
	R.Say( M.Id $ ":" @ (M.Problem != "" ? M.Problem : ("loaded," @ M.Changes.Length @ "function(s) changed")) );
}

/** Mod i's own class, None if it has none or isn't loaded. */
static function class<QoLMod> MainOf( int i )
{
	if( !default.Mods[i].bLoaded || default.Mods[i].MainName == "" )
		return None;
	return class<QoLMod>( DynamicLoadObject( default.Mods[i].MainName, class'Class', true ) );
}

/** The game has run for a while with the mods: they didn't crash it. */
static function RunningFine()
{
	local QoLRouter R;

	if( default.Mods.Length == 0 || default.bSafeStart )
		return;
	R = new class'QoLRouter';
	R.QoLModSafe( 2 );
}

/** Should this mod load when the game starts? */
static function bool IsOn( string Id )
{
	local int i;

	for( i = 0; i < class'VCQoLConfig'.default.ModsOff.Length; i++ )
		if( class'VCQoLConfig'.default.ModsOff[i] ~= Id )
			return false;
	return true;
}

static function SetOn( string Id, bool bOn )
{
	local int i;

	for( i = class'VCQoLConfig'.default.ModsOff.Length - 1; i >= 0; i-- )
		if( class'VCQoLConfig'.default.ModsOff[i] ~= Id )
			class'VCQoLConfig'.default.ModsOff.Remove( i, 1 );
	if( !bOn )
		class'VCQoLConfig'.default.ModsOff.AddItem( Id );
}

/** Which other loaded mods change the same functions as mod i? "" = none. Both work, the later one runs first. */
static function string SharedWith( int i )
{
	local int k, f;
	local string S;

	for( k = 0; k < default.Mods.Length; k++ )
	{
		if( k == i || !default.Mods[k].bLoaded )
			continue;
		for( f = 0; f < default.Mods[i].Changes.Length; f++ )
			if( Changes( k, default.Mods[i].Changes[f] ) )
			{
				S $= (S == "" ? "" : ", ") $ default.Mods[k].Title;
				break;
			}
	}
	return S;
}

static function bool Changes( int i, string Target )
{
	local int f;

	for( f = 0; f < default.Mods[i].Changes.Length; f++ )
		if( default.Mods[i].Changes[f] ~= Target )
			return true;
	return false;
}

/** The loaded mods, in order: "A 1.0, B 2.1". Without bAll only the ones every player needs. */
static function string Signature( optional bool bAll )
{
	local int i;
	local string S;

	for( i = 0; i < default.Mods.Length; i++ )
		if( default.Mods[i].bLoaded && (bAll || default.Mods[i].bEveryone) )
			S $= (S == "" ? "" : ", ") $ default.Mods[i].Title $ (default.Mods[i].Version == "" ? "" : (" " $ default.Mods[i].Version));
	return S;
}

static function LevelStarted( GameInfo Game )
{
	local int i;

	for( i = 0; i < default.Mods.Length; i++ )
		if( MainOf( i ) != None )
			MainOf( i ).static.LevelStarted( Game );
}

/** The console command "Mod <Text>"; without a text it lists the mods. */
static function Command( PlayerController PC, string Text )
{
	local int i;

	if( Text != "" )
	{
		for( i = 0; i < default.Mods.Length; i++ )
			if( MainOf( i ) != None && MainOf( i ).static.Command( PC, Text ) )
				return;
		PC.ClientMessage( "[Mods] No mod knows \"" $ Text $ "\"." );
		return;
	}
	if( default.Mods.Length == 0 )
		PC.ClientMessage( "[Mods] No mods installed (the Mods folder in the game's main folder)." );
	for( i = 0; i < default.Mods.Length; i++ )
		PC.ClientMessage( "[Mods]" @ default.Mods[i].Title @ default.Mods[i].Version $ ":" @ (default.Mods[i].Problem != "" ? default.Mods[i].Problem : "loaded") );
}