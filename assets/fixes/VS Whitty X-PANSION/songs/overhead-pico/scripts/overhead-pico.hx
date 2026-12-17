// the mod's scripts/songs/overhead-pico.hxc (OverheadPicoMixSong): the arrows coming in one pair at a time, Whitty's
// and Pico's idle changes, the rage meter, Pico's fourth-wall break, the gunfight, the middlescroll bits (the mod's
// "modchart"), and in Story Mode the talk before the song and the ending that turns the alley into Ballistic's,
// then the demo's credits video.
// MegaMix LAN: the middlescroll is only for whoever plays Pico's line (the user asked); Whitty's player, and anyone
// watching, keep the normal layout.
import flixel.group.FlxSpriteGroup;
import flixel.addons.text.FlxTypeText;
import flixel.math.FlxRect;
import openfl.utils.Assets;
import funkin.game.cutscenes.VideoCutscene;
import backend.Lan;

var game = PlayState.instance;
var camTop:FlxCamera; // the mod's camCutscene: above the HUD

var thefunnyeffect:FunkinSprite;
var cameraDarken:FlxSprite;
var fourthWall:FunkinSprite;
var diagonalStage:FunkinSprite;
var picoGunfight:FunkinSprite;
var rageMeterGroup:FlxSpriteGroup;
var rageMeterHearts:FunkinSprite;
var rageMeter:FunkinSprite;
var rageMeterFull:FunkinSprite;
var newMeterVisibility = false;
var oldMeterVisibility = false;
var dadX:Null<Float> = null;
var gfX:Null<Float> = null;

// --- the middlescroll ---
var modchart = false; // whether this game moves the strums
var modUsed = false;
var baseScale:Array<Float> = [0.7, 0.7];
var lineX:Array<Float> = [0, 0]; // each line's left end, before the middlescroll
var space:Array<Float> = [112, 112]; // between two arrows
var pMid = {x: 0.0}; // the middle of Pico's line
var pMul = {x: 1.0, y: 1.0};
var oMul = {x: 1.0, y: 1.0};

var hasPlayedCutscene = false;
var hasPlayedEndCutscene = false;
var ready = false;
var pending = false;

function atlas(x:Float, y:Float, path:String, anims:Array<Dynamic>):FunkinSprite {
	var s = new FunkinSprite(x, y);
	s.loadSprite(Paths.image(path, null, true)); // true: an atlas folder
	s.applyStageMatrix = false; // as the port's atlas characters: placed as V-Slice places them
	for (a in anims) s.anim.addByFrameLabel(a[0], a[0], 24, a[1] == true);
	s.antialiasing = true;
	return s;
}
function sparrow(x:Float, y:Float, path:String, anim:String, prefix:String, fps:Int, loop:Bool):FunkinSprite {
	var s = new FunkinSprite(x, y);
	s.frames = Paths.getFrames(path);
	s.animation.addByPrefix(anim, prefix, fps, loop);
	s.animation.play(anim);
	s.antialiasing = true;
	return s;
}
function image(x:Float, y:Float, path:String):FunkinSprite {
	var s = new FunkinSprite(x, y, Paths.image(path));
	s.antialiasing = true;
	return s;
}
// the mod's zIndex: in Codename the stage is the PlayState's own list, so put things next to what they sit by
function addAfter(obj, ref) { var i = game.members.indexOf(ref); if (i < 0) game.add(obj); else game.insert(i + 1, obj); return obj; }
function addBefore(obj, ref) { var i = game.members.indexOf(ref); if (i < 0) game.add(obj); else game.insert(i, obj); return obj; }
function onTop(obj) { obj.cameras = [camTop]; game.add(obj); return obj; }
function prop(name:String) return stage.getSprite(name);
function sound(path:String, ?volume:Float = 1) return FlxG.sound.play(Paths.sound(path), volume);
function stepSecs(n:Float) return Conductor.stepCrochet * n / 1000;

function postCreate() {
	camTop = new FlxCamera();
	camTop.bgColor = 0;
	FlxG.cameras.add(camTop, false);

	// Pico's sheet is a sparrow one, so songs/whitty.hx leaves this on; his atlas animations (the mod's) need it off,
	// or the cutscene ones draw far off screen
	boyfriend.applyStageMatrix = false;
	modchart = !strumLines.members[1].cpu; // whoever plays Pico's line: solo, or LAN; not opponent mode or Whitty's LAN player
	game.comboGroup.x -= 430; // comboPopUps.offsets [-430, 0]

	setupRageMeter(); // under cameraDarken and fourthWall (zIndex 0, 2, 3)
	cameraDarken = new FlxSprite(-100, -100).makeGraphic(FlxG.width * 2, FlxG.height * 2, 0xFF000000);
	cameraDarken.alpha = 0;
	onTop(cameraDarken);
	fourthWall = atlas(0, 0, "characters/pico-whitty/PicoFourthWall", [["nahMyTurn", false]]);
	fourthWall.scale.set(0.7, 0.7);
	fourthWall.screenCenter();
	fourthWall.alpha = 0;
	onTop(fourthWall);
	fourthWall.animation.finishCallback = function(name) {
		if (name != "nahMyTurn") return;
		fourthWall.alpha = 0;
		boyfriend.visible = true;
		boyfriend.playAnim("cheese", true, "LOCK");
		FlxTween.tween(cameraDarken, {alpha: 0}, 0.2);
	};

	diagonalStage = image(110, -20, "whitty/erect/diagonalStage");
	diagonalStage.visible = false;
	addBefore(diagonalStage, gf); // zIndex 48
	picoGunfight = atlas(550, 230, "characters/pico-whitty/PicoGunfight", [["picoGunfightWrestle", false], ["picoGunfightIdle", true], ["picoGunfightRecoil", false], ["picoGunfightCalm", false]]);
	picoGunfight.visible = false;
	addAfter(picoGunfight, dad); // zIndex 80
	picoGunfight.animation.finishCallback = function(name) if (name == "picoGunfightRecoil") picoGunfight.animation.play("picoGunfightIdle");
	if (Options.gameplayShaders) fourthWall.shader = picoGunfight.shader = boyfriend.shader; // the same colours as Pico's

	thefunnyeffect = sparrow(0, 0, "whitty/thefunnyeffect", "RoaringKnightAhOverlay", "RoaringKnightAhOverlay", 12, true);
	thefunnyeffect.cameras = [camHUD];
	thefunnyeffect.setGraphicSize(FlxG.width, FlxG.height);
	thefunnyeffect.updateHitbox();
	thefunnyeffect.alpha = 0;
	thefunnyeffect.blend = 9; // multiply
	game.add(thefunnyeffect);

	// the arrows come in two at a time, from beat 12
	if (!PlayState.chartingMode) for (i in 0...2) for (s in strumLines.members[i].members) s.visible = false;

	ready = true;
	if (pending) new FlxTimer().start(0.001, function(_) whittyCutIntro()); // after the other scripts have placed the characters
}

