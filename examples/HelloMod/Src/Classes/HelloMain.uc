// The mod's own class (Main= in mod.txt). Optional: a mod with only Replace lines doesn't need one.
class HelloMain extends QoLMod;

/** Someone typed "Mod <Text>" in the console. True = it was meant for this mod. */
static function bool Command( PlayerController PC, string Text )
{
	if( !(Text ~= "Hello") )
		return false;
	PC.ClientMessage( "Hello from the mod!" );
	LogInternal( "[HelloMod] said hello" );
	return true;
}

/** Every time a level starts (single player or the host). */
static function LevelStarted( GameInfo Game )
{
	LogInternal( "[HelloMod] level started:" @ Game.WorldInfo.GetMapName() );
}
