// FPS Plus behaviour for this port: camera, events, character animation rules, note types and the stages,
// translated from the mod's own scripts and FPS Plus' PlayState (github.com/ThatRozebudDude/FPS-Plus-Public).
// Codename runs the notes, input, score and HUD; everything the mod scripted runs here.
import flixel.FlxObject;
import flixel.math.FlxMath;
import flixel.addons.effects.FlxSkewedSprite;
import funkin.menus.PauseSubState;
import funkin.game.GameOverSubstate;

// ---------- characters (data/characters/*.hxc) ----------
// anim: [name, frame label, looped, loop frame (negative counts from the end), start offset, length]
var CHARS = [
	"BfBk" => {facesLeft: true, idle: ["idle0", "idle1"], bop: null, release: 4, repos: [32, 5], icon: "bf", ee: "bf-ee", death: "BfBkDead", anims: [
		["idle0", "Idle"], ["idle1", "Idle"],
		["singUP", "Sing Up"], ["singLEFT", "Sing Left"], ["singRIGHT", "Sing Right"], ["singDOWN", "Sing Down"],
		["singUPmiss", "Miss Up", true, -4], ["singLEFTmiss", "Miss Left", true, -4], ["singRIGHTmiss", "Miss Right", true, -4], ["singDOWNmiss", "Miss Down", true, -4],
		["idle0-worried", "Idle Worried 1", true, -6], ["idle1-worried", "Idle Worried 2", true, -6],
		["singUP-worried", "Sing Up Worried"], ["singLEFT-worried", "Sing Left Worried"], ["singRIGHT-worried", "Sing Right Worried"], ["singDOWN-worried", "Sing Down Worried"],
		["hey", "Hey"], ["cheer", "Cheer"], ["fuck", "Fuck Dude... Fuck...", true, -4], ["killbind", "Killbind", true, -65],
		["idleLoop", "Idle", true], ["idea", "Idea"]]},
	"Bk" => {facesLeft: false, idle: ["idle0", "idle1"], bop: 1, release: 4, repos: [0, 0], icon: "bk", ee: "bk-ee", death: "BkDead", anims: [
		["idle0", "Idle Up"], ["idle1", "Idle Down"],
		["singUP", "Sing Up"], ["singLEFT", "Sing Left"], ["singRIGHT", "Sing Right"], ["singDOWN", "Sing Down"],
		["singUP-up", "Sing Up Up"], ["singLEFT-keep", "Sing Left Keep"], ["singRIGHT-try", "Sing Right Try"], ["singDOWN-to", "Sing Down To"], ["singLEFT-this", "Sing Left This"],
		["singUPmiss", "Miss Up"], ["singLEFTmiss", "Miss Left"], ["singRIGHTmiss", "Miss Right"], ["singDOWNmiss", "Miss Down"],
		["singUPmiss-faster", "Miss Up", false, 0, 1, 19], ["singLEFTmiss-faster", "Miss Left", false, 0, 1, 19],
		["singRIGHTmiss-faster", "Miss Right", false, 0, 1, 19], ["singDOWNmiss-faster", "Miss Down", false, 0, 1, 19],
		["laugh", "LOL"], ["startUp", "Start Up"], ["explode", "Explosion", true, 21],
		["idle0-gameover", "Idle Green"], ["idle1-gameover", "Idle Blue"], ["laugh-gameover", "LOL Alt"]]},
	"DadBk" => {facesLeft: false, idle: ["idle"], bop: null, release: 6.1, repos: [26, 1], icon: "dad", ee: null, death: null, anims: [
		["idle", "Idle", true, -4],
		["singUP", "Sing Up", true, -4], ["singRIGHT", "Sing Right", true, -4], ["singDOWN", "Sing Down", true, -4], ["singLEFT", "Sing Left", true, -4],
		["singUPmiss", "Miss Up", true, -4], ["singRIGHTmiss", "Miss Right", true, -4], ["singDOWNmiss", "Miss Down", true, -4], ["singLEFTmiss", "Miss Left", true, -4],
		["idea", "Idea", true, -4]]},
	"Einhoff" => {facesLeft: false, idle: ["idle"], bop: null, release: 4, repos: [0, 20], icon: "face", ee: null, death: null, anims: [["idle", "Idle"]]},
	// the base game's girlfriend comes with the engine (Codename's sheet), with FPS Plus' Gf rules
	"gf" => {facesLeft: false, idle: ["danceLeft", "danceRight"], bop: 1, release: 4, repos: [20, 9], icon: "gf", ee: null, death: null, anims: null}
];
CHARS["BfBkWithDad"] = {facesLeft: true, idle: ["idle0", "idle1"], bop: null, release: 4, repos: [32, 5], icon: "enemies", ee: "enemies-ee", death: "BfBkDead", anims: CHARS["BfBk"].anims};

var SING = ["singLEFT", "singDOWN", "singUP", "singRIGHT"];
var all:Array<Dynamic> = []; // every FPS Plus character: {c, def, isPlayer, ...}

function swapSide(n:String):String {
	if (StringTools.startsWith(n, "singLEFT")) return "singRIGHT" + n.substr(8);
	if (StringTools.startsWith(n, "singRIGHT")) return "singLEFT" + n.substr(9);
	return n;
}

// Character.swapLeftAndRightAnimations: singLEFT<set> and singRIGHT<set> (misses too) trade places;
// one without a partner is also copied to the other side
function swapAnims(list:Array<Dynamic>):Array<Dynamic> {
	var names = [for (a in list) a[0]];
	var out = [for (a in list) [swapSide(a[0])].concat(a.slice(1))];
	for (a in list) if (swapSide(a[0]) != a[0] && names.indexOf(swapSide(a[0])) < 0) out.push(a);
	return out;
}

