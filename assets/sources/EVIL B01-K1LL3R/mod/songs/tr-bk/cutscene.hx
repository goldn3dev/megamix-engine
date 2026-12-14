// TRBKIntro.hxc: start-up, a laugh at 7s, the countdown at 7.5s
var time = 0.0;
var step = 0;

function create() {
	fpsPlayAnim("dad", "startUp", true);
	fpsPlayAnim("gf", "idleLoop", true);
	executeEvent("camFocus;dad;-220;60");
	executeEvent("camZoom;1.4;1.9;expoOut");
	FlxG.sound.play(Paths.sound("tuesday1/bk-start-up"));
}

function update(elapsed:Float) {
	time += elapsed;
	if (step == 0 && time >= 7) {
		step = 1;
		executeEvent("garage-forceLaugh");
		executeEvent("camZoom;1;1.9;expoOut");
		executeEvent("camFocus;dad;30;0");
		FlxG.sound.play(Paths.sound("tuesday1/laughing"));
	}
	if (step == 1 && time >= 7.5) {
		step = 2;
		fadeInHud(); // next(): the countdown, with the HUD fading in
		close();
	}
}

function onSkipCutscene(e) fadeInHud();
