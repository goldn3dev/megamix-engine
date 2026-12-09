// Winter Horrorland: the intro, lights, bars, chromatic aberration and camera tilts. Its other camera moves are in vslice-events.json
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import openfl.filters.ShaderFilter;
import psychlua.LuaUtils;
import substates.GameOverSubstate;

// [time, strength, seconds, ease]
var CHROMA = [[31698, 0.3, 0.15, 'smootherStepInOut'], [32075, 0.6, 0.15, 'smootherStepInOut'], [32453, 0.9, 0.15, 'smootherStepInOut'], [32830, 1.2, 0.15, 'smootherStepInOut'],
	[33325, 0.15, 0.15, 'cubeOut'], [45118, 0.2, 0.3, 'smootherStepInOut'], [57358, 0.1, 0.1, 'backOut'], [69434, 0.8, 0.15, 'backOut'], [81509, 0.1, 0.85, 'backOut'],
	[93601, 0.25, 0.85, 'sineOut'], [98868, 0.65, 0.15, 'sineOut'], [99623, 0.15, 2.15, 'sineOut'], [105736, 0.25, 0.15, 'sineOut'], [114642, 1, 3.5, 'sineInOut'],
	[117736, 0.15, 0.25, 'sineInOut'], [129811, 0.25, 0.25, 'sineInOut'], [132075, 0.5, 0.25, 'sineInOut'], [132453, 0.75, 0.25, 'sineInOut'], [132830, 0.15, 0.65, 'sineInOut'],
	[135623, 0, 1, 'sineInOut'], [135849, 1.25, 0.25, 'sineInOut'], [138962, 0.15, 2, 'sineInOut'], [143420, 0.8, 0.7, 'backOut']];
// [time, angle, steps, ease]
var TILTS = [[10566, -1, 16, 'sineOut'], [13585, -1.75, 16, 'sineOut'], [15472, 0, 12, 'smootherStepInOut'], [31698, 2, 2, 'cubeOut'], [32075, 4, 2, 'cubeOut'], [32453, 8, 2, 'cubeOut'],
	[32830, 14, 2, 'cubeOut'], [33396, 0, 8, 'backOut']];

var dark = null;
var fog = null;
var snowman = null;

var chroma = {strength: 0.0};
var chromaShader = null;
var cam = null;
var bars = [];
var bar = {size: 160.0}; // how much of the screen's top and bottom is black
var black = null;

var seenIntro = PlayState.seenCutscene || PlayState.chartingMode;
var begun = false;
var introTime = -1.0;
var introStep = 0;
var introSound = null;
var introBf = null;
var introSteps = null;
var nextChroma = 0;
var nextTilt = 0;
var laughs = [];
var lastBeat = 0;
var ending = false;

function onCreate()
{
	game.skipCountdown = true;
}

function onStartCountdown()
	return seenIntro ? Function_Continue : Function_Stop;

function onCreatePost()
{
	GameOverSubstate.characterName = 'bf-wh-dead';
	GameOverSubstate.deathSoundName = 'gameplay/gameover/fnf_loss_sfx-xmas-wh';
	GameOverSubstate.loopSoundName = 'gameplay/gameover/gameOver-xmas-wh';
	GameOverSubstate.endSoundName = 'gameplay/gameover/gameOverEnd-xmas-wh';

	dark = getVar('darkLight');
	fog = getVar('blend2');
	snowman = getVar('snowman');
	fog.alpha = 0.25;
	game.camHUD.alpha = 0;

	if(ClientPrefs.data.shaders)
	{
		chromaShader = game.createRuntimeShader('chromaticAbberation');
		chromaShader.setFloat('strength', 0);
		game.camGame.filters = (game.camGame.filters == null ? [] : game.camGame.filters).concat([new ShaderFilter(chromaShader)]);
	}

	cam = new FlxCamera();
	cam.bgColor = 0;
	FlxG.cameras.insert(cam, FlxG.cameras.list.indexOf(game.camHUD), false);
	for (i in 0...2) bars.push(cover());
	black = cover();

	game.camFollow.setPosition(350, -100); // Boyfriend
	FlxG.camera.snapToTarget();
	zoomTo(1.6);
	hideOpponentStrums();

	if(seenIntro) begin();
	else startIntro();
	begun = true;
}

function cover()
{
	var spr = new FlxSprite().makeGraphic(1, 1, 0xFF000000);
	spr.scale.set(FlxG.width, FlxG.height);
	spr.updateHitbox();
	spr.cameras = [cam];
	spr.scrollFactor.set();
	game.add(spr);
	return spr;
}

function zoomTo(zoom)
	FlxG.camera.zoom = game.defaultCamZoom = 0.4 * zoom;

function begin()
{
	if(black.alpha > 0) FlxTween.tween(black, {alpha: 0}, 1.8, {ease: FlxEase.backOut});
	setChroma(0.05, 2, 'sineInOut');
}

function onCountdownStarted()
	if(begun) hideOpponentStrums();

function hideOpponentStrums()
	for (strum in game.opponentStrums.members)
	{
		strum.x -= FlxG.width;
		strum.alpha = 0;
	}

function onSongStart()
	FlxG.sound.music.fadeIn(1, 0, 1);

// ---- Intro ----

function startIntro()
{
	game.inCutscene = true;
	introTime = 0;
	bar.size = 60;
	snowman.x += 350;
	setChroma(0.1, 0, 'sineOut');

	introBf = new FlxAnimate(game.boyfriend.x - 0, game.boyfriend.y - 0);
	introBf.showPivot = false;
	Paths.loadAnimateAtlas(introBf, 'stages/xMassCityMallNasty/intro-cutscene');
	introBf.antialiasing = ClientPrefs.data.antialiasing;
	introBf.addAnimation('intro', 'spritemap', null, 24, false);
	introBf.shader = getVar('horrorlandShade');
	game.insert(game.members.indexOf(game.boyfriendGroup) + 1, introBf);
	introBf.anim.play('intro', true);
	introBf.anim.pause();
	game.boyfriend.visible = false;

	introSound = FlxG.sound.load(Paths.sound('songs/lemon-intro'));
	introSteps = [
		[0.15, function() {
			introSound.play();
			introBf.anim.play('intro', true);
			FlxTween.tween(black, {alpha: 0}, 0.5, {ease: FlxEase.sineOut});
			zoomTo(2);
			camera(null, null, 1.8, 0.75, FlxEase.cubeOut);
		}],
		[0.15 + 33 / 24, function() {
			camera(470, -150, 1.7, 13 / 24, FlxEase.quadInOut);
			setChroma(0, 0.15, 'sineOut');
			moveBars(85, 1.1, 0);
		}],
		[0.15 + 90 / 24, function() {
			camera(-250, -500, 0.9, 26 / 24, FlxEase.quadInOut);
			moveBars(35, 1.1, 0);
		}],
		[0.15 + 97 / 24, function() {
			play(game.dad, 'trans');
			moveBars(80, 0.35, 0.6);
		}],
		[0.15 + 114 / 24, function() {
			setChroma(0.25, 0.15, 'sineOut');
			game.camGame.shake(0.0025, 0.6);
			dark.alpha = 0.5;
			FlxTween.tween(dark, {alpha: 0.6}, 1, {ease: FlxEase.bounceIn, onComplete: function(_) {
				setChroma(0.05, 1, 'cubeOut');
				FlxTween.tween(dark, {alpha: 0.9}, 25 / 24, {ease: FlxEase.quadOut});
			}});
		}],
		[0.15 + 133 / 24, function() { // the end of "trans"
			play(game.dad, 'singRIGHT-alt');
			camera(null, null, 1.1, 0.35, FlxEase.backOut);
		}],
		[7.8, endIntro]
	];
}

function play(char, anim)
{
	if(!char.hasAnimation(anim)) return;
	char.playAnim(anim, true);
	char.specialAnim = true;
}

function camera(x, y, zoom, time, ease)
{
	FlxTween.tween(FlxG.camera, {zoom: 0.4 * zoom}, time, {ease: ease});
	if(x != null) FlxTween.tween(FlxG.camera.scroll, {x: x - FlxG.width / 2, y: y - FlxG.height / 2}, time, {ease: ease});
}

function moveBars(size, time, delay)
{
	FlxTween.cancelTweensOf(bar);
	FlxTween.tween(bar, {size: size}, time, {ease: FlxEase.backOut, startDelay: delay});
}

function updateIntro(elapsed)
{
	introTime += elapsed;
	if(introBf.visible && introBf.anim.finished && introTime > 1)
	{
		introBf.visible = false;
		game.boyfriend.visible = true;
	}
	if(introTime > 0.5 && controls.ACCEPT) endIntro();
	while(introTime >= 0 && introStep < introSteps.length && introTime >= introSteps[introStep][0])
	{
		introStep++;
		introSteps[introStep - 1][1]();
	}
}

function endIntro()
{
	introTime = -1;
	seenIntro = true;
	introBf.visible = false;
	introSound.stop();
	game.boyfriend.visible = true;
	for (object in [FlxG.camera, FlxG.camera.scroll, dark]) FlxTween.cancelTweensOf(object);
	dark.alpha = 0.9;
	zoomTo(FlxG.camera.zoom / 0.4);
	game.camFollow.setPosition(FlxG.camera.scroll.x + FlxG.width / 2, FlxG.camera.scroll.y + FlxG.height / 2);
	begin();
	game.startCountdown();
}

// ---- Song ----

function setChroma(strength, time, ease)
{
	FlxTween.cancelTweensOf(chroma);
	if(time <= 0) chroma.strength = strength;
	else FlxTween.tween(chroma, {strength: strength}, time / game.playbackRate, {ease: LuaUtils.getTweenEaseByString(ease)});
}

function tween(object, values, time, ease)
	FlxTween.tween(object, values, time / game.playbackRate, {ease: ease});