function setupRageMeter() {
	rageMeterGroup = new FlxSpriteGroup();
	rageMeterHearts = atlas(0, 0, "whitty/erect/rageMeter/rageHearts", [["normalBeat", true], ["angryBeat", true], ["ooooImEVILandKeepingTheBarInThisOne", false], ["evilLoop", true]]);
	rageMeterHearts.scale.set(0.85, 0.85);
	rageMeterHearts.updateHitbox();
	rageMeterHearts.y = (FlxG.height - rageMeterHearts.height) / 2;
	rageMeterHearts.x -= 70;
	rageMeterHearts.y -= 65;
	rageMeterHearts.animation.play("normalBeat");
	rageMeterHearts.animation.finishCallback = function(name) if (name == "ooooImEVILandKeepingTheBarInThisOne") rageMeterHearts.animation.play("evilLoop");
	rageMeter = image(0, 0, "whitty/erect/rageMeter/rageMeter");
	rageMeter.scale.set(0.85, 0.85);
	rageMeter.updateHitbox();
	rageMeter.y = (FlxG.height - rageMeter.height) / 2;
	rageMeter.y += 60;
	rageMeterFull = image(0, 0, "whitty/erect/rageMeter/redStuff");
	rageMeterFull.scale.set(0.85, 0.85);
	rageMeterFull.updateHitbox();
	rageMeterFull.y = rageMeter.y;
	rageMeterFull.clipRect = FlxRect.get(0, rageMeterFull.height, rageMeterFull.width * 2, rageMeterFull.height * 2);
	// zIndex: meter 1, red 2, hearts 3
	rageMeterGroup.add(rageMeter);
	rageMeterGroup.add(rageMeterFull);
	rageMeterGroup.add(rageMeterHearts);
	rageMeterGroup.x = -rageMeter.width - 50;
	onTop(rageMeterGroup);
}

function setRageMeter(changeValue:Bool, newValue:Float, changeTime:Float, meterVisible:Bool, easeFill) {
	if (changeValue) {
		FlxTween.cancelTweensOf(rageMeterFull.clipRect);
		FlxTween.tween(rageMeterFull.clipRect, {y: rageMeterFull.height * (newValue / 100)}, changeTime, {ease: easeFill});
	}
	newMeterVisibility = meterVisible;
	if (newMeterVisibility != oldMeterVisibility) {
		FlxTween.cancelTweensOf(rageMeterGroup);
		if (newMeterVisibility) FlxTween.tween(rageMeterGroup, {x: rageMeter.width - 60}, 1.5, {ease: FlxEase.expoOut});
		else FlxTween.tween(rageMeterGroup, {x: -rageMeter.width - 60}, 1.5, {ease: FlxEase.expoIn});
	}
	oldMeterVisibility = newMeterVisibility;
}

function beatHit(curBeat:Int) {
	if ((curBeat > 176 && curBeat < 240) || (curBeat > 304 && curBeat < 368)) for (c in [dad, boyfriend]) {
		var idle = "idle" + c.idleSuffix;
		if (c.getAnimName() == idle) c.playAnim(idle, true, "DANCE");
	}
	if (curBeat % 2 == 0 && curBeat > 239 && curBeat < 256) {
		thefunnyeffect.alpha = 0.6;
		FlxTween.tween(thefunnyeffect, {alpha: 0.2}, 0.5, {ease: FlxEase.cubeIn});
	}
	var show = switch (curBeat) { case 12: [0, 0, 1]; case 13: [0, 2, 3]; case 14: [1, 0, 1]; case 15: [1, 2, 3]; default: null; };
	if (show != null) for (i in 1...3) { var s = strumLines.members[show[0]].members[show[i]]; if (s != null) s.visible = true; }
}

function stepHit(curStep:Int) {
	if (modchart) modChartStepHit(curStep);
	switch (curStep) {
		case 342, 398, 543, 598: dad.idleSuffix = "-alt";
		case 369, 433, 569, 639: dad.idleSuffix = "";
		case 819, 1311: dad.idleSuffix = "-pissed";
		case 966: dad.idleSuffix = "-gunfight";
	}
	switch (curStep) {
		case 335, 473, 597, 1360: boyfriend.idleSuffix = "-alt";
		case 408, 529, 657, 1520: boyfriend.idleSuffix = "";
	}
	switch (curStep) {
		case 332: setRageMeter(true, 80, 1, true, FlxEase.cubeOut);
		case 368: setRageMeter(true, 90, 1.5, false, FlxEase.cubeInOut);
		case 394: setRageMeter(true, 60, 1, true, FlxEase.expoOut);
		case 432: setRageMeter(true, 80, 1.5, false, FlxEase.cubeInOut);
		case 470: setRageMeter(true, 70, 3, true, FlxEase.cubeInOut);
		case 502, 631: setRageMeter(false, 70, 3, false, FlxEase.cubeInOut);
		case 540, 594: setRageMeter(true, 60, 1, true, FlxEase.cubeInOut);
		case 567: setRageMeter(true, 70, 1.5, false, FlxEase.cubeInOut);
		case 814:
			fourthWall.alpha = 1;
			fourthWall.animation.play("nahMyTurn", true);
			boyfriend.visible = false;
			FlxTween.tween(cameraDarken, {alpha: 0.3}, 0.2);
			setRageMeter(true, 40, 1.5, true, FlxEase.expoOut);
		case 847: setRageMeter(true, 0, 7.8, true, FlxEase.sineInOut);
		case 940:
			sound("whitty/whittyTweak", 0.6);
			rageMeterHearts.animation.play("angryBeat");
		case 952:
			if (dadX == null) dadX = dad.x;
			FlxTween.cancelTweensOf(dad, ["x"]);
			FlxTween.tween(dad, {x: dadX + 300}, stepSecs(8), {ease: FlxEase.cubeOut});
		case 956:
			if (gfX == null) gfX = gf.x;
			FlxTween.cancelTweensOf(dad, ["x"]); // as the mod: Whitty stops where he is
			FlxTween.tween(gf, {x: gfX + 50}, 0.5, {ease: FlxEase.expoIn});
		case 962:
			diagonalStage.visible = picoGunfight.visible = thefunnyeffect.visible = true;
			picoGunfight.animation.play("picoGunfightWrestle", true);
			dad.visible = boyfriend.visible = false;
			for (p in ["lampLight", "fastCar", "bottle"]) prop(p).visible = false;
			gf.color = 0xFFA3A3A3;
		case 1024:
			sound("whitty/picoGunFire", 0.3);
			camGame.flash(0x30FFFFFF, 1);
			picoGunfight.animation.play("picoGunfightRecoil", true);
			dad.playAnim("recoil-gunfight", false, "LOCK");
			dad.visible = true;
			FlxTween.tween(thefunnyeffect, {alpha: 0}, 0.5, {ease: FlxEase.cubeIn});
			rageMeterHearts.animation.play("normalBeat");
			setRageMeter(true, 30, 1.5, true, FlxEase.expoOut);
		case 1041: setRageMeter(true, 50, 4, true, FlxEase.sineInOut);
		case 1078:
			picoGunfight.animation.play("picoGunfightCalm", true);
			setRageMeter(false, 50, 4, false, FlxEase.sineInOut);
		case 1088:
			if (dadX == null) dadX = dad.x;
			if (gfX == null) gfX = gf.x;
			FlxTween.cancelTweensOf(dad, ["x"]);
			FlxTween.tween(dad, {x: dadX}, 1, {ease: FlxEase.expoOut});
			diagonalStage.visible = picoGunfight.visible = false;
			boyfriend.visible = true;
			boyfriend.playAnim("train", false, "LOCK");
			for (p in ["lampLight", "fastCar", "bottle"]) prop(p).visible = true;
			FlxTween.tween(gf, {x: gfX}, 1, {ease: FlxEase.expoOut});
			gf.color = 0xFFFFFFFF;
			thefunnyeffect.visible = false;
			dad.idleSuffix = "-cool";
		case 1308: setRageMeter(true, 0, 12, true, FlxEase.sineInOut);
		case 1452: rageMeterHearts.animation.play("angryBeat");
		case 1512:
			rageMeterHearts.animation.play("ooooImEVILandKeepingTheBarInThisOne");
			rageMeter.visible = rageMeterFull.visible = false;
			sound("whitty/whittyStabbed", 0.6);
			thefunnyeffect.visible = true;
			thefunnyeffect.alpha = 0.8;
			FlxTween.tween(thefunnyeffect, {alpha: 0.5}, 0.5, {ease: FlxEase.cubeIn});
	}
}

