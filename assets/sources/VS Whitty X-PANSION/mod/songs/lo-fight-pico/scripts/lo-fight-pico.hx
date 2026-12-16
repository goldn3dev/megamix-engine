// the mod's scripts/songs/lo-fight-pico.hxc: in Story Mode, the BonusweekendIntro video, then Pico ambushing Whitty
// (shot, Nene's phone call, mic toss) and their talk before the song; the HUD fades out at the end.
import funkin.game.cutscenes.VideoCutscene;
import flixel.text.FlxText.FlxTextBorderStyle;

var game = PlayState.instance;
var conversation;
var ready = false;
var pending = false;
var started = false;

var cutsceneSkipped = false;
var canSkipCutscene = false;
var skipText:FlxText;
var whittyCutSound;
var allLikeThatTwo;
var sequences:Array<Dynamic> = [];
var props:Array<FlxSprite> = [];
var fakeWhitty:FunkinSprite;
var flashAlley; var extraLamp; var darkness; var carAlarm; var shadowPico; var aBullet; var nenePhone; var micToss; var whitSub; var whitDom;

function postCreate() {
	ready = true;
	if (pending) new FlxTimer().start(0.001, function(_) startVideo()); // after the other scripts have placed the characters
}

function onStartCountdown(e) {
	if (!game.playCutscenes || started || PlayState.seenCutscene) return;
	started = true;
	PlayState.seenCutscene = true; // a retry goes straight to the song, as in the mod
	e.cancel();
	if (ready) startVideo(); else pending = true;
}

function startVideo() {
	game.inCutscene = true;
	camHUD.alpha = 0;
	game.openSubState(new VideoCutscene(Paths.video("BonusweekendIntro"), whittyCutIntro));
}

function stageProp(name:String) return game.stage.stageSprites.get(name);

function atlas(x:Float, y:Float, path:String, label:String, fps:Int, loop:Bool) {
	var s = new FunkinSprite(x, y);
	s.loadSprite(Paths.image(path));
	s.applyStageMatrix = false;
	s.antialiasing = true;
	s.anim.addByFrameLabel(label, label, fps, loop);
	return s;
}

function image(x:Float, y:Float, path:String) {
	var s = new FlxSprite(x, y).loadGraphic(Paths.image(path));
	s.antialiasing = true;
	return s;
}

function insertAfter(obj, after) game.insert(game.members.indexOf(after) + 1, obj);

function onCutsceneCam(s) {
	s.cameras = [camCutscene];
	game.add(s);
}

