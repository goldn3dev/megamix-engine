package objects;

import flixel.math.FlxRect;

/**
	LAN play: a player's name over the head of the character they play, in Psych and Codename songs alike. It goes wherever the character
	goes and, when a song swaps the character for another (a bigger one), over that one's head: `target` says which character it is, each frame.
	It's on the character's camera, so the camera's moves and zoom take it along; it keeps its size through the zoom, to stay readable.
**/
class LanNameTag extends FlxText
{
	var target:Void->FlxSprite;
	var bounds:FlxRect = FlxRect.get();
	var placed:Bool = false;
	var normal:FlxColor;
	var missLeft:Float = 0;

	public function new(name:String, color:FlxColor, target:Void->FlxSprite)
	{
		super(0, 0, 0, name, 22);
		setFormat(Paths.font('vcr.ttf'), 22, color, CENTER, OUTLINE, FlxColor.BLACK);
		borderSize = 2;
		antialiasing = ClientPrefs.data.antialiasing;
		this.target = target;
		normal = color;
	}

	/** This player missed: their name flashes red **/
	public function missed()
	{
		missLeft = 0.35;
		color = FlxColor.RED;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(missLeft > 0 && (missLeft -= elapsed) <= 0) color = normal;
		var char:FlxSprite = target();
		visible = char != null && char.exists && char.visible && char.alpha > 0.05;
		if(!visible) return;

		var cam:FlxCamera = char.camera;
		cameras = char.cameras != null ? char.cameras : [cam];
		scrollFactor.copyFrom(char.scrollFactor);
		var zoom:Float = Math.max(0.4, Math.min(2.5, 1 / cam.zoom));
		scale.set(zoom, zoom);

		// what the character shows this frame (its animation's frame size, scale and offsets), back in the world's coordinates
		char.getScreenBounds(bounds, cam);
		if(bounds.width < 2 || bounds.height < 2) bounds.set(char.x - cam.scroll.x * char.scrollFactor.x, char.y - cam.scroll.y * char.scrollFactor.y, char.width, char.height);
		var headX:Float = bounds.x + Std.int(cam.scroll.x * char.scrollFactor.x) + bounds.width / 2;
		var headY:Float = bounds.y + Std.int(cam.scroll.y * char.scrollFactor.y);
		var toX:Float = headX - width / 2;
		var toY:Float = headY - 8 * zoom - height * (1 + zoom) / 2; // its bottom just over the head, at its zoomed size
		// a head above the view (a tall character, a zoom): the name stays in sight, under where the strums are when they're at the top
		var top:Float = cam.viewMarginY + 0.22 * cam.height / cam.zoom - height * (1 - zoom) / 2 + Std.int(cam.scroll.y * char.scrollFactor.y);
		toY = Math.max(toY, Math.min(top, headY + bounds.height / 2));
		// each animation's frame and offsets differ a little: eased, the name doesn't jump with every note, but keeps up with the character
		var ease:Float = placed ? 1 - Math.exp(-elapsed * 14) : 1;
		x += (toX - x) * ease;
		y += (toY - y) * ease;
		alpha = Math.min(1, char.alpha);
		placed = true;
	}

	override function destroy()
	{
		bounds.put();
		super.destroy();
	}
}