// the mod's ModChartStrumline: Pico's arrows jump to the middle with a squash, Whitty's shrink. As there, a line's
// scale also spreads or packs its arrows: Whitty's from their left end, Pico's from their middle (from the left, at
// 1.3 his right arrow would leave the screen here).
function toMiddle() {
	if (!modUsed) {
		modUsed = true;
		for (i in 0...2) {
			var line = strumLines.members[i];
			baseScale[i] = line.members[0].scale.x;
			lineX[i] = line.members[0].x;
			space[i] = line.members[1].x - line.members[0].x;
		}
		pMid.x = lineX[1] + space[1] * 2;
	}
	var s = stepSecs(1);
	FlxTween.cancelTweensOf(pMid);
	FlxTween.tween(pMid, {x: FlxG.width / 2}, s * 4, {ease: FlxEase.bounceOut});
	scaleTo(pMul, 1.25, 0.75, s * 2, FlxEase.linear, function() scaleTo(pMul, 0.75, 1.25, s, FlxEase.linear, function() scaleTo(pMul, 1, 1, s, FlxEase.bounceOut)));
	scaleTo(oMul, 0.75, 0.75, s * 4, FlxEase.bounceOut);
}
function backFromMiddle() {
	var s = stepSecs(1);
	FlxTween.cancelTweensOf(pMid);
	FlxTween.tween(pMid, {x: lineX[1] + space[1] * 2}, s * 8, {ease: FlxEase.expoOut});
	scaleTo(oMul, 1, 1, s * 8, FlxEase.expoOut);
}
function scaleTo(mul, x:Float, y:Float, duration:Float, ease, ?then) {
	FlxTween.cancelTweensOf(mul);
	FlxTween.tween(mul, {x: x, y: y}, duration, {ease: ease, onComplete: then == null ? null : function(_) then()});
}
function modChartStepHit(step:Int) {
	var s = stepSecs(1);
	switch (step) {
		case 330, 472, 542, 596: toMiddle();
		case 384, 512, 564, 640: backFromMiddle();
		case 394: scaleTo(pMul, 1.15, 1.15, s * 2, FlxEase.expoOut); scaleTo(oMul, 0.85, 0.85, s * 2, FlxEase.expoOut);
		case 396: scaleTo(pMul, 1.3, 1.3, s * 4, FlxEase.elasticOut); scaleTo(oMul, 0.7, 0.7, s * 4, FlxEase.elasticOut);
		case 400: scaleTo(pMul, 1, 1, s * 8, FlxEase.expoOut); scaleTo(oMul, 1, 1, s * 8, FlxEase.expoOut);
	}
}
function placeLine(line, left:Float, gap:Float, mul, base:Float, ?mid:Null<Float>) {
	for (i in 0...line.members.length) {
		var s = line.members[i];
		s.x = mid == null ? left + gap * i * mul.x : mid - gap / 2 + (i - 1.5) * gap * mul.x;
		s.scale.set(base * mul.x, base * mul.y);
	}
	line.notes.forEachAlive(function(n) {
		n.scale.x = base * mul.x;
		if (!n.isSustainNote) n.scale.y = base * mul.y; // a hold's height is its length
	});
}

// before the notes follow their arrows this frame
function update(elapsed:Float) {
	if (!modUsed) return;
	placeLine(strumLines.members[0], lineX[0], space[0], oMul, baseScale[0]);
	placeLine(strumLines.members[1], 0, space[1], pMul, baseScale[1], pMid.x);
}

function destroy() {
	if (camTop != null && FlxG.cameras.list.contains(camTop)) FlxG.cameras.remove(camTop, true);
}

// ---------------- Story Mode: before the song ----------------

var conversation;
var fakeWhitty:FunkinSprite;
var motherTrucker:FunkinSprite;
var darkness:FunkinSprite;
var waterScreenSplash:FunkinSprite;
var tensionAlt:FlxSound;

function onStartCountdown(e) {
	if (!game.playCutscenes || hasPlayedCutscene) return;
	hasPlayedCutscene = true;
	e.cancel();
	if (ready) whittyCutIntro(); else pending = true;
}

function cutCam(zoom:Float, durZoom:Float, onPlayer:Bool, ox:Float, oy:Float, durCam:Float, easeZoom, easeCam) {
	var p = charFocus(onPlayer ? 0 : 1);
	tweenCameraTo(p.x + ox, p.y + oy, durCam, easeCam);
	tweenZoomTo(zoom, durZoom, easeZoom);
}

function endIntro(skipped:Bool) {
	new FlxTimer().start(0.5, function(_) {
		dad.visible = true;
		fakeWhitty.alpha = 0;
		dad.playAnim("idle", true);
		if (skipped) for (p in ["lampLight", "floorLight"]) { prop(p).alpha = 0; prop(p).visible = true; }
		game.inCutscene = false;
		game.startCountdown();
		FlxTween.tween(camHUD, {alpha: 1}, 1);
	});
	new FlxTimer().start(1, function(_) {
		if (tensionAlt != null) tensionAlt.stop();
		conversation.destroy();
		for (o in [fakeWhitty, darkness, motherTrucker, waterScreenSplash]) { game.remove(o, true); o.destroy(); }
	});
}

