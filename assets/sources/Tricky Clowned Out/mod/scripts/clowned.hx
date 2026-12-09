// What Clowned Out's own scripts do in the base game, for every song of it
import flixel.math.FlxRect;
import substates.GameOverSubstate;
import substates.PauseSubState;
import shaders.AdjustColorShader;

var stage:String = PlayState.curStage;
var nevada:Bool = StringTools.startsWith(stage, 'nevada'); // the songs with the red HUD
var expurgation:Bool = stage == 'nevada-expurgation';
var hellclown:Bool = stage == 'nevada-hellclown';
var madness:Bool = stage == 'nevada-madness';
var firstPlay:Bool = !PlayState.seenCutscene; // startCountdown marks it seen before asking scripts

var trickyWords = ['SUFFER', 'INCORRECT', 'INCOMPLETE', 'INSUFFICIENT', 'INVALID', 'CORRECTION', 'MISTAKE', 'REDUCE', 'ERROR', 'ADJUSTING', 'IMPROBABLE', 'IMPLAUSIBLE', 'MISJUDGED', 'FATUOUS', 'INSIPID', 'MORE', 'COME ON', 'FREAK', 'SCUMBAG', 'OMFG'];
var missWords = ['TERRIBLE', 'WASTE', 'MISS CALCULTED', 'PREDICTED', 'FAILURE', 'DISGUSTING', 'ABHORRENT', 'FORESEEN', 'CONTEMPTIBLE', 'PROGNOSTICATE', 'DISPICABLE', 'REPREHENSIBLE', 'UNSURPRISING', 'PREDETERMINED', 'CYAN RAT'];
var singNames = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];

function makeAtlas(name, folder, x, y, anims, before)
{
	var spr = new FlxAnimate(x, y);
	spr.showPivot = false;
	Paths.loadAnimateAtlas(spr, folder);
	for (a in anims) spr.addAnimation(a[0], a[1], a[2], a[3], a[4]);
	spr.antialiasing = ClientPrefs.data.antialiasing;
	if(before == null) game.add(spr);
	else game.insert(game.members.indexOf(before), spr);
	spr.anim.play(anims[0][0], true);
	setVar(name, spr);
	return spr;
}

function makeBigger(spr, x, y)
{
	spr.scale.set(x, y);
	spr.updateHitbox();
}

// ---- stage ----

var signFront = null;
var signBack = null;
var signStart = null;
var signGone:Bool = false;
var front:Bool = true;
var skeletons:Bool = false;
var hank = null;
var knives = null;
var hands = null;
var lings = [];
var lingBack = null;
var skeleton = null;
var pillar = null;
var floating = [];
var time:Float = 0;

var staticSpr = null;
var word = null;
var consoleText = null;