function setupChar(c, name:String, isPlayer:Bool) {
	var def = CHARS[name];
	var facingDefault = !(def.facesLeft && !isPlayer) && !(!def.facesLeft && isPlayer);
	var f = {c: c, name: name, def: def, isPlayer: isPlayer, facingDefault: facingDefault, idleIndex: 0, lockout: false,
		holdTimer: 0.0, isSinging: false, lastSingTime: -5000.0, timeInAnim: 0.0, canAutoAnim: true, animSet: "", curAnim: "",
		bopEvery: 0, bopOffset: 0, swappedIcon: true};
	c.danceOnBeat = false;
	c.globalOffset.set(0, 0);
	c.cameraOffset.set(0, 0);
	if (def.anims != null) {
		c.animation.destroyAnimations();
		c.animOffsets.clear(); // a player's are swapped left for right on load, which leaves null ones when it had none
		var timeline = c.anim.getDefaultTimeline();
		// FPS Plus mirrors a character that faces the other way and swaps its left and right animations
		for (a in (facingDefault ? def.anims : swapAnims(def.anims))) {
			var frames = c.anim.findFrameLabelIndices(a[1]);
			if (frames.length == 0) { trace("fpsplus: no label " + a[1] + " in " + name); continue; }
			if (a.length > 4) {
				var start = frames[0] + a[4];
				frames = [for (i in 0...a[5]) start + i];
			}
			var looped = a.length > 2 && a[2];
			c.anim.addByTimelineIndices(a[0], timeline, frames, 24, looped);
			if (looped) {
				var lp = a.length > 3 && a[3] != null ? a[3] : 0;
				c.animation.getByName(a[0]).loopPoint = lp < 0 ? frames.length + lp : lp;
			}
		}
		c.useRenderTexture = true;
	} else if (name == "gf") {
		c.animOffsets.set("sad", FlxPoint.get(0, 0)); // Codename's own offset is for applyStageMatrix on, and lifts her speaker off the floor
		// FPS Plus' Gf: "idleLoop" plays the whole dance on a loop
		if (c.isAnimate) c.anim.addBySymbolIndices("idleLoop", "GF Dancing Beat", [for (i in 0...30) i], 24, true);
		else c.animation.addByIndices("idleLoop", "GF Dancing Beat", [for (i in 0...30) i], "", 24, true);
	}
	if (c.isAnimate) c.applyStageMatrix = false; // FPS Plus' atlases leave it off; Codename's turn it on
	c.flipX = !facingDefault;
	// so Codename's draw-time mirroring for flipped players stays off: FPS Plus' flip is the whole story
	c.playerOffsets = c.isPlayer;
	c.__baseFlipped = c.flipX;
	c.antialiasing = true;
	all.push(f);
	c.extra.set("fps", f);
	playAnim(f, def.idle[0], true);
	dance(f);
	return f;
}

function fpsOf(c) return c == null ? null : c.extra.get("fps");

function playAnim(f, name:String, ?force:Bool = false, ?reversed:Bool = false, ?frame:Int = 0):Bool {
	if (f == null) return false;
	var c = f.c;
	if (f.animSet != "" && c.hasAnim(name + "-" + f.animSet)) name = name + "-" + f.animSet;
	if (!c.hasAnim(name)) return false;
	c.playAnim(name, force, "LOCK", reversed, frame);
	f.curAnim = name;
	f.isSinging = false;
	f.timeInAnim = 0;
	if (f.name == "gf") { // Gf's playAnim hook
		if (name == "singLEFT") f.idleIndex = 1;
		else if (name == "singRIGHT") f.idleIndex = 0;
	}
	return true;
}

function singAnim(f, name:String, ?force:Bool = false):Bool {
	if (!playAnim(f, name, force)) return false;
	f.isSinging = true;
	f.lastSingTime = Conductor.songPosition;
	f.holdTimer = 0;
	return true;
}

function dance(f) {
	if (f.lockout) { f.lockout = false; return; }
	var seq = f.def.idle;
	f.idleIndex = f.idleIndex % seq.length;
	playAnim(f, seq[f.idleIndex], true);
	f.idleIndex++;
}

function animFinished(f):Bool return f.c.isAnimFinished();

// ---------- state ----------
var game = PlayState.instance;
var songId = PlayState.SONG.meta.name;
var stageName = PlayState.SONG.stage;
var bf; var dadF; var gfF; var dadFriend = null;
var startingZoom = 0.8;
var camFollow = FlxPoint.get(); var camFollowOffset = FlxPoint.get();
var camTween = null; var offsetTween = null; var zoomTween = null; var zoomAdjustTween = null; var uiTween = null;
var cam = {zoom: 0.8, adjust: 0.0, bopFrequency: 4, bopOffset: 0, bopIntensity: 1.0};
var returnedToCenter = true;
var events:Array<Dynamic> = [];
var songStarted = false;
var instantStart = false;
var allowPlayerInput = true;
var canChangeVocalVolume = true;
var speedMult = {player: 1.0, opponent: 1.0};
var speedTweens = {player: null, opponent: null};
var baseSpeed = PlayState.SONG.scrollSpeed;
var hudAlpha = {a: 1.0};
var hudTween = null;
var camOverlay;
var playerLine; var oppLine;

// static stage cameras (all three stages use them)
var staticCam = ["dad" => [650, 450], "bf" => [800, 450], "gf" => [725, 400]];

function create() {
	game.playCutscenes = true; // FPS Plus plays this mod's cutscenes in Freeplay too (storyOnly is false)
	PauseSubState.script = "data/scripts/fpsplus-pause";
	GameOverSubstate.script = "data/scripts/fpsplus-gameover";
	if (songId == "2v1") { instantStart = true; game.introLength = 0; } // InstantStartScript

	camOverlay = new FlxCamera();
	camOverlay.bgColor = 0;
	FlxG.cameras.insert(camOverlay, FlxG.cameras.list.indexOf(game.camHUD), false);

	oppLine = game.strumLines.members[0];
	playerLine = game.strumLines.members[1];
	var gfLine = game.strumLines.members[2];
	// LaunchSequenceRScript swaps the two after they're built: the player is the one built as the opponent
	var swapped = songId == "launch-sequence-r";
	dadF = setupChar(oppLine.characters[0], PlayState.SONG.strumLines[0].characters[0], swapped);
	bf = setupChar(playerLine.characters[0], PlayState.SONG.strumLines[1].characters[0], !swapped);
	gfF = setupChar(gfLine.characters[0], PlayState.SONG.strumLines[2].characters[0], false);
	bf.bopEvery = 2; bf.bopOffset = 1; dadF.bopEvery = 2; gfF.bopEvery = 1;
	for (f in [bf, dadF, gfF]) if (f.def.bop != null) f.bopEvery = f.def.bop;

	buildStage();

	// feet positions: FPS Plus' default starts, moved by the stage
	var bfStart = [975.5 + 130, 862 + (stageName == "BkGarage" ? 10 : 0)];
	if (stageName == "BkGarageWithDad") bfStart = [975.5 + 220, 862 + 60];
	var dadStart = [314.5, 867 - 20];
	var gfStart = [751.5 - 20, 778 - 20];
	if (songId == "launch-sequence-r") { // LaunchSequenceRScript swaps the two: the player stands where the opponent was
		var t = bfStart; bfStart = dadStart; dadStart = t;
	}
	placeChar(bf, bfStart); placeChar(dadF, dadStart); placeChar(gfF, gfStart);

	bf.c.scrollFactor.set(1.07, 1.07);
	dadF.c.scrollFactor.set(1.07, 1.07);
	gfF.c.scrollFactor.set(0.98, 0.98);
	// the stage tints "boyfriend" before LaunchSequenceRScript's swap, so there it's the hidden one
	(swapped ? dadF : bf).c.color = 0xFFF4C8BD;
	if (swapped) dadF.c.visible = false;
	gfF.c.color = 0xFFF4C8BD;

	startingZoom = 0.8;
	cam.zoom = startingZoom;
	var d = focusPos("dad"), b = focusPos("bf");
	camFollow.set(FlxMath.lerp(d[0], b[0], 0.5), FlxMath.lerp(d[1], b[1], 0.5));
	FlxG.camera.followLerp = 1;

	loadEvents();
}

