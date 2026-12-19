package backend;

import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.math.FlxMath;

// Where this player's notes are drawn when they play the opponent: above everything else. It moves as the HUD's camera does, but not so far that they couldn't be played
class NotesCamera extends #if CODENAME_ALLOWED funkin.game.HudCamera #else FlxCamera #end
{
	public function new()
	{
		super();
		bgColor = 0;
		FlxG.cameras.cameraAdded.add(place);
		FlxG.cameras.cameraRemoved.add(place);
	}

	override function destroy()
	{
		FlxG.cameras.cameraAdded.remove(place);
		FlxG.cameras.cameraRemoved.remove(place);
		super.destroy();
	}

	// Songs find cameras by their number (Kekkan Draiton's third) or as the one under the HUD, so this one goes after both; but not last in the list: pause menus and videos go on that one
	function place(_:FlxCamera)
	{
		var list:Array<FlxCamera> = FlxG.cameras.list;
		if(list.length < 3 || !list.remove(this)) return;
		var last:FlxCamera = list[list.length - 1];
		list.insert(#if CODENAME_ALLOWED last is funkin.game.HudCamera ? 1 : #end list.length - 1, this);
		for (i => camera in list) camera.ID = i;
	}

	var stays:Bool = false;
	var midFor:Float = 0;
	/** How far it stays where it belongs, from 0 to 1, as a song throws the HUD about **/
	public var held(default, null):Float = 0;
	/** How far the arrows are in the middle, from 0 to 1, as Boyfriend's are there and the other side's would be no fair place to play from **/
	public var middle(default, null):Float = 0;
	/** Whether this player's notes are drawn elsewhere than the HUD puts them **/
	public var moved(get, never):Bool;
	inline function get_moved():Bool return held > 0 || middle > 0;

	/** due: whether this player has notes to hit; mine and theirs: the opponent's arrows and Boyfriend's **/
	public function copy(hud:FlxCamera, due:Bool = false, ?mine:Array<Dynamic>, ?theirs:Array<Dynamic>)
	{
		if(!FlxG.cameras.list.contains(this)) return; // a script took it out
		// shown last, wherever it is in the list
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
		var to:Null<Float> = mine == null ? null : middleOf(theirs, hud, true), from:Null<Float> = to == null ? null : middleOf(mine, hud, false);
		midFor = from != null && Math.abs(to - FlxG.width / 2) < 60 ? midFor + FlxG.elapsed : 0; // not for passing through it
		middle = FlxMath.bound(middle + (midFor > 0.3 ? 4 : -4) * FlxG.elapsed, 0, 1);
		if(midFor > 0) slide = to - from;
		if(middle == 0) slide = 0;

		// All-Stars drops the HUD and fades it out; Rewrite's Trinity, whose window is narrow, moves it so that only Boyfriend's arrows are in it
		var off:Bool = Math.abs(hud.angle) >= 10;
		if(mine != null) for (strum in mine)
		{
			var x:Float = screenX(hud, strum.x + strum.width / 2) + slide * middle;
			if(x < 0 || x > FlxG.width) off = true;
		}
		if(!off) stays = false;
		else if(due) stays = true;
		held = FlxMath.bound(held + (stays ? 4 : -4) * FlxG.elapsed, 0, 1);
		x = x * (1 - held) + slide * middle;
		y *= 1 - held;
		angle *= 1 - held;
		if(due)
		{
			visible = true;
			alpha = 1;
		}
		#if CODENAME_ALLOWED
		if(hud is funkin.game.HudCamera)
		{
			downscroll = cast(hud, funkin.game.HudCamera).downscroll;
			noFlip = cast(hud, funkin.game.HudCamera).noFlip;
		}
		#end
	}

	var slide:Float = 0;

	// Where the middle of a side's four arrows is on the screen, across: null if they aren't side by side (Unbeatable's end splits the opponent's round Boyfriend's) or don't show
	static function middleOf(strums:Array<Dynamic>, hud:FlxCamera, shown:Bool):Null<Float>
	{
		if(strums == null || strums.length != 4) return null;
		var sum:Float = 0, last:Float = 0;
		for (i in 0...4)
		{
			var strum:FlxSprite = strums[i];
			if(strum == null || (shown && (!strum.visible || strum.alpha < 0.1))) return null;
			var x:Float = strum.x + strum.width / 2;
			if(i > 0 && (x - last < strum.width * 0.4 || x - last > strum.width * 1.7)) return null;
			last = x;
			var cams = @:privateAccess strum._cameras;
			sum += screenX(shown && cams != null && cams.length > 0 ? cams[0] : hud, x);
		}
		return sum / 4;
	}

	/** Where something at x is on the screen, across **/
	public static function screenX(cam:FlxCamera, x:Float):Float
		return cam.x + cam.width / 2 + (x - cam.scroll.x - cam.width / 2) * cam.zoom;

	/** Whether any of these arrows, moved this far, are drawn over any of those **/
	public static function overlap(mine:Array<Dynamic>, theirs:Array<Dynamic>, moved:Float = 0):Bool
	{
		for (a in mine)
			for (b in theirs)
				if(a != null && b != null && Math.abs(a.x + moved - b.x) < a.width * 0.6 && Math.abs(a.y - b.y) < a.height * 0.6) return true;
		return false;
	}
}