function onCreate()
{
	PauseSubState.songName = 'breakfast-tricky';
	if(game.gf != null) game.gf.scrollFactor.set(1, 1);

	if(nevada)
	{
		GameOverSubstate.characterName = PlayState.SONG.player1;
		GameOverSubstate.loopSoundName = 'gameOver-tricky';
		GameOverSubstate.endSoundName = 'gameOverEnd-tricky';
		GameOverSubstate.deathSoundName = 'fnf_loss_sfx-tricky-' + (expurgation ? 'expurgation' : hellclown ? 'hellclown' : PlayState.SONG.player1 == 'bf-grunt-madness' ? 'madness' : 'improbableOutset');
		if(!expurgation) game.skipCountdown = true;
	}

	if(stage == 'nevada')
	{
		game.dad.visible = false;
		getVar('stopsign').visible = false;
	}
	else if(madness)
	{
		skeletons = FlxG.random.bool(5);
		var all = 'trickyStages/nevada/madnessSigns/';
		signBack = makeAtlas('signBack', all + (skeletons ? 'skeleton' : 'back'), -2045, -910, [['idle', skeletons ? 'back' : 'M StopSign Back', null, 24, false]], game.gfGroup);
		makeBigger(signBack, 1.4, 1);
		var start = skeletons ? 'start' : 'Tricky Sign Madness Transition';
		signStart = makeAtlas('signStart', all + (skeletons ? 'skeleton' : 'start'), -2145, -1010, [['idle', start, [0], 24, true], ['trans', start, null, 24, false]], game.gfGroup);
		signFront = makeAtlas('signFront', all + (skeletons ? 'skeleton' : 'front'), -2045, -610, [['idle', skeletons ? 'front' : 'Madness StopSign Front', null, 24, false]], null);
		signFront.scrollFactor.set(1.2, 1);
		signBack.alpha = 0;
		signFront.alpha = 0;
		if(skeletons) FlxG.sound.play(Paths.sound('tricky/skeleton/incitingIndcident'));
	}
	else if(hellclown)
	{
		hank = makeAtlas('hank', 'trickyStages/hellclownStage/hank', 205, -900, [['idle', 'idle', null, 24, false]], null);
		makeBigger(hank, 1.5, 1.5);
		hank.scrollFactor.set(1.2, 1.2);
		hank.visible = false;
	}
	else if(expurgation) createExpurgation();
	else if(stage == 'trickyAssaultStage') makeAtlas('speaker', 'trickyStages/assault/Speaker', -700, -900, [['idle', 'idle', null, 24, false]], game.gfGroup);
	else if(stage == 'tikyStage' && ClientPrefs.data.shaders)
	{
		var pixels = new FlxRuntimeShader(Paths.getTextFromFile('shaders/MosaicShader.frag'));
		pixels.setFloatArray('uBlocksize', [3.0, 3.0]);
		var jpeg = new FlxRuntimeShader(Paths.getTextFromFile('shaders/jpegify.frag'));
		jpeg.setFloat('u_strength', 0.8);
		jpeg.setFloat('u_quality', -20.0);
		for (cam in [game.camGame, game.camHUD]) cam.filters = [new ShaderFilter(pixels), new ShaderFilter(jpeg)];
	}

	if(ClientPrefs.data.shaders && (hellclown || expurgation))
	{
		var tint = new AdjustColorShader();
		tint.brightness = hellclown ? -50 : -30;
		tint.hue = hellclown ? 0 : -17;
		tint.contrast = hellclown ? 0 : -5;
		tint.saturation = hellclown ? 0 : -20;
		var tinted = hellclown ? [game.boyfriend, game.gf, hank] : [game.boyfriend, game.gf, game.dad, hands, skeleton, lingBack, lings[0], lings[1]];
		for (spr in tinted) if(spr != null) spr.shader = tint;
	}

	if(madness || hellclown || expurgation)
	{
		staticSpr = new FlxSprite().loadGraphic(Paths.image('characters/tricky/trickyM/TrickyStatic'));
		staticSpr.setGraphicSize(FlxG.width);
		staticSpr.updateHitbox();
		staticSpr.alpha = 0.4;
		staticSpr.cameras = [game.camHUD];
		staticSpr.visible = false;

		word = new FlxText(0, 0, 0, 'RARRR', 120);
		word.font = Paths.font('impact.ttf');
		word.color = 0xFFFF0000;
		word.visible = false;
		game.insert(game.members.indexOf(game.dadGroup) + 1, word);
	}

	if(madness)
	{
		consoleText = new FlxText(10, 10, 0, '', 20);
		consoleText.font = Paths.font('vcr.ttf');
		consoleText.color = 0xFFFF0000;
		consoleText.cameras = [game.camOther];
		game.add(consoleText);
	}
}

function createExpurgation()
{
	var tricky = 'characters/tricky/exTricky';
	var phase4 = 'trickyStages/phase4/';
	game.dad.visible = false;
	if(game.gf != null) game.gf.scrollFactor.set(0.8, 0.8);

	knives = makeAtlas('knives', tricky, -1555, -1400, [['loop', 'swords', [18], 24, true], ['up', 'swords', null, 24, false]], game.dadGroup);
	skeleton = makeAtlas('skeleton', phase4 + 'skeleton', -150, -1800, [['idle', 'idle', null, 16, true], ['intro', 'intro', null, 16, false]], game.dadGroup);
	makeBigger(skeleton, 1.4, 1.4);
	skeleton.visible = false;
	lingBack = makeAtlas('lingBack', phase4 + 'tricklingBack', -1080, -900, [['idle', 'loop', null, 24, true], ['intro', 'intro', null, 24, false]], game.gfGroup);
	lingBack.visible = false;
	lings = [
		makeAtlas('lingLeft', phase4 + 'tricklingLeft', -1250, -550, [['idle', 'play', [36], 24, true], ['play', 'play', null, 24, false]], getVar('rocksfront')),
		makeAtlas('lingRight', phase4 + 'tricklingRight', -800, -550, [['idle', 'play', [46], 24, true], ['play', 'play', null, 24, false]], getVar('rocksfront'))
	];
	hands = makeAtlas('hands', tricky, -1655, -1350, [['idle', 'downHands-hold', null, 24, true], ['down', 'downHands', null, 24, false]], null);
	makeBigger(hands, 1.1, 1.1);
	hands.visible = false;
	pillar = makeAtlas('pillarSlam', phase4 + 'pillar', 55, -1150, [['idle', 'pillar', [0], 24, true], ['slam', 'pillar', null, 24, false]], null);

	var names = ['rock1', 'rock2', 'pebble1', 'pebble2', 'pebble3', 'pebble4'];
	var distances = [40, -50, 30, -25, 20, -25];
	var speeds = [1, 1.1, 0.7, 0.65, 0.6, 0.55];
	for (i in 0...names.length)
	{
		var rock = getVar(names[i]);
		floating.push([rock, rock.y, distances[i], speeds[i]]);
	}
}

