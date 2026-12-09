import backend.Difficulty;
import flixel.group.FlxTypedGroup;

// The original chart's camera events, which Psych's sections and zooms are only some of.
// Who is 0 for Boyfriend, 1 for Dad and 2 for the tower at the end; lengths are in beats.
// [beat, who, x, y, ease, length]
var FOCUS = [
	[0, 1, 0, 0, 'classic', 1],
	[16, 0, 0, 0, 'classic', 1],
	[32, 1, 0, 0, 'classic', 1],
	[40, 0, 0, 0, 'classic', 1],
	[48, 1, 0, 0, 'cubeOut', 1],
	[56, 0, 50, 60, 'cubeOut', 0.875],
	[60, 0, 183.5, 133.5, 'cubeOut', 0.875],
	[63, 0, 243.5, 165.5, 'cubeOut', 0.875],
	[64, 1, 0, 0, 'classic', 1],
	[68, 1, 25, 0, 'classic', 1],
	[80, 0, 23, 35, 'classic', 1],
	[86, 0, 143.5, 116.5, 'classic', 1],
	[92, 0, 140, 0, 'sineIn', 4],
	[96, 1, -60, 0, 'instant', 1],
	[98.875, 0, 100, 79.5, 'sineInOut', 12.5],
	[112, 1, -72.5, 0, 'expoOut', 0.75],
	[124, 0, -150, 0, 'sineIn', 6],
	[128, 0, 150, 100, 'cubeOut', 0.75],
	[144, 1, -50, 0, 'instant', 0.75],
	[148, 0, 100, 117, 'instant', 0.75],
	[152, 0, -100, 0, 'sineIn', 8],
	[160, 1, -100, 8, 'sineInOut', 1.75],
	[162, 1, 120, -158, 'smootherStepInOut', 24.25],
	[192, 0, 100, 75, 'sineInOut', 31.5],
	[219.9167, 0, 394, 91.5, 'quadIn', 4.1],
	[283, 1, -50, -50, 'instant', 1],
	[286, 1, -153, -29, 'cubeOut', 1.5],
	[288, 1, 55.5, 0, 'sineOut', 1],
	[296, 0, 100, 82, 'cubeOut', 1.5],
	[304, 1, -12.5, -3, 'instant', 1],
	[308, 0, 111.5, 120, 'instant', 1],
	[312, 1, 120, -100, 'instant', 1],
	[316, 1, -100, 150, 'circIn', 4.5],
	[320, 1, -50, 50, 'cubeOut', 1],
	[332, 1, 164.5, 50, 'quadIn', 5.675],
	[336, 0, 50, 50, 'classic', 1],
	[348, 0, 150, 80, 'circInOut', 4],
	[352, 1, 0, 0, 'classic', 1],
	[360, 0, 0, 0, 'classic', 1],
	[368, 1, 0, 0, 'classic', 1],
	[376, 0, 100, 50, 'classic', 1],
	[384, 2, -2.5, -350, 'classic', 1]
];
// [beat, times the stage's own, ease, length]
var ZOOM = [
	[39.875, 1.1, 'classic', 1],
	[47.875, 1.15, 'classic', 1],
	[55.875, 1.25, 'cubeOut', 0.875],
	[63, 1.4, 'cubeOut', 0.875],
	[64, 1, 'classic', 1],
	[76, 1.06, 'cubeOut', 2],
	[78, 1.16, 'cubeOut', 2],
	[80, 1.05, 'cubeOut', 2.25],
	[86, 1.2, 'classic', 1],
	[92, 0.9, 'smootherStepInOut', 6],
	[96, 1.3, 'instant', 1],
	[98.875, 1.1, 'sineInOut', 12.5],
	[112, 1, 'expoOut', 0.75],
	[124, 1.2, 'sineIn', 6],
	[128, 1.1, 'cubeOut', 0.75],
	[140, 1.2, 'classic', 1],
	[144, 1.36, 'instant', 1],
	[148, 1.2, 'instant', 1],
	[159.75, 0.85, 'smootherStepInOut', 52.5],
	[159.8333, 0.85, 'smootherStepInOut', 46],
	[207, 0.9, 'classic', 1],
	[210, 0.95, 'classic', 1],
	[212, 1.05, 'classic', 1],
	[215, 1.1, 'classic', 1],
	[220, 2, 'quadIn', 3.5],
	[282.75, 1.6, 'instant', 1],
	[285.875, 1.2, 'cubeOut', 1.5],
	[287.875, 1, 'cubeOut', 1],
	[295.9167, 1.25, 'cubeOut', 1.5],
	[304, 1.05, 'instant', 1],
	[308, 1.31, 'instant', 1],
	[312, 0.9, 'instant', 1],
	[315.9167, 1, 'circIn', 4.5],
	[319.9167, 1.1, 'classic', 4.5],
	[350, 1.2, 'classic', 1],
	[351, 1.25, 'classic', 1],
	[352, 1, 'classic', 1],
	[368, 1.1, 'classic', 1],
	[376, 1.2, 'classic', 1],
	[380, 1.3, 'classic', 1]
];
// [beat, degrees, ease, length]
var ANGLE = [
	[92, 2, 'smootherStepInOut', 6],
	[96, 0, 'instant', 0],
	[159.875, -4, 'smootherStepInOut', 52.975],
	[225.5833, 0, 'linear', 1]
];
// [beat, height, ease, seconds]
var BARS = [[282.5, 120, 'instant', 0], [285.9375, 70, 'sineOut', 1.25], [287.8125, 30, 'sineOut', 0.5], [383.875, 120, 'cubeOut', 1.5]];
// [beat, how many beats apart, how strong]
var BOPS = [[31.75, 2, 1], [287.75, 1, 1.2], [351.75, 4, 1.4]];
var POINTS = [[650, 375], [350, 350], [700, -750]];
var VIDEO = [223, 286]; // when it starts, and when it's over if there's none to say so