function setupConversation() {
	fakeWhitty = atlas(dad.x - 694, dad.y - 37, "characters/whitty/whittyOverheadPicoCutscene", [["whosThisBonusWeekend", false], ["wetty", true], ["boiIfYouDontShutYoAssUp", false], ["snapToIdle", false]]);
	for (a in [["isThisGoldenAgeSimpsonsBecause", "imAboutToChokeAChild"], ["WhittyTalk-WTF", "whatTheFUCKtalk"], ["WhittyTalk-reallyPissed", "reallyPissedTalk"], ["WhittyTalk-whatever", "whateverTalk"], ["WhittyTalk-fuckyou", "whateverFuckYouTalk"]])
		fakeWhitty.anim.addByFrameLabel(a[0], a[1], 24, false);
	fakeWhitty.shader = dad.shader;
	addAfter(fakeWhitty, dad);
	fakeWhitty.animation.finishCallback = function(name) if (name == "whosThisBonusWeekend") fakeWhitty.animation.play("wetty");
	dad.visible = false;
	motherTrucker = image(-2000, 650, "whitty/erect/twoTrucksHavingSex");
	addAfter(motherTrucker, prop("lampLight")); // zIndex 111
	darkness = image(0, 0, "whitty/erect/darkness");
	darkness.setGraphicSize(FlxG.width, FlxG.height);
	darkness.updateHitbox();
	darkness.alpha = 0.001;
	onTop(darkness);
	waterScreenSplash = image(0, 0, "whitty/erect/waterScreenSplash");
	waterScreenSplash.alpha = 0.001;
	waterScreenSplash.blend = 9; // multiply
	waterScreenSplash.scale.set(0.8, 0.8);
	waterScreenSplash.setPosition(-200, -200);
	onTop(waterScreenSplash);
	prop("lampLight").visible = prop("floorLight").visible = false;

	conversation = newConversation("overhead-pico", fakeWhitty, true);
	conversation.playerBopping = false;
	var c = conversation;
	var expo = FlxEase.expoOut;
	c.setEntry([
		1 => function() runSequence([
			{time: 0, callback: function() { c.playPlayerBubbleAnim("SpeechClose"); boyfriend.playAnim("picoOverheadReload", true, "LOCK"); }},
			{time: 0.4, callback: function() {
				sound("cutscene/overhead/pico/picoClipFall");
				darkness.alpha = 0.5;
				FlxTween.tween(darkness, {alpha: 0.2}, 0.8);
			}},
			{time: 1.35, callback: function() { darkness.alpha = 0.7; FlxTween.tween(darkness, {alpha: 0}, 1); }},
			{time: 2.2, callback: function() c.playPlayerBubbleAnim("SpeechOpen")},
			{time: 2.5, callback: function() { cutCam(0.8, 3, true, -100, 0, 3, expo, expo); c.playPlayerBubbleAnim("SpeechBubble"); c.playNextDialogue(); }}
		]),
		2 => function() runSequence([
			{time: 0, callback: function() {
				cutCam(0.5, 2, false, 200, 0, 2, expo, expo);
				c.playPlayerBubbleAnim("SpeechClose");
				fakeWhitty.animation.play("boiIfYouDontShutYoAssUp");
				sound("cutscene/overhead/pico/whittyShakeOff");
			}},
			{time: 0.68, callback: function() {
				cutCam(0.75, 0.7, false, 0, 0, 0.7, FlxEase.elasticOut, FlxEase.elasticOut);
				for (p in ["lampLight", "floorLight"]) { prop(p).alpha = 0; prop(p).visible = true; }
			}},
			{time: 0.8, callback: function() c.playOpponentBubbleAnim("PissedOpen")},
			{time: 1, callback: function() {
				c.playMusic("whitty/talkingSmackTension", "shared", 0.6);
				c.playOpponentBubbleAnim("PissedBubble");
				c.playNextDialogue();
				gf.dance();
			}}
		]),
		13 => function() runSequence([
			{time: 0, callback: function() {
				c.playOpponentBubbleAnim("PissedClose");
				boyfriend.playAnim("picoCocking", true, "LOCK");
				sound("cutscene/overhead/pico/picoClipReload");
				cutCam(0.7, 1.5, true, 0, 0, 1.5, expo, expo);
			}},
			{time: 0.45, callback: function() {
				c.opponentTextPos.add(920 - c.opponentBubble.x, 100 - c.opponentBubble.y);
				c.opponentBubble.setPosition(920, 100);
				cutCam(0.95, 0, true, 100, 0, 0, FlxEase.expoIn, FlxEase.expoIn);
				darkness.alpha = 1;
				FlxTween.tween(darkness, {alpha: 0}, 1);
				camGame.angle = -5;
				FlxTween.tween(camGame, {angle: 0}, 3, {ease: expo});
			}},
			{time: 0.46, callback: function() cutCam(0.8, 3, true, -100, 0, 3, expo, expo)},
			{time: 1, callback: function() c.playPlayerBubbleAnim("SpeechOpen")},
			{time: 1.2, callback: function() { c.playPlayerBubbleAnim("SpeechBubble"); c.playNextDialogue(); }}
		]),
		14 => function() runSequence([
			{time: 0, callback: function() { cutCam(0.8, 3, true, -120, 0, 3, expo, expo); boyfriend.playAnim("picoCockToTalk", true, "LOCK"); }},
			{time: 0.3, callback: function() c.playNextDialogue()}
		]),
		15 => function() runSequence([
			{time: 0, callback: function() { cutCam(0.75, 3, false, 100, 0, 3, expo, expo); c.playPlayerBubbleAnim("SpeechClose"); c.playOpponentBubbleAnim("SpeechOpen"); }},
			{time: 0.2, callback: function() { c.playOpponentBubbleAnim("SpeechBubble"); c.playNextDialogue(); }}
		]),
		17 => function() runSequence([
			{time: 0, callback: function() { cutCam(0.8, 3, true, -100, 0, 3, expo, expo); c.playOpponentBubbleAnim("SpeechClose"); c.playPlayerBubbleAnim("SpeechOpen"); }},
			{time: 0.2, callback: function() c.playNextDialogue()}
		]),
		20 => function() {
			c.playPlayerBubbleAnim("SpeechClose");
			cutCam(0.75, 3, false, 200, 0, 3, expo, expo);
			runSequence([
				{time: 5 / 24, callback: function() c.playOpponentBubbleAnim("SpeechOpen")},
				{time: 10 / 24, callback: function() { c.playOpponentBubbleAnim("SpeechBubble"); c.playNextDialogue(); c.allowFastForwarding = false; }},
				{time: 1, callback: function() c.playPlayerBubbleAnim("SpeechOpen")},
				{time: 1.2, callback: function() { cutCam(0.8, 3, true, -100, 0, 3, expo, expo); c.playNextDialogue(); c.playPlayerBubbleAnim("SpeechBubble"); }}
			]);
		},
		21 => function() runSequence([
			{time: 0, callback: function() {
				c.allowFastForwarding = true;
				c.playPlayerBubbleAnim("SpeechClose");
				c.playOpponentBubbleAnim("SpeechClose");
				fakeWhitty.animation.play("isThisGoldenAgeSimpsonsBecause");
				if (c.music != null) FlxTween.tween(c.music, {pitch: 2}, 0.75);
				FlxTween.tween(darkness, {alpha: 0.5}, 0.8);
				sound("cutscene/overhead/pico/whittyPiss");
				cutCam(0.9, 3, false, 0, 0, 3, expo, expo);
			}},
			{time: 0.8, callback: function() {
				darkness.alpha = 1;
				FlxTween.tween(darkness, {alpha: 0.5}, 1);
				if (c.music != null) { c.music.pitch = 1; c.music.volume = 0; }
				tensionAlt = FlxG.sound.load(Paths.music("whitty/tensionAlt"), 1, true);
				tensionAlt.play();
				setRageMeter(true, 45, 1.5, true, FlxEase.cubeOut);
				cutCam(1, 1, false, -100, 0, 1, FlxEase.elasticOut, FlxEase.elasticOut);
			}},
			{time: 1.5, callback: function() { darkness.alpha = 0.7; FlxTween.tween(darkness, {alpha: 0.2}, 1); }},
			{time: 2.3, callback: function() sound("cutscene/overhead/pico/whittyHuh")},
			{time: 3.5, callback: function() sound("cutscene/overhead/pico/whittyCalm")},
			{time: 3.925, callback: function() setRageMeter(true, 100, 2, true, FlxEase.cubeInOut)},
			{time: 4.2, callback: function() { cutCam(0.75, 2, false, 0, 0, 2, FlxEase.cubeInOut, FlxEase.cubeInOut); FlxTween.tween(darkness, {alpha: 0}, 2); }},
			{time: 4.8, callback: function() setRageMeter(false, 100, 2, false, FlxEase.cubeInOut)},
			{time: 6, callback: function() c.playOpponentBubbleAnim("SpeechOpen")},
			{time: 6.2, callback: function() { c.playOpponentBubbleAnim("SpeechBubble"); c.playNextDialogue(); }}
		]),
		22 => function() runSequence([
			{time: 0, callback: function() { cutCam(0.8, 3, true, -100, 0, 3, expo, expo); c.playOpponentBubbleAnim("SpeechClose"); c.playPlayerBubbleAnim("SpeechOpen"); }},
			{time: 0.2, callback: function() c.playNextDialogue()}
		]),
		23 => function() runSequence([
			{time: 0, callback: function() { cutCam(0.75, 3, false, 100, 0, 3, expo, expo); c.playPlayerBubbleAnim("SpeechClose"); c.playOpponentBubbleAnim("SpeechOpen"); }},
			{time: 0.2, callback: function() { c.playOpponentBubbleAnim("SpeechBubble"); c.playNextDialogue(); }}
		]),
		24 => function() {
			c.dialogueAvailable = false;
			c.hideDialogueStuff();
			fakeWhitty.animation.play("snapToIdle");
			boyfriend.playAnim("picoSwagToIdle", true, "LOCK");
			c.playOpponentBubbleAnim("SpeechClose");
			if (tensionAlt != null) tensionAlt.fadeOut(1, 0);
			cutCam(0.6, 3, false, 0, 0, 3, expo, expo);
			endIntro(false);
		}
	]);
	c.onDialogueSkip = function() {
		c.hideDialogueStuff();
		if (tensionAlt != null) tensionAlt.fadeOut(0.5, 0);
		if (c.music != null) c.music.fadeOut(0.5, 0);
		cutCam(stageZoom, 3, false, 0, 0, 3, expo, expo);
		endIntro(true);
	};
}