function placeChar(f, start) {
	var c = f.c;
	c.x = start[0] - c.frameWidth * c.scale.x / 2;
	c.y = start[1] - c.frameHeight * c.scale.y;
	c.x += f.def.repos[0] * (f.facingDefault ? 1 : -1);
	c.y += f.def.repos[1];
}

function postCreate() {
	setIcon(game.iconP1, bf.def.icon);
	setIcon(game.iconP2, dadF.def.icon);
	if (songId == "launch-sequence-r") game.iconP2.visible = false;
	game.healthBar.createFilledBar(0xFFFF0000, 0xFF66FF33);
	game.healthBar.updateBar();
	game.camZooming = false;
	FlxG.camera.zoom = cam.zoom;
	updateCamFollow();
	FlxG.camera.snapToTarget();
	for (line in game.strumLines.members) line.onNoteUpdate.add(forceMissUpdate);
	if (game.inCutscene) hudIn.a = 0; // FPS Plus shows no HUD during a start cutscene; next() brings it back
}

// FPS Plus health icons: three frames side by side, any size
public function setIcon(icon, name:String) {
	var path = Paths.image("ui/healthIcons/" + name);
	if (!Assets.exists(path)) { icon.setIcon(name); return; } // FPS Plus' own icons (bf) aren't in the mod: the engine's
	var g = FlxG.bitmap.add(path);
	icon.animated = false;
	icon.loadGraphic(g, true, Std.int(g.width / 3), g.height);
	icon.animation.add(name, [0, 1, 2], 0, false, icon.isPlayer);
	icon.animation.play(name);
	icon.healthSteps = [0 => 1, 20 => 0, 80 => 2];
	icon.curAnimState = -1;
	icon.curCharacter = name;
	icon.defaultScale = 1;
	icon.scale.set(1, 1);
	icon.updateHitbox();
	icon.antialiasing = true;
}

// ---------- camera (PlayState camMove / camChangeZoom / uiBop) ----------
public function focusPos(who:String) {
	var p = staticCam[who == "dad" || who == "gf" ? who : "bf"];
	return [p[0], p[1]];
}

public function camMove(x:Float, y:Float, time:Float, ease) {
	if (camTween != null) camTween.cancel();
	if (time > 0) camTween = FlxTween.tween(camFollow, {x: x, y: y}, time, {ease: ease});
	else camFollow.set(x, y);
}

public function changeCamOffset(x:Float, y:Float, ?time:Float = 1.4, ?ease) {
	if (ease == null) ease = FlxEase.expoOut;
	if (offsetTween != null) offsetTween.cancel();
	if (time > 0) offsetTween = FlxTween.tween(camFollowOffset, {x: x, y: y}, time, {ease: ease});
	else camFollowOffset.set(x, y);
}

public function camFocus(who:String, ox:Float, oy:Float, ?time:Float = 1.9, ?ease) {
	if (ease == null) ease = FlxEase.expoOut;
	var p = focusPos(who);
	camMove(p[0] + ox, p[1] + oy, time, ease);
	changeCamOffset(0, 0);
}

public function camChangeZoom(zoom:Float, time:Float, ?ease) {
	if (zoomTween != null) zoomTween.cancel();
	if (time > 0) zoomTween = FlxTween.tween(cam, {zoom: zoom}, time, {ease: ease == null ? FlxEase.linear : ease});
	else cam.zoom = zoom;
}

function uiBop(camZoom:Float, uiZoom:Float, time:Float, ?ease) {
	if (ease == null) ease = FlxEase.quintOut;
	camZoom *= cam.bopIntensity;
	uiZoom *= cam.bopIntensity;
	if (zoomAdjustTween != null) zoomAdjustTween.cancel();
	cam.adjust = camZoom;
	zoomAdjustTween = FlxTween.tween(cam, {adjust: 0}, time, {ease: ease});
	if (uiTween != null) uiTween.cancel();
	game.camHUD.zoom = 1 + uiZoom;
	uiTween = FlxTween.tween(game.camHUD, {zoom: 1}, time, {ease: ease});
}

function getExtraCamMovement(dir:Int) {
	var a = 10;
	switch (dir) {
		case 0: changeCamOffset(-a, 0);
		case 1: changeCamOffset(0, a);
		case 2: changeCamOffset(0, -a);
		case 3: changeCamOffset(a, 0);
	}
}

function updateCamFollow() {
	game.camFollow.setPosition(camFollow.x + camFollowOffset.x - 1, camFollow.y + camFollowOffset.y - 1);
}

function onCameraMove(e) e.cancel();

var inVideoCutscene = false;
public function setVideoCutscene(v:Bool) inVideoCutscene = v;

