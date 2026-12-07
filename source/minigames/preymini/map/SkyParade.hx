package minigames.preymini.map;

import flixel.FlxBasic;

/** The enemies of Vs Sonic.exe's minigame flying past behind "Prey". Not in this game. **/
class SkyParade
{
	public static final LANES:Array<{layer:Int}> = [];
	public static function halo():Dynamic return null;

	public var groups:Array<FlxBasic> = [];
	public var crowd:Float = 1;

	public function new(speed:Dynamic, y:Dynamic, scale:Float) {}
	public function update(elapsed:Float) {}
	public function strike() {}
}