var EASES = ['circIn' => FlxEase.circIn, 'circInOut' => FlxEase.circInOut, 'circOut' => FlxEase.circOut, 'cubeOut' => FlxEase.cubeOut, 'expoOut' => FlxEase.expoOut, 'linear' => FlxEase.linear, 'quadIn' => FlxEase.quadIn, 'quadOut' => FlxEase.quadOut, 'sineIn' => FlxEase.sineIn, 'sineInOut' => FlxEase.sineInOut, 'sineOut' => FlxEase.sineOut, 'smootherStepInOut' => FlxEase.smootherStepInOut];
var stageZoom = 1.0;
var zoom = {value: 0.0, from: 0.0, to: 0.0, start: 0.0, length: 0.0, ease: 'instant', next: 0};
var angle = {value: 0.0, from: 0.0, to: 0.0, start: 0.0, length: 0.0, ease: 'instant', next: 0};
var bump = 0.0;
var focus = {x: 0.0, y: 0.0, fromX: 0.0, fromY: 0.0, start: 0.0, length: 0.0, ease: 'classic', next: 0};
var nextBop = 0;
var bars = [];
var barSize = {value: 40.0};
var nextBar = 0;
var world = null;
var playerNotes = null;
var dadSpot = {x: 0.0, y: 0.0, fromX: 0.0, fromY: -50.0, toX: 0.0, toY: 0.0, start: 31.0, length: 0.5};
var dadIdle = true;
var shaking = [0.05, 0.05, 0.05, 0.05];
var strumScale = null;
var strumMoves = [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0], [0.0, 0.0]];
var hard = false;
var lightAt = -1.0; // the beat the video ended
var danger = null;
var dangerTime = -300.0;
var shown = false;
var gone = false;
var keysOff = false;
var videoDone = false;

function now() return Conductor.songPosition / Conductor.crochet;
function easing(name) return EASES.get(name);

// How far something from one beat to another is
function along(from, length, name)
	return easing(name)(Math.max(0, Math.min(1, (now() - from) / length)));

// CAMERA

function follow(track, events, scale, elapsed)
{
	while(track.next < events.length && now() >= events[track.next][0])
	{
		var event = events[track.next++];
		track.from = track.value;
		track.to = event[1] * scale;
		track.ease = event[2];
		track.start = event[0];
		track.length = event[3];
	}

	if(track.ease == 'instant') track.value = track.to;
	else if(track.ease == 'classic') track.value = FlxMath.lerp(track.to, track.value, Math.exp(-elapsed * 3.125 * game.playbackRate));
	else track.value = track.from + (track.to - track.from) * along(track.start, track.length, track.ease);
}

