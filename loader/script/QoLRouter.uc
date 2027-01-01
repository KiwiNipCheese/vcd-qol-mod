// The bridge to QoLRouter.dll (Binaries\Win64\UserCode). Plain int and string arguments only (see QoLNetStats).
class QoLRouter extends Object
	dllbind(QoLRouter);

dllimport final function int QoLText( int Slot, int Chars );
dllimport final function int QoLRouteNow();
dllimport final function int QoLWhy( int Part );

/** Puts every routed function back. Returns how many. */
dllimport final function int QoLUnrouteAll();

/** Only the last Count. */
dllimport final function int QoLUnrouteLast( int Count );

// Finding mods, and the safe start (see qolrouter.cpp).
dllimport final function int QoLModScan();
dllimport final function int QoLModUnpacked();
dllimport final function int QoLModNumber( int Mod, int What );
dllimport final function int QoLModText( int Mod, int Field, int Part );
dllimport final function int QoLModSafe( int What );
dllimport final function int QoLModLog();
dllimport final function int QoLModLint();
dllimport final function int QoLKeep();

// Mods dropped on the game's window, and the button for their folder.
dllimport final function int QoLDropped();
dllimport final function int QoLDropText( int Part );
dllimport final function int QoLOpenMods();

/** Sends calls to the game function Target to With instead ("Package.Class.Function"). With's calls to Target (super)
 * reach the original, or the mod routed before it. 1 = routed, 2 = routed but it never calls the original, 0 = refused
 * (Why says why). */
final function int Route( string Target, string With, optional out string Why )
{
	local class<Object> C;
	local int R;

	C = class<Object>( DynamicLoadObject( ClassPath( With ), class'Class', true ) );
	if( C == None )
	{
		Why = "can't load" @ With;
		return 0;
	}
	Send( 0, Target );
	Send( 1, With );
	R = QoLRouteNow();
	Why = Reason();
	return R;
}

/** "Package.Class" of "Package.Class.Function" or "Package.Class.State.Function". */
private final function string ClassPath( string S )
{
	local array<string> P;

	P = SplitString( S, "." );
	return P.Length > 2 ? (P[0] $ "." $ P[1]) : S;
}

private final function Send( int Slot, string S )
{
	local int i;

	QoLText( Slot, 0 );
	for( i = 0; i < Len(S); i += 4 )
		QoLText( Slot, Asc(Mid(S, i, 1)) | (Code(S, i + 1) << 8) | (Code(S, i + 2) << 16) | (Code(S, i + 3) << 24) );
}

private final function int Code( string S, int i )
{
	return i < Len(S) ? (Asc(Mid(S, i, 1)) & 127) : 0;
}

/** A text of installed mod number Mod (fields: see QoLModText in qolrouter.cpp). */
final function string ModText( int Mod, int Field )
{
	local string S;
	local int i, k, C;

	for( i = 0; i < 125; i++ )
	{
		C = QoLModText( Mod, Field, i );
		if( C == 0 )
			break;
		for( k = 0; k < 4 && C != 0; k++ )
		{
			S $= Chr( C & 255 );
			C = C >>> 8;
		}
	}
	return S;
}

/** What came of the dropped files, a line for each. Only once. */
final function string DropText()
{
	local string S;
	local int i, k, C;

	for( i = 0; i < 400; i++ )
	{
		C = QoLDropText( i );
		if( C == 0 )
			break;
		for( k = 0; k < 4 && C != 0; k++ )
		{
			S $= Chr( C & 255 );
			C = C >>> 8;
		}
	}
	QoLDropText( -1 );
	return S;
}

/** Loads a class and keeps it in memory for as long as the game runs. */
final function bool KeepClass( string Path )
{
	if( DynamicLoadObject( Path, class'Class', true ) == None )
		return false;
	Send( 1, Path );
	return QoLKeep() == 1;
}

/** A line for loader.log, next to the mods. */
final function Say( string S )
{
	Send( 2, S );
	QoLModLog();
}

private final function string Reason()
{
	local string S;
	local int i, k, C;

	for( i = 0; i < 80; i++ )
	{
		C = QoLWhy( i );
		if( C == 0 )
			break;
		for( k = 0; k < 4 && C != 0; k++ )
		{
			S $= Chr( C & 255 );
			C = C >>> 8;
		}
	}
	return S;
}

/** The router compares functions with this one to tell ordinary script from functions built into the engine. */
final function int PlainScript( int X )
{
	return X + 1;
}