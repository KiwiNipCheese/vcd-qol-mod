// ==========================================================================================
// [QoL] Settings for the QoL mod, in UDKGame\Config\UDKGame.ini, section [VisceraGame.VCQoLConfig].
//
// This engine version can't give config variables default values, so every setting is written so that
// a missing/zero value means "default". The defaults keep the game vanilla:
//  - fixes and additions that don't change gameplay are ON: their switch is bDisable... (unset = on)
//  - anything that changes gameplay is OFF: its switch is bEnable... (unset = off)
//  - numbers use 0 = default
// Always read settings through the static accessors below.
//
// Gameplay settings (broom, bins, teleporters, dispensers, capacities, chip scan) are decided by the HOST's
// file. Visual settings (sniffer highlight/markers, chip markers, paperwork tab, jobs menu) are each player's own.
// ==========================================================================================
class VCQoLConfig extends Object
	config(Game)
	abstract;

// --- Sniffer (each player), off by default ---
var globalconfig bool	bEnableSnifferHighlight;	// detected objects glow and show through walls
var globalconfig int	SnifferHighlightMax;		// most objects highlighted at once (0 = 40)
var globalconfig bool	bEnableSnifferMarkers;		// screen markers for decals + nearest-mess pointer

// --- Gravity broom (host), off by default ---
var globalconfig bool	bEnableGravityBroom;		// broom right-click gathers mess into a floating ball
var globalconfig int	GravityBallMaxItems;		// 0 = 25
var globalconfig float	GravityBallGrabRadius;		// Unreal units, ~2 cm each (0 = 80)
var globalconfig float	GravityBallDistance;		// how far in front the ball floats (0 = 110)
var globalconfig float	GravityBallFlingSpeed;		// 0 = 900
var globalconfig bool	bDisableSweepToGrab;		// if False, only items your broom swept recently can be gathered
var globalconfig float	SweepTagSeconds;			// how long a swept item stays gatherable (0 = 8)
var globalconfig bool	bEnableSpawnBroom;			// players start levels with a broom as well as the mop

// --- Office computer (each player) ---
var globalconfig bool	bDisableJobsMenu;			// JOBS folder on the office computer: start a level from there

// --- Paperwork ---
var globalconfig bool	bDisablePDAPaperwork;		// (each player) "Paperwork" tab on the PDA with the punch-out report forms
var globalconfig bool	bEnableIDChipMarkers;		// (each player) sniffer marks employee ID chips not yet filed at the punch machine
var globalconfig bool	bEnablePDAChipScan;			// (host) PDA "Scan ID chips" files nearby chips without the punch machine

// --- Teleporters (host), off by default ---
var globalconfig bool	bEnableTeleporterTweaks;	// faster charge/cooldown, bigger pad (below)
var globalconfig float	TeleporterChargeTime;		// seconds (0 = 1.5; original 5)
var globalconfig float	TeleporterCooldown;			// seconds between sends (0 = 0.5; original 2.5)
var globalconfig bool	bNoTeleporterMalfunctions;	// True = no malfunctions (originally a 10% chance to duplicate what's on the pad)
var globalconfig float	TeleporterPadScale;			// pad size multiplier (0 = 1.5)
var globalconfig bool	bEnableTeleportWholePad;	// send everything on the pad at once (originally one object per send)
var globalconfig int	TeleporterMaxItems;			// most objects per send (0 = 40; contents of bins don't count)
var globalconfig bool	bEnableTeleportAllBins;		// any bin/bucket carries its contents (originally only quantum bins)

// --- Network (host) ---
var globalconfig bool	bDisableRaisedSendRate;		// True = the game's own per-player rate (at most 14 KB/s)
var globalconfig int	HostSendRateKB;				// KB/s the host may send each player (0 = 500)

// --- Holding (each player) ---
var globalconfig bool	bDisableHostDrivenCorpses;	// True = a corpse in your hands is simulated on your screen (snappier, but can differ from the host)
var globalconfig bool	bDisableScrollHoldDistance;	// mouse wheel moves a held object nearer/further instead of switching tools

// --- Movement (host), off by default ---
var globalconfig bool	bEnableCrouch;				// the crouch key (C) crouches: lower camera and collision, slower walk

// --- Bins (host) ---
var globalconfig bool	bDisableBinLock;			// items in a carried bin/bucket stay put until tipped
var globalconfig float	BinPourAngle;				// tilt in degrees at which the lock lets go (0 = 70)
var globalconfig bool	bEnableAutoUpright;			// experimental, off by default: empty bins/buckets on their side roll upright

