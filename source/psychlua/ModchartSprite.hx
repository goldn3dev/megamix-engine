package psychlua;

class ModchartSprite extends FlxSprite
{
	public var animOffsets:Map<String, Array<Float>> = new Map<String, Array<Float>>();
	public var zoomFactor:Float = 1; // how much of the camera's zoom it gets
	public function new(?x:Float = 0, ?y:Float = 0)
	{
		super(x, y);
		antialiasing = ClientPrefs.data.antialiasing;
	}

	public function playAnim(name:String, forced:Bool = false, ?reverse:Bool = false, ?startFrame:Int = 0)
	{
		animation.play(name, forced, reverse, startFrame);
		
		var daOffset = animOffsets.get(name);
		if (animOffsets.exists(name)) offset.set(daOffset[0], daOffset[1]);
	}

	public function addOffset(name:String, x:Float, y:Float)
	{
		animOffsets.set(name, [x, y]);
	}

	override function draw()
	{
		if(zoomFactor == 1) return super.draw();
		var before:Array<Float> = zoom(this, zoomFactor);
		super.draw();
		unzoom(this, before);
	}

	public static function zoom(sprite:FlxSprite, factor:Float):Array<Float>
	{
		var before:Array<Float> = [sprite.offset.x, sprite.offset.y, sprite.scale.x, sprite.scale.y];
		var camera:FlxCamera = sprite.camera;
		var mult:Float = FlxMath.lerp(1 / camera.zoom, 1, factor);
		sprite.offset.add((sprite.x - camera.scroll.x * sprite.scrollFactor.x + sprite.origin.x - sprite.offset.x - camera.width / 2) * (1 - mult),
			(sprite.y - camera.scroll.y * sprite.scrollFactor.y + sprite.origin.y - sprite.offset.y - camera.height / 2) * (1 - mult));
		sprite.scale.scale(mult);
		return before;
	}

	public static function unzoom(sprite:FlxSprite, before:Array<Float>)
	{
		sprite.offset.set(before[0], before[1]);
		sprite.scale.set(before[2], before[3]);
	}
}