// ---------- events (data/songs/<song>/events.json) ----------
var DEFAULTS = [
	"camFocus" => ["bf", "0", "0", "1.9", "expoOut"],
	"camFocusBetween" => ["dad", "bf", "0.5", "0", "0", "1.9", "expoOut"],
	"camZoom" => ["1", "4b", "quadInOut", "true"],
	"camBop" => ["1", "0.8", "quintOut"],
	"camBopFreq" => ["4", "0"],
	"camBopIntensity" => ["1"],
	"fadeOut" => ["1b", "0x000000"],
	"fadeOutHud" => ["1b", "0x000000"],
	"flashHud" => ["1b", "0xFFFFFF"],
	"playAnim" => ["bf", "", "false", "false", "0"],
	"setAnimSet" => ["bf", ""],
	"toggleAnimLock" => ["bf"],
	"allowPlayerInput" => ["true"],
	"setHudAlpha" => ["1", "1b", "quartOut"],
	"scrollSpeedMultiplier" => ["1", "0", "quartOut", "all"],
	"playVocals" => ["all"],
	"playSound" => ["", "1"],
	"allowDeath" => ["true"],
	"tweenHealthToZero" => ["1b"],
	"flashHudAtStart" => ["1b", "0xFFFFFF"]
];
var AT_START = ["camFocus", "camFocusBetween", "camZoom", "camBopFreq", "camBopIntensity", "setAnimSet", "flashHudAtStart"];

function loadEvents() {
	var path = Paths.file("fpsplus/songs/" + songId + "/events.json");
	if (!Assets.exists(path)) return;
	events = Json.parse(Assets.getText(path)).events;
	var i = 0;
	for (e in events) { e.order = i++; }
	events.sort(function(a, b) return a.time == b.time ? a.order - b.order : (a.time < b.time ? -1 : 1));
}

function getArgs(tag:String):Array<String> {
	var args = tag.split(";");
	var prefix = args.shift();
	var def = DEFAULTS[prefix];
	if (def == null) return args;
	return [for (i in 0...def.length) (args[i] != null && args[i].length > 0) ? args[i] : def[i]];
}

function parseTime(v:String):Float {
	if (StringTools.endsWith(v, "b")) return Conductor.crochet / 1000 * Std.parseFloat(v.split("b")[0]);
	if (StringTools.endsWith(v, "s")) return Conductor.stepCrochet / 1000 * Std.parseFloat(v.split("s")[0]);
	return Std.parseFloat(v);
}
function parseBool(v:String):Bool return StringTools.startsWith(StringTools.trim(v.toLowerCase()), "t");
function parseEase(v:String) {
	var e = Reflect.field(FlxEase, v);
	return e == null ? FlxEase.linear : e;
}
function parseColor(v:String):Int return FlxColor.fromString(StringTools.replace(v, "0x", "#"));
function charFor(who:String) return who == "dad" ? dadF : (who == "gf" ? gfF : bf);

public function executeEvent(tag:String) {
	var prefix = tag.split(";")[0];
	var a = getArgs(tag);
	switch (prefix) {
		case "camFocus": camFocus(a[0], Std.parseFloat(a[1]), Std.parseFloat(a[2]), parseTime(a[3]), parseEase(a[4]));
		case "camFocusBetween":
			var s = focusPos(a[0]), e = focusPos(a[1]), l = Std.parseFloat(a[2]);
			camMove(FlxMath.lerp(s[0], e[0], l) + Std.parseFloat(a[3]), FlxMath.lerp(s[1], e[1], l) + Std.parseFloat(a[4]), parseTime(a[5]), parseEase(a[6]));
			changeCamOffset(0, 0);
		case "camZoom":
			var z = Std.parseFloat(a[0]);
			if (parseBool(a[3])) z *= startingZoom;
			camChangeZoom(z, parseTime(a[1]), parseEase(a[2]));
		case "camBop": uiBop(0.0175 * Std.parseFloat(a[0]), 0.03 * Std.parseFloat(a[0]), parseTime(a[1]), parseEase(a[2]));
		case "camBopFreq": cam.bopFrequency = Std.parseInt(a[0]); cam.bopOffset = Std.parseInt(a[1]);
		case "camBopIntensity": cam.bopIntensity = Std.parseFloat(a[0]);
		case "fadeOut": FlxG.camera.stopFX(); FlxG.camera.fade(parseColor(a[1]), parseTime(a[0]));
		case "fadeOutHud": game.camHUD.stopFX(); game.camHUD.fade(parseColor(a[1]), parseTime(a[0]));
		case "flashHud" | "flashHudAtStart": game.camHUD.stopFX(); game.camHUD.fade(parseColor(a[1]), parseTime(a[0]), true);
		case "playAnim": playAnim(charFor(a[0]), a[1], parseBool(a[2]), parseBool(a[3]), Std.parseInt(a[4]));
		case "setAnimSet": charFor(a[0]).animSet = a[1];
		case "toggleAnimLock": var f = charFor(a[0]); f.canAutoAnim = !f.canAutoAnim;
		case "allowPlayerInput": allowPlayerInput = parseBool(a[0]);
		case "setHudAlpha":
			var t = parseTime(a[1]);
			if (hudTween != null) hudTween.cancel();
			if (t > 0) hudTween = FlxTween.tween(hudAlpha, {a: Std.parseFloat(a[0])}, t, {ease: parseEase(a[2])});
			else hudAlpha.a = Std.parseFloat(a[0]);
		case "scrollSpeedMultiplier":
			var t = parseTime(a[1]), m = Std.parseFloat(a[0]);
			for (side in (a[3] == "bf" ? ["player"] : (a[3] == "dad" ? ["opponent"] : ["player", "opponent"]))) {
				var old = Reflect.field(speedTweens, side);
				if (old != null) old.cancel();
				var to = {}; Reflect.setField(to, side, m);
				if (t > 0) Reflect.setField(speedTweens, side, FlxTween.tween(speedMult, to, t, {ease: parseEase(a[2])}));
				else Reflect.setField(speedMult, side, m);
			}
		case "playVocals":
			if (a[0] != "dad") playerLine.vocals.volume = 1;
			if (a[0] != "bf") oppLine.vocals.volume = 1;
			game.vocals.volume = 1;
		case "toggleVocalVolumeLock": canChangeVocalVolume = !canChangeVocalVolume;
		case "playSound": FlxG.sound.play(Paths.sound(a[0]), Std.parseFloat(a[1]));
		case "allowDeath": game.canDie = parseBool(a[0]);
		case "tweenHealthToZero": FlxTween.tween(game, {health: 0}, parseTime(a[0]));
		default: stageEvent(prefix, a);
	}
}

