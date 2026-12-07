package minigames.preymini.map;

/** Where the floors of "Prey" (Vs Sonic.exe; images/prey/floor-variants) go up and down: [x, from, to], in pixels of the image and 64ths of it. **/
class SongFloors
{
	static inline var RAMP:Int = 142;
	static final UP:Int = 49;
	static final DOWN:Int = 65;
	static final RAMPS:Array<Array<Array<Int>>> = [
		[[768 + UP, 0, 1], [1792 + DOWN, 1, 0]],
		[[256 + DOWN, 0, -1], [1280 + UP, -1, 0], [1792 + UP, 0, 1], [3584 + DOWN, 1, 0]],
		[[256 + DOWN, 0, -1], [1280 + UP, -1, 0], [1536 + DOWN, 0, -1], [2560 + UP, -1, 0]],
		[[768 + UP, 0, 1], [1792 + DOWN, 1, 0], [2048 + DOWN, 0, -1], [3072 + UP, -1, 0]],
		[[512 + UP, 0, 1], [1536 + DOWN, 1, 0], [2048 + UP, 0, 1], [3072 + DOWN, 1, 0]],
		[[512 + UP, 0, 1], [2048 + DOWN, 1, 0]]
	];

	public static function count():Int
		return RAMPS.length;

	public static function ramps(id:Int):Array<Array<Int>>
		return RAMPS[id - 1] == null ? [] : RAMPS[id - 1];

	/** The flat parts. **/
	public static function clear(id:Int):Array<Array<Float>>
	{
		var parts:Array<Array<Float>> = [];
		var from:Float = 0;
		for (ramp in ramps(id))
		{
			parts.push([from, ramp[0]]);
			from = ramp[0] + RAMP;
		}
		parts.push([from, Math.POSITIVE_INFINITY]);
		return parts;
	}

	/** Not a number on a ramp. **/
	public static function levelAt(id:Int, x:Float, margin:Float):Float
	{
		var level:Float = 0;
		for (ramp in ramps(id))
		{
			if(x < ramp[0] - margin) return level;
			if(x <= ramp[0] + RAMP + margin) return Math.NaN;
			level = ramp[2];
		}
		return level;
	}
}
