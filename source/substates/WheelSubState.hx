package substates;

import flixel.tweens.FlxEase;

// LAN play's song wheel: a reel of song names that spins down onto the one picked (the same pick on both players' screens)
class WheelSubState extends MusicBeatSubstate
{
	static inline var SPIN:Float = 4; // seconds
	static inline var ROW:Int = 64;

	var names:Array<String>;
	var target:Float;
	var time:Float = 0;
	var rows:Array<FlxText> = [];
	var lastRow:Int = 0;
	var lastTick:Float = 0;
	var onDone:Void->Void;

	public function new(names:Array<String>, pick:Int, from:String, onDone:Void->Void)
	{
		super();
		this.names = names;
		this.onDone = onDone;
		target = names.length * Math.max(3, Math.ceil(30 / names.length)) + pick; // at least about 30 rows go by

		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		bg.alpha = 0.9;
		bg.scrollFactor.set();
		add(bg);
		var band:FlxSprite = new FlxSprite(0, FlxG.height / 2 - ROW / 2).makeGraphic(FlxG.width, ROW, 0x40FFD84A);
		band.scrollFactor.set();
		add(band);

		for (i in 0...9)
		{
			var row:FlxText = new FlxText(140, 0, FlxG.width - 280, '', 36);
			row.setFormat(Paths.font('vcr.ttf'), 36, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			row.scrollFactor.set();
			rows.push(row);
			add(row);
		}
		var title:FlxText = new FlxText(0, 30, FlxG.width, 'SONG WHEEL ($from)', 32);
		title.setFormat(Paths.font('vcr.ttf'), 32, 0xFFFFD84A, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		title.scrollFactor.set();
		add(title);
		for (side in [-1, 1])
		{
			var arrow:FlxText = new FlxText(side < 0 ? 60 : FlxG.width - 110, FlxG.height / 2 - 26, 50, side < 0 ? '>' : '<', 48);
			arrow.setFormat(Paths.font('vcr.ttf'), 48, 0xFFFFD84A, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			arrow.scrollFactor.set();
			add(arrow);
		}
		place();
	}

	function place()
	{
		var at:Float = target * FlxEase.quartOut(Math.min(1, time / SPIN));
		var first:Int = Math.floor(at);
		for (i => row in rows)
		{
			var offset:Int = i - 4;
			var index:Int = ((first + offset) % names.length + names.length) % names.length;
			row.text = names[index];
			row.y = FlxG.height / 2 + (offset - (at - first)) * ROW - row.height / 2;
			row.alpha = Math.max(0, 1 - Math.abs(offset - (at - first)) * 0.25);
			row.color = time >= SPIN && offset == 0 ? 0xFFFFD84A : FlxColor.WHITE;
		}
		if(first != lastRow && time - lastTick > 0.06) // a tick per name, as fast as it can still be heard
		{
			lastRow = first;
			lastTick = time;
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
		}
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		var wasSpinning:Bool = time < SPIN;
		time += elapsed;
		place();
		if(wasSpinning && time >= SPIN) FlxG.sound.play(Paths.sound('confirmMenu'));
		if(time >= SPIN + 1.5)
		{
			close();
			if(onDone != null) onDone();
		}
	}
}
