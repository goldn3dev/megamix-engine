package substates;

import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;

#if sys
/** After a game update that downloads a different version of a mod the player has (a new port), offers to replace theirs. **/
class OutdatedModsSubState extends MusicBeatSubstate
{
	var folders:Array<String>;
	var leaving:Bool = false;
	var bg:FlxSprite;
	var text:FlxText;

	public function new(folders:Array<String>)
	{
		super();
		this.folders = folders;
	}

	override function create()
	{
		super.create();
		bg = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		bg.scrollFactor.set();
		bg.alpha = 0;
		add(bg);

		var names:String = folders.join(', ');
		text = new FlxText(0, 0, FlxG.width,
			(folders.length == 1 ? 'Your copy of $names is outdated!' : 'These mods are outdated:\n$names') + '\n\n'
			+ 'MegaMix Engine now downloads a different\nversion of ${folders.length == 1 ? 'it' : 'them'}, and recommends switching.\n\n'
			+ 'Press ENTER to replace ${folders.length == 1 ? 'it' : 'them'} now.\nYour scores and saves stay.\n\n'
			+ 'Press ESCAPE to keep ${folders.length == 1 ? 'it' : 'them'} for now:\nFreeplay marks ${folders.length == 1 ? 'it' : 'them'} as outdated,\nand Mods on the main menu can replace ${folders.length == 1 ? 'it' : 'them'} later.',
			32);
		text.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER);
		text.scrollFactor.set();
		text.screenCenter(Y);
		text.alpha = 0;
		add(text);

		FlxTween.tween(bg, {alpha: 0.8}, 0.6, {ease: FlxEase.sineIn});
		FlxTween.tween(text, {alpha: 1}, 0.6, {ease: FlxEase.sineIn});
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(leaving) return;
		if(controls.ACCEPT)
		{
			leaving = true;
			FlxG.sound.play(Paths.sound('confirmMenu'));
			MusicBeatState.switchState(new states.ModDownloaderState(false, folders));
		}
		else if(controls.BACK)
		{
			leaving = true;
			FlxG.sound.play(Paths.sound('cancelMenu'));
			FlxTween.tween(bg, {alpha: 0}, 0.9, {ease: FlxEase.sineOut});
			FlxTween.tween(text, {alpha: 0}, 1, {ease: FlxEase.sineOut, onComplete: _ -> {
				FlxG.state.persistentUpdate = true;
				close();
			}});
		}
	}
}
#end