// ---- HUD and notes ----

var flames = null;
var glow = null;
var smokes = [];
var gremlin = null;
var gremlinAnim:String = '';
var gremlinTime:Float = 1;
var signposts = [];
var flash = null;

function onCreatePost()
{
	for (note in game.unspawnNotes) setUpNote(note);
	if(!nevada) return;

	var bar = game.healthBar;
	if(hellclown || expurgation)
	{
		bar.x -= 200;
		game.scoreTxt.x -= 200;
	}
	flames = new FlxSprite();
	flames.frames = Paths.getSparrowAtlas('trickyHud/healthBar');
	flames.animation.addByPrefix('idle', 'loop', 24, true);
	flames.animation.play('idle');
	flames.flipX = true;
	flames.setPosition(bar.x - 25, bar.y - flames.height + bar.height);
	glow = new FlxSprite().loadGraphic(Paths.image('trickyHud/healthBarGlow'));
	glow.flipX = true;
	glow.setPosition(flames.x + 7, bar.y + bar.height / 2 - glow.height / 2);
	var at = game.uiGroup.members.indexOf(bar) + 1;
	for (spr in [glow, flames])
	{
		spr.cameras = [game.camHUD];
		spr.antialiasing = ClientPrefs.data.antialiasing;
		spr.visible = !ClientPrefs.data.hideHud;
		spr.alpha = ClientPrefs.data.healthBarAlpha;
		game.uiGroup.insert(at, spr);
	}
	if(staticSpr != null) game.insert(game.members.indexOf(game.uiGroup), staticSpr);

	if(hellclown)
	{
		for (i in 0...2)
		{
			var black = new FlxSprite().makeGraphic(1, 1, 0xFF000000);
			black.scale.set(FlxG.width * 2, FlxG.height / 4);
			black.updateHitbox();
			black.angle = 10;
			black.setPosition(FlxG.width / 2 - black.width / 2, i == 0 ? -black.height : FlxG.height);
			black.cameras = [game.camHUD];
			game.insert(game.members.indexOf(game.uiGroup), black);
		}
		for (i in 0...4)
		{
			var smoke = new FlxSprite();
			smoke.frames = Paths.getSparrowAtlas('trickyHud/hurtSplash');
			smoke.animation.addByPrefix('boom', 'smoke', 30, false);
			smoke.cameras = [game.camHUD];
			smoke.visible = false;
			game.add(smoke);
			smokes.push(smoke);
		}
	}

	if(expurgation)
	{
		gremlin = makeAtlas('gremlin', 'trickyStages/phase4/tricklingHP', 0, game.iconP1.y - 680, [['start', 'start', null, 24, false], ['loop', 'loop', null, 24, true], ['end', 'end', null, 24, false]], null);
		gremlin.scale.set(0.45, 0.45);
		gremlin.flipY = ClientPrefs.data.downScroll;
		gremlin.cameras = [game.camHUD];
		gremlin.visible = false;
		for (i in 1...4)
		{
			var post = makeAtlas('post' + i, 'trickyStages/phase4/signpost', i == 1 ? -330 : -430, ClientPrefs.data.downScroll ? -1920 : -1200, [['block', 'block' + i, null, 24, false]], null);
			post.scale.set(0.35, 0.35);
			post.flipY = ClientPrefs.data.downScroll;
			post.cameras = [game.camHUD];
			post.visible = false;
			signposts.push(post);
		}
		flash = new FlxSprite().makeGraphic(1, 1, 0xFFFF0000);
		flash.scale.set(FlxG.width, FlxG.height);
		flash.updateHitbox();
		flash.cameras = [game.camHUD];
		flash.alpha = 0;
		game.add(flash);
	}
}

