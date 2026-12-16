// V-Slice rules for this port, for every song: where characters stand, the camera (FocusCamera, ZoomCamera,
// SetCameraBop, CameraPanel), SetTargetBopSpeed, PlayAnimation, ScrollSpeed and the mod's note kinds.
// Translated from the base game's PlayState/Stage/BaseCharacter and the mod's scripts/ (events, notekinds, characters).
import flixel.FlxObject;
import backend.Lan;

var game = PlayState.instance;

var DIRS = ["LEFT", "DOWN", "UP", "RIGHT"];
public var vsChars:Map<String, Dynamic> = []; // "dad", "boyfriend", "girlfriend" -> {c, focus}
public var stageZoom:Float = 1;
public var currentCameraZoom:Float = 1;
public var cameraBopMultiplier:Float = 1;
public var cameraZoomRate:Int = 4;
var cameraZoomRateOffset:Int = 0;
var cameraBopIntensity:Float = 1.015;
var hudCameraZoomIntensity:Float = 0.03;
public var zoomLocked:Bool = false; // a cutscene drives the zoom itself
var zoomTween:FlxTween;
var camTween:FlxTween;
var scrollTweens:Array<FlxTween> = [];
public var camPanel:FlxCamera;
var camPanelFollow:FlxObject;
var camPanelZoom:Float = 1;
var panelTween:FlxTween;
var panelZoomTween:FlxTween;
var baseSpeed:Float = 1;

function vsSetup(posName:String, line) {
	var c = line.characters[0];
	if (c == null) return;
	var pos = stage.characterPoses[posName];
	c.beatInterval = c.hasAnimation("danceLeft") ? 1 : 2;
	if (c.isAnimate) c.applyStageMatrix = false;
	c.dance();
	var w = c.frameWidth * c.scale.x, h = c.frameHeight * c.scale.y;
	c.x = pos.x - w / 2;
	c.y = pos.y - h;
	// V-Slice: the focus point is fixed when the character is placed, from its first frame
	var focus = FlxPoint.get(c.x + c.globalOffset.x + w / 2 + c.cameraOffset.x, c.y + c.globalOffset.y + h / 2 + c.cameraOffset.y);
	vsChars.set(posName, {c: c, focus: focus});
}

public function charFocus(which:Int):FlxPoint {
	var o = vsChars.get(which == 0 ? "boyfriend" : (which == 1 ? "dad" : "girlfriend"));
	return o == null ? null : o.focus;
}

public function vsChar(name:String) {
	var o = switch (name) {
		case "boyfriend", "bf", "player": vsChars.get("boyfriend");
		case "dad", "opponent": vsChars.get("dad");
		case "girlfriend", "gf": vsChars.get("girlfriend");
		default: null;
	}
	return o == null ? null : o.c;
}

function postCreate() {
	if (boyfriend != null && boyfriend.curCharacter == "pico-whitty") {
		// Pico's game over is the mod's haymaker knockout (pico-whitty-dead), so its sounds as well
		game.lossSFX = "gameplay/gameover/fnf_loss_sfx-pico-haymaker";
		game.retrySFX = "gameplay/gameover/whittyHaymaker/friedretry";
		game.gameOverSong = "../sounds/gameplay/gameover/whittyHaymaker/fried"; // the static that loops until retry (a sound in the mod, not music)
	}
	vsSetup("dad", strumLines.members[0]);
	vsSetup("boyfriend", strumLines.members[1]);
	vsSetup("girlfriend", strumLines.members[2]);
	stageZoom = currentCameraZoom = game.defaultCamZoom;
	game.camZooming = false;
	baseSpeed = game.scrollSpeed;

	if (Lambda.exists(SONG.events, function(ev) return ev.name == "CameraPanel")) {
		camPanelFollow = new FlxObject(0, 0, 1, 1);
		camPanel = new FlxCamera(0, 0, Std.int(FlxG.width / 2), FlxG.height);
		camPanel.bgColor = 0;
		camPanel.x = -camPanel.width;
		camPanel.follow(camPanelFollow, null, 1);
		FlxG.cameras.insert(camPanel, FlxG.cameras.list.indexOf(camGame) + 1, true); // draws what the game camera does
	}

	// the song starts on Girlfriend, as V-Slice's resetCamera does before the first FocusCamera
	var gfFocus = charFocus(2);
	if (gfFocus != null) { game.camFollow.setPosition(gfFocus.x, gfFocus.y); FlxG.camera.focusOn(gfFocus); }
	FlxG.camera.zoom = currentCameraZoom;
}

