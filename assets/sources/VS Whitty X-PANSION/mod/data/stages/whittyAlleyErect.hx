// WhittyAlleyErectStage: the flickering street lamp (off while the camera is on the player), the city windows
// that light up every 4 beats, the passing car and the characters' colour grading (the mod's "shaders" option, on by default).
var shouldFlicker = true;
var fastCarCanDrive = false;

// AdjustColorShader: brightness, hue, contrast, saturation as the base game sets them
function adjustColor(brightness:Float, hue:Float, contrast:Float, saturation:Float) {
	var s = new CustomShader("adjustColor");
	var a = hue * Math.PI / 180, c = Math.cos(a), n = Math.sin(a);
	s.hueMatrix = [
		0.213 + c * 0.787 - n * 0.213, 0.715 - c * 0.715 - n * 0.715, 0.072 - c * 0.072 + n * 0.928,
		0.213 - c * 0.213 + n * 0.143, 0.715 + c * 0.285 + n * 0.140, 0.072 - c * 0.072 - n * 0.283,
		0.213 - c * 0.213 - n * 0.787, 0.715 - c * 0.715 + n * 0.715, 0.072 + c * 0.928 + n * 0.072];
	var t = 1 + saturation / 100;
	s.saturationMatrix = [
		0.213 + 0.787 * t, 0.715 - 0.715 * t, 0.072 - 0.072 * t,
		0.213 - 0.213 * t, 0.715 + 0.285 * t, 0.072 - 0.072 * t,
		0.213 - 0.213 * t, 0.715 - 0.715 * t, 0.072 + 0.928 * t];
	s.brightness = brightness / 255;
	s.contrast = 1 + contrast / 100;
	return s;
}

function postCreate() {
	if (Options.gameplayShaders) {
		boyfriend.shader = adjustColor(-12, -15, -12, -25);
		gf.shader = adjustColor(-9, -15, -9, -22);
		dad.shader = adjustColor(-6, -10, -6, -20);
	}
	resetFastCar();
}

function resetFastCar() {
	fastCar.active = true;
	fastCar.x = -12600;
	fastCar.y = FlxG.random.int(800, 910);
	fastCar.velocity.x = 0;
	fastCarCanDrive = true;
}

function fastCarDrive() {
	var speed = FlxG.random.int(170, 220) / FlxG.elapsed * 3;
	if (FlxG.random.bool(50)) {
		fastCar.flipX = true;
		FlxG.sound.play(Paths.sound("whitty/carPass" + FlxG.random.int(2, 3)), 0.2);
		fastCar.velocity.x = -speed;
		fastCar.x = 12600;
	} else {
		fastCar.flipX = false;
		FlxG.sound.play(Paths.sound("whitty/carPass" + FlxG.random.int(0, 1)), 0.2);
		fastCar.velocity.x = speed;
	}
	fastCarCanDrive = false;
	new FlxTimer().start(2, function(_) resetFastCar());
}

function update(elapsed:Float) {
	if (shouldFlicker) {
		var to = FlxG.random.float(0.2, 1);
		lampLight.alpha = FlxMath.lerp(lampLight.alpha, to, elapsed * 5);
		floorLight.alpha = FlxMath.lerp(floorLight.alpha, to, elapsed * 5);
	}
}

function beatHit(curBeat:Int) {
	if (curBeat % 4 == 0) for (w in [city1windows, city2windows, city3windows]) {
		FlxTween.cancelTweensOf(w);
		w.alpha = 0.5;
		FlxTween.tween(w, {alpha: 0}, 0.75);
	}
	if (FlxG.random.bool(10) && fastCarCanDrive) fastCarDrive();
}

function onEvent(e) {
	if (e.event.name != "FocusCamera" || e.event.params[0] == null) return;
	if (e.event.params[0].char != 1) {
		shouldFlicker = false;
		FlxTween.tween(lampLight, {alpha: 0}, 0.4, {ease: FlxEase.elasticInOut});
		FlxTween.tween(floorLight, {alpha: 0}, 0.4, {ease: FlxEase.elasticInOut});
	} else {
		FlxTween.tween(floorLight, {alpha: 1}, 0.4, {ease: FlxEase.elasticInOut});
		FlxTween.tween(lampLight, {alpha: 1}, 0.4, {ease: FlxEase.elasticInOut, onComplete: function(_) shouldFlicker = true});
	}
}
