// changes everything about the game that it can, none of which may be left once Psych is back; copied over testmod's
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.addons.effects.FlxTrail;
import flixel.addons.transition.FlxTransitionableState;
import flixel.sound.FlxSound;
import flixel.system.FlxAssets;
import flixel.util.FlxColor;

function postStateSwitch() {
	FlxG.timeScale = 1.5;
	FlxG.animationTimeScale = 0.5;
	FlxG.fixedTimestep = true;
	FlxG.autoPause = true;
	FlxG.updateFramerate = FlxG.drawFramerate = 90;
	FlxG.sound.volume = 0.2;
	FlxG.sound.soundTrayEnabled = false;
	FlxG.sound.volumeUpKeys = [];
	FlxG.mouse.visible = true;
	FlxG.keys.preventDefaultKeys = [];
	FlxG.game.focusLostFramerate = 5;
	FlxG.stage.color = FlxColor.RED;
	FlxSprite.defaultAntialiasing = !FlxSprite.defaultAntialiasing;
	FlxObject.defaultPixelPerfectPosition = true;
	FlxCamera.defaultZoom = 2;
	FlxSound.defaultTimeScaledPitch = true;
	FlxTrail.defaultDelayBackwardCompatibility = false;
	FlxAssets.FONT_DEFAULT = "nothing";
	FlxG.stage.window.title = "testswitch";
	FlxG.stage.window.resizable = false;
	FlxG.stage.window.opacity = 0.5;
	FlxG.stage.window.resize(640, 480);
	FlxG.maxElapsed = 0.5;
	FlxG.mouse.enabled = false;
	FlxG.signals.postUpdate.add(() -> {});
	trace("PASS everything changed");
}

var save = FlxG.save;
lime.app.Application.current.onExit.add(function(_) {
	save.data.closed = true;
	trace((FlxG.save == save ? "PASS" : "FAIL") + " closed while the save is still this mod's");
});