function moveFocus()
{
	var cam = game.camGame;
	while(focus.next < FOCUS.length && now() >= FOCUS[focus.next][0])
	{
		var event = FOCUS[focus.next++];
		game.isCameraOnForcedPos = true;
		focus.fromX = cam.scroll.x + cam.width / 2 - cam.targetOffset.x;
		focus.fromY = cam.scroll.y + cam.height / 2 - cam.targetOffset.y;
		focus.x = POINTS[event[1]][0] + event[2];
		focus.y = POINTS[event[1]][1] + event[3];
		focus.ease = event[4];
		focus.start = event[0];
		focus.length = event[5];
		game.camFollow.setPosition(focus.x, focus.y);
		if(focus.ease == 'instant') cam.snapToTarget();
		game.callOnScripts('onMoveCamera', [event[1] == 0 ? 'boyfriend' : 'dad']);
	}

	if(focus.ease == 'classic' || focus.ease == 'instant' || now() > focus.start + focus.length + 0.5) return;
	var t = along(focus.start, focus.length, focus.ease);
	game.camFollow.setPosition(focus.fromX + (focus.x - focus.fromX) * t, focus.fromY + (focus.y - focus.fromY) * t);
	cam.snapToTarget();
}

function moveCameras(elapsed)
{
	var cam = game.camGame;
	moveFocus();
	follow(zoom, ZOOM, stageZoom, elapsed);
	follow(angle, ANGLE, 1, elapsed);
	bump *= Math.exp(-elapsed * 3.125 * game.playbackRate);
	game.defaultCamZoom = zoom.value;
	cam.zoom = zoom.value + bump;
	cam.angle = angle.value;

	while(nextBop < BOPS.length && now() >= BOPS[nextBop][0])
	{
		var bop = BOPS[nextBop++];
		game.beatsPerZoom = bop[1];
		game.camZoomingMult = bop[2];
	}
}

function hitCamera(zooms)
{
	game.camGame.shake(0.01, 0.1);
	game.camHUD.shake(0.017, 0.011);
	if(!zooms || !ClientPrefs.data.camZooms) return;
	bump += 0.052;
	game.camHUD.zoom += 0.052;
}

// CINEMATIC BARS

function makeBars()
{
	for (i in 0...2)
	{
		var bar = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		bar.scale.set(FlxG.width * 1.5, FlxG.height);
		bar.updateHitbox();
		bar.screenCenter();
		bar.scrollFactor.set();
		bar.cameras = [game.camHUD];
		insert(game.members.indexOf(game.uiGroup), bar);
		bars.push(bar);
	}
}

function moveBars()
{
	while(nextBar < BARS.length && now() >= BARS[nextBar][0])
	{
		var event = BARS[nextBar++];
		FlxTween.cancelTweensOf(barSize);
		if(event[3] <= 0) barSize.value = event[1];
		else FlxTween.tween(barSize, {value: event[1]}, event[3] / game.playbackRate, {ease: easing(event[2])});
	}
	bars[0].y = barSize.value - bars[0].height;
	bars[1].y = FlxG.height - barSize.value;
}

// DAD'S NOTES, in the stage behind him

function moveWorld()
{
	game.noteGroup.replace(game.strumLineNotes, game.playerStrums);
	game.noteGroup.replace(game.notes, playerNotes = new FlxTypedGroup());
	world = new FlxTypedGroup();
	for (group in [game.opponentStrums, world])
	{
		group.cameras = [game.camGame];
		insert(game.members.indexOf(game.boyfriendGroup), group);
	}
	for (strum in game.opponentStrums.members)
	{
		strum.downScroll = true;
		strum.scrollFactor.set(1, 1);
		strum.scale.set(strum.scale.x * 1.15, strum.scale.y * 1.15);
	}
}

function onSpawnNote(note)
{
	if(world == null || note.mustPress) return;
	note.scale.x *= 1.15;
	if(!note.isSustainNote) note.scale.y *= 1.15;
}

function sendDad(x, y, milliseconds)
{
	dadSpot.fromX = dadSpot.x;
	dadSpot.fromY = dadSpot.y;
	dadSpot.toX = x;
	dadSpot.toY = y;
	dadSpot.start = now();
	dadSpot.length = milliseconds / Conductor.crochet;
}