function onCameraMove(e) e.cancel();

// ---------- eases: V-Slice names them "expo" + "Out", or "linear", "INSTANT", "CLASSIC" ----------
public function vsEase(ease:String, dir:String) {
	if (ease == null || ease == "linear") return FlxEase.linear;
	if (dir == null) dir = "Out";
	var f = Reflect.field(FlxEase, ease + dir);
	if (f == null) f = Reflect.field(FlxEase, ease);
	return f == null ? FlxEase.linear : f;
}

function steps(n:Float):Float return Conductor.stepCrochet * n / 1000;

// ---------- camera ----------
public function cancelCameraTween() {
	if (camTween != null) { camTween.cancel(); camTween = null; }
	FlxG.camera.follow(game.camFollow, null, Flags.DEFAULT_CAMERA_FOLLOW_SPEED);
}

public function tweenCameraTo(x:Float, y:Float, duration:Float, ease) {
	game.camFollow.setPosition(x, y);
	if (camTween != null) camTween.cancel();
	FlxG.camera.target = null;
	var sx = x - FlxG.camera.width / 2, sy = y - FlxG.camera.height / 2;
	if (duration <= 0) {
		FlxG.camera.scroll.set(sx, sy);
		FlxG.camera.follow(game.camFollow, null, Flags.DEFAULT_CAMERA_FOLLOW_SPEED);
		return;
	}
	camTween = FlxTween.tween(FlxG.camera.scroll, {x: sx, y: sy}, duration, {ease: ease, onComplete: function(_) {
		camTween = null;
		FlxG.camera.follow(game.camFollow, null, Flags.DEFAULT_CAMERA_FOLLOW_SPEED);
	}});
}

public function focusCamera(v) {
	var x:Float = v.x == null ? 0 : v.x, y:Float = v.y == null ? 0 : v.y;
	var char:Int = v.char == null ? 0 : Std.int(v.char);
	if (char >= 0) {
		var p = charFocus(char);
		if (p == null) return;
		x += p.x; y += p.y;
	}
	var ease:String = v.ease == null ? "CLASSIC" : v.ease;
	switch (ease) {
		case "CLASSIC":
			cancelCameraTween();
			game.camFollow.setPosition(x, y);
		case "INSTANT":
			tweenCameraTo(x, y, 0, null);
		default:
			tweenCameraTo(x, y, steps(v.duration == null ? 4 : v.duration), vsEase(ease, v.easeDir));
	}
}

public function zoomCamera(v) {
	var zoom:Float = v.zoom == null ? 1 : v.zoom;
	var target = v.mode == "direct" ? zoom : stageZoom * zoom;
	if (zoomTween != null) zoomTween.cancel();
	if (v.ease == "INSTANT") currentCameraZoom = target;
	else zoomTween = FlxTween.num(currentCameraZoom, target, steps(v.duration == null ? 4 : v.duration), {ease: vsEase(v.ease, v.easeDir)}, function(n) currentCameraZoom = n);
}

public function tweenZoomTo(target:Float, duration:Float, ease) {
	if (zoomTween != null) zoomTween.cancel();
	if (duration <= 0) currentCameraZoom = target;
	else zoomTween = FlxTween.num(currentCameraZoom, target, duration, {ease: ease}, function(n) currentCameraZoom = n);
}