function setupConversation() {
	fakeWhitty = new FunkinSprite(dad.x - 110, dad.y - 147);
	fakeWhitty.loadSprite(Paths.image("characters/whitty/whittyLoFightPicoCutscene"));
	fakeWhitty.applyStageMatrix = false;
	fakeWhitty.antialiasing = true;
	for (a in [["peterWhatAreYouDoing", "peterWhatAreYouDoing", 20, false], ["handsUpBitch", "handsUpBitch", 24, false],
		["WhittyTalk-scared", "whittyTalkScared", 24, false], ["WhittyShittingHimself", "whittyShittingHimself", 24, true],
		["WhittyNeneShowsUp", "whittyNeneShowsUp", 24, false], ["WhittyTalk-mic", "whittyTalkMic", 24, false],
		["WhittyUgh", "whittyUgh", 24, false], ["WhittyRefIdle", "whittyRefIdle", 24, false]])
		fakeWhitty.anim.addByFrameLabel(a[0], a[1], a[2], a[3]);
	if (dad.shader != null) fakeWhitty.shader = dad.shader;

	aBullet = atlas(-600, 470, "whitty/erect/bulletShoot", "aBullet", 24, false);
	nenePhone = atlas(1910, 400, "whitty/erect/nenePhone", "nenePhone", 24, false);
	micToss = atlas(680, -150, "whitty/erect/micToss", "micToss", 29, false);
	carAlarm = atlas(-900, -100, "whitty/erect/carAlarm", "carAlarm", 20, true);
	carAlarm.blend = 0; // shortcut: the mod uses overlay, which this runtime lacks; add is the closest
	shadowPico = image(1200, 100, "whitty/erect/shadowPico");
	flashAlley = image(-1000, -500, "whitty/erect/alleyShootLight");
	flashAlley.blend = 0;
	extraLamp = image(377, 20, "whitty/erect/lampLight");
	extraLamp.blend = 0;

	// the mod's zIndexes: fakeWhitty 71, bullet/phone/mic 72, shadowPico 73, carAlarm 74 (inserted backwards after Whitty)
	for (s in [carAlarm, shadowPico, micToss, nenePhone, aBullet, fakeWhitty]) insertAfter(s, dad);
	insertAfter(flashAlley, stageProp("floorLight"));
	insertAfter(extraLamp, stageProp("lampLight"));
	for (s in [aBullet, nenePhone, micToss, carAlarm, shadowPico, flashAlley, extraLamp]) s.alpha = 0.001;
	carAlarm.playAnim("carAlarm", true);

	conversation = newConversation("lo-fight-pico", fakeWhitty, true, boyfriend);
	conversation.gfBopping = false;
	conversation.playerBopping = false;
	conversation.onDialogueSkip = skipCutscene;

	darkness = image(0, 0, "whitty/erect/darkness");
	darkness.setGraphicSize(FlxG.width, FlxG.height);
	darkness.updateHitbox();
	whitSub = image(0, 0, "whitty/erect/subtitles");
	whitDom = image(0, 0, "whitty/erect/domtitles");
	for (s in [whitSub, whitDom]) { s.screenCenter(); s.y = FlxG.height - s.height; }
	for (s in [darkness, whitSub, whitDom]) { s.alpha = 0.001; onCutsceneCam(s); }
	skipText = new FlxText(936, 618, 0, "Skip [ ENTER ]", 20); // shortcut: key name fixed to the default accept key
	skipText.setFormat(Paths.font("vcr.ttf"), 40, 0xFFFFFFFF, "right", FlxTextBorderStyle.OUTLINE, 0xFF000000);
	skipText.scrollFactor.set();
	skipText.borderSize = 2;
	skipText.alpha = 0;
	onCutsceneCam(skipText);
	props = [fakeWhitty, aBullet, nenePhone, micToss, carAlarm, shadowPico, flashAlley, extraLamp, darkness, whitSub, whitDom, skipText];

	dad.visible = gf.visible = boyfriend.visible = false;

	conversation.setEntry([
		function() conversation.playNextDialogue(),
		function() {
			conversation.resetOpponentText();
			conversation.playOpponentBubbleAnim("SpikeyClose");
			sequence([
				{time: 0, callback: function() {
					var p = charFocus(0);
					conversation.setCameraPosition(FlxPoint.weak(p.x - 100, p.y), 3);
					conversation.setCameraZoom(0.8, 3);
				}},
				{time: 5 / 24, callback: function() conversation.playPlayerBubbleAnim("SpeechOpen")},
				{time: 10 / 24, callback: function() conversation.playNextDialogue()}
			]);
		},
		function() {
			conversation.resetPlayerText();
			conversation.playPlayerBubbleAnim("SpeechClose");
			sequence([
				{time: 0, callback: function() {
					var p = charFocus(1);
					conversation.setCameraPosition(FlxPoint.weak(p.x + 200, p.y), 3);
					conversation.setCameraZoom(0.75, 3);
				}},
				{time: 5 / 24, callback: function() conversation.playOpponentBubbleAnim("SpikeyOpen")},
				{time: 10 / 24, callback: function() {
					conversation.playOpponentBubbleAnim("SpikeyBubble");
					conversation.playNextDialogue();
				}}
			]);
		},
		function() {
			conversation.playOpponentBubbleAnim("SpikeyClose");
			conversation.resetOpponentText();
			sequence([
				{time: 0, callback: function() {
					cutsceneCamera(0.6, 3, true, -200, 0, 3, FlxEase.expoOut, FlxEase.expoOut);
					boyfriend.playAnim("picoPhoneCall", true, "LOCK");
					fakeWhitty.playAnim("WhittyNeneShowsUp", true); // the mod asks for "whittyNeneShowsUp", which it never defined
					whittyCutSound = FlxG.sound.play(Paths.sound("cutscene/lo-fight/pico/picoPhoneCall"), 1);
				}},
				{time: 2.4, callback: function() { nenePhone.playAnim("nenePhone", true); nenePhone.alpha = 1; }},
				{time: 2.6, callback: function() whitSub.alpha = 1},
				{time: 3.9, callback: function() whitSub.alpha = 0},
				{time: 4.55, callback: function() {
					whitDom.alpha = 1;
					cutsceneCamera(0.65, 5, true, -500, -40, 5, FlxEase.cubeInOut, FlxEase.cubeInOut);
				}},
				{time: 6.7, callback: function() whitDom.alpha = 0},
				{time: 7.6, callback: function() { gf.playAnim("neneShowUp", true, "LOCK"); gf.visible = true; }},
				{time: 7.7, callback: function() {
					if (conversation.music != null) conversation.music.volume = 0;
					if (allLikeThatTwo != null) allLikeThatTwo.volume = 0.6;
					cutsceneCamera(0.8, 2, true, -300, 0, 2, FlxEase.expoOut, FlxEase.expoOut);
				}},
				{time: 9.25, callback: function() {
					micToss.playAnim("micToss", true);
					micToss.alpha = 1;
					conversation.opponentBubble.setPosition(950, 200);
					cutsceneCamera(0.6, 3, true, -350, -100, 3, FlxEase.expoOut, FlxEase.expoOut);
				}},
				{time: 10.8, callback: function() conversation.playOpponentBubbleAnim("SpeechOpen")},
				{time: 11, callback: function() {
					cutsceneCamera(0.65, 8, true, -350, -100, 8, FlxEase.expoOut, FlxEase.expoOut);
					conversation.playOpponentBubbleAnim("SpeechBubble");
					conversation.playNextDialogue();
				}},
				{time: 11.3, callback: function() conversation.playPlayerBubbleAnim("SpeechOpen")},
				{time: 11.5, callback: function() {
					conversation.gfBopping = true;
					conversation.playerBopping = true;
					conversation.playPlayerBubbleAnim("SpeechBubble");
					conversation.playNextDialogue();
				}}
			]);
		},
		function() {
			conversation.playOpponentBubbleAnim("SpeechClose");
			conversation.playPlayerBubbleAnim("SpeechClose");
			if (allLikeThatTwo != null) allLikeThatTwo.volume = 0;
			sequence([
				{time: 0, callback: function() {
					whittyCutSound = FlxG.sound.play(Paths.sound("cutscene/lo-fight/pico/whittyBruh"), 0.7);
					cutsceneCamera(1.5, 1.5, false, -100, -40, 1.5, FlxEase.circIn, FlxEase.circIn);
				}},
				{time: 1.5, callback: function() {
					fakeWhitty.playAnim("WhittyUgh", true); // the mod asks for "whittyUgh", which it never defined
					cutsceneCamera(1, 3, false, -100, -40, 3, FlxEase.expoOut, FlxEase.expoOut);
				}},
				{time: 2, callback: function() for (n in ["lampLight", "floorLight"]) { stageProp(n).alpha = 0; stageProp(n).visible = true; }},
				{time: 3.2, callback: function() {
					dad.visible = true;
					fakeWhitty.alpha = 0;
					cutsceneSkipped = true;
					endCutscene();
				}},
				{time: 3.6, callback: function() cleanUp()}
			]);
		}
	]);
}

