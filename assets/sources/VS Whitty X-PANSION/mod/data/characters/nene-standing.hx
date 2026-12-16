// NeneStandingCharacter: she raises her knife while the player's health is low, and lowers it again.
// (Her speaker's music visualizer is left out.)
var state = "default";
var blinkCountdown = 3;
var animDone = false;

function onDance(e) {
	switch (state) {
		case "default": return; // danceLeft / danceRight as usual
		case "preRaise": e.cancel(); playAnim("danceLeft", false, "DANCE");
		case "ready":
			e.cancel();
			if (blinkCountdown == 0) { playAnim("idleKnife", false, "DANCE"); blinkCountdown = FlxG.random.int(3, 7); }
			else blinkCountdown--;
		case "lower": e.cancel(); if (getAnimName() != "lowerKnife") playAnim("lowerKnife", false, "DANCE");
		default: e.cancel();
	}
}

function update(elapsed) {
	var game = PlayState.instance;
	if (game == null || !danceOnBeat) return;
	var name = getAnimName();
	var finished = isAnimFinished();
	switch (state) {
		case "default": if (game.health <= 0.5 * game.maxHealth / 2) state = "preRaise";
		case "preRaise":
			if (game.health > 0.5 * game.maxHealth / 2) state = "default";
			else if (name == "danceLeft" && animation.curAnim != null && animation.curAnim.curFrame >= 13) { state = "raise"; playAnim("raiseKnife", true, "LOCK"); }
		case "raise": if (name == "raiseKnife" && finished) state = "ready";
		case "ready": if (game.health > 0.5 * game.maxHealth / 2) state = "lower";
		case "lower":
			if (name == "lowerKnife") { if (finished) state = "default"; }
			else playAnim("lowerKnife", true, "LOCK");
	}
}