function moveDadNotes()
{
	playerNotes.clear();
	world.clear();
	for (note in game.notes.members) if(note != null && note.exists) (note.mustPress ? playerNotes : world).add(note);

	if(!dadIdle && StringTools.startsWith(game.dad.getAnimationName(), 'idle'))
	{
		dadIdle = true;
		shaking = [0.05, 0.05, 0.05, 0.05];
		sendDad(0, game.dad.idleSuffix == '' ? 0 : -50, 250);
	}

	var t = along(dadSpot.start, dadSpot.length, 'circOut');
	dadSpot.x = dadSpot.fromX + (dadSpot.toX - dadSpot.fromX) * t;
	dadSpot.y = dadSpot.fromY + (dadSpot.toY - dadSpot.fromY) * t;
	var alpha = ClientPrefs.data.opponentStrums ? 0.5 * along(31, 0.5, 'quadOut') : 0;
	for (i in 0...4)
	{
		var strum = game.opponentStrums.members[i];
		var shake = shaking[i] * 12;
		strum.x = -152 + i * 129 + dadSpot.x + FlxG.random.float(-shake, shake);
		strum.y = -70 + dadSpot.y + FlxG.random.float(-shake, shake) + Math.cos(Conductor.songPosition / 1000 * 1.2 + i * 1.8) * 7.5;
		strum.alpha = alpha;
	}
}

function opponentNoteHit(note)
{
	if(game.health > 0.1 && !game.opponentPlay)
		game.health -= (note.isSustainNote ? 0.075 * Conductor.stepCrochet / 1000 : 0.0125) * (game.boyfriend.idleSuffix == '' ? 1 : Math.max(1, game.health * 0.85));
	if(note.isSustainNote) return;

	dadIdle = false;
	shaking = [0.05, 0.05, 0.05, 0.05];
	shaking[note.noteData] = 0.75;
	var by = [[-25, 0], [0, 20], [0, -45], [35, 0]][note.noteData];
	sendDad(by[0], by[1], 100);
}

// THE PLAYER'S NOTES

function movePlayerNotes()
{
	var still = game.noModcharts;
	var beat = now();
	var wild = lightAt < 0 ? 0 : along(lightAt + 1.5, 19.5, 'circOut');
	var pulse = beat < 284 ? 1 : 1.1 - 0.15 * along(Math.floor(beat / 2) * 2, 1, 'sineOut');
	var time = Conductor.songPosition / 1000;
	if(strumScale == null) strumScale = [for (strum in game.playerStrums.members) strum.scale.x];

	for (i in 0...game.playerStrums.members.length)
	{
		var strum = game.playerStrums.members[i];
		if(game.opponentPlay && beat < 384) strum.alpha = 1; // Dad's notes come when Boyfriend's strums would be hidden
		else if(beat < 223) strum.alpha = along(37 + 0.2 * i, 1, 'quadOut');
		else if(beat < 284) strum.alpha = 1 - along(223, 1, 'circOut');
		else strum.alpha = along(284, 1.75, 'sineInOut') * (1 - along(384, 1, 'sineIn'));
		if(still) continue;

		var x = 50 * (1 - along(37, 2, 'circOut'));
		var y = 50 * (1 - along(37 + 0.2 * i, 1, 'circOut')) + Math.cos(time * 2 + i * 1.8) * 16 * 0.65 * wild + (ClientPrefs.data.downScroll ? 30 : -30) * along(384, 1, 'sineIn');
		strum.x += x - strumMoves[i][0];
		strum.y += y - strumMoves[i][1];
		strumMoves[i] = [x, y];
		strum.scale.set(strumScale[i] * pulse, strumScale[i] * pulse);
	}

	var wave = hard ? 0.35 + 0.3 * wild : 0.65 * wild;
	if(still || (wave <= 0 && pulse == 1)) return;
	for (note in game.notes.members)
	{
		if(note == null || !note.exists || !note.mustPress) continue;
		if(note.isSustainNote) continue;
		// straight again where they're hit; those with holds too, whose pieces would come apart
		if(note.copyX && note.tail.length < 1) note.x += wave * 14 * Math.tan(Math.sin(time * 1.5 + note.distance * 0.008)) * Math.min(1, Math.abs(note.distance) / 300);
		if(pulse == 1) continue;
		if(!note.extraData.exists('scale')) note.extraData.set('scale', note.scale.x);
		var size = note.extraData.get('scale') * pulse;
		note.scale.set(size, size);
	}
}

// HUD

function hudParts() return [game.healthBar, game.iconP1, game.iconP2, game.scoreTxt];

function makeDanger()
{
	var side = game.healthBar.leftBar;
	danger = new FlxSprite().loadGraphic(side.graphic);
	danger.scale.set(side.scale.x, side.scale.y);
	danger.updateHitbox();
	danger.scrollFactor.set();
	danger.shader = game.createRuntimeShader('animaniaDanger');
	game.healthBar.insert(game.healthBar.members.indexOf(game.healthBar.bg), danger); // the outline is over it
}