function onUpdate(elapsed)
{
	if(game.isDead) return;
	if(introTime >= 0) updateIntro(elapsed);

	while(nextChroma < CHROMA.length && CHROMA[nextChroma][0] <= Conductor.songPosition)
	{
		var to = CHROMA[nextChroma++];
		setChroma(to[1], to[2], to[3]);
	}
	while(nextTilt < TILTS.length && TILTS[nextTilt][0] <= Conductor.songPosition)
	{
		var to = TILTS[nextTilt++];
		FlxTween.cancelTweensOf(game.camGame, ['angle']);
		FlxTween.tween(game.camGame, {angle: to[1]}, to[2] * Conductor.stepCrochet / 1000 / game.playbackRate, {ease: LuaUtils.getTweenEaseByString(to[3])});
	}
	if(chromaShader != null) chromaShader.setFloat('strength', chroma.strength);

	for (i in 0...2)
	{
		bars[i].visible = bar.size > 0;
		bars[i].y = i == 0 ? bar.size - FlxG.height : FlxG.height - bar.size;
	}
}

// Its notes hurt, but don't kill
function opponentNoteHit(note)
	if(!game.opponentPlay && game.health > 0.1) game.health -= note.isSustainNote ? 0.05 * Conductor.stepCrochet / 1000 : 0.0075;

function laugh(x, y)
{
	var ha = new FlxSprite(x, y).loadGraphic(Paths.image('stages/xMassCityMallNasty/ha'));
	ha.antialiasing = ClientPrefs.data.antialiasing;
	ha.angle = FlxG.random.float(-10, 10);
	ha.scale.set(0.9, 0.9);
	game.insert(game.members.indexOf(dark) + 1, ha);
	laughs.push(ha);
	tween(ha, {angle: ha.angle + FlxG.random.float(-7, 7)}, 0.15, FlxEase.cubeOut);
	tween(ha.scale, {x: 1.1, y: 1.1}, 0.15, FlxEase.cubeOut);
}

function light(alpha, time, ease)
	tween(dark, {alpha: alpha}, time, ease);

function onBeatHit() // lag or the chart editor can skip some
	while(lastBeat < curBeat) doBeat(++lastBeat);

function doBeat(beat)
{
	switch(beat)
	{
		case 8:
			setChroma(0.35, 0, '');
			setChroma(0.15, 41 / 24, 'cubeOut');
			FlxTween.cancelTweensOf(dark);
			dark.alpha = 0.4;
			light(0.7, 41 / 24, FlxEase.cubeOut);
			fog.alpha = 1;
			tween(fog, {alpha: 0.6}, 41 / 24, FlxEase.cubeOut);
			moveBars(110, 1.1, 0);
			if(snowman.x > 350) snowman.x -= 350;

		case 22:
			light(0.85, 15 / 24, FlxEase.linear);
			tween(game.camHUD, {alpha: 1}, 1.25, FlxEase.backOut);
			var way = ClientPrefs.data.downScroll ? 25 : -25;
			for (strum in game.playerStrums.members)
			{
				strum.y += way;
				strum.alpha = 0;
				tween(strum, {y: strum.y - way, alpha: 1}, 0.5, FlxEase.cubeOut);
			}
			game.healthBar.y -= way;
			tween(game.healthBar, {y: game.healthBar.y + way}, 0.5, FlxEase.cubeOut);
			setChroma(0.075, 3, 'sineOut');

		case 24: moveBars(-190, 1.1, 0);
		case 40: light(1, 25 / 24, FlxEase.quadInOut);
		case 56: light(0.6, 30 / 24, FlxEase.quadInOut);
		case 72: light(1, 56 / 24, FlxEase.linear);

		case 84:
			light(0, 12 / 24, FlxEase.cubeOut);
			laugh(-800, -800);
		case 85: laugh(-1150, -665);
		case 86: laugh(-1350, -1115);
		case 87: laugh(-850, -1150);

		case 88:
			fog.alpha = 1;
			tween(fog, {alpha: 0.7}, 18 / 24, FlxEase.cubeOut);
			for (ha in laughs)
			{
				tween(ha, {alpha: 0, angle: ha.angle + FlxG.random.float(-10, 10)}, 0.25, FlxEase.cubeOut);
				tween(ha.scale, {x: 0.5, y: 0.5}, 0.25, FlxEase.cubeOut);
			}

		case 386:
			game.add(black); // over the HUD
			black.cameras = [game.camOther];
			black.alpha = 0;
			tween(black, {alpha: 1}, 1.5, FlxEase.sineOut);
	}
}

function onEndSong()
{
	if(ending || PlayState.chartingMode) return Function_Continue;
	ending = true;
	new FlxTimer().start(1, function(_) game.endSong());
	return Function_Stop;
}

// ---- Game over ----

function onGameOver()
{
	game.camGame.angle = 0;
	cam.visible = false;
	return Function_Continue;
}

function onGameOverStart()
{
	FlxG.camera.zoom = 0.44;
	GameOverSubstate.instance.camFollow.y += 130;
}

function onGameOverConfirm(retry)
	if(retry) FlxTween.tween(FlxG.camera, {zoom: FlxG.camera.zoom * 1.15}, 2, {ease: FlxEase.backOut});
