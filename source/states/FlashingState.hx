package states;

import flixel.FlxSubState;

import flixel.effects.FlxFlicker;
import lime.app.Application;

class FlashingState extends MusicBeatState
{
	public static var leftState:Bool = false;

	var isYes:Bool = ClientPrefs.data.flashing;
	var texts:FlxTypedSpriteGroup<FlxText>;
	var bg:FlxSprite;

	override function create()
	{
		super.create();

		bg = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		add(bg);

		texts = new FlxTypedSpriteGroup<FlxText>();
		texts.alpha = 0.0;
		add(texts);

		var warnText:FlxText = new FlxText(0, 0, FlxG.width,
			"Hey, watch out!\n
			This Mod contains some flashing lights!\n
			Do you want to keep them on?");
		warnText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER);
		warnText.screenCenter(Y);
		texts.add(warnText);

		final keys = ["Yes", "No"];
		for (i in 0...keys.length) {
			final button = new FlxText(0, 0, FlxG.width, keys[i]);
			button.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER);
			button.y = (warnText.y + warnText.height) + 24;
			button.x += (128 * i) - 80;
			texts.add(button);
		}

		FlxTween.tween(texts, {alpha: 1.0}, 0.5, {
			onComplete: (_) -> updateItems()
		});
	}

	// The pack's first-boot note; it can only be closed after INTRO_WAIT seconds
	static inline var INTRO_WAIT:Float = 8;
	var introText:FlxText;
	var introHint:FlxText;
	var introTime:Float = -1;

	function showIntro()
	{
		introText = new FlxText(80, 0, FlxG.width - 160,
			"Thank you for downloading MegaMix Engine! Do NOT expect everything to work perfectly, as most of these songs have gone untested "
			+ "due to how many there are and how lazy I am, not wanting to play them all start to finish.

"
			+ "A majority of them should play start to finish, but certain events, effects and mechanics may not work.

"
			+ "You are more than welcome to push a commit to the GitHub for a community fix, or request a song fix, "
			+ "but do not expect me to get to them ASAP. I will try my best to make sure every song works as intended <3");
		introText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER);
		introText.screenCenter(Y);
		introText.y -= 30;
		add(introText);
		introHint = new FlxText(0, FlxG.height - 70, FlxG.width, "");
		introHint.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER);
		add(introHint);
		introTime = 0;
	}

	override function update(elapsed:Float)
	{
		if(introTime >= 0) {
			introTime += elapsed;
			if(introTime < INTRO_WAIT)
				introHint.text = 'You can continue in ${Math.ceil(INTRO_WAIT - introTime)}...';
			else {
				introHint.text = "Press ENTER to continue";
				if(controls.ACCEPT) {
					introTime = -1;
					FlxG.sound.play(Paths.sound('confirmMenu'));
					MusicBeatState.switchState(new TitleState());
				}
			}
		}
		if(leftState) {
			super.update(elapsed);
			return;
		}
		var back:Bool = controls.BACK;
		if (controls.UI_LEFT_P || controls.UI_RIGHT_P) {
			FlxG.sound.play(Paths.sound("scrollMenu"), 0.7);
			isYes = !isYes;
			updateItems();
		}
		if (controls.ACCEPT || back) {
			leftState = true;
			if(!back) ClientPrefs.data.flashing = isYes;
			FlxG.save.data.setupDone = true;
			ClientPrefs.saveSettings();
			FlxTransitionableState.skipNextTransIn = true;
			FlxTransitionableState.skipNextTransOut = true;
			if(!back) {
				FlxG.sound.play(Paths.sound('confirmMenu'));
				final button = texts.members[isYes ? 1 : 2];
				FlxFlicker.flicker(button, 1, 0.1, false, true, function(flk:FlxFlicker) {
					new FlxTimer().start(0.5, function (tmr:FlxTimer) {
						FlxTween.tween(texts, {alpha: 0}, 0.2, {
							onComplete: (_) -> showIntro()
						});
					});
				});
			} else {
				FlxG.sound.play(Paths.sound('cancelMenu'));
				FlxTween.tween(texts, {alpha: 0}, 1, {
					onComplete: (_) -> showIntro()
				});
			}
		}
		super.update(elapsed);
	}

	function updateItems() {
		// it's clunky but it works.
		texts.members[1].alpha = isYes ? 1.0 : 0.6;
		texts.members[2].alpha = isYes ? 0.6 : 1.0;
	}
}
