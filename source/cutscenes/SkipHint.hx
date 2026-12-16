package cutscenes;

// Cutscenes are skipped by holding Space; pressing Enter or Escape during one says so in the bottom left
class SkipHint
{
	static var text:FlxText;
	static var voteText:FlxText;

	/** Whether the cutscene skips now. In a LAN match both players must ask to; what the vote says is shown until then **/
	public static function agreed(asked:Bool):Bool
	{
		if(backend.Lan.skip(asked)) return true;
		var say:String = backend.Lan.skipText();
		if(say == null || (voteText != null && voteText.exists && voteText.text == say)) return false;
		hideVote();
		voteText = add(say);
		return false;
	}

	static function hideVote()
	{
		if(voteText != null) voteText.kill(); // its state destroys it
		voteText = null;
	}

	/** The cutscene is over **/
	public static function over()
	{
		heldFor = 0;
		hide();
		hideVote();
		backend.Lan.clearSkip();
	}

	static var heldFor:Float = 0;
	/** Dialogue: a tap of Space is the next line, holding it a second skips it all **/
	public static function heldLong(elapsed:Float):Bool
	{
		heldFor = FlxG.keys.pressed.SPACE || (Controls.instance.pressed('accept') && Controls.instance.controllerMode) ? heldFor + elapsed : 0;
		return heldFor >= 1;
	}

	public static function held():Bool
	{
		if(FlxG.keys.anyJustPressed([ENTER, ESCAPE])) show();
		return FlxG.keys.pressed.SPACE || (Controls.instance.pressed('accept') && Controls.instance.controllerMode);
	}

	static function show()
	{
		hide();
		if(voteText != null && voteText.exists) return; // it's said already
		text = add('Hold SPACE to skip');
		FlxTween.tween(text, {alpha: 0}, 0.5, {startDelay: 2});
	}

	static function add(say:String):FlxText
	{
		var text = new FlxText(20, 0, 0, say, 28);
		text.setFormat(Paths.font('vcr.ttf'), 28, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		text.borderSize = 2;
		text.y = FlxG.height - text.height - 20;
		text.scrollFactor.set();
		text.cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
		(FlxG.state.subState == null ? FlxG.state : FlxG.state.subState).add(text);
		return text;
	}

	public static function hide()
	{
		if(text == null) return;
		FlxTween.cancelTweensOf(text);
		text.kill(); // its state destroys it
		text = null;
	}
}
