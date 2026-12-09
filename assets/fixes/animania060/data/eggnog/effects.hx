import backend.StageData;
import flixel.FlxG;
import flixel.FlxSprite;

var lastBeat = 0;
var black = null;
var cutscene = false;
var lightsOff = false;

function onCreatePost()
{
	if(!PlayState.isStoryMode) return;
	var cover = blackScreen(1);
	cover.cameras = [game.camOther];
	FlxTween.tween(cover, {alpha: 0}, 1, {ease: FlxEase.sineIn});
}

function blackScreen(alpha)
{
	var spr = new FlxSprite(FlxG.width / 2, FlxG.height / 2).makeGraphic(1, 1, 0xFF000000);
	spr.scale.set(FlxG.width * 5, FlxG.height * 5);
	spr.scrollFactor.set();
	spr.alpha = alpha;
	add(spr);
	return spr;
}

function onSpawnNote(note) // at the start the original sets the opponent's scroll speed to 2.7, on every difficulty
{
	if(!note.mustPress) note.multSpeed = 2.7 / game.songSpeed;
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
		case 221: fadeSnowman(0.4);
		case 222: getVar('playCops')('throw');
		case 224:
			if(game.health > 0.3) game.health -= 0.2;
		case 226:
			game.dad.playAnim('eggL', true);
			game.dad.specialAnim = true;
			fadeSnowman(1);
		case 232, 284:
			game.dad.idleSuffix = '-angry';
			game.dad.recalculateDanceIdle();
	}
}

function fadeSnowman(alpha)
{
	var snowman = getVar('snowman');
	if(snowman != null) FlxTween.tween(snowman, {alpha: alpha}, 0.25 / game.playbackRate, {ease: FlxEase.backOut});
}

// ---- The end of the song in story mode: the parents turn the lights off ----

function onEndSong()
{
	if(!PlayState.isStoryMode || cutscene) return Function_Continue;
	cutscene = true;

	black = blackScreen(0);
	game.isCameraOnForcedPos = true;
	game.camZooming = false;
	FlxG.camera.target = null;
	FlxTween.tween(FlxG.camera, {zoom: StageData.getStageFile(PlayState.curStage).defaultZoom * 1.5}, 7.5, {ease: FlxEase.backOut});
	FlxTween.tween(FlxG.camera.scroll, {x: -550 - FlxG.width / 2, y: -70 - FlxG.height / 2}, 7.25, {ease: FlxEase.backOut});

	new FlxTimer().start(1.75, function(_)
	{
		game.dad.playAnim('endCutscene', true);
		game.dad.skipDance = true;
		FlxG.sound.play(Paths.sound('gameplay/stages/CityMall/parentsPress'));
	});
	new FlxTimer().start(6.75, function(_) game.endSong());
	return Function_Stop;
}

function onUpdatePost(elapsed)
{
	if(!cutscene || lightsOff || game.dad.getAnimationName() != 'endCutscene' || game.dad.atlas.anim.curFrame < 39) return;
	lightsOff = true;
	FlxG.sound.play(Paths.sound('gameplay/stages/CityMall/lightsOff'));
	game.camHUD.alpha = 0;
	black.alpha = 1;
	game.remove(game.dadGroup, true);
	add(game.dadGroup);
}
