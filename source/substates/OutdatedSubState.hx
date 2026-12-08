package substates;

import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;

#if sys
import backend.MegaUpdater;

class OutdatedSubState extends MusicBeatSubstate
{
	var busy:Bool = false;
	var leftState:Bool = false;

	var bg:FlxSprite;
	var warnText:FlxText;

	override function create()
	{
		super.create();

		bg = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		bg.scrollFactor.set();
		bg.alpha = 0.0;
		add(bg);

		var current:String = MegaUpdater.installed();
		warnText = new FlxText(0, 0, FlxG.width,
			'A new MegaMix Engine update is out!\n\n'
			+ 'Installed: ${current == '' ? 'unknown' : current}\nNew: ${MegaUpdater.latest}\n\n'
			+ 'Press ENTER to download it, install it\nand restart the game.\n\n'
			+ 'Press ESCAPE to keep playing for now.\n\n'
			+ 'You can turn this off with "Check for Updates"\nin the Options menu.',
			32);
		warnText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER);
		warnText.scrollFactor.set();
		warnText.screenCenter(Y);
		warnText.alpha = 0.0;
		add(warnText);

		FlxTween.tween(bg, { alpha: 0.8 }, 0.6, { ease: FlxEase.sineIn });
		FlxTween.tween(warnText, { alpha: 1.0 }, 0.6, { ease: FlxEase.sineIn });
	}

	function say(text:String)
	{
		warnText.text = text;
		warnText.screenCenter(Y);
	}

	override function update(elapsed:Float)
	{
		if(!leftState && !busy)
		{
			if (controls.ACCEPT)
			{
				busy = true;
				FlxG.sound.play(Paths.sound('confirmMenu'));
				say('Downloading update ${MegaUpdater.latest}...');
				MegaUpdater.download(
					progress -> if(busy) say('Downloading update ${MegaUpdater.latest}... ${Math.floor(progress * 100)}%'),
					function(error:String)
					{
						if(error == null)
						{
							say('Update ${MegaUpdater.latest} installed!\n\nRestarting...');
							new FlxTimer().start(1.5, _ -> MegaUpdater.restart());
							return;
						}
						busy = false;
						say('The update could not be installed:\n\n$error\n\nPress ENTER to try again or ESCAPE to go back.');
					});
			}
			else if(controls.BACK) leftState = true;

			if(leftState)
			{
				FlxG.sound.play(Paths.sound('cancelMenu'));
				FlxTween.tween(bg, { alpha: 0.0 }, 0.9, { ease: FlxEase.sineOut });
				FlxTween.tween(warnText, {alpha: 0}, 1, {
					ease: FlxEase.sineOut,
					onComplete: function (twn:FlxTween) {
						FlxG.state.persistentUpdate = true;
						close();
					}
				});
			}
		}
		super.update(elapsed);
	}
}
#end