function executeEventsAtStart() {
	var done = [];
	for (e in events) {
		if (e.time > 0) break;
		if (e.time == 0 && AT_START.indexOf(e.tag.split(";")[0]) >= 0) { executeEvent(e.tag); done.push(e); }
	}
	for (e in done) events.remove(e);
}

// ScriptedCutscene.focusCameraBasedOnFirstSection
public function focusCameraBasedOnFirstSection() {
	for (e in events) {
		if (StringTools.startsWith(e.tag, "camFocus;bf")) { camFocus("bf", 0, 0); if (e.time == 0) events.remove(e); return; }
		if (StringTools.startsWith(e.tag, "camFocus;dad")) { camFocus("dad", 0, 0); if (e.time == 0) events.remove(e); return; }
	}
	camFocus("dad", 0, 0);
}

// ---------- song flow ----------
var hudIn = {a: 1.0}; // FPS Plus' camHUD alpha; setHudAlpha drives the other factor
public function showHud() { FlxTween.cancelTweensOf(hudIn); hudIn.a = 1; }
public function fadeInHud() {
	FlxTween.cancelTweensOf(hudIn);
	hudIn.a = 0;
	FlxTween.tween(hudIn, {a: 1}, 0.3);
}

function onStartCountdown(e) {
	executeEventsAtStart();
	if (!instantStart) countdownBeat(-1);
}

function onCountdown(e) {
	var tick = e.swagCounter;
	if (tick >= 4) return;
	for (f in [gfF, dadF, bf]) if (f.bopEvery > 0 && (tick - f.bopOffset) % f.bopEvery == 0) dance(f);
	countdownBeat(tick);
}

function onSongStart() songStarted = true;

function beatHit(curBeat:Int) {
	if (!songStarted) return;
	if (cam.bopFrequency > 0 && (curBeat - cam.bopOffset) % cam.bopFrequency == 0) uiBop(0.0175, 0.03, 0.8);
	if (gfF.bopEvery > 0 && (curBeat - gfF.bopOffset) % gfF.bopEvery == 0 && gfF.canAutoAnim
		&& (gfF.curAnim.indexOf("sing") >= 0 || gfF.def.idle.indexOf(gfF.curAnim) >= 0 || gfF.timeInAnim > 1 / 24)) dance(gfF);
	if (dadF.bopEvery > 0 && (curBeat - dadF.bopOffset) % dadF.bopEvery == 0 && dadF.canAutoAnim && dadF.holdTimer == 0 && !dadF.isSinging && !notesInRange(oppLine)
		&& (dadF.curAnim.indexOf("sing") >= 0 || dadF.def.idle.indexOf(dadF.curAnim) >= 0 || dadF.timeInAnim > 1 / 24)) dance(dadF);
	if (bf.bopEvery > 0 && (curBeat - bf.bopOffset) % bf.bopEvery == 0 && bf.canAutoAnim && !bf.isSinging && !notesInRange(playerLine)
		&& (bf.curAnim.indexOf("sing") >= 0 || bf.def.idle.indexOf(bf.curAnim) >= 0 || bf.timeInAnim > 1 / 24)) dance(bf);
	stageBeat(curBeat);
}

function notesInRange(line):Bool {
	var pos = Conductor.songPosition, found = false;
	line.notes.forEachAlive(function(n) {
		if (!found && !n.isSustainNote && !n.wasGoodHit && n.strumTime > pos - 160 && n.strumTime < pos + 160) found = true;
	});
	return found;
}

function keyHeld():Bool {
	var c = game.controls;
	return c.NOTE_LEFT || c.NOTE_DOWN || c.NOTE_UP || c.NOTE_RIGHT;
}

function update(elapsed:Float) {
	if (FlxG.keys.justPressed.NINE) for (f in [bf, dadF]) if (f.def.ee != null) {
		f.swappedIcon = !f.swappedIcon;
		setIcon(f == bf ? game.iconP1 : game.iconP2, f.swappedIcon ? f.def.icon : f.def.ee);
	}

	for (f in all) {
		if (f.isSinging) f.holdTimer += elapsed; else f.holdTimer = 0;
		f.timeInAnim += elapsed;
		if (f == bf || f == dadFriend) {
			if (StringTools.endsWith(f.curAnim, "miss") && animFinished(f) && f.canAutoAnim) { dance(f); f.lockout = true; }
		} else if (f == dadF) {
			if (f.holdTimer >= Conductor.stepCrochet / 1000 * f.def.release && f.canAutoAnim && !notesInRange(oppLine)) { dance(f); f.lockout = true; f.holdTimer = 0; }
		}
		if (f.lockout && animFinished(f) && !f.c.animation.curAnim.looped) f.lockout = false; // animationEnd clears the lockout
	}
	if (bf.holdTimer > Conductor.stepCrochet / 1000 * bf.def.release && !keyHeld() && bf.canAutoAnim && !notesInRange(playerLine) && bf.isSinging) {
		dance(bf); bf.lockout = true;
	}
	if (songStarted) {
		var pos = Conductor.songPosition;
		while (events.length > 0 && Math.max(events[0].time, 0) <= pos) executeEvent(events.shift().tag);
	}
	stageUpdate(elapsed);
}

function postUpdate(elapsed:Float) {
	if (!bf.isSinging && !dadF.isSinging && !returnedToCenter) { returnedToCenter = true; changeCamOffset(0, 0); }
	if (bf.isSinging || dadF.isSinging) returnedToCenter = false;
	updateCamFollow();
	game.camZooming = false;
	if (!inVideoCutscene) FlxG.camera.zoom = cam.zoom + cam.adjust;
	game.camHUD.alpha = hudAlpha.a * hudIn.a;
	for (s in playerLine.members) s.scrollSpeed = baseSpeed * speedMult.player;
	for (s in oppLine.members) s.scrollSpeed = baseSpeed * speedMult.opponent;
	stagePostUpdate();
}

function onInputUpdate(e) if (!allowPlayerInput) e.cancel();

// what data/scripts/fpsplus-gameover.hx needs, as FPS Plus hands it to GameOverSubState
function onGameOver(e) {
	var c = bf.c;
	game.scripts.publicVariables.set("fpsDeath", {char: bf.def.death, x: c.x, y: c.y,
		feetX: c.x + c.frameWidth * c.scale.x / 2, feetY: c.y + c.frameHeight * c.scale.y,
		camX: camFollow.x + camFollowOffset.x, camY: camFollow.y + camFollowOffset.y, zoom: FlxG.camera.zoom});
}

