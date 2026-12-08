package cutscenes;

// Cutscenes are skipped by holding Space; pressing Enter or Escape during one says so in the bottom left
class SkipHint
{
	static var text:FlxText;

	public static function held():Bool
	{
		if(FlxG.keys.anyJustPressed([ENTER, ESCAPE])) show();
		return FlxG.keys.pressed.SPACE || (Controls.instance.pressed('accept') && Controls.instance.controllerMode);
	}

	static function show()
	{
		hide();
		text = new FlxText(20, 0, 0, 'Hold SPACE to skip', 28);
		text.setFormat(Paths.font('vcr.ttf'), 28, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		text.borderSize = 2;
		text.y = FlxG.height - text.height - 20;
		text.scrollFactor.set();
		text.cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
		(FlxG.state.subState == null ? FlxG.state : FlxG.state.subState).add(text);
		FlxTween.tween(text, {alpha: 0}, 0.5, {startDelay: 2});
	}

	public static function hide()
	{
		if(text == null) return;
		FlxTween.cancelTweensOf(text);
		text.kill(); // its state destroys it
		text = null;
	}
}
