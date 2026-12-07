// a menu of the mod's own
import flixel.text.FlxTextBorderStyle;
import flixel.effects.FlxFlicker;
import funkin.options.OptionsMenu;

var logo:FlxSprite;
var chosen = false;

function create() {
	CoolUtil.playMenuSong();
	var bg = new FlxSprite().makeSolid(FlxG.width, FlxG.height, 0xFF203050);
	add(bg);
	logo = new FunkinSprite(0, 150, Paths.image("stages/boxes/tile"));
	logo.scale.set(3, 3);
	logo.updateHitbox();
	logo.screenCenter(FlxAxes.X);
	add(logo);
	var text = new FunkinText(0, 480, FlxG.width, "CODENAME TEST MOD\nENTER: play   SHIFT: substate", 48, true);
	text.alignment = "center";
	add(text);
	add(new Alphabet(40, 40, "own menu", "bold"));
	trace("PASS own state");
}

function beatHit(beat) logo.angle += 15;

function update(elapsed:Float) {
	if (FlxG.keys.justPressed.SHIFT) openSubState(new ModSubState("TestSub"));
	if (controls.ACCEPT && !chosen) {
		chosen = true;
		trace("PASS controls in own state");
		CoolUtil.playMenuSFX(1);
		new FlxTimer().start(0.5, function(_) {
			PlayState.loadSong("boxes", "normal");
			FlxG.switchState(new PlayState());
		});
	}
	if (controls.SWITCHMOD) {
		persistentUpdate = false;
		openSubState(new funkin.menus.ModSwitchMenu());
	}
}
