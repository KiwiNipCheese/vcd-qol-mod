// ==========================================================================================
// [QoL] Connection stats from the modern networking library (QoLSteamNet), through the small helper
// Binaries\Win64\UserCode\QoLNetStats.dll that the installer puts in. Without modern networking installed, every
// call reports "not available" (-1) and the game just shows less.
//
// Only plain int arguments and int results: UDK's 64-bit DLLBind passes a bad pointer for a fifth argument (it
// crashed the host), so the helper packs its results into the return value; the functions below unpack them.
// ==========================================================================================
class QoLNetStats extends Object
	dllbind(QoLNetStats);

/** 1 when the modern networking library is installed and in use. */
dllimport final function int QoLNetAvailable();

/** A player's connection (UniqueId.Uid.A / .B), packed (see GetPeer). -1 = not available. */
dllimport final function int QoLNetPeer(int Lo, int Hi);

/** This player's connection attempt, packed (see GetConnect). -1 = not available. */
dllimport final function int QoLNetConnect();

/** Networking mode this game started with: 0 modern, 1 old + Steam relay, 2 old (original). -1 = the modern networking
 * library isn't installed, so modes can't be switched. */
dllimport final function int QoLNetMode();

/** The mode the next start will use. -1 = not installed. */
dllimport final function int QoLNetSavedMode();

/** Saves the mode for the next start. 1 = saved. */
dllimport final function int QoLNetSetMode(int Mode);

/** Starts a waiter that restarts the game once it has quit (through Steam if Steam started it). 1 = started; then quit. */
dllimport final function int QoLRestartGame();

/** 1 connected (ping ms, quality %, route 1 direct / 2 relay), 0 not connected yet, 2 failed, -1 not available.
 * On the host this is the host's link to that player. */
final function int GetPeer( int Lo, int Hi, out int PingMs, out int Quality, out int Route )
{
	local int P;

	P = QoLNetPeer( Lo, Hi );
	if( P < 0 )
		return -1;
	Route = (P >>> 2) & 3;
	Quality = (P >>> 4) & 127;
	PingMs = (P >>> 11) & 16383;
	return P & 3;
}

/** 0 nothing sent, 1 reaching the host, 2 connected, 3 failed, -1 not available. Ms = time since the first packet. */
final function int GetConnect( out int Ms, out int PingMs, out int Route )
{
	local int P;

	P = QoLNetConnect();
	if( P < 0 )
		return -1;
	Route = (P >>> 2) & 3;
	PingMs = (P >>> 4) & 8191;
	Ms = ((P >>> 17) & 8191) * 100;
	return P & 3;
}

defaultproperties
{
}
