import animate.FlxAnimate as AnimateSprite;
import psychlua.LuaUtils;

var black;
var rope;
var sign;
var sfx = null;
var endingPlayed = false;
var ropeMoves;

function onCreatePost()
{
	black = new FlxSprite(-2000, -2000);
	black.makeGraphic(1, 1, FlxColor.WHITE);
	black.scale.set(FlxG.width + 4000, FlxG.height + 4000);
	black.updateHitbox();
	black.scrollFactor.set();
	black.color = FlxColor.BLACK;
	black.alpha = 0;
	game.insert(game.members.indexOf(getVar('vin2')) + 1, black);

	rope = new FlxSprite(520, -1380);
	rope.loadGraphic(Paths.image('stages/mainStageAmTake/gf_event'));
	rope.antialiasing = ClientPrefs.data.antialiasing;
	rope.visible = false;
	game.insert(game.members.indexOf(game.gfGroup), rope);

	sign = new AnimateSprite(325, -1150, Paths.modFolders('images/stages/mainStageAmTake/solotime_cardboard'));
	sign.anim.addByFrameLabel('off', 'off loop', 24, false);
	sign.anim.addByFrameLabel('turn', 'turned on', 24, false);
	sign.anim.addByFrameLabel('on', 'on loop', 24, false);
	sign.anim.onFinish.add(function(name) if (name == 'turn') sign.anim.play('on', true));
	sign.anim.play('off', true);
	sign.applyStageMatrix = true;
	sign.antialiasing = ClientPrefs.data.antialiasing;
	game.insert(game.members.indexOf(getVar('boomBoxStageLeft')), sign);

	// By the frame of Girlfriend's animation
	ropeMoves = [
		[1, function() {
			rope.visible = true;
			FlxTween.tween(rope, {y: rope.y + 800}, 6, {startDelay: 6, ease: FlxEase.cubeOut});
		}],
		[333, function() moveBefore(rope, game.dadGroup)],
		[369, function() moveBefore(rope, game.gfGroup)],
		[371, function() rope.y += 2],
		[377, function() rope.y += 2],
		[379, function() rope.y += 5],
		[381, function() rope.y -= 5],
		[383, function() rope.y -= 4],
		[387, function() moveBefore(rope, game.dadGroup)],
		[389, function() FlxTween.tween(rope, {y: rope.y - 800}, 4, {ease: FlxEase.cubeIn})]
	];
}

function moveBefore(spr, other)
{
	game.remove(spr, true);
	game.insert(game.members.indexOf(other), spr);
}

// It starts at 56 s, at 24 frames a second
function onUpdate(elapsed)
	while (ropeMoves != null && ropeMoves.length > 0 && Conductor.songPosition >= 56000 + ropeMoves[0][0] / 24 * 1000)
	{
		var move = ropeMoves.shift()[1];
		move();
	}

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
	var vin2 = getVar('vin2');
	var dad = game.dad;
	switch (beat)
	{
		case 108:
			game.remove(game.dadGroup, true);
			game.insert(game.members.indexOf(black) + 1, game.dadGroup);
			black.alpha = 1;
			FlxTween.tween(dad, {alpha: 0}, 0.8, {startDelay: 1.2, ease: FlxEase.cubeOut});
		case 112:
			FlxTween.cancelTweensOf(dad);
			dad.alpha = 1;
			moveBefore(game.dadGroup, game.boyfriendGroup);
			vin2.alpha = black.alpha = 1;
			FlxTween.tween(black, {alpha: 0}, 7, {ease: FlxEase.smootherStepInOut});
			FlxTween.tween(vin2, {alpha: 0.8}, 12, {ease: FlxEase.smootherStepInOut});
		case 116:
			moveHud(10, 1, FlxEase.sineInOut);
			getVar('moveStrums')(0, {x: -100, scale: 0.65, alpha: 0.75}, 12.25, FlxEase.sineOut);
			getVar('moveStrums')(1, {x: 20 - FlxG.width / 4, scale: 1.1}, 14.55, FlxEase.sineInOut);
		case 128:
			FlxTween.tween(sign, {y: sign.y + 800}, 4, {ease: FlxEase.sineOut});
		case 143:
			sign.anim.play('turn', true);
			FlxTween.tween(sign, {y: sign.y - 800}, 7, {startDelay: 12, ease: FlxEase.sineIn});
		case 144:
			FlxTween.cancelTweensOf(vin2);
			FlxTween.cancelTweensOf(black);
			vin2.alpha = 0;
			black.alpha = 0;
			if (!ClientPrefs.data.flashing) return;
			black.color = FlxColor.WHITE;
			black.blend = LuaUtils.blendModeFromString('add');
			black.alpha = 1;
			FlxTween.tween(black, {alpha: 0}, 1.2, {ease: FlxEase.sineOut});
		case 174:
			moveHud(1.5, -1, FlxEase.sineOut);
			getVar('moveStrums')(0, {x: 0, scale: 1, alpha: 1}, 2.65, FlxEase.backOut);
			getVar('moveStrums')(1, {x: 0, scale: 1}, 2.45, FlxEase.cubeOut);
	}
}

function moveHud(time, way, ease)
	for (part in [game.healthBar, game.iconP1, game.iconP2, game.scoreTxt])
		FlxTween.tween(part, {y: part.y + way * (ClientPrefs.data.downScroll ? -200 : 200)}, time, {ease: ease});

// The sounds that go over the song

function onSongStart()
{
	if (!FileSystem.exists(Paths.modFolders('songs/fresh/Inst-sfx.ogg'))) return;
	sfx = FlxG.sound.play(Paths.returnSound('fresh/Inst-sfx', 'songs'));
	sfx.pitch = game.playbackRate;
}

function onPause()
	if (sfx != null) sfx.pause();

function onResume()
	if (sfx != null && !game.startingSong)
	{
		sfx.resume();
		sfx.time = FlxG.sound.music.time;
	}

function onGameOver()
	if (sfx != null) sfx.stop();

// The video after it in the week

function onEndSong()
{
	if (!PlayState.isStoryMode || endingPlayed) return Function_Continue;
	endingPlayed = true;
	game.inCutscene = true;

	FlxTween.tween(game.camHUD, {alpha: 0}, 1);
	FlxTween.tween(game.camGame, {zoom: 0.9}, 1.9, {ease: FlxEase.quadInOut});
	FlxTween.tween(game.camGame.scroll, {x: game.camGame.scroll.x + 100, y: game.camGame.scroll.y + 50}, 1.9, {ease: FlxEase.quadInOut});
	FlxTween.cancelTweensOf(black);
	black.color = FlxColor.BLACK;
	black.blend = LuaUtils.blendModeFromString('normal');
	FlxTween.tween(black, {alpha: 1}, 1.75, {ease: FlxEase.quadInOut});
	new FlxTimer().start(2, function(_) if (game.startVideo('FRESH_CUTSCENE') == null) game.endSong());
	return Function_Stop;
}
