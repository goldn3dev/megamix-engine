package backend;

import flixel.text.FlxText;
import flixel.util.FlxColor;

/**
	osu!-style break countdown for Psych and Codename songs: during a long gap in the player's notes,
	shows the seconds left until they play again.
**/
class BreakTimer extends FlxText
{
	static inline var MIN_GAP:Float = 5000; // ms between the player's notes before it counts as a break

	var times:Array<Float>;
	var next:Int = 0;

	public function new(times:Array<Float>)
	{
		super(0, 0, FlxG.width, '', 64);
		setFormat(backend.Paths.font('vcr.ttf'), 64, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		borderSize = 3;
		screenCenter(Y);
		scrollFactor.set();
		alpha = 0;
		times.sort(Reflect.compare);
		this.times = times;
	}

	public function tick(songPos:Float, elapsed:Float)
	{
		while (next > 0 && times[next - 1] > songPos) next--; // restarts and time skips go back
		while (next < times.length && times[next] <= songPos) next++;
		var last:Float = next > 0 ? times[next - 1] : 0;
		var left:Float = next < times.length ? times[next] - songPos : 0;
		var on:Bool = left > 500 && left + songPos - last >= MIN_GAP && songPos - last > 1000;
		alpha = on ? Math.min(1, alpha + elapsed * 4) : Math.max(0, alpha - elapsed * 4);
		if (on) text = Std.string(Math.ceil(left / 1000));
	}
}