function setCameraBop(v) {
	var intensity:Float = v.intensity == null ? 1 : v.intensity;
	cameraBopIntensity = 0.015 * intensity + 1;
	hudCameraZoomIntensity = 0.015 * intensity * 2;
	cameraZoomRate = v.rate == null ? 4 : Std.int(v.rate);
	cameraZoomRateOffset = v.offset == null ? 0 : Std.int(v.offset);
}

function cameraPanel(v) {
	if (camPanel == null) return;
	var open:Bool = v.type == null ? true : v.type;
	var char:Int = v.char == null ? 1 : Std.int(v.char);
	var zoom:Float = v.zoom == null ? 1 : v.zoom;
	var duration = steps(v.duration == null ? 4 : v.duration);
	var ease = v.ease == null ? "expo" : v.ease;
	var easeF = ease == "INSTANT" ? null : vsEase(ease, v.easeDir);
	if (char == 3) {
		if (panelZoomTween != null) panelZoomTween.cancel();
		panelZoomTween = FlxTween.num(camPanelZoom, zoom, Math.max(duration, 0.001), {ease: easeF}, function(n) camPanelZoom = n);
		return;
	}
	if (open) {
		var x:Float = v.x == null ? 0 : v.x, y:Float = v.y == null ? 0 : v.y;
		if (char >= 0) { var p = charFocus(char); if (p != null) { x += p.x; y += p.y; } }
		camPanelFollow.setPosition(x, y);
		camPanel.scroll.set(x, y);
	}
	var targetX = (open ? 0 : -camPanel.width) + (v.offset == null ? 0 : v.offset);
	if (panelTween != null) panelTween.cancel();
	if (ease == "INSTANT") camPanel.x = targetX;
	else panelTween = FlxTween.tween(camPanel, {x: targetX}, duration, {ease: easeF});
}

/** MegaMix LAN: this game's player plays Whitty's line (not a watcher, not solo). The user asked for some of the mod's
 changes to the notes to apply only to the player they're meant for. **/
public function lanPlaysWhitty():Bool return Lan.connected && !strumLines.members[0].cpu;

function scrollSpeed(v) {
	var target:Float = v.scroll == null ? 1 : v.scroll;
	if (v.absolute != true) target *= baseSpeed;
	var lines = v.strumline == "player" ? [strumLines.members[1]] : (v.strumline == "opponent" ? [strumLines.members[0]] : [strumLines.members[0], strumLines.members[1]]);
	for (line in lines) {
	if (line == strumLines.members[0] && lanPlaysWhitty()) continue; // LAN: Whitty's player reads his own notes at the normal speed
	for (s in line.members) {
		var from:Float = s.scrollSpeed == null ? game.scrollSpeed : s.scrollSpeed;
		if (v.ease == "INSTANT") s.scrollSpeed = target;
		else {
			s.scrollSpeed = from;
			scrollTweens.push(FlxTween.tween(s, {scrollSpeed: target}, steps(v.duration == null ? 4 : v.duration), {ease: vsEase(v.ease, v.easeDir)}));
		}
	}
	}
}

public function vsPlayAnim(target:String, anim:String, ?force:Bool = false) {
	var c = vsChar(target);
	if (c == null) {
		var prop = stage.stageSprites.get(target);
		if (prop != null) prop.playAnim(anim, force);
		return;
	}
	if (c.hasAnimation(anim)) c.playAnim(anim, true, force ? "LOCK" : "NONE");
}

function onEvent(e) {
	var v = e.event.params[0];
	if (v == null) return;
	switch (e.event.name) {
		case "FocusCamera": focusCamera(v);
		case "ZoomCamera": zoomCamera(v);
		case "SetCameraBop": setCameraBop(v);
		case "CameraPanel": cameraPanel(v);
		case "ScrollSpeed": scrollSpeed(v);
		case "PlayAnimation": vsPlayAnim(v.target, v.anim, v.force == true);
		case "SetTargetBopSpeed":
			var c = vsChar(v.target);
			if (c != null) {
				var rate:Int = Std.int(v.rate);
				c.danceOnBeat = rate > 0;
				if (rate > 0) c.beatInterval = rate;
			}
	}
}

