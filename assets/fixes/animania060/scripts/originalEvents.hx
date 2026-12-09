// Plays the events of the original charts that Psych Engine doesn't have, from data/(song)/originalEvents.json:
// {"focus": {"0": [x, y] of Boyfriend, "1": the opponent, "2": Girlfriend}, "cameraSpeed": 1, "events": [{"t": ms, "e": name, "v": values}]}
import haxe.Json;
import Reflect;

var events = null;
var focus;
var next = 0;
var stageZoom = 1.0;
var zoomTween = null;
var focusTween = null;
var bopEvery = 16;
var bopAt = 0;
var bopBy = 1.0;
var bars = [];
var baseSpeed = 1.0;
var speed = {opponent: 1.0, player: 1.0};
var speedNow = 1.0;
var playerNow = 1.0;

function onCreatePost()
{
	var path = Paths.modFolders('data/' + game.songName + '/originalEvents.json');
	if (!FileSystem.exists(path)) return;

	var data = Json.parse(File.getContent(path));
	focus = data.focus;
	events = data.events;
	stageZoom = game.defaultCamZoom;
	baseSpeed = game.songSpeed;
	if (data.cameraSpeed != null) game.cameraSpeed = data.cameraSpeed;
	game.beatsPerZoom = 0;
	game.isCameraOnForcedPos = true;
	game.eventNotes = game.eventNotes.filter(function(event) return event.event != 'Mega Pack Zoom'); // the converted ZoomCamera

	for (event in events) if (event.e == 'FocusCamera')
	{
		look(event.v.char, 0, 0);
		game.camGame.snapToTarget();
		break;
	}

	var barCam = new FlxCamera();
	barCam.bgColor = 0;
	FlxG.cameras.insert(barCam, FlxG.cameras.list.indexOf(game.camHUD), false);
	for (i in 0...2)
	{
		var bar = new FlxSprite(0, i == 0 ? -FlxG.height : FlxG.height);
		bar.makeGraphic(1, 1, FlxColor.BLACK);
		bar.scale.set(FlxG.width, FlxG.height);
		bar.updateHitbox();
		bar.cameras = [barCam];
		game.add(bar);
		bars.push(bar);
	}
}

function onSongStart()
	if (events != null) game.camZooming = true;

function onUpdate(elapsed)
{
	if (events == null || game.startingSong || game.endingSong) return;
	while (next < events.length && events[next].t <= Conductor.songPosition)
	{
		var event = events[next];
		next++;
		play(event.e, event.v);
	}
	updateSpeeds();
}

function onStepHit()
{
	if (events == null || bopEvery < 1 || curStep % bopEvery != bopAt || !ClientPrefs.data.camZooms || game.endingSong) return;
	if (game.camGame.zoom >= game.defaultCamZoom * 1.35) return;
	game.camGame.zoom += game.defaultCamZoom * 0.015 * bopBy;
	game.camHUD.zoom += 0.03 * bopBy;
}

function steps(amount)
	return (amount == null ? 4 : amount) * Conductor.stepCrochet / 1000 / game.playbackRate;

function easing(name, dir)
{
	if (name == null) return null;
	var found = Reflect.field(FlxEase, name + (dir == null ? '' : dir));
	return found != null ? found : Reflect.field(FlxEase, name);
}

function play(name, v)
{
	switch (name)
	{
		case 'FocusCamera':
			focusOn(v);
		case 'ZoomCamera':
			zoom(v);
		case 'SetCameraBop':
			bopEvery = Math.round((v.rate == null ? 4 : v.rate) * 4);
			bopAt = Math.round((v.offset == null ? 0 : v.offset) * 4);
			bopBy = v.intensity == null ? 1 : v.intensity;
		case 'AddCameraZoom':
			if (!ClientPrefs.data.camZooms) return;
			game.camGame.zoom += v.gameZoom;
			game.camHUD.zoom += v.hudZoom;
		case 'CinematicBars':
			moveBar(0, -FlxG.height + v.upY, v.upTime, easing(v.upEase, v.easeDirup));
			moveBar(1, FlxG.height - v.downY, v.downTime, easing(v.downEase, v.easeDirdown));
		case 'ScreenShake':
			if (v.gameTime > 0) game.camGame.shake(v.gameIntensity, v.gameTime);
			if (v.hudTime > 0) game.camHUD.shake(v.hudIntensity, v.hudTime);
		case 'ScrollSpeed':
			changeSpeed(v);
		case 'BopperSpeed':
			if (v.bopper == 'girlfriend' && game.gf != null) game.gf.danceEveryNumBeats = v.danceEvery;
		case 'SetProperty':
			if (v.target == 'currentCameraSpeed') game.cameraSpeed = Std.parseFloat(v.value);
		case 'SoloTime':
			game.triggerEvent('SoloTime', v.randParam, '', Conductor.songPosition);
	}
}