function setUpNote(note)
{
	if(nevada)
	{
		note.rgbShader.enabled = false;
		note.noteSplashData.r = 0xFFFF0000;
		note.noteSplashData.g = 0xFFFFFFFF;
		note.noteSplashData.b = 0xFF700000;
	}
	if(!note.mustPress && note.isSustainNote && (madness || hellclown || expurgation)) note.noAnimation = true; // they have an animation for holding a note
	if(!note.mustPress && (hellclown || expurgation)) note.visible = false;

	var hell = note.noteType == 'hellNote';
	if(!hell && note.noteType != 'trickyDeathNote') return;
	note.ignoreNote = true;
	note.lowPriority = true;
	note.missHealth = 0;
	note.hitHealth = 0;
	note.noteSplashData.disabled = true;
	if(note.isSustainNote) return;

	note.texture = hell ? 'trickyHud/NOTE_hell' : 'trickyHud/NOTE_death';
	note.offsetX += (112 - note.width) / 2;
	if(!hell) note.offsetY -= 10;
	else if(!ClientPrefs.data.downScroll) note.offsetY -= 55;
	else
	{
		// the flames trail behind it, and the arrow in them still has to point the right way
		note.offsetY -= 200;
		note.flipY = true;
		if(note.noteData == 1 || note.noteData == 2)
		{
			note.animation.addByPrefix('flipped', note.noteData == 1 ? 'green0' : 'blue0', 24, true);
			note.animation.play('flipped', true);
		}
	}
}

function onCountdownStarted()
{
	if(!nevada) return;
	for (strum in game.strumLineNotes.members)
	{
		strum.useRGBShader = false;
		strum.rgbShader.enabled = false;
	}
	if(hellclown || expurgation) for (strum in game.opponentStrums.members) strum.visible = false;
	for (i in 0...smokes.length)
	{
		var strum = game.playerStrums.members[i];
		smokes[i].setPosition(strum.x + 56 - 157, strum.y + 56 - 171);
	}
}

var introDone:Bool = false;
function onStartCountdown()
{
	// Story Mode only, as in the original: Improbable Outset's "SOMEWHERE IN NEVADA", Madness's video (scripts/songs/*.hxc)
	if(PlayState.isStoryMode && firstPlay && !introDone && stage == 'nevada')
	{
		introDone = true;
		nevadaIntro();
		return Function_Stop;
	}
	if(PlayState.isStoryMode && firstPlay && !introDone && madness && game.startVideo('madness_cutscene') != null)
	{
		introDone = true;
		return Function_Stop;
	}
	if(!expurgation || introDone) return Function_Continue;
	introDone = true;
	game.dad.visible = true;
	game.dad.playAnim('intro', true);
	game.dad.specialAnim = true;
	FlxG.sound.play(Paths.sound('tricky/expurgation-intro'));
	new FlxTimer().start(0.7, function(_) game.startCountdown());
	return Function_Stop;
}

function nevadaIntro()
{
	var block = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
	block.setGraphicSize(FlxG.width, FlxG.height);
	block.updateHitbox();
	block.cameras = [game.camOther];
	game.add(block);
	var txt = new FlxText(0, 0, 1280, '', 60);
	txt.setFormat(Paths.font('tahoma-bold.ttf'), 60, 0xFFFF0000, 'center');
	txt.cameras = [game.camOther];
	game.add(txt);
	var line:String = 'SOMEWHERE IN NEVADA';
	function type()
	{
		if(txt.text.length >= line.length) return;
		FlxG.sound.play(Paths.sound('tricky/menu/trickyType'), 0.7);
		txt.text += line.charAt(txt.text.length);
		txt.screenCenter();
		new FlxTimer().start(line.charAt(txt.text.length) == ' ' ? 0.2 : 0.1, function(_) type());
	}
	new FlxTimer().start(1, function(_) type());
	new FlxTimer().start(6, function(_)
	{
		FlxTween.tween(txt, {alpha: 0}, 1.3);
		FlxTween.tween(block, {alpha: 0}, 1.3, {onComplete: function(_) game.startCountdown()});
	});
}