// --- Frame rate (your own) ---
var globalconfig float	FrameRateCap;				// highest frame rate (0 = the game's own 62). 140 tested fine; above ~150 ragdolls
													// get floaty and walking can slow, the game being tuned around 60

// --- Cleaning (host) ---
var globalconfig bool	bNoDispenserJams;			// turn off dispenser jams that spit out body parts
var globalconfig float	MopCapacityScale;			// mess a mop holds before rinsing (0 = 1x, as originally)
var globalconfig float	BucketCapacityScale;		// filth a bucket of water takes (0 = 1x, as originally)

// --- Mods (your own) ---
var globalconfig array<string> ModsOff;				// folder names of installed mods that shouldn't load (one ModsOff= line each)

static final function bool SnifferHighlight()		{ return default.bEnableSnifferHighlight; }
static final function int SnifferHighlightMaxCount()	{ return default.SnifferHighlightMax > 0 ? default.SnifferHighlightMax : 40; }
static final function bool SnifferMarkers()			{ return default.bEnableSnifferMarkers; }

static final function bool JobsMenu()				{ return !default.bDisableJobsMenu; }

static final function bool PDAPaperwork()			{ return !default.bDisablePDAPaperwork; }
static final function bool IDChipMarkers()			{ return default.bEnableIDChipMarkers; }
static final function bool PDAChipScan()			{ return default.bEnablePDAChipScan; }

static final function bool TeleporterTweaks()		{ return default.bEnableTeleporterTweaks; }
static final function float TeleChargeTime()	{ return default.TeleporterChargeTime > 0 ? FClamp(default.TeleporterChargeTime, 0.3, 10) : 1.5; }
static final function float TeleCooldown()	{ return default.TeleporterCooldown > 0 ? FMin(default.TeleporterCooldown, 10) : 0.5; }
static final function bool TeleporterMalfunctions()	{ return !default.bNoTeleporterMalfunctions; }
static final function float TelePadScale()	{ return default.TeleporterPadScale > 0 ? FClamp(default.TeleporterPadScale, 0.5, 4) : 1.5; }
static final function bool TeleportWholePad()		{ return default.bEnableTeleportWholePad; }
static final function int TeleMaxItems()		{ return default.TeleporterMaxItems > 0 ? Min(default.TeleporterMaxItems, 100) : 40; }
static final function bool TeleportAllBins()		{ return default.bEnableTeleportAllBins; }

static final function bool HostDrivenCorpses()		{ return !default.bDisableHostDrivenCorpses; }
static final function bool RaisedSendRate()		{ return !default.bDisableRaisedSendRate; }
static final function int HostSendRate()			{ return (default.HostSendRateKB > 0 ? Clamp(default.HostSendRateKB, 10, 1000) : 500) * 1000; }
static final function bool GravityBroom()			{ return default.bEnableGravityBroom; }
static final function int BallMaxItems()			{ return default.GravityBallMaxItems > 0 ? Min(default.GravityBallMaxItems, 60) : 25; }
static final function float BallGrabRadius()		{ return default.GravityBallGrabRadius > 0 ? FMin(default.GravityBallGrabRadius, 300) : 80.0; }
static final function float BallDistance()			{ return default.GravityBallDistance > 0 ? FClamp(default.GravityBallDistance, 60, 250) : 110.0; }
static final function float BallFlingSpeed()		{ return default.GravityBallFlingSpeed > 0 ? FMin(default.GravityBallFlingSpeed, 2500) : 900.0; }
static final function bool SweepToGrab()			{ return !default.bDisableSweepToGrab; }
static final function bool SpawnWithBroom()			{ return default.bEnableSpawnBroom; }
static final function bool ScrollHoldDistance()		{ return !default.bDisableScrollHoldDistance; }
static final function bool Crouch()					{ return default.bEnableCrouch; }
static final function float SweepTagTime()			{ return default.SweepTagSeconds > 0 ? FMin(default.SweepTagSeconds, 120) : 8.0; }

static final function bool BinLock()				{ return !default.bDisableBinLock; }
static final function float PourAngle()				{ return default.BinPourAngle > 0 ? FClamp(default.BinPourAngle, 20, 170) : 70.0; }
static final function bool AutoUpright()			{ return default.bEnableAutoUpright; }
static final function float FrameCap()				{ return default.FrameRateCap > 0 ? FClamp(default.FrameRateCap, 30, 240) : 0.0; }

static final function bool NoDispenserJams()		{ return default.bNoDispenserJams; }
static final function float MopScale()				{ return default.MopCapacityScale > 0 ? FMax(default.MopCapacityScale, 1.0) : 1.0; }
static final function float BucketScale()			{ return default.BucketCapacityScale > 0 ? FMax(default.BucketCapacityScale, 1.0) : 1.0; }