// ---------- notes (data/notetypes/BKNotes.hxc and FPS Plus' defaults) ----------
function typeOf(note):String return note.noteType == null ? "" : note.noteType;
function argsOf(note):Array<String> { var a = typeOf(note).split(";"); a.shift(); return a; }

function shouldPlay(f):Bool return Math.abs(f.lastSingTime - Conductor.songPosition) > 20;

function defaultNoteHit(note, f) {
	if (f.canAutoAnim) {
		if (!note.isSustainNote && shouldPlay(f)) singAnim(f, SING[note.strumID], true);
		f.holdTimer = 0;
	}
	if (!note.isSustainNote) getExtraCamMovement(note.strumID);
}

function defaultNoteMiss(dir:Int, f) {
	if (f.canAutoAnim) singAnim(f, SING[dir] + "miss", true);
}

function hitWith(note, f) {
	var t = typeOf(note), prefix = t.split(";")[0];
	switch (prefix) {
		case "dadNote": if (!note.isSustainNote) getExtraCamMovement(note.strumID);
		case "playAnim":
			var a = argsOf(note);
			if (f.canAutoAnim) {
				if (!note.isSustainNote && shouldPlay(f)) { if (a[0] != null && a[0] != "") singAnim(f, a[0], true); else singAnim(f, SING[note.strumID], true); }
				f.holdTimer = 0;
			}
			if (!note.isSustainNote && (a[2] == null || parseBool(a[2]))) getExtraCamMovement(note.strumID);
		case "animSet":
			var prev = f.animSet;
			f.animSet = argsOf(note)[0];
			defaultNoteHit(note, f);
			f.animSet = prev;
		default: defaultNoteHit(note, f);
	}
	if (dadFriend != null && (prefix == "dadNote" || prefix == "bothNote")) defaultNoteHit(note, dadFriend);
}

var RATING_HEAL = ["sick" => 0.03, "good" => 0.015, "bad" => 0.0, "shit" => -0.02];

function onPlayerHit(e) {
	e.cancelAnim();
	var note = e.note, prefix = typeOf(note).split(";")[0];
	hitWith(note, bf);
	if (note.isSustainNote) e.healthGain = prefix == "noHeal" ? 0 : 0.12 * Conductor.stepCrochet / 1000;
	else e.healthGain = prefix == "noHeal" ? 0 : (RATING_HEAL.exists(e.rating) ? RATING_HEAL[e.rating] : 0);
	if (!canChangeVocalVolume) e.unmuteVocals = false;
	e.enableCamZooming = false;
}

function onDadHit(e) {
	e.cancelAnim();
	var note = e.note, prefix = typeOf(note).split(";")[0];
	hitWith(note, dadF);
	e.enableCamZooming = false;
	if (prefix == "damagePlayer" && !note.isSustainNote) {
		var a = argsOf(note);
		var amount = Std.parseFloat(a.length > 0 && a[0] != "" ? a[0] : "1") / 100 * 2;
		if (game.health > amount + 0.001) game.health -= amount; else game.health = 0.001;
	}
}

function onPlayerMiss(e) {
	e.cancelAnim();
	var note = e.note;
	var prefix = note == null ? "" : typeOf(note).split(";")[0];
	e.gfSad = false;
	if (note == null) { // wrong press: no combo break or miss count
		e.healthGain = -0.04; e.score = -10; e.misses = 0; e.resetCombo = false;
	} else {
		e.healthGain = -0.08; e.score = -100;
		if (game.combo >= 10) gfF.lockout = playAnim(gfF, "sad"); // comboBreak
	}
	if (!canChangeVocalVolume) e.muteVocals = false;
	if (prefix != "dadNote") defaultNoteMiss(e.direction, bf);
	if (dadFriend != null && (note == null || prefix == "dadNote" || prefix == "bothNote")) defaultNoteMiss(e.direction, dadFriend);
	if (note != null) stageNoteMiss(note);
}

// forceMiss: can't be hit, scores nothing, and both sides play their miss animation when it passes (ForceMiss skin)
function onNoteCreation(e) {
	if (e.noteType != "forceMiss") return;
	e.cancel(); // its sheet has one animation for every direction
	var n = e.note;
	n.frames = Paths.getFrames("tuesday1/notes/miss");
	for (name in ["scroll", "hold", "holdend"]) n.animation.addByPrefix(name, "forced miss note", 12, true);
	var scale = e.noteScale / 0.7 * 0.8; // the skin's 0.8 against the default 0.7
	n.scale.set(scale, scale);
	n.antialiasing = true;
}
function onPostNoteCreation(e) {
	if (e.noteType != "forceMiss") return;
	var n = e.note;
	n.updateHitbox();
	n.offset.x -= 4; // the skin's x offset
	n.avoid = true; // botplay leaves it alone too
}

function forceMissUpdate(e) {
	var n = e.note;
	if (typeOf(n) != "forceMiss") return;
	e.cancel();
	var line = n.strumLine;
	if (e.strum != null) { e.strum.updateNotePosition(n); if (n.isSustainNote) n.updateSustain(e.strum); }
	var pos = Conductor.songPosition;
	if (!n.isSustainNote && !n.extra.exists("fired") && n.strumTime < pos) {
		n.extra.set("fired", true);
		var f = line == playerLine ? bf : dadF;
		defaultNoteMiss(n.strumID, f);
		if (line == playerLine) stageNoteMiss(n);
	}
	if (pos - n.strumTime - n.sustainLength > 1000) line.deleteNote(n);
}

// ---------- stages (data/stages/*.hxc) ----------
var BACK = 0.8; var FRONT = 1.2;
var skews:Array<Dynamic> = [];
var bgElements:Array<Dynamic> = [];
var dadBopper; var einhoffBopper; var turnOffSprite; var friendlyMessage; var friendlyMessageBlack;

function image(path:String) return Paths.image("tuesday1/stage/" + path);

function makeSprite(x:Float, y:Float, path:String) {
	var s = new FlxSprite(x, y).loadGraphic(image(path));
	s.antialiasing = true;
	return s;
}

