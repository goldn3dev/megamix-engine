// The original charts' camera and effect events, for songs that have them in data/<song>/vslice-events.json.
// All of it follows the song's time, so pausing and playback speeds need nothing special.
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import haxe.Json;
import psychlua.LuaUtils;
import Reflect;

var events = null;
var focus = {}; // getVar('vsliceFocus'): where the camera looks for "0" (Boyfriend), "1" (opponent) and "2" (Girlfriend), if not at them
var next = 0;
var stageZoom = 1;

var move = null;
var zoom = null;

var bopRate = 4;
var bopOffset = 0;
var bopIntensity = 1;

var camBars = null;
var bars = [];
var sound = null;

function onCreatePost()
{
	var text = Paths.getTextFromFile('data/' + Paths.formatToSongPath(PlayState.SONG.song) + '/vslice-events.json');
	if(text == null) return;

	var json = Json.parse(text);
	events = json.events;
	if(json.focus != null) focus = json.focus;
	setVar('vsliceFocus', focus);

	stageZoom = game.defaultCamZoom;
	game.isCameraOnForcedPos = true;
	game.beatsPerZoom = 0; // onBeatHit does those
	game.eventNotes = game.eventNotes.filter(function(event) return event.event != 'Mega Pack Zoom');

	camBars = new FlxCamera();
	camBars.bgColor = 0;
	FlxG.cameras.insert(camBars, FlxG.cameras.list.indexOf(game.camHUD), false);
	for (i in 0...2)
	{
		var bar = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF000000);
		bar.cameras = [camBars];
		bar.scrollFactor.set();
		game.add(bar);
		bars.push({spr: bar, size: 0, tween: null});
	}
	placeBars();
	runEvents();
}

function onSongStart()
{
	if(events != null) game.camZooming = true;
}

function onUpdate(elapsed)
{
	if(events == null) return;
	runEvents();

	if(zoom != null)
	{
		var value = at(zoom);
		FlxG.camera.zoom += value - game.defaultCamZoom;
		game.defaultCamZoom = value;
		if(over(zoom)) zoom = null;
	}
	placeBars();
}

function onUpdatePost(elapsed)
{
	if(move == null || game.isDead) return;
	game.camFollow.setPosition(at(move.x), at(move.y));
	FlxG.camera.snapToTarget();
	if(over(move.x)) move = null;
}

function onBeatHit()
{
	if(events == null || bopRate < 1 || (curBeat - bopOffset) % bopRate != 0) return;
	bump(game.defaultCamZoom * 0.015 * bopIntensity, 0.03 * bopIntensity);
}

function onPause()
{
	if(sound != null && sound.playing) sound.pause();
}

function onResume()
{
	if(sound != null && sound.time > 0) sound.resume();
}

function onGameOver()
{
	if(sound != null) sound.stop();
	if(camBars != null) camBars.visible = false;
}

function onEndSong()
{
	events = move = zoom = null;
}

function runEvents()
{
	while(next < events.length && events[next].t <= Conductor.songPosition)
	{
		var event = events[next];
		next++;
		run(event.e, event.v);
	}
}

function run(name, v)
{
	switch(name)
	{
		case 'FocusCamera':
			lookAt('' + v.char, or(v.x, 0), or(v.y, 0), or(v.ease, 'CLASSIC'), steps(v), v.easeDir);
		case 'ZoomCamera':
			var target = stageZoom * v.zoom;
			zoom = null;
			if(v.ease == 'INSTANT') FlxG.camera.zoom = game.defaultCamZoom = target;
			else if(v.ease == 'classicLerp') game.defaultCamZoom = target; // the game's own zooming gets it there
			else zoom = tween(game.defaultCamZoom, target, steps(v), v.ease, v.easeDir);
		case 'SetCameraBop':
			bopRate = or(v.rate, 4);
			bopOffset = or(v.offset, 0);
			bopIntensity = or(v.intensity, 1);
		case 'AddCameraZoom':
			bump(v.gameZoom, v.hudZoom);
		case 'CinematicBars':
			bars[0].tween = tween(bars[0].size, v.upY, v.upTime * 1000, v.upEase, v.easeDirup);
			bars[1].tween = tween(bars[1].size, v.downY, v.downTime * 1000, v.downEase, v.easeDirdown);
		case 'ScreenShake':
			game.camGame.shake(v.gameIntensity, v.gameTime);
			game.camHUD.shake(v.hudIntensity, v.hudTime);
		case 'SetProperty':
			if(v.target == 'currentCameraSpeed') game.cameraSpeed = Std.parseFloat(v.value);
		case 'SoloTime':
			game.triggerEvent('SoloTime', v.randParam, '', Conductor.songPosition);
		case 'PlaySound':
			sound = FlxG.sound.play(Paths.sound(v.snd), v.vol);
			sound.pitch = v.pitch * game.playbackRate;
	}
}

function lookAt(char, x, y, ease, time, dir)
{
	var place = Reflect.field(focus, char);
	if(place != null) game.camFollow.setPosition(place[0], place[1]);
	else if(char == '2') game.moveCameraToGirlfriend();
	else game.moveCamera(char == '1');
	game.callOnScripts('onMoveCamera', [char == '1' ? 'dad' : (char == '2' ? 'gf' : 'boyfriend')]);
	game.camFollow.x += x;
	game.camFollow.y += y;

	move = null;
	if(ease == 'INSTANT') FlxG.camera.snapToTarget();
	else if(ease != 'CLASSIC')
	{
		var scroll = FlxG.camera.scroll;
		move = {
			x: tween(scroll.x + FlxG.camera.width / 2, game.camFollow.x, time, ease, dir),
			y: tween(scroll.y + FlxG.camera.height / 2, game.camFollow.y, time, ease, dir)
		};
	}
}

function bump(gameZoom, hudZoom)
{
	if(!ClientPrefs.data.camZooms) return;
	FlxG.camera.zoom += gameZoom;
	game.camHUD.zoom += hudZoom;
}

function placeBars()
{
	for (i in 0...bars.length)
	{
		var bar = bars[i];
		if(bar.tween != null) bar.size = at(bar.tween);
		bar.spr.visible = bar.size > 0;
		bar.spr.y = i == 0 ? bar.size - FlxG.height : FlxG.height - bar.size;
	}
}

// ---- Tweens along the song ----

function tween(from, to, time, ease, dir)
{
	var name = ('' + ease).toLowerCase();
	if(name != 'linear' && !StringTools.endsWith(name, 'in') && !StringTools.endsWith(name, 'out')) name += or(dir, 'In').toLowerCase();
	return {from: from, to: to, start: Conductor.songPosition, time: time, ease: LuaUtils.getTweenEaseByString(name)};
}

function over(tween)
	return Conductor.songPosition >= tween.start + tween.time;

function at(tween)
	return over(tween) ? tween.to : tween.from + (tween.to - tween.from) * tween.ease(Math.max(0, (Conductor.songPosition - tween.start) / tween.time));

function steps(v)
	return or(v.duration, 4) * Conductor.stepCrochet;

function or(value, def)
	return value == null ? def : value;