function updateDanger(elapsed)
{
	var side = game.healthBar.leftBar;
	var health = game.healthBar.percent / 50;
	danger.setPosition(side.x, side.y);
	danger.offset.set(side.offset.x, side.offset.y);
	danger.flipY = side.flipY;
	danger.alpha = side.alpha;
	danger.visible = game.healthBar.visible;
	dangerTime += elapsed * health;
	danger.shader.setFloat('cutoff', 1 - health / 2);
	danger.shader.setFloat('fadeSize', Math.max(0.01, health / 2 * 0.9));
	danger.shader.setFloat('strength', Math.cos(FlxEase.sineInOut(dangerTime)));
}

// VIDEO

function onKeyPressPre(key) return keysOff ? Function_Stop : Function_Continue;

function startVideo()
{
	keysOff = true;
	var video = game.startVideo('DADBATTLE_SOLOTIME_CUTSCENE', true, false, false, true);
	if(video == null) return;
	video.videoSprite.bitmap.volumeAdjust = 0;
	video.finishCallback = endVideo;
}

function endVideo()
{
	if(videoDone) return;
	videoDone = true;
	keysOff = false;
	lightAt = now();
	if(game.videoCutscene != null) game.videoCutscene.visible = false;
	if(ClientPrefs.data.flashing) game.camGame.flash(FlxColor.WHITE, 1);
	game.boyfriend.idleSuffix = game.boyfriend.animSuffix = '';
	game.dad.idleSuffix = '-alt';
	game.callOnHScript('onDadbattleVideoEnd');
}

// CALLBACKS

function onCreate()
{
	if(!PlayState.chartingMode) game.skipCountdown = true;
}

function onCreatePost()
{
	stageZoom = zoom.value = zoom.to = game.defaultCamZoom;
	hard = Difficulty.getString().toLowerCase() == 'hard';
	game.boyfriend.idleSuffix = game.boyfriend.animSuffix = '-angry';
	game.boyfriend.dance();
	makeBars();
	for (part in hudParts()) part.alpha = 0;

	game.isCameraOnForcedPos = true;
	game.camFollow.setPosition(POINTS[1][0], POINTS[1][1]);
	game.camGame.snapToTarget();
}

function onCountdownStarted()
{
	if(ClientPrefs.data.shaders) makeDanger();
	if(!game.noModcharts && !game.opponentPlay) moveWorld();
}

function onUpdatePost(elapsed)
{
	if(game.isDead || game.startingSong && !game.startedCountdown) return;
	moveCameras(elapsed);
	moveBars();
	if(world != null) moveDadNotes();
	movePlayerNotes();
	if(danger != null) updateDanger(elapsed);

	if(!shown && now() >= 31)
	{
		shown = true;
		for (part in hudParts()) FlxTween.tween(part, {alpha: ClientPrefs.data.healthBarAlpha}, 0.75, {ease: FlxEase.backOut});
	}
	if(!gone && now() >= 384)
	{
		gone = true;
		for (part in hudParts()) FlxTween.tween(part, {alpha: 0, y: part.y + 50}, 0.6, {ease: FlxEase.sineIn});
		for (part in [game.timeBar, game.timeTxt]) FlxTween.tween(part, {alpha: 0}, 1, {ease: FlxEase.sineIn});
	}
}

function onBeatHit()
{
	var bop = nextBop > 0 ? BOPS[nextBop - 1] : [0, 4, 1];
	if(curBeat % bop[1] == 0 && ClientPrefs.data.camZooms) bump = Math.max(bump, 0.015 * bop[2] * zoom.value);

	if(curBeat == VIDEO[0]) startVideo();
	if(curBeat > 222 && curBeat < 250) game.vocals.volume = 1;
	if(curBeat == 112) hitCamera(false);
	if(curBeat == 120) hitCamera(true);
	if(curBeat >= VIDEO[1] - (game.opponentPlay ? 4 : 0) && !videoDone) endVideo(); // Dad sings before it's over

	if(curBeat == 392)
	{
		var black = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		black.scale.set(2000, 2000);
		black.updateHitbox();
		black.screenCenter();
		black.scrollFactor.set();
		black.cameras = [game.camOther];
		black.alpha = 0;
		add(black);
		FlxTween.tween(black, {alpha: 1}, 2.5, {ease: FlxEase.sineOut});
	}
}

function onStepHit()
	if(curStep == 462) hitCamera(true);