function whittyCutIntro() {
	game.inCutscene = true;
	setupConversation();
	var p = charFocus(2);
	tweenCameraTo(p.x, p.y - 90, 0, null);
	tweenZoomTo(stageZoom, 0, null);
	camHUD.alpha = 0;
	runSequence([
		{time: 0, callback: function() {
			fakeWhitty.animation.play("whosThisBonusWeekend", true);
			gf.playAnim("neneSplashBlock", true, "LOCK");
			boyfriend.playAnim("picoSplashBlock", true, "LOCK");
			sound("cutscene/overhead/pico/YOUSTINK");
		}},
		{time: 2.7, callback: function() FlxTween.tween(motherTrucker, {x: 4000}, 0.4)},
		{time: 2.85, callback: function() FlxTween.tween(waterScreenSplash, {alpha: 0.5}, 0.3, {ease: FlxEase.expoOut})},
		{time: 4, callback: function() FlxTween.tween(waterScreenSplash, {alpha: 0}, 2)},
		{time: 5.5, callback: function() conversation.playPlayerBubbleAnim("SpeechOpen")},
		{time: 5.7, callback: function() {
			cutCam(0.8, 3, true, -100, 0, 3, FlxEase.expoOut, FlxEase.expoOut);
			conversation.playPlayerBubbleAnim("SpeechBubble");
			conversation.start();
		}}
	]);
}

// ---------------- Story Mode: after the song ----------------

function onSongEnd(e) {
	if (!game.playCutscenes || hasPlayedEndCutscene) return;
	hasPlayedEndCutscene = true;
	e.cancel();
	game.canPause = false;
	game.vocals.stop();
	for (l in strumLines.members) l.vocals.stop();
	whittyBallisticCutscene();
}

function colorShader(b:Float, h:Float, c:Float, s:Float) return Options.gameplayShaders ? stage.stageScript.call("adjustColor", [b, h, c, s]) : null;