// Madness's ending in Story Mode: Tricky turns into the clown (scripts/songs/madness.hx)
var endingDone:Bool = false;
var clown = null;
var clownText = null;
var endStatic = null;
function onEndSong()
{
	if(!madness || !PlayState.isStoryMode || endingDone) return Function_Continue;
	endingDone = true;
	FlxG.sound.play(Paths.sound('tricky/madness-ending'));
	clown = makeAtlas('mclown', 'characters/tricky/trickyMclown', game.dad.x - 300, game.dad.y - 1800,
		[['start', 'clownStart', null, 24, true], ['cutscene', 'clown', null, 24, false], ['loop', 'clown-loop', null, 24, true]], null);
	endStatic = new FlxSprite().loadGraphic(Paths.image('characters/tricky/trickyM/TrickyStatic'));
	endStatic.scrollFactor.set();
	endStatic.antialiasing = false;
	endStatic.setGraphicSize(FlxG.width * 2, FlxG.height * 2);
	endStatic.updateHitbox();
	endStatic.screenCenter();
	endStatic.visible = false;
	game.add(endStatic);
	var red = new FlxSprite().makeGraphic(1, 1, 0xFFFF0000);
	red.setGraphicSize(FlxG.width * 4, FlxG.height * 4);
	red.updateHitbox();
	red.scrollFactor.set();
	red.screenCenter();
	red.alpha = 0;
	game.add(red);
	clownText = new FlxText(-2200, -800, 1280, 'YOU DONT KILL CLOWN', 32);
	clownText.setFormat(Paths.font('tahoma-bold.ttf'), 32, 0xFFFF0000, 'center');
	clownText.scale.set(3, 4);
	clownText.updateHitbox();
	clownText.visible = false;
	game.add(clownText);

	game.dad.alpha = 0.001;
	game.moveCamera(true);
	game.camFollow.x -= 150;
	game.isCameraOnForcedPos = true;
	FlxTween.tween(game.camHUD, {alpha: 0.001}, 1);
	game.defaultCamZoom = 0.8;
	FlxTween.tween(FlxG.camera, {zoom: 0.8}, 2, {ease: FlxEase.quartOut});
	function staticFor(time)
	{
		FlxG.sound.play(Paths.sound('tricky/staticSound'));
		endStatic.visible = true;
		new FlxTimer().start(time, function(_) endStatic.visible = false);
	}
	new FlxTimer().start(6, function(_) { staticFor(1); clownText.visible = true; });
	new FlxTimer().start(17, function(_) clown.anim.play('cutscene', true));
	new FlxTimer().start(20, function(_) { staticFor(2); clownText.text = 'CLOWN KILLS YOU'; clownText.y += 500; });
	new FlxTimer().start(22, function(_) FlxTween.tween(red, {alpha: 1}, 4, {ease: FlxEase.quartOut, onComplete: function(_) new FlxTimer().start(2, function(_) game.endSong())}));
	return Function_Stop;
}

// ---- what happens in songs ----

function showStatic(miss)
{
	if(staticSpr == null || staticSpr.visible) return;
	staticSpr.visible = true;
	if(!hellclown)
	{
		var words = miss ? missWords : trickyWords;
		word.visible = true;
		word.text = words[FlxG.random.int(0, words.length - 1)];
		word.updateHitbox();
		word.setPosition(game.dad.x - word.width / 2 + FlxG.random.float(0, game.dad.width), game.dad.y + FlxG.random.float(0, game.dad.height - word.height));
	}
	FlxG.sound.play(Paths.sound('tricky/staticSound'));
	new FlxTimer().start(FlxG.random.float(0.1, 0.7), function(_)
	{
		staticSpr.visible = false;
		word.visible = false;
	});
}

function opponentNoteHit(note)
{
	if(!madness && !hellclown && !expurgation) return;
	var anim = singNames[note.noteData];
	if(note.isSustainNote)
	{
		game.dad.holdTimer = 0;
		if(!StringTools.startsWith(game.dad.getAnimationName(), anim)) game.dad.playAnim(anim, true);
		return;
	}

	if(FlxG.random.bool(8)) showStatic(false);
	if(hellclown) game.camGame.shake(0.002, 0.1);
	if(!expurgation) return;
	if(note.noteData == 1)
	{
		hands.visible = true;
		hands.anim.play('down', true);
	}
	else if(note.noteData == 2) knives.anim.play('up', true);
}