function beatHit(curBeat:Int) {
	if (Options.camZoomOnBeat && !zoomLocked && FlxG.camera.zoom < 1.35 && cameraZoomRate > 0 && (curBeat + cameraZoomRateOffset) % cameraZoomRate == 0) {
		cameraBopMultiplier = cameraBopIntensity;
		camHUD.zoom += hudCameraZoomIntensity;
	}
}

function update(elapsed:Float) {
	var keep = Math.pow(0.95, elapsed * 60);
	cameraBopMultiplier = FlxMath.lerp(1, cameraBopMultiplier, keep);
	camHUD.zoom = FlxMath.lerp(1, camHUD.zoom, keep);
	// V-Slice: an animation with a "-hold" twin goes on to it when it ends
	for (o in vsChars) {
		var c = o.c, name = c.getAnimName();
		if (name != null && c.isAnimFinished() && c.hasAnimation(name + "-hold")) c.playAnim(name + "-hold", true, c.lastAnimContext);
	}
}

function postUpdate(elapsed:Float) {
	game.camZooming = false;
	if (!zoomLocked) FlxG.camera.zoom = currentCameraZoom * cameraBopMultiplier;
	if (camPanel != null) camPanel.zoom = camPanelZoom * cameraBopMultiplier;
}

// ---------- note kinds ----------
function onNoteCreation(e) {
	if (e.noteType == "opponentMiss" && !e.mustHit) e.note.avoid = true; // OpponentMissNoteKindWhitty: Whitty lets it pass
}

function kindAnim(e, c, dir:Int):Bool {
	switch (e.noteType) {
		case "noanim": e.cancelAnim(); return true;
		case "hey", "cheer":
			if (c != null && c.hasAnimation(e.noteType)) { e.cancelAnim(); c.playAnim(e.noteType, true, "LOCK"); }
			return true;
		case "alt", "xplode", "gunfight": e.animSuffix = "-" + e.noteType; return true;
	}
	return false;
}

function onDadHit(e) {
	e.enableCamZooming = false;
	var c = vsChar("dad");
	kindAnim(e, c, e.direction);
	if (c != null && c.curCharacter == "whitty-ballistic" && !e.note.isSustainNote) { // WhittyBallisticCharacter, the "screen shake" option (on by default)
		camGame.shake(0.01, 0.1);
		camHUD.shake(0.005, 0.1);
	}
}

function onPlayerHit(e) {
	e.enableCamZooming = false;
	var c = vsChar("boyfriend");
	if (e.noteType == "haymaker") {
		e.cancelAnim();
		if (c != null && c.hasAnimation("dodge")) c.playAnim("dodge", true, "LOCK");
		var d = vsChar("dad");
		if (d != null && d.hasAnimation("punch")) d.playAnim("punch", true, "LOCK");
		return;
	}
	kindAnim(e, c, e.direction);
}

public var haymakerDeath:Bool = false;
function onPlayerMiss(e) {
	e.gfSad = false;
	var gfc = vsChar("girlfriend");
	if (gfc != null && game.combo >= 70 && gfc.hasAnimation("drop70")) gfc.playAnim("drop70", true, "LOCK");
	if (e.noteType == "alt") e.animSuffix = "-alt-miss";
	if (e.noteType == "haymaker") { // PicoWhittyCharacter: a missed haymaker is a knockout
		haymakerDeath = true;
		e.healthGain = 0;
		game.health = 0;
	}
}

function destroy() {
	if (camPanel != null && FlxG.cameras.list.contains(camPanel)) FlxG.cameras.remove(camPanel, true);
	for (o in vsChars) o.focus.put();
}
