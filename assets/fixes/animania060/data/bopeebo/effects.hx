var pulsing = false;
var locked = false;

// Beats can be skipped when the game lags
var lastBeat = -1;
function onBeatHit()
	while (lastBeat < curBeat)
	{
		lastBeat++;
		beatHit(lastBeat);
	}

function beatHit(beat)
{
	var downScroll = ClientPrefs.data.downScroll;
	var offset = downScroll ? -300 : 300;
	var hud = [game.healthBar, game.iconP1, game.iconP2, game.scoreTxt];
	if (pulsing) getVar('pulseStrums')(1.1, 0.95, Conductor.crochet / 1000, FlxEase.sineOut);

	switch (beat)
	{
		case 96:
			pulsing = true;
			for (part in hud) FlxTween.tween(part, {y: part.y + offset, alpha: 0}, 6.26, {ease: FlxEase.sineInOut});
			getVar('moveStrums')(0, {y: 25, scale: 0.9, alpha: 0.75}, 14, FlxEase.sineInOut);
			getVar('moveStrums')(1, {x: -150, scale: 1.075}, 16, FlxEase.sineInOut);

			var vin2 = getVar('vin2');
			FlxTween.tween(vin2, {alpha: 0.6}, 0.25, {ease: FlxEase.cubeIn, onComplete: function(_) FlxTween.tween(vin2, {alpha: 0}, 9, {ease: FlxEase.sineInOut})});
			if (game.noModcharts) return;
			FlxTween.tween(game.camHUD, {angle: -2, y: downScroll ? -15 : 15}, 17, {ease: FlxEase.sineInOut});
			FlxTween.tween(game, {defaultHudZoom: 0.75}, 13, {startDelay: 5, ease: FlxEase.sineInOut});
		case 128:
			pulsing = false;
			FlxTween.cancelTweensOf(game.camHUD, ['angle', 'y']);
			FlxTween.cancelTweensOf(game, ['defaultHudZoom']);
			FlxTween.tween(game.camHUD, {angle: 0, y: 0}, 0.6, {ease: FlxEase.cubeOut});
			game.defaultHudZoom = 1;
			for (part in hud) FlxTween.tween(part, {y: part.y - offset, alpha: part == game.scoreTxt ? 1 : ClientPrefs.data.healthBarAlpha}, 0.26, {ease: FlxEase.sineInOut});
			getVar('moveStrums')(0, {y: 0, scale: 1, alpha: 1}, 1, FlxEase.backOut);
			getVar('moveStrums')(1, {x: 0, scale: 1}, 1, FlxEase.cubeOut);
			getVar('pulseStrums')(1, 1, 0.1, FlxEase.linear);
		case 131: // Boyfriend's surprise
			locked = true;
		case 132:
			getVar('moveStrums')(1, {x: 0, scale: 1, alpha: 0.1}, 0.15, FlxEase.sineOut);
		case 135:
			locked = false;
			game.playerStrums.members[2].playAnim('static', true);
			getVar('moveStrums')(1, {alpha: 1}, 0.5, FlxEase.sineInOut);
	}
}

function onKeyPressPre(key)
	return locked ? Function_Stop : Function_Continue;
