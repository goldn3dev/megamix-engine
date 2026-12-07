package states;

// Where VS Sonic's scripts go for its own menus
class CustomState extends MusicBeatState
{
	override function create()
	{
		super.create();
		FlxG.sound.playMusic(Paths.music('freakyMenu'));
		MusicBeatState.switchState(new FreeplayState());
	}
}
