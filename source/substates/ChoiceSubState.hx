package substates;

// Asks to pick one of a few things, such as which mod's version of a song to play
class ChoiceSubState extends MusicBeatSubstate
{
	var options:Array<FlxText> = [];
	var curSelected:Int = 0;
	var onPick:Int->Void;
	var onCancel:Void->Void;

	public function new(title:String, question:String, choices:Array<String>, onPick:Int->Void, ?onCancel:Void->Void)
	{
		super();
		this.onPick = onPick;
		this.onCancel = onCancel;

		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		bg.alpha = 0.9;
		bg.scrollFactor.set();
		add(bg);

		var top:FlxText = addLine(120, title, 40);
		var asked:FlxText = addLine(Math.max(175, top.y + top.height + 15), question, 28);
		for (i => choice in choices) // below however many lines those take
			options.push(addLine(Math.max(260, asked.y + asked.height + 35) + i * 50, choice, 32));
		changeSelection();
	}

	function addLine(y:Float, text:String, size:Int):FlxText
	{
		var line:FlxText = new FlxText(40, y, FlxG.width - 80, text, size);
		line.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		line.scrollFactor.set();
		add(line);
		return line;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(controls.UI_UP_P) changeSelection(-1);
		if(controls.UI_DOWN_P) changeSelection(1);

		var clicked:Bool = false;
		for (i => option in options)
		{
			if(!FlxG.mouse.overlaps(option)) continue;
			if((FlxG.mouse.justMoved || FlxG.mouse.justPressed) && i != curSelected) changeSelection(i - curSelected);
			clicked = FlxG.mouse.justPressed;
		}

		if(controls.BACK)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			close();
			if(onCancel != null) onCancel();
		}
		else if(controls.ACCEPT || clicked)
		{
			close();
			onPick(curSelected);
		}
	}

	function changeSelection(change:Int = 0)
	{
		curSelected = FlxMath.wrap(curSelected + change, 0, options.length - 1);
		for (i => option in options)
			option.color = (i == curSelected) ? FlxColor.YELLOW : FlxColor.GRAY;
		if(change != 0) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
	}
}
