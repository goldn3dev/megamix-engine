package backend;

import flixel.FlxCamera;

// Where this player's notes are drawn when they play the opponent: above everything else. It moves as the HUD's camera does
class NotesCamera extends #if CODENAME_ALLOWED funkin.game.HudCamera #else FlxCamera #end
{
	public function new()
	{
		super();
		bgColor = 0;
	}

	public function copy(hud:FlxCamera)
	{
		if(!FlxG.cameras.list.contains(this)) return; // a script took it out
		// shown last, but not last in the list: pause menus and videos go on that one
		@:privateAccess FlxG.game.setChildIndex(flashSprite, FlxG.game.getChildIndex(FlxG.game._inputContainer) - 1);

		if(width != hud.width || height != hud.height) setSize(hud.width, hud.height);
		x = hud.x;
		y = hud.y;
		zoom = hud.zoom;
		zoomMultiplier = hud.zoomMultiplier;
		angle = hud.angle;
		alpha = hud.alpha;
		visible = hud.visible;
		scroll.copyFrom(hud.scroll);
		#if CODENAME_ALLOWED
		if(hud is funkin.game.HudCamera)
		{
			downscroll = cast(hud, funkin.game.HudCamera).downscroll;
			noFlip = cast(hud, funkin.game.HudCamera).noFlip;
		}
		#end
	}

	/** Whether any of these arrows are drawn over any of those **/
	public static function overlap(mine:Array<Dynamic>, theirs:Array<Dynamic>):Bool
	{
		for (a in mine)
			for (b in theirs)
				if(a != null && b != null && Math.abs(a.x - b.x) < a.width * 0.6 && Math.abs(a.y - b.y) < a.height * 0.6) return true;
		return false;
	}
}