function sequence(steps) sequences.push(runSequence(steps));

function cutsceneCamera(zoom:Float, durZoom:Float, onPlayer:Bool, offsetX:Float, offsetY:Float, durCam:Float, easeZoom, easeCam) {
	var p = charFocus(onPlayer ? 0 : 1);
	conversation.setCameraPosition(FlxPoint.weak(p.x + offsetX, p.y + offsetY), durCam, easeCam);
	conversation.setCameraZoom(zoom, durZoom, easeZoom);
}

function whittyCutIntro() {
	game.inCutscene = true;
	camHUD.alpha = 0;
	FlxG.camera.fade(0xFF000000, 1, true);
	setupConversation();
	sequence([
		{time: 0, callback: function() {
			whittyCutSound = FlxG.sound.play(Paths.sound("cutscene/lo-fight/pico/cutsceneIntro"), 1);
			var p = charFocus(1);
			conversation.setCameraPosition(FlxPoint.weak(p.x - 1100, p.y - 400), 0);
			conversation.setCameraZoom(1.2, 0);
			fakeWhitty.playAnim("peterWhatAreYouDoing", true);
			conversation.setCameraPosition(FlxPoint.weak(p.x - 200, p.y + 100), 4, FlxEase.quintInOut);
			conversation.setCameraZoom(0.65, 4, FlxEase.cubeInOut);
		}},
		{time: 5, callback: function() FlxTween.tween(shadowPico, {alpha: 1}, 6)},
		{time: 10.75, callback: function() {
			darkness.alpha = 1;
			FlxTween.tween(darkness, {alpha: 0}, 1);
			boyfriend.playAnim("picoAiming", true, "LOCK");
			boyfriend.visible = true;
			tweenZoomTo(0.7, 2, FlxEase.expoOut);
		}},
		{time: 11.5, callback: function() {
			aBullet.alpha = 1;
			aBullet.playAnim("aBullet", true);
			boyfriend.playAnim("picoShootGun", true, "LOCK");
			conversation.setCameraZoom(0.6, 0.5, FlxEase.elasticOut);
		}},
		{time: 11.6, callback: function() {
			flashAlley.alpha = 1;
			FlxTween.tween(flashAlley, {alpha: 0}, 0.3);
			extraLamp.alpha = 1;
			FlxTween.tween(extraLamp, {alpha: 0}, 0.3);
			shadowPico.alpha = 0;
			skipText.visible = false;
			canSkipCutscene = false;
			cutsceneSkipped = true;
			stageProp("lampLight").visible = false;
			stageProp("floorLight").visible = false;
		}},
		{time: 12, callback: function() { carAlarm.alpha = 1; FlxTween.tween(carAlarm, {alpha: 0}, 10); }},
		{time: 14, callback: function() {
			conversation.setCameraPosition(charFocus(0), 3, FlxEase.cubeInOut);
			conversation.setCameraZoom(0.7, 3, FlxEase.cubeInOut);
		}},
		{time: 16, callback: function() boyfriend.playAnim("picoBro", true, "LOCK")},
		{time: 18, callback: function() {
			conversation.playOpponentBubbleAnim("SpikeyOpen");
			fakeWhitty.playAnim("handsUpBitch", true);
			var p = charFocus(1);
			conversation.setCameraPosition(FlxPoint.weak(p.x + 200, p.y), 3);
			conversation.setCameraZoom(0.75, 3);
		}},
		{time: 18.3, callback: function() {
			conversation.playOpponentBubbleAnim("SpikeyBubble");
			conversation.start();
			conversation.playMusic("whitty/allLikeThat/allLikeThat", "shared", 0.6, 1);
			allLikeThatTwo = FlxG.sound.load(Paths.music("whitty/allLikeThat/allLikeThatNene"), 0, true);
			allLikeThatTwo.play();
		}}
	]);
}

function update(elapsed:Float) {
	// the mod's onFinish: once scared Whitty finishes talking he keeps shaking
	if (fakeWhitty != null && fakeWhitty.getAnimName() == "WhittyTalk-scared" && fakeWhitty.isAnimFinished()) fakeWhitty.playAnim("WhittyShittingHimself", true);

	if (conversation == null || cutsceneSkipped || !game.controls.ACCEPT) return;
	if (canSkipCutscene) { skipCutscene(); return; }
	FlxTween.tween(skipText, {alpha: 1}, 0.5, {ease: FlxEase.quadOut});
	new FlxTimer().start(0.5, function(_) canSkipCutscene = true);
}

function endCutscene() {
	game.inCutscene = false;
	game.startCountdown();
	FlxTween.cancelTweensOf(camHUD);
	FlxTween.tween(camHUD, {alpha: 1}, 1);
	cutsceneCamera(0.6, 3, false, 0, 0, 3, FlxEase.expoOut, FlxEase.expoOut);
}

function cleanUp() {
	for (s in sequences) cancelSequence(s);
	sequences = [];
	if (conversation != null) conversation.destroy();
	if (whittyCutSound != null) whittyCutSound.stop();
	if (allLikeThatTwo != null) allLikeThatTwo.stop();
	for (s in props) { FlxTween.cancelTweensOf(s); game.remove(s, true); s.destroy(); }
	props = [];
	fakeWhitty = null;
}

function skipCutscene() {
	if (conversation != null) conversation.hideDialogueStuff();
	cutsceneSkipped = true;
	canSkipCutscene = false;
	for (s in sequences) cancelSequence(s);
	camCutscene.fade(0xFF000000, 0.5, false, null, true);
	for (snd in [whittyCutSound, allLikeThatTwo, conversation.music]) if (snd != null) snd.fadeOut(0.5, 0);
	new FlxTimer().start(0.5, function(_) {
		cleanUp();
		camCutscene.fade(0xFF000000, 0.5, true, null, true);
		for (n in ["lampLight", "floorLight"]) stageProp(n).visible = true;
		dad.visible = gf.visible = boyfriend.visible = true;
		for (c in [gf, dad, boyfriend]) c.dance();
		endCutscene();
	});
}

function stepHit(curStep:Int) {
	if (curStep == 957 && PlayState.isStoryMode) FlxTween.tween(camHUD, {alpha: 0}, 0.2);
}
