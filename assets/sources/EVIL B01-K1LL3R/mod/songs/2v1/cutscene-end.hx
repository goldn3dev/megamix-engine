// BKFinalEnding.hxc: music, two images over black, the end at 19s
var black; var image1; var image2;
var time = 0.0;
var step = 0;

function create() {
	var cam = getCamOverlay();
	black = new FlxSprite(-50, -50).makeGraphic(1, 1, 0xFF000000);
	black.scale.set(1400, 1400);
	black.updateHitbox();
	black.scrollFactor.set();
	black.cameras = [cam];
	image1 = new FlxSprite(625, 300).loadGraphic(Paths.image("tuesday1/end-cutscene/0"));
	image1.alpha = 0;
	image1.cameras = [cam];
	image2 = new FlxSprite(625, 300).loadGraphic(Paths.image("tuesday1/end-cutscene/1"));
	image2.visible = false;
	image2.cameras = [cam];

	FlxG.sound.play(Paths.music("tuesday1/2-nintendo-switches-end"));
	add(black); add(image1); add(image2);
	FlxTween.tween(image1, {alpha: 1}, 5);
}

function update(elapsed:Float) {
	time += elapsed;
	if (step == 0 && time >= 5.8) { step = 1; image1.visible = false; image2.visible = true; }
	if (step == 1 && time >= 11.6) { step = 2; FlxTween.tween(image2, {alpha: 0}, 6.6); }
	if (step == 2 && time >= 19) { step = 3; close(); }
}