function makeAtlas(x:Float, y:Float, path:String) {
	var s = new FunkinSprite(x, y);
	s.loadSprite(image(path));
	s.applyStageMatrix = false; // as FPS Plus' AtlasSprite
	s.antialiasing = true;
	return s;
}
function addLabel(s, name:String, label:String) s.anim.addByFrameLabel(name, label, 24, false);

// PerspectiveSkewSprite
function makeSkew(path:String, bx:Float, by:Float, tx:Float, ty:Float, bs:Float, ts:Float, vertical:Bool) {
	var s = new FlxSkewedSprite();
	// always drawn: the on-screen check looks at the unskewed box, which can be off screen while the wall isn't
	// (a script class can't override isOnScreen here: only methods the extended class itself declares)
	s.onDraw = function(spr) for (c in spr.cameras) if (c.visible && c.exists) spr.drawComplex(c);
	s.scrollFactor.set(1, 1);
	s.loadGraphic(image(path));
	s.matrixExposed = true;
	s.antialiasing = true;
	var p = {s: s, bx: bx, by: by, tx: tx, ty: ty, bs: bs, ts: ts, v: vertical};
	skews.push(p);
	updateSkew(p);
	return p;
}

function updateSkew(p) {
	var s = p.s, sc = FlxG.camera.scroll;
	var cbx = p.bx + sc.x * (s.scrollFactor.x - p.bs), cby = p.by + sc.y * (s.scrollFactor.y - p.bs);
	var ctx = p.tx + sc.x * (s.scrollFactor.x - p.ts), cty = p.ty + sc.y * (s.scrollFactor.y - p.ts);
	var m = s.transformMatrix;
	if (!p.v) {
		var dx = ctx - cbx, dy = cty - (cby - s.height);
		m.a = 1; m.b = 0; m.c = -(dx / s.height); m.d = 1 - (dy / s.height); m.tx = dx / 2; m.ty = dy / 2;
		s.x = cbx - s.width / 2; s.y = cby - s.height;
	} else {
		var dx = ctx - cbx, dy = cty - cby;
		m.a = -(dx / s.width); m.b = -(dy / s.width); m.c = 0; m.d = 1; m.tx = dx / 2; m.ty = dy / 2;
		s.x = cbx - s.width / 2; s.y = cby - s.height / 2;
	}
}

function scrollFrom(p, pos:Float):Float {
	var top = p.v ? p.tx : p.ty, bottom = p.v ? p.bx : p.by;
	if (pos <= top) return p.ts;
	if (pos >= bottom) return p.bs;
	return FlxMath.lerp(p.ts, p.bs, FlxMath.remapToRange(pos, top, bottom, 0, 1));
}

function buildStage() {
	var bg = [], fg = [], overlay = [], chars = [];
	var backWall = makeSprite(300, 150, "back-wall");
	backWall.scrollFactor.set(BACK, BACK);
	bg.push(backWall);

	var ceiling = makeSkew("ceiling", 745, 160, 745, 160 - 387, BACK, FRONT, false);
	var floor = makeSkew("floor", 745, 560 + 387, 745, 560, FRONT, BACK, false);
	var rightWall = makeSkew("right-wall", 1170 + 882, 360, 1170, 360, FRONT, BACK, true);
	var leftWall = makeSkew("left-wall", 315, 360, 315 - 882, 360, BACK, FRONT, true);
	for (p in [ceiling, floor, rightWall, leftWall]) bg.push(p.s);

	var buttons = makeSprite(1185, 350, "buttons");
	var sf = scrollFrom(rightWall, buttons.x + 30); buttons.scrollFactor.set(sf, sf);
	var board = makeSprite(-400, 30, "board");
	sf = scrollFrom(leftWall, board.x + 200); board.scrollFactor.set(sf, sf);
	var closedBox = makeSprite(1240, 570, "closed-box");
	sf = scrollFrom(floor, closedBox.y + closedBox.height - 25); closedBox.scrollFactor.set(sf, sf);
	var openBox = makeSprite(1308, 563, "open-box");
	sf = scrollFrom(floor, openBox.y + openBox.height - 50); openBox.scrollFactor.set(sf, sf);
	var glow = makeSprite(160, 250, "glow");
	glow.scrollFactor.set(BACK, BACK);
	glow.blend = BlendMode.ADD;
	for (s in [buttons, board, closedBox, openBox, glow]) bg.push(s);

	if (stageName == "BkGarage") {
		dadBopper = makeAtlas(840, -25, "dad");
		addLabel(dadBopper, "bop", "Bop"); addLabel(dadBopper, "laugh", "Laugh");
		sf = scrollFrom(floor, dadBopper.y + dadBopper.height - 30); dadBopper.scrollFactor.set(sf, sf);
		dadBopper.playAnim("bop", true);
		bg.push(dadBopper);
	}
	if (stageName == "BkGarageWithDad") {
		dadFriend = setupChar(new Character(730, -10, "DadBk", true), "DadBk", true);
		dadFriend.c.setPosition(730, -10);
		sf = scrollFrom(floor, dadFriend.c.y + dadFriend.c.height - 50); dadFriend.c.scrollFactor.set(sf, sf);
		dadFriend.c.color = 0xFFF4C8BD;
		chars.push(dadFriend.c);
	}
	if (stageName == "BkGarage" || stageName == "BkGarageWithDad") {
		einhoffBopper = makeAtlas(175, -35, "einhoff");
		if (stageName == "BkGarage") { addLabel(einhoffBopper, "bop", "Bop"); addLabel(einhoffBopper, "laugh", "Laugh"); }
		else { addLabel(einhoffBopper, "bop0", "Worried 1"); addLabel(einhoffBopper, "bop1", "Worried 2"); addLabel(einhoffBopper, "fried", "Fried"); addLabel(einhoffBopper, "puff", "Puff"); }
		sf = scrollFrom(floor, einhoffBopper.y + einhoffBopper.height - 30); einhoffBopper.scrollFactor.set(sf, sf);
		einhoffBopper.playAnim(stageName == "BkGarage" ? "bop" : "bop0", true);
		bg.push(einhoffBopper);
	}
	if (stageName == "BkGarageSolo") {
		var dummy = makeSprite(790, 490, "bf-dummy");
		dummy.scale.set(0.9, 0.9);
		dummy.updateHitbox();
		sf = scrollFrom(floor, dummy.y + dummy.height - 50); dummy.scrollFactor.set(sf, sf);
		dummy.color = 0xFFF4C8BD;
		chars.push(dummy);
	}

	var lights = [[700, "off"], [-200, "on"]];
	if (stageName != "BkGarageSolo") lights.push([700, "off"]);
	for (l in lights) {
		var light = makeAtlas(l[0], -250, "lights");
		addLabel(light, "on", "On");
		addLabel(light, "off", "Off");
		light.scrollFactor.set(FRONT, FRONT);
		light.playAnim(l[1], true);
		fg.push(light);
	}
	var foregroundBox = makeSprite(-225, 700, "foreground-box");
	foregroundBox.scrollFactor.set(FRONT + 0.15, FRONT + 0.15);
	fg.push(foregroundBox);

	var vignette = makeSprite(0, 0, "vignette");
	overlay.push(vignette);
	if (stageName != "BkGarageSolo") {
		turnOffSprite = makeAtlas(-340, -170, "turn-off");
		turnOffSprite.applyStageMatrix = true;
		turnOffSprite.postStageMatrixApply = true; // FPS Plus' flixel-animate applies it this way
		turnOffSprite.anim.addByTimeline("off", turnOffSprite.anim.getDefaultTimeline(), 24, false);
		turnOffSprite.visible = false;
		overlay.push(turnOffSprite);
	}
	if (stageName != "BkGarageSolo") for (s in bg) bgElements.push(s);
	if (stageName != "BkGarageSolo") for (s in fg) bgElements.push(s);
	if (stageName != "BkGarageSolo") bgElements.push(vignette);

	// layers: background, gf, dad, the dad friend, bf, the dummy, foreground; the overlay over the game, under the HUD
	var gfIndex = game.members.indexOf(gfF.c);
	for (s in bg) game.insert(gfIndex++, s);
	var last = Std.int(Math.max(game.members.indexOf(dadF.c), game.members.indexOf(bf.c))) + 1;
	if (dadFriend != null) last = game.members.indexOf(bf.c); // Daddy Dearest stands behind Boyfriend
	for (s in chars) game.insert(last++, s);
	if (dadFriend != null) last++; // past bf
	if (songId == "launch-sequence-r") { // the script takes both out and adds the hidden one, then the player, after the stage's
		game.remove(dadF.c, true); game.remove(bf.c, true);
		last -= 2;
		game.insert(last++, dadF.c); game.insert(last++, bf.c);
	}
	for (s in fg) game.insert(last++, s);
	for (s in overlay) { s.cameras = [camOverlay]; game.add(s); }

	if (stageName == "BkGarageWithDad") {
		friendlyMessageBlack = new FlxSprite().makeGraphic(1, 1, 0xFF000000);
		friendlyMessageBlack.screenCenter();
		friendlyMessageBlack.scale.set(1300, 1300);
		friendlyMessageBlack.visible = false;
		friendlyMessage = new FlxSprite().loadGraphic(image("friendly-message"));
		friendlyMessage.antialiasing = true;
		friendlyMessage.screenCenter();
		friendlyMessage.visible = false;
		for (s in [friendlyMessageBlack, friendlyMessage]) { s.cameras = [game.camHUD]; game.add(s); }
	}
}

