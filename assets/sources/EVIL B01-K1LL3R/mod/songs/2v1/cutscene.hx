// VideoCutsceneBK.hxc ["tuesday1/bk-2v1-cutscene", skipable, no zoom out, camera moved at once]:
// the video over black on the overlay camera; Accept fades it out over 0.4s; then the song starts at once
import hxvlc.flixel.FlxVideoSprite;

var video; var black;
var over = false;

function create() {
	setVideoCutscene(true);
	var cam = getCamOverlay();
	black = new FlxSprite().makeGraphic(1, 1, 0xFF000000);
	black.scale.set(1600, 900);
	black.updateHitbox();
	black.screenCenter();
	black.scrollFactor.set();
	black.cameras = [cam];
	PlayState.instance.add(black); // in the game, so it can fade after the cutscene is gone

	video = new FlxVideoSprite();
	video.antialiasing = true;
	video.scrollFactor.set();
	video.cameras = [cam];
	video.bitmap.onFormatSetup.add(function() {
		video.setGraphicSize(1280, 720);
		video.updateHitbox();
		video.screenCenter();
	});
	video.bitmap.onEndReached.add(finish);
	add(video);
	if (video.load(Assets.getPath(Paths.video("tuesday1/bk-2v1-cutscene")))) video.play();
	else finish();
}

function update(elapsed:Float) {
	if (!over && controls.ACCEPT) skip();
}

function skip() {
	over = true;
	FlxTween.tween(video, {alpha: 0, volumeAdjust: 0}, 0.4, {ease: FlxEase.quadInOut, onComplete: function(_) finish()});
}

function onSkipCutscene(e) { // the pause menu's Skip does the same as Accept
	e.cancel();
	if (!over) skip();
}

var finished = false;
function finish() {
	if (finished) return;
	finished = over = true;
	video.stop();
	video.visible = false; // destroyed with the cutscene
	showHud(); // next(false): no HUD fade
	close(); // the song starts here (instant start)
	setVideoCutscene(false);
	var g = PlayState.instance, b = black; // locals, as this script is gone by the time the fade ends
	FlxTween.tween(b, {alpha: 0}, 0.4, {ease: FlxEase.quadInOut, onComplete: function(_) { g.remove(b, true); b.destroy(); }});
	focusCameraBasedOnFirstSection();
}
