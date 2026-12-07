package testlib;

class Spinner extends flixel.FlxSprite {
	public var updates:Int = 0;

	public function new(x:Float, y:Float) {
		super(x, y);
		makeGraphic(60, 60, 0xFFFF8800);
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		angle += 180 * elapsed;
		updates++;
	}
}
