import flixel.FlxG;
import flixel.FlxSprite;

var lastBeat = 0;
var scales = [1, 1]; // the opponent's strums and notes, and the player's
var size = 0;

function onCreate()
{
	game.skipCountdown = true;
}

function onCreatePost()
{
	game.camHUD.alpha = 0;
}

function onBeatHit() // a stutter can skip some
{
	while(lastBeat < curBeat)
	{
		lastBeat++;
		beatHit(lastBeat);
	}
}

function beatHit(beat)
{
	switch(beat)
	{
		case 12:
			FlxTween.tween(game.camHUD, {alpha: 1}, Conductor.crochet / 1000 / game.playbackRate, {ease: FlxEase.cubeOut});
		case 146:
			strums(0, -40, 0.75, 0.95, 1.75, FlxEase.sineOut);
			strums(1, 20 - FlxG.width / 10, 1, 1.05, 1.55, FlxEase.backOut);
		case 184:
			strums(0, 40, 1, 1, 4.65, FlxEase.backOut);
			strums(1, FlxG.width / 10 - 20, 1, 1, 4.45, FlxEase.cubeOut);
		case 256:
			if(!PlayState.isStoryMode) return;
			var black = new FlxSprite(FlxG.width / 2, FlxG.height / 2).makeGraphic(1, 1, 0xFF000000);
			black.scale.set(FlxG.width * 2, FlxG.height * 2);
			black.scrollFactor.set();
			black.cameras = [game.camOther];
			black.alpha = 0;
			add(black);
			FlxTween.tween(black, {alpha: 1}, 4 / game.playbackRate, {ease: FlxEase.sineOut});
	}
}

function strums(side, x, alpha, scale, time, ease)
{
	var group = side == 1 ? game.playerStrums : game.opponentStrums;
	time /= game.playbackRate;
	if(!ClientPrefs.data.middleScroll)
	{
		for (i in 0...group.members.length)
		{
			var strum = group.members[i];
			var spread = (scale - scales[side]) * (i - 1.5) * Note.swagWidth;
			FlxTween.tween(strum, {x: strum.x + x + spread, alpha: strum.alpha > 0 ? alpha : 0}, time, {ease: ease});
		}
	}
	FlxTween.num(scales[side], scale, time, {ease: ease}, function(value) scales[side] = value);
}

function onSpawnNote(note)
{
	note.extraData.set('size', note.scale.x);
}

function onUpdatePost(elapsed)
{
	if(curBeat < 146 || game.playerStrums.members.length < 1) return;
	if(size == 0) size = game.playerStrums.members[0].scale.x;
	for (strum in game.opponentStrums.members) strum.scale.set(size * scales[0], size * scales[0]);
	for (strum in game.playerStrums.members) strum.scale.set(size * scales[1], size * scales[1]);
	for (note in game.notes.members)
	{
		if(note == null || !note.alive || note.isSustainNote || !note.extraData.exists('size')) continue;
		var scale = note.extraData.get('size') * scales[note.mustPress ? 1 : 0];
		note.scale.set(scale, scale);
	}
}