function goodNoteHit(note)
{
	if(note.isSustainNote) return;
	if(note.noteType == 'hellNote')
	{
		FlxG.sound.play(Paths.sound('tricky/menu/burnSound'));
		game.health -= 0.4;
		if(smokes.length > 0)
		{
			smokes[note.noteData].visible = true;
			smokes[note.noteData].animation.play('boom', true);
		}
	}
	else if(note.noteType == 'trickyDeathNote' && note.rating != 'shit' && note.rating != 'bad') game.health = 0;
}

function noteMiss(note)
{
	if(expurgation) game.health -= 0.2;
	showStatic(true);
}

function noteMissPress(direction)
	showStatic(true);

var dodging:Bool = false;
var dodgeBeat:Int = 0;
var dodged:Bool = false;
var safe:Bool = false;
var gfDead:Bool = false;

function onEvent(name, value1, value2, strumTime)
{
	if(name != 'Clowned Out') return;
	switch(value1)
	{
		case 'system': // Tricky comes in
			if(game.dad.visible) return;
			game.dad.visible = true;
			game.dad.playAnim('improbableOutsetIntro', true);
			game.dad.specialAnim = true;
			FlxG.sound.play(Paths.sound('tricky/improbable-outset-intro'));
		case 'stopsign':
			if(signGone) return;
			signGone = true;
			signStart.anim.play('trans', true);
		case 'hank':
			if(hank.visible) return;
			hank.visible = true;
			hank.y += 400;
			FlxTween.tween(hank, {y: hank.y - 400}, 1, {ease: FlxEase.quartOut});
		case 'skeletonJIT':
			if(skeleton.visible) return;
			skeleton.visible = true;
			skeleton.anim.play('intro', true);
			FlxG.sound.play(Paths.sound('tricky/skeletonIntro'));
			game.camGame.shake(0.003, 1);
		case 'healthTricky':
			gremlinTime = Std.parseFloat(value2);
			gremlin.visible = true;
			playGremlin('start');
		case 'noteBlock':
			var post = signposts[Std.parseInt(value2) - 1];
			post.visible = true;
			post.anim.play('block', true);
		case 'gf':
			if(value2 == 'death')
			{
				gfDead = true;
				FlxG.sound.play(Paths.sound('tricky/expurgation-gfDie'));
				return;
			}
			dodging = true;
			dodged = false;
			safe = false;
			dodgeBeat = game.curBeat;
	}
}

function playGremlin(anim)
{
	gremlinAnim = anim;
	gremlin.anim.play(anim, true);
}

function onUpdate(elapsed)
{
	if(clown != null)
	{
		clownText.angle = FlxG.random.float(-10, 10);
		endStatic.y = FlxG.random.float(-400, -300);
		if(clown.anim.finished && clown.anim.curSymbol != null && clown.visible) clown.anim.play('loop', true);
	}
	if(!dodging || dodged) return;
	// Space, on the third red flash
	if(FlxG.keys.justPressed.SPACE || (game.cpuControlled && game.curBeat >= dodgeBeat + 3))
	{
		dodged = true;
		safe = game.curBeat >= dodgeBeat + 3;
		game.boyfriend.playAnim('dodge', true);
		game.boyfriend.specialAnim = true;
		if(safe) FlxG.sound.play(Paths.sound('tricky/pillar-success'));
	}
}

