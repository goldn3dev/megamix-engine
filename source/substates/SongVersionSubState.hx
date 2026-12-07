package substates;

// Shown when a song exists in more than one mod: asks which mod's version to play
class SongVersionSubState extends MusicBeatSubstate
{
	var options:Array<FlxText> = [];
	var curSelected:Int = 0;
	var onPick:Int->Void;

	public function new(songName:String, folders:Array<String>, onPick:Int->Void)
	{
		super();
		this.onPick = onPick;

		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		bg.alpha = 0.8;
		bg.scrollFactor.set();
		add(bg);

		addLine(120, '"$songName" is in ${folders.length} mods', 40);
		addLine(175, 'Which version do you want to play?', 28);
		for (i => folder in folders)
			options.push(addLine(260 + i * 50, folder.length > 0 ? folder : "Friday Night Funkin' (base game)", 32));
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

		if(controls.BACK)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			close();
		}
		else if(controls.ACCEPT)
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