function bopperDone(s):Bool return s.isAnimFinished();

function stageBeat(curBeat:Int) {
	if (stageName == "BkGarage") {
		if (einhoffBopper.getAnimName() == "bop" || bopperDone(einhoffBopper)) einhoffBopper.playAnim("bop", true);
		if (dadBopper.getAnimName() == "bop" || bopperDone(dadBopper)) dadBopper.playAnim("bop", true);
	} else if (stageName == "BkGarageWithDad") {
		var anim = einhoffBopper.getAnimName();
		if (anim == "bop0" || anim == "bop1") einhoffBopper.playAnim(curBeat % 2 == 0 ? "bop0" : "bop1", true);
		var f = dadFriend;
		if (curBeat % 2 == 0 && f.canAutoAnim && f.holdTimer == 0 && !f.isSinging && !notesInRange(playerLine)
			&& (f.curAnim.indexOf("sing") >= 0 || f.def.idle.indexOf(f.curAnim) >= 0 || f.timeInAnim > 1 / 24)) dance(f);
	}
}

function countdownBeat(tick:Int) stageBeat(tick);

function stageUpdate(elapsed:Float) {
	if (dadFriend != null) {
		var f = dadFriend;
		if (f.holdTimer > Conductor.stepCrochet / 1000 * f.def.release && !keyHeld() && f.canAutoAnim && !notesInRange(playerLine) && f.isSinging) { dance(f); f.lockout = true; }
	}
}

function stagePostUpdate() for (p in skews) updateSkew(p);

function stageNoteMiss(note) {
	if (stageName == "BkGarage" && dadBopper.getAnimName() == "bop") dadBopper.playAnim("laugh", true);
}

public function stageEvent(prefix:String, a:Array<String>) {
	switch (prefix) {
		case "garage-gameoverFakeout":
			for (e in bgElements) e.visible = false;
			gfF.c.visible = false;
			bf.c.color = 0xFFFFFFFF;
			var frame = dadF.c.animation.curAnim == null ? 0 : dadF.c.animation.curAnim.curFrame;
			playAnim(dadF, dadF.curAnim, true, false, frame);
		case "garage-turnOff": turnOffSprite.playAnim("off", true); turnOffSprite.visible = true;
		case "garage-forceLaugh": einhoffBopper.playAnim("laugh", true); dadBopper.playAnim("laugh", true);
		case "garage-einhoffFried": einhoffBopper.playAnim("fried", true);
		case "garage-einhoffPuff": einhoffBopper.playAnim("puff", true);
		case "garage-showMessage": friendlyMessage.visible = friendlyMessageBlack.visible = true;
		case "garage-hideMessage": friendlyMessage.visible = friendlyMessageBlack.visible = false;
		case "dadFriend-toggleAnimLock": dadFriend.canAutoAnim = !dadFriend.canAutoAnim;
		case "dadFriend-playAnim": playAnim(dadFriend, a[0], true);
		default: trace("fpsplus: no event " + prefix);
	}
}

// for the cutscenes
public function fpsChar(who:String) return charFor(who);
public function fpsPlayAnim(who:String, anim:String, force:Bool) playAnim(charFor(who), anim, force);
public function getCamOverlay() return camOverlay;
public function getCam() return cam;
public function isInstantStart() return instantStart;