function onUpdatePost(elapsed)
{
	if(game.isDead) return;
	time += elapsed;
	if(glow != null)
	{
		var rect = glow.clipRect != null ? glow.clipRect : new FlxRect(0, 0, glow.width, glow.height);
		rect.x = 14 + game.healthBar.width * game.health / 2;
		glow.clipRect = rect;
	}
	if(staticSpr != null && staticSpr.visible)
	{
		staticSpr.y = FlxG.random.float(FlxG.height - staticSpr.height, 0);
		word.angle = FlxG.random.float(-10, 10);
	}
	if(stage == 'nevada' && game.dad.visible && !getVar('stopsign').visible && game.dad.getAnimationName() == 'danceRight') getVar('stopsign').visible = true;
	if(madness && signGone && signStart.visible && signStart.anim.finished) signStart.visible = false;
	if(!expurgation) return;

	for (f in floating) f[0].y = f[1] + Math.cos(time * f[3]) * f[2];
	for (spr in [skeleton, lingBack, lings[0], lings[1], hands])
		if(spr.visible && spr.anim.finished) spr.anim.play('idle', true);
	if(hands.visible && !StringTools.startsWith(game.dad.getAnimationName(), 'singDOWN')) hands.visible = false;
	for (post in signposts) if(post.visible && post.anim.finished) post.visible = false;
	if(gfDead && game.gf.visible && (game.gf.getAnimationName() != 'death' || game.gf.isAnimationFinished())) game.gf.visible = false;

	if(!gremlin.visible) return;
	gremlin.x = game.iconP1.x - 500;
	if(gremlinAnim == 'loop')
	{
		game.health -= game.health * 0.25 * elapsed * game.playbackRate;
		return;
	}
	if(!gremlin.anim.finished) return;
	if(gremlinAnim == 'end') gremlin.visible = false;
	else
	{
		playGremlin('loop');
		new FlxTimer().start(gremlinTime / game.playbackRate, function(_) playGremlin('end'));
	}
}

function onBeatHit()
{
	var beat = game.curBeat;
	if(hank != null && hank.visible && beat % 2 == 0) hank.anim.play('idle', true);
	if(stage == 'trickyAssaultStage' && beat % 2 == 0) getVar('speaker').anim.play('idle', true);

	if(madness)
	{
		if(beat % 8 == 0 && (!signStart.visible || beat >= 7))
		{
			if(skeletons) FlxG.sound.play(Paths.sound('tricky/skeleton/skeleRun'));
			var sign = front ? signFront : signBack;
			var strength = front ? 0.002 : 0.001;
			signBack.alpha = front ? 0 : 1;
			signFront.alpha = front ? 1 : 0;
			sign.anim.play('idle', true);
			front = !front;
			new FlxTimer().start(0.15, function(_) game.camGame.shake(strength, 0.3));
		}
		if(beat == 16 || beat == 250) printConsole('- <ERROR:  function murder() unavailable - FNF mode active>;');
	}

	if(!expurgation) return;
	if(beat % 2 == 0 && FlxG.random.bool(50)) lings[FlxG.random.int(0, 1)].anim.play('play', false);
	if(beat == 100 && !lingBack.visible)
	{
		lingBack.visible = true;
		lingBack.anim.play('intro', true);
	}
	if(!dodging || beat <= dodgeBeat) return;
	if(beat < dodgeBeat + 4)
	{
		flash.alpha = 0.3;
		FlxTween.tween(flash, {alpha: 0}, 0.1);
		FlxG.sound.play(Paths.sound('tricky/pillarCount'));
		return;
	}
	dodging = false;
	if(safe) pillar.anim.play('slam', true);
	else
	{
		GameOverSubstate.characterName = 'bf-grunt-expurgation-pillar';
		GameOverSubstate.deathSoundName = 'fnf_loss_sfx-tricky-expurgation-pillar';
		game.health = 0;
	}
}

function printConsole(text)
{
	consoleText.text = '';
	consoleText.alpha = 1;
	new FlxTimer().start(0.04, function(tmr)
	{
		consoleText.text = text.substr(0, tmr.elapsedLoops);
		if(tmr.loopsLeft < 1) FlxTween.tween(consoleText, {alpha: 0}, 2);
	}, text.length);
}

// ---- game over ----

function onGameOverStart()
{
	if(!nevada) return;
	var over = GameOverSubstate.instance;
	over.boyfriend.shader = null;
	var mid = over.boyfriend.getGraphicMidpoint();
	over.camFollow.setPosition(mid.x + (hellclown ? -50 : expurgation ? -200 : 0), mid.y + (hellclown ? -150 : 120)); // the art is wider than what the base game shows of it
	FlxG.camera.focusOn(over.camFollow.getPosition());
	FlxG.camera.zoom = game.defaultCamZoom * 1.1;
}

function onGameOverConfirm(retry)
	if(retry && hellclown) FlxG.sound.play(Paths.sound('fnf_loss_sfx-tricky-hellclown-end'));
