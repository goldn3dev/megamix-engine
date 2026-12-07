package states.stages;

import backend.StageData;
import flixel.group.FlxSpriteGroup;
import objects.Character;

/** The part of "Hijacked Transmission" (Vs Sonic.exe) that isn't in its scripts. **/
class Hijacked extends BaseStage
{
	public static var instance:Hijacked;
	public var gf2:Character;

	override function createPost()
	{
		instance = this;
		var place:Array<Dynamic> = StageData.getStageFile(PlayState.curStage).opponent;
		var group:FlxSpriteGroup = new FlxSpriteGroup(place[0] - 50, place[1]);
		gf2 = new Character(0, 0, 'lili');
		gf2.x += gf2.positionArray[0];
		gf2.y += gf2.positionArray[1];
		group.add(gf2);
		gf2.blend = SCREEN;
		gf2.alpha = 0;
		add(group);
	}
}