function whittyBallisticCutscene() {
	game.inCutscene = true;
	var bf = boyfriend;
	// whittyEndCutsceneProps
	if (gf.getAnimName() == null || gf.getAnimName().indexOf("dance") == -1) gf.dance();
	if (dad.getAnimName() != "stabbed") dad.playAnim("stabbed", true, "LOCK"); else dad.lastAnimContext = "LOCK"; // still stabbing when the song ends: hold it (with the knife) instead of going back to idle
	FlxTween.cancelTweensOf(camHUD);
	FlxTween.tween(camHUD, {alpha: 0}, 0.5);
	setRageMeter(false, 0, 0, false, null);
	var stabbedPico = atlas(bf.x - 340, bf.y - 98, "characters/pico-whitty/picoOverheadEnding", [["picoCut", false]]);
	stabbedPico.animation.play("picoCut");
	stabbedPico.shader = bf.shader;
	addAfter(stabbedPico, bf);
	bf.visible = false;
	var pissedWhitty = atlas(dad.x - 155, dad.y, "characters/whitty/whittyPicoOverheadEnding", [["whittyCut", false]]);
	pissedWhitty.animation.play("whittyCut");
	pissedWhitty.shader = dad.shader;
	pissedWhitty.visible = false;
	addAfter(pissedWhitty, dad);
	var neneDies = atlas(gf.x - 1495, gf.y + 25, "characters/nene-whitty/neneOverheadEnding", [["neneCut", false]]);
	neneDies.animation.play("neneCut");
	neneDies.shader = gf.shader;
	neneDies.visible = false;
	addAfter(neneDies, gf);
	var carLightTween = atlas(-400, 1000, "whitty/erect/carLightTween", [["carLight", false]]);
	carLightTween.blend = 0; // add
	carLightTween.visible = false;
	addAfter(carLightTween, neneDies);
	var bulletOverhead = atlas(1100, 500, "whitty/erect/bulletOverhead", [["bulletOverhead", false]]);
	bulletOverhead.alpha = 0;
	addAfter(bulletOverhead, carLightTween); // zIndex 52
	var wallKnife = image(630, 160, "whitty/erect/wallKnife");
	wallKnife.scale.set(0.8, 0.8);
	wallKnife.alpha = 0;
	addAfter(wallKnife, prop("bg")); // zIndex 41
	var behindWhittyDarkness = new FlxSprite(-3000, -3000).makeGraphic(8000, 8000, 0xFF000000);
	behindWhittyDarkness.alpha = 0.01;
	addAfter(behindWhittyDarkness, bulletOverhead); // zIndex 53
	function fullScreen(path:String) {
		var s = image(0, 0, path);
		s.setGraphicSize(FlxG.width, FlxG.height);
		s.updateHitbox();
		s.alpha = 0;
		s.blend = 3; // difference
		return onTop(s);
	}
	var doomsday = fullScreen("whitty/erect/doomsday");
	var flashback = fullScreen("whitty/erect/flashback");

	var blackScreen = onTop(new FlxSprite(-100, -100).makeGraphic(FlxG.width * 2, FlxG.height * 2, 0xFF000000));
	blackScreen.alpha = 0;
	var endOfDemo = image(0, 0, "whitty/erect/endOfDemo");
	endOfDemo.setPosition(FlxG.width - endOfDemo.width - 15, FlxG.height - endOfDemo.height - 15);
	endOfDemo.alpha = 0;
	onTop(endOfDemo);
	var continued = image(0, 0, "whitty/erect/continued");
	continued.setPosition(FlxG.width - continued.width - 15, FlxG.height - continued.height - 15);
	continued.alpha = 0;
	onTop(continued);
	var fakeBallisticWhitty = atlas(dad.x - 20, dad.y + 70, "characters/whitty/whittyBallisticPicoIntro", [["whittyBallisticPicoStand", true], ["whittyBallisticPicoLighter", false]]);
	fakeBallisticWhitty.animation.play("whittyBallisticPicoStand");
	fakeBallisticWhitty.visible = false;
	addAfter(fakeBallisticWhitty, dad); // zIndex 71
	var djDarnell = atlas(gf.x - 300, gf.y - 600, "characters/darnellSpeakerIntro", [["darnellBallisticIntroSpeaker", false], ["darnellBallisticIntroTransform", false], ["darnellBallisticIntroIdle", true]]);
	djDarnell.animation.finishCallback = function(name) if (name == "darnellBallisticIntroTransform") djDarnell.animation.play("darnellBallisticIntroIdle");
	djDarnell.animation.play("darnellBallisticIntroSpeaker");
	djDarnell.visible = false;
	addAfter(djDarnell, gf); // zIndex 51
	var bombGraphic = atlas(0, 0, "whitty/xplodeTimer/bombGraphic", [["bombIdle", false], ["bombIntro", false], ["bombPanic1", false], ["bombPanic2", false], ["bombExplode", false]]);
	bombGraphic.setPosition(FlxG.width - 200, FlxG.height - bombGraphic.height + 25);
	bombGraphic.alpha = 0;
	// the fuse: a bar that fills from the bottom (FlxBar in the mod)
	var theFuseBar = image(bombGraphic.x + 114, bombGraphic.y - 333, "whitty/xplodeTimer/fuse");
	var fuse = {value: 0.0};
	theFuseBar.clipRect = FlxRect.get(0, theFuseBar.frameHeight, theFuseBar.frameWidth, theFuseBar.frameHeight);
	function setFuse(v:Float) { fuse.value = v; theFuseBar.clipRect.y = theFuseBar.frameHeight * (1 - v / 100); theFuseBar.clipRect = theFuseBar.clipRect; }
	onTop(theFuseBar);
	var fuseBurn = sparrow(0, 0, "whitty/xplodeTimer/fuseBurn", "fuseBurn", "fuseBurn", 24, true);
	fuseBurn.setPosition(theFuseBar.x - 49, theFuseBar.y - 70);
	fuseBurn.alpha = 0;
	onTop(fuseBurn);
	onTop(bombGraphic);
	bf.playAnim("picoBallisticIntroDead", true, "LOCK");
	rageMeterHearts.visible = false;
	var waitAsecondImWhite = onTop(new FlxSprite(-100, -100).makeGraphic(FlxG.width * 2, FlxG.height * 2, 0xFFFFFFFF));
	waitAsecondImWhite.alpha = 0;
	var whitRoute = new FunkinSprite(400, 40);
	whitRoute.frames = Paths.getFrames("whitty/erect/whitRoute");
	whitRoute.animation.addByPrefix("thankYou", "thankYou", 1, true);
	whitRoute.animation.addByPrefix("proceed", "proceed", 24, false);
	whitRoute.animation.play("thankYou");
	whitRoute.alpha = 0;
	onTop(whitRoute);
	// Whitty's louder voice for the last line, typed along unseen
	var whittyText = new FlxTypeText(0, 0, 100, "", 8);
	whittyText.visible = false;
	whittyText.sounds = [];
	for (i in 1...7) {
		var p = Paths.sound("textSound/whittyBallistic/whittyBallistic-" + i);
		if (Assets.exists(p)) whittyText.sounds.push(FlxG.sound.load(p, 0));
	}
	game.add(whittyText);

	var overlay2:FunkinSprite = null;
	var sketch:FunkinSprite = null;
	var imSoOurple:FunkinSprite = null;
	function setBallisticStage() {
		prop("bottle").visible = false;
		for (p in [["sky", "skyErect"], ["city3", "city3"], ["city2", "city2"], ["city1", "city1"], ["city3windows", "city3windows"], ["city2windows", "city2windows"], ["city1windows", "city1windows"], ["bridge", "bridgeErect"], ["lampLight", "lampLight"], ["floorLight", "floorLight"]])
			prop(p[0]).loadGraphic(Paths.image("whitty/erect/ballistic/" + p[1]));
		var bg = prop("bg");
		var fakeBallisticBG = sparrow(-1000, -410, "whitty/erect/ballistic/ballisticAlleyErect", "idle", "mainBGMAINBASE", 24, true);
		addAfter(fakeBallisticBG, bg);
		sketch = sparrow(-1005, -330, "whitty/erect/ballistic/sketchErect", "idle", "sketch", 24, true);
		sketch.blend = 0; // add
		sketch.alpha = 0;
		addAfter(sketch, fakeBallisticBG);
		imSoOurple = image(-1012, -420, "whitty/erect/ballistic/imSoOurple");
		imSoOurple.alpha = 0;
		addAfter(imSoOurple, sketch);
		addAfter(image(-1000, -500, "whitty/erect/ballistic/alleyRim"), imSoOurple);
		// overlay1, 3 and 4 use the overlay blend, which Codename doesn't have
		overlay2 = image(1210, -620, "whitty/erect/ballistic/overlay2");
		overlay2.blend = 9; // multiply
		addAfter(overlay2, prop("lampLight"));
		if (Options.gameplayShaders) {
			var dadColor = colorShader(-27, -8, 33, 10);
			fakeBallisticWhitty.shader = pissedWhitty.shader = dadColor;
			djDarnell.shader = colorShader(3, -15, 10, 14);
		}
	}

	var expo = FlxEase.expoOut;
	conversation = newConversation("ballistic-pico", fakeBallisticWhitty, true);
	var c = conversation;
	c.playerBopping = false;
	c.allowDialogueSkipping = false;
	c.setEntry([
		15 => function() runSequence([
			{time: 0, callback: function() { bf.playAnim("picoBallisticIntroStandUp", true, "LOCK"); sound("cutscene/ballistic/pico/picoStand"); c.playNextDialogue(); }},
			{time: 0.3, callback: function() bf.playAnim("picoBallisticIntroStandIdle1", true, "LOCK")}
		]),
		17 => function() runSequence([
			{time: 0, callback: function() { c.allowFastForwarding = false; c.playNextDialogue(); }},
			{time: 0.8, callback: function() { bf.playAnim("picoBallisticIntroHuh", true, "LOCK"); sound("cutscene/ballistic/pico/picoRemorse"); }}
		]),
		18 => function() runSequence([
			{time: 0, callback: function() { bf.playAnim("picoBallisticIntroThink", true, "LOCK"); sound("cutscene/ballistic/pico/picoShuffle"); c.allowFastForwarding = true; c.playNextDialogue(); }}
		]),
		27 => function() runSequence([
			{time: 0, callback: function() {
				c.playOpponentBubbleAnim("GlitchClose");
				c.allowFastForwarding = false;
				bf.playAnim("picoBallisticIntroAuraFarm", true, "LOCK");
				sound("cutscene/ballistic/pico/picoBallisticSounds");
				cutCam(1, 2.3, true, 120, 90, 2.3, FlxEase.smootherStepInOut, FlxEase.smootherStepInOut);
			}},
			{time: 2.4, callback: function() if (c.music != null) c.music.fadeOut(0.2, 0)},
			{time: 2.5, callback: function() cutCam(1.15, 1, true, 120, 90, 1, expo, expo)},
			{time: 4.7, callback: function() cutCam(0.9, 1, true, 50, 60, 1, expo, expo)},
			{time: 5.7, callback: function() cutCam(1.3, 1.8, true, -330, 100, 1.8, FlxEase.smootherStepInOut, FlxEase.smootherStepInOut)},
			{time: 6.3, callback: function() djDarnell.animation.play("darnellBallisticIntroTransform")},
			{time: 7.2, callback: function() cutCam(0.65, 1.5, true, -330, -90, 1.5, FlxEase.cubeInOut, FlxEase.cubeInOut)},
			{time: 8.2, callback: function() cutCam(0.8, 0.7, true, -330, -60, 0.7, FlxEase.backInOut, FlxEase.backInOut)},
			{time: 8.6, callback: function() camGame.shake(0.01, 0.2)},
			{time: 8.7, callback: function() c.playMusic("whitty/nawww", "shared", 0.8)},
			{time: 9.3, callback: function() cutCam(0.85, 1, true, -330, -60, 1, expo, expo)},
			{time: 10.5, callback: function() cutCam(0.75, 1.5, true, -180, -100, 1.5, FlxEase.backOut, FlxEase.backOut)},
			{time: 11.4, callback: function() cutCam(0.85, 1, true, -100, -10, 1, FlxEase.quartInOut, FlxEase.quartInOut)},
			{time: 11.9, callback: function() cutCam(0.85, 2, true, -100, -10, 2, expo, expo)},
			{time: 12.3, callback: function() c.playPlayerBubbleAnim("SpeechOpen")},
			{time: 12.5, callback: function() { c.playPlayerBubbleAnim("SpeechBubble"); c.playNextDialogue(); }}
		]),
		30 => function() runSequence([
			{time: 0, callback: function() {
				c.playPlayerBubbleAnim("SpeechClose");
				bf.playAnim("picoBallisticIntroIdle", true, "LOCK");
				cutCam(1.1, 3.5, false, 50, -70, 3.5, FlxEase.smoothStepInOut, FlxEase.smoothStepInOut);
			}},
			{time: 0.3, callback: function() c.playOpponentBubbleAnim("GlitchOpen")},
			{time: 0.5, callback: function() {
				c.playOpponentBubbleAnim("GlitchBubble");
				c.playNextDialogue();
				whittyText.resetText("You're about to be part of the answer.");
				whittyText.start(0.04 * 1.5);
				for (s in whittyText.sounds) FlxTween.tween(s, {volume: 1}, 2.8);
				for (s in c.opponentText.sounds) FlxTween.tween(s, {volume: 0}, 2.8);
			}},
			{time: 1.5, callback: function() {
				fakeBallisticWhitty.animation.play("whittyBallisticPicoLighter");
				FlxTween.tween(camHUD, {alpha: 1}, 2.5);
			}},
			{time: 2.8, callback: function() {
				bombGraphic.alpha = 1;
				bombGraphic.animation.play("bombIntro", true);
				fuseBurn.alpha = 1;
				fuseBurn.scale.set(0.1, 0.1);
				FlxTween.num(0, 100, 1, {ease: expo}, setFuse);
				FlxTween.tween(fuseBurn.scale, {x: 1, y: 1}, 1, {ease: FlxEase.elasticOut});
				fuseBurn.y += 400;
				FlxTween.tween(fuseBurn, {y: fuseBurn.y - 400}, 1, {ease: expo});
			}},
			{time: 3.5, callback: function() cutCam(1.15, 0.51, false, 30, -70, 0.51, FlxEase.expoIn, FlxEase.expoIn)},
			{time: 4, callback: function() { blackScreen.alpha = 1; endOfDemo.alpha = 1; }},
			{time: 7, callback: function() { continued.alpha = 1; endOfDemo.alpha = 0; }},
			{time: 10, callback: function() { FlxTween.tween(continued, {alpha: 0}, 4); if (c.music != null) c.music.fadeOut(5, 0); }},
			{time: 16, callback: function() {
				var black = new FlxSprite(-100, -100).makeGraphic(2000, 2500, 0xFF000000);
				onTop(black);
				fuseBurn.alpha = bombGraphic.alpha = 0;
				setFuse(0);
				blackScreen.alpha = 0;
				c.destroy();
				game.openSubState(new VideoCutscene(Paths.video("whittyDemoCredits"), function() game.endSong()));
			}}
		])
	]);

	function flash(s, a:Float, d:Float) { s.alpha = a; FlxTween.tween(s, {alpha: 0}, d, {ease: FlxEase.cubeIn}); }
	function darken(a:Float, to:Float, d:Float) { behindWhittyDarkness.alpha = a; FlxTween.tween(behindWhittyDarkness, {alpha: to}, d, {ease: FlxEase.sineOut}); }
	var end = 1889 / 24;
	runSequence([
		{time: 0, callback: function() c.playMusic("whitty/overheadPicoEnding", "shared", 1, 0)},
		{time: 95 / 24, callback: function() { neneDies.visible = true; gf.visible = false; }},
		{time: 169 / 24, callback: function() {
			thefunnyeffect.cameras = [camTop];
			thefunnyeffect.visible = true;
			thefunnyeffect.alpha = 0;
			thefunnyeffect.color = 0xFF000000;
			FlxTween.cancelTweensOf(thefunnyeffect);
			FlxTween.tween(thefunnyeffect, {alpha: 1}, 266 / 24, {ease: FlxEase.cubeIn});
			cutCam(1.2, 218 / 24, false, -90, -70, 218 / 24, FlxEase.smoothStepInOut, FlxEase.smoothStepInOut);
		}},
		{time: 274 / 24, callback: function() flash(flashback, 0.2, 0.2)},
		{time: 325 / 24, callback: function() flash(flashback, 0.3, 0.2)},
		{time: 365 / 24, callback: function() flash(flashback, 0.4, 0.2)},
		{time: 385 / 24, callback: function() { pissedWhitty.visible = true; dad.visible = false; flash(flashback, 0.5, 0.2); }},
		{time: 388 / 24, callback: function() {
			FlxTween.cancelTweensOf(thefunnyeffect);
			FlxTween.tween(thefunnyeffect, {alpha: 0}, 2, {ease: FlxEase.cubeIn});
			cutCam(0.7, 3.3, true, -300, -60, 3.3, FlxEase.expoInOut, FlxEase.expoInOut);
		}},
		{time: 400 / 24, callback: function() flash(flashback, 0.5, 8 / 24)},
		{time: 411 / 24, callback: function() flash(flashback, 0.6, 5 / 24)},
		{time: 424 / 24, callback: function() flash(flashback, 0.8, 0.2)},
		{time: 529 / 24, callback: function() { cutCam(0.6, 2, true, -300, -60, 2, expo, expo); thefunnyeffect.color = 0xFFFFFFFF; }},
		{time: 575 / 24, callback: function() {
			FlxTween.tween(thefunnyeffect, {alpha: 1}, 18, {ease: FlxEase.smoothStepInOut});
			camGame.shake(0.0015, 10);
			diagonalStage.visible = true;
			prop("bottle").visible = false;
			neneDies.visible = stabbedPico.visible = false;
			cutCam(0.8, 0.5, true, -300, -90, 0.5, FlxEase.elasticOut, FlxEase.elasticOut);
			prop("lampLight").visible = prop("floorLight").visible = false;
			darken(0.5, 0, 1.5);
		}},
		{time: 599 / 24, callback: function() cutCam(1.4, 20, true, -250, -250, 20, FlxEase.smoothStepInOut, FlxEase.smoothStepInOut)},
		{time: 699 / 24, callback: function() { flash(doomsday, 0.1, 0.2); darken(0.5, 0, 1.5); }},
		{time: 797 / 24, callback: function() { flash(doomsday, 0.2, 0.2); darken(0.5, 0, 1.5); }},
		{time: 815 / 24, callback: function() camGame.shake(0.003, 10)},
		{time: 868 / 24, callback: function() { flash(doomsday, 0.4, 0.2); darken(0.5, 0, 1.5); }},
		{time: 927 / 24, callback: function() { flash(doomsday, 0.6, 0.2); darken(0.5, 0, 1); }},
		{time: 975 / 24, callback: function() { flash(doomsday, 0.8, 0.2); darken(0.5, 0.2, 0.6); }},
		{time: 1010 / 24, callback: function() { flash(doomsday, 0.9, 0.2); darken(0.5, 0.3, 0.4); }},
		{time: 1032 / 24, callback: function() { flash(doomsday, 1, 0.2); darken(0.5, 0.3, 0.4); }},
		{time: 1044 / 24, callback: function() { flash(doomsday, 1, 0.2); darken(0.5, 0.4, 0.2); }},
		{time: 1056 / 24, callback: function() {
			camGame.flash(0x60FF0000, 1);
			thefunnyeffect.alpha = 0;
			diagonalStage.visible = false;
			cutCam(0.6, 2, true, -300, 60, 2, expo, expo);
			game.remove(neneDies, true);
			addAfter(neneDies, prop("bottle")); // neneDies.zIndex = bottle + 1
			neneDies.visible = djDarnell.visible = stabbedPico.visible = true;
			wallKnife.alpha = 1;
			darken(0.5, 0, 1.5);
		}},
		{time: 1192 / 24, callback: function() { carLightTween.visible = true; carLightTween.animation.play("carLight"); }},
		{time: 1217 / 24, callback: function() cutCam(0.75, 1.1, true, -450, 140, 1.1, FlxEase.quintIn, FlxEase.quintIn)},
		{time: 1243 / 24, callback: function() { cutCam(0.6, 0.9, true, -300, 60, 0.9, FlxEase.elasticOut, FlxEase.elasticOut); camGame.flash(0x60FFFFFF, 1); }},
		{time: 1311 / 24, callback: function() {
			FlxTween.tween(behindWhittyDarkness, {alpha: 1}, 3, {ease: FlxEase.smoothStepInOut});
			cutCam(0.7, 3, true, -270, -60, 3, FlxEase.smoothStepInOut, FlxEase.smoothStepInOut);
		}},
		{time: 1386 / 24, callback: function() cutCam(1.2, 0.8, true, 100, 90, 0.8, FlxEase.cubeInOut, FlxEase.cubeInOut)},
		{time: 1422 / 24, callback: function() camGame.flash(0x40FFFFFF, 1)},
		{time: 1487 / 24, callback: function() cutCam(0.75, 0, false, 250, 100, 0, expo, expo)},
		{time: 1488 / 24, callback: function() {
			darken(0.5, 1, 1.5);
			cutCam(0.8, 4.6, false, 0, 100, 4.6, FlxEase.sineOut, FlxEase.sineOut);
			bulletOverhead.alpha = 1;
			bulletOverhead.animation.play("bulletOverhead");
		}},
		{time: 1524 / 24, callback: function() darken(0.5, 1, 1.5)},
		{time: 1569 / 24, callback: function() { setBallisticStage(); wallKnife.alpha = 0; darken(0.5, 1, 1.5); }},
		{time: 1601 / 24, callback: function() cutCam(1, 6, false, -90, -10, 6, FlxEase.quadInOut, FlxEase.quadInOut)},
		{time: 1652 / 24, callback: function() FlxTween.tween(behindWhittyDarkness, {alpha: 0}, 2.5, {ease: FlxEase.sineOut})},
		{time: 1715 / 24, callback: function() {
			cutCam(0.6, 1.5, false, -90, -10, 1.5, expo, expo);
			FlxTween.tween(waitAsecondImWhite, {alpha: 1}, 4.5, {ease: FlxEase.sineOut});
			FlxTween.tween(imSoOurple, {alpha: 1}, 3, {ease: FlxEase.sineOut});
		}},
		{time: 1811 / 24, callback: function() FlxTween.tween(whitRoute, {alpha: 1}, 3, {ease: FlxEase.sineOut})},
		{time: 1875 / 24, callback: function() { blackScreen.alpha = 1; waitAsecondImWhite.alpha = 0; whitRoute.animation.play("proceed"); }},
		{time: end, callback: function() {
			for (o in [carLightTween, stabbedPico, whitRoute, imSoOurple, pissedWhitty, neneDies, bulletOverhead, wallKnife, flashback, doomsday]) { game.remove(o, true); o.destroy(); }
			if (c.music != null) c.music.fadeOut(0.1, 0);
			bf.visible = true;
			game.iconP2.setIcon("whitty-ballistic");
			game.health = 1;
			cutCam(1.4, 0, true, 170, 140, 0, expo, expo);
			fakeBallisticWhitty.visible = true;
			blackScreen.alpha = 0;
			prop("lampLight").visible = prop("floorLight").visible = true;
			sketch.alpha = 1;
		}},
		{time: end + 0.1, callback: function() {
			sound("cutscene/ballistic/pico/picoGasp");
			bf.playAnim("picoBallisticIntroGasp", true, "LOCK");
			c.playMusic("whitty/siren", "shared", 0.6, 3);
		}},
		{time: end + 1.6, callback: function() cutCam(0.7, 5, false, 250, 100, 5, FlxEase.smoothStepInOut, FlxEase.smoothStepInOut)},
		{time: end + 2.7, callback: function() bf.playAnim("picoBallisticIntroSit", true, "LOCK")},
		{time: end + 4.6, callback: function() c.playOpponentBubbleAnim("GlitchOpen")},
		{time: end + 4.8, callback: function() { c.playOpponentBubbleAnim("GlitchBubble"); c.start(); }}
	]);
}