function look(char, x, y)
{
	var point = Reflect.field(focus, '' + char);
	game.camFollow.setPosition(point[0] + x, point[1] + y);
	game.callOnScripts('onMoveCamera', [char == 0 ? 'boyfriend' : (char == 2 ? 'gf' : 'dad')]);
}

function focusOn(v)
{
	if (focusTween != null) focusTween.cancel();
	focusTween = null;
	look(v.char, v.x == null ? 0 : v.x, v.y == null ? 0 : v.y);
	if (v.ease == null || v.ease == 'CLASSIC') return;
	if (v.ease == 'INSTANT')
	{
		game.camGame.snapToTarget();
		return;
	}

	var toX = game.camFollow.x;
	var toY = game.camFollow.y;
	var fromX = game.camGame.scroll.x + game.camGame.width / 2;
	var fromY = game.camGame.scroll.y + game.camGame.height / 2;
	focusTween = FlxTween.num(0, 1, steps(v.duration), {ease: easing(v.ease, v.easeDir)}, function(at) {
		game.camFollow.setPosition(fromX + (toX - fromX) * at, fromY + (toY - fromY) * at);
		game.camGame.snapToTarget();
	});
}

function zoom(v)
{
	if (zoomTween != null) zoomTween.cancel();
	zoomTween = null;
	var to = v.zoom * (v.mode == 'stage' ? stageZoom : 1);
	if (v.ease == 'classicLerp') game.defaultCamZoom = to; // the engine's own
	else if (v.ease == 'INSTANT') game.camGame.zoom = game.defaultCamZoom = to;
	else zoomTween = FlxTween.num(game.defaultCamZoom, to, steps(v.duration), {ease: easing(v.ease, v.easeDir)}, function(now) {
		game.camGame.zoom += now - game.defaultCamZoom; // keeps what the beats add to it
		game.defaultCamZoom = now;
	});
}

function moveBar(i, y, time, ease)
{
	FlxTween.cancelTweensOf(bars[i]);
	if (time > 0) FlxTween.tween(bars[i], {y: y}, time / game.playbackRate, {ease: ease});
	else bars[i].y = y;
}

// SCROLL SPEED, of each side

function changeSpeed(v)
{
	if (game.songSpeedType == 'constant') return;
	var to = v.absolute == true ? v.scroll / PlayState.SONG.speed : v.scroll;
	FlxTween.cancelTweensOf(speed);
	var ease = {ease: easing(v.ease, v.easeDir)};
	if (v.strumline == 'player') FlxTween.tween(speed, {player: to}, steps(v.duration), ease);
	else if (v.strumline == 'opponent') FlxTween.tween(speed, {opponent: to}, steps(v.duration), ease);
	else FlxTween.tween(speed, {player: to, opponent: to}, steps(v.duration), ease);
}

function updateSpeeds()
{
	if (speed.opponent != speedNow)
	{
		speedNow = speed.opponent;
		game.songSpeed = baseSpeed * speedNow;
	}
	if (speed.player / speedNow == playerNow) return;
	playerNow = speed.player / speedNow;
	for (note in game.notes.members) if (note != null && note.mustPress) note.multSpeed = playerNow;
}

function onSpawnNote(note)
	if (events != null && note.mustPress && playerNow != 1) note.multSpeed = playerNow;
