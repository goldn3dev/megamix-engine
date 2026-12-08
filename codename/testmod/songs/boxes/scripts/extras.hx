// what 1.0.1's libraries had that 1.1's have changed, or don't have
import flixel.effects.particles.FlxEmitterMode;
import flixel.math.FlxAngle;
import hxvlc.flixel.FlxVideoSprite;
import modchart.Manager;

var once:Map<String, Bool> = [];
function pass(name, ?ok) {
	if (once.exists(name)) return;
	once.set(name, true);
	trace((ok == null || ok ? "PASS " : "FAIL ") + name);
}

var video:FlxVideoSprite;
var manager:Manager;
var shown = false;

function postCreate() {
	pass("FlxAngle", Math.abs(FlxAngle.TO_RAD - 0.01745) < 0.001);
	pass("FlxEmitterMode", FlxEmitterMode.SQUARE != null && FlxEmitterMode.SQUARE != FlxEmitterMode.CIRCLE);

	video = new FlxVideoSprite(40, 400);
	pass("position of a video", video.x == 40 && video.y == 400);
	video.cameras = [camHUD];
	video.bitmap.onFormatSetup.add(function() shown = true);
	video.bitmap.onEndReached.add(function() pass("end of a video"));
	add(video);

	manager = new Manager();
	add(manager);
	manager.addModifier("drunk");
	manager.addModifier("rotate");
	manager.ease("drunk", 2, 2, 1, FlxEase.quadOut);
	manager.ease("rotateY", 4, 4, 30, FlxEase.quadOut, 1);
}

function onSongStart() pass("load of a video", video.load(Assets.getPath(Paths.video("bars"))) && video.play());

function beatHit(beat) if (beat == 6) {
	pass("video", shown && video.frameWidth == 320 && video.bitmap.time > 0);
	pass("modchart", manager.getPercent("drunk", 0) == 1);
}
