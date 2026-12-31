// ==========================================================================================
// [QoL] A mod's own class, optional: "Main=MyPackage.MyMod" in its mod.txt. Everything is static, no object is made.
// Most mods only need Replace lines; this is for doing something at the start, per level, or on a console command.
// ==========================================================================================
class QoLMod extends Object
	abstract;

/** The mod is loaded and its functions are in place (once, when the game starts). */
static function Started();

/** A level is starting, on the host or in single player. */
static function LevelStarted( GameInfo Game );

/** A player typed "Mod <Text>" in the console (runs on that player's own game). True: it was for this mod. */
static function bool Command( PlayerController PC, string Text ) { return false; }