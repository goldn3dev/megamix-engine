// the mod's scripts/songs/ballistic.hxc: the Xplode bomb timer on the HUD (its fuse burns down through the song and
// it blows up Boyfriend and Girlfriend at the end), the wind and darkness parts, and in Story Mode Whitty's rant
// before the song. The "classic" difficulty uses the same script, as in the mod.
import flixel.ui.FlxBar;
import flixel.ui.FlxBar.FlxBarFillDirection;
import flixel.math.FlxMath;

var game = PlayState.instance;
var conversation;
var hasPlayedCutscene = false;
var ready = false;
var pending = false;

var panicMode = false;
var bombTimerStart:Float = 0;
var bombTimerEnd:Float = 0;
var bombBopDir = 1;
var bombExploded = false;
var bombTimerLerp:Float = 0;
var bombGraphic:FunkinSprite;
var theFuseBar:FlxBar;
var fuseBurn:FunkinSprite;
var bombTickSound:FlxSound;
var screenDarkness:FlxSprite;
var bfBlownUp:FunkinSprite;
var gfBlownUp:FunkinSprite;
var lastStep = 0;

function atlas(path:String):FunkinSprite {
	var s = new FunkinSprite();
	s.loadSprite(Paths.image(path, null, true)); // true: an atlas folder
	s.applyStageMatrix = false;
	s.antialiasing = true;
	return s;
}

function funny() return stage.stageSprites.get("thefunnyeffect");

function postCreate() {
	ready = true;
	setUpXplodeBomb();
	screenDarkness = new FlxSprite(-870, -130).makeGraphic(3500, 1400, 0xFF231137);
	screenDarkness.alpha = 0;
	screenDarkness.blend = 9; // multiply
	insert(members.indexOf(boyfriend), screenDarkness); // the mod's zIndex 67: over Whitty, under Boyfriend
	if (game.playCutscenes) setupDialogue();
	if (pending) new FlxTimer().start(0.001, function(_) whittyCutIntro()); // after the other scripts have placed the characters
}

// the smoke is made when the bomb goes off: by then the global script has placed the characters
function blowUp(c, path:String, dx:Float, dy:Float) {
	var s = atlas(path);
	s.setPosition(c.x + dx, c.y + dy);
	s.anim.addByTimeline("wholeTimeline", s.library.timeline, null, true); // the whole timeline, as in the mod
	s.anim.play("wholeTimeline", true);
	insert(members.indexOf(c) + 1, s);
	c.visible = false;
	return s;
}

function onStartCountdown(e) {
	gf.idleSuffix = "";
	if (!game.playCutscenes || hasPlayedCutscene) return;
	hasPlayedCutscene = true;
	e.cancel();
	if (ready) whittyCutIntro(); else pending = true;
}

// ---------------- the Xplode bomb ----------------

function setUpXplodeBomb() {
	bombTimerStart = Conductor.getTimeForStep(32);
	bombTimerEnd = Conductor.getTimeForStep(2078);
	bombTickSound = FlxG.sound.load(Paths.sound("whitty/bombTicks"));
	bombGraphic = atlas("whitty/xplodeTimer/bombGraphic");
	for (l in ["bombIdle", "bombIntro", "bombPanic1", "bombPanic2", "bombExplode"]) bombGraphic.anim.addByFrameLabel(l, l, 24, false);
	bombGraphic.cameras = [camHUD];
	bombGraphic.setPosition(FlxG.width - 200, FlxG.height - bombGraphic.height + 25);
	theFuseBar = new FlxBar(bombGraphic.x + 114, bombGraphic.y - 333, FlxBarFillDirection.BOTTOM_TO_TOP, 19, 411);
	theFuseBar.createImageBar(null, Paths.image("whitty/xplodeTimer/fuse"), 0x0);
	theFuseBar.value = 0;
	theFuseBar.cameras = [camHUD];
	fuseBurn = new FunkinSprite();
	fuseBurn.frames = Paths.getSparrowAtlas("whitty/xplodeTimer/fuseBurn");
	fuseBurn.animation.addByPrefix("fuseBurn", "fuseBurn", 24, true);
	fuseBurn.animation.play("fuseBurn");
	fuseBurn.setPosition(theFuseBar.x - 49, theFuseBar.y - 70);
	fuseBurn.cameras = [camHUD];
	fuseBurn.alpha = 0;
	bombGraphic.alpha = 0;
	add(theFuseBar);
	add(fuseBurn);
	add(bombGraphic);
	// Codename's downscroll mirrors the HUD's y positions; the mod's bomb stays bottom right either way
	if (camHUD.noFlip == null) camHUD.noFlip = [];
	for (o in [theFuseBar, fuseBurn, bombGraphic]) camHUD.noFlip.push(o);
}

function beatHit(beat:Int) {
	if (bombExploded) return;
	if (panicMode) {
		bombBopDir++;
		if (bombBopDir == 3) bombBopDir = 1;
		bombGraphic.anim.play("bombPanic" + bombBopDir, true);
	} else bombGraphic.anim.play("bombIdle", true);
}

function stepHit(curStep:Int) {
	if (lastStep > curStep) { lastStep = curStep; return; }
	for (step in lastStep...curStep) switch (step + 1) {
		case 32:
			bombGraphic.alpha = 1;
			bombGraphic.anim.play("bombIntro", true);
			fuseBurn.alpha = 1;
			fuseBurn.scale.set(0.1, 0.1);
			FlxTween.tween(fuseBurn.scale, {x: 1, y: 1}, 1, {ease: FlxEase.elasticOut});
		case 1312:
			panicMode = true;
			dad.idleSuffix = "-alt";
			gf.idleSuffix = "-wind";
		case 1440:
			gf.idleSuffix = "";
			gf.playAnim("windTransition", true, "LOCK");
		case 1568:
			FlxTween.cancelTweensOf(funny());
			FlxTween.cancelTweensOf(screenDarkness);
			FlxTween.tween(funny(), {alpha: 0}, 2, {ease: FlxEase.expoOut});
			FlxTween.tween(screenDarkness, {alpha: 0.9}, 4, {ease: FlxEase.expoOut});
		case 1823:
			FlxTween.cancelTweensOf(funny());
			FlxTween.cancelTweensOf(screenDarkness);
			FlxTween.tween(funny(), {alpha: 1}, 2, {ease: FlxEase.expoOut});
			FlxTween.tween(screenDarkness, {alpha: 0}, 2, {ease: FlxEase.expoOut});
		case 2016:
			bombTickSound.play(true);
	}
	lastStep = curStep;
}

function update(elapsed:Float) {
	var t = Conductor.songPosition;
	if (t >= bombTimerEnd && !bombExploded) {
		bombExploded = true;
		bombGraphic.anim.play("bombExplode", true);
		theFuseBar.value = 0;
		fuseBurn.alpha = 0;
		funny().alpha = 0;
		FlxG.sound.play(Paths.sound("whitty/whittyBlowsUp"));
		FlxG.camera.flash(0xFFFFFFFF, 3);
		bfBlownUp = blowUp(boyfriend, "characters/bfBallisticSmoke", 22, -463);
		gfBlownUp = blowUp(gf, "characters/gfBallisticSmoke", 95, -456);
		camHUD.alpha = 0;
	}
	if (t >= bombTimerStart && t < bombTimerEnd) {
		var bombTimer:Float = (1 - (t - bombTimerStart) / bombTimerEnd) * 100;
		bombTimerLerp = FlxMath.lerp(bombTimerLerp, bombTimer, 0.15);
		theFuseBar.value = bombTimerLerp;
		fuseBurn.y = theFuseBar.y + (theFuseBar.height * FlxMath.remapToRange(theFuseBar.value, 0, 100, 100, 0) * 0.01) - (fuseBurn.height / 2);
	}
}

function onGamePause(e) if (bombTickSound != null) bombTickSound.pause();
function onGameOver(e) if (bombTickSound != null) bombTickSound.stop();
function onSubstateClose(e) if (bombTickSound != null && bombTickSound.time > 0 && !bombExploded) bombTickSound.resume();

// ---------------- Story Mode: before the song ----------------

function whittyCutIntro() {
	game.inCutscene = true;
	conversation.playMusic("whitty/ballistic-ringtone", "shared", 0.6, 1);
	var beat = conversation.onCutsceneBeatHit;
	conversation.onCutsceneBeatHit = function() { beat(); dad.dance(); };
	var g = charFocus(2);
	tweenCameraTo(g.x, g.y - 400, 0, null);
	tweenZoomTo(4, 0, null);
	camHUD.alpha = 0;
	var d = charFocus(1);
	conversation.setCameraPosition(FlxPoint.weak(d.x + 200, d.y - 50), 6);
	conversation.setCameraZoom(1.1, 6);
	cutsceneCamera().fade(0xFF000000, 3, true, null, true);
	runSequence([
		{time: 1.5, callback: function() conversation.playOpponentBubbleAnim("SpikeyOpen")},
		{time: 1.7, callback: function() {
			conversation.playOpponentBubbleAnim("SpikeyBubble");
			conversation.start();
		}}
	]);
}

function setupDialogue() {
	conversation = newConversation("ballistic");
	var next = function() conversation.playNextDialogue();
	conversation.setEntry([next, next, next, next, next, next,
		function() {
			conversation.resetOpponentText();
			conversation.playOpponentBubbleAnim("SpeechClose");
			function miss(anim) { boyfriend.playAnim(anim, true, "LOCK"); boyfriend.lastHit = Conductor.songPosition; }
			runSequence([
				{time: 0, callback: function() {
					var p = charFocus(0);
					conversation.setCameraPosition(FlxPoint.weak(p.x + 100, p.y), 1);
					conversation.setCameraZoom(1.3, 1);
				}},
				{time: 0.5, callback: function() { FlxG.sound.play(Paths.sound("cutscene/ballistic/pohBrap")); miss("singUPmiss"); }},
				{time: 0.9, callback: function() miss("singDOWNmiss")},
				{time: 0.98, callback: function() miss("singRIGHTmiss")},
				{time: 1.7, callback: function() {
					conversation.playOpponentBubbleAnim("SpikeyOpen");
					var p = charFocus(1);
					conversation.setCameraPosition(FlxPoint.weak(p.x + 200, p.y - 50), 1);
					conversation.setCameraZoom(1.1, 1);
				}},
				{time: 1.9, callback: function() {
					conversation.playOpponentBubbleAnim("SpikeyBubble");
					conversation.playNextDialogue();
				}}
			]);
		},
		// the last line runs by itself, and the song starts under it
		function() runSequence([
			{time: 0.1, callback: function() {
				conversation.playNextDialogue();
				conversation.allowFastForwarding = false;
				conversation.opponentText.completeCallback = function() {};
				conversation.music.fadeOut(5, 0);
			}},
			{time: 1.2, callback: function() conversation.playNextDialogue()},
			{time: 4.5, callback: function() {
				conversation.dialogueAvailable = false; // pausing works again
				game.introLength = 0; // the mod skips the countdown here
				game.startCountdown();
				FlxTween.tween(camHUD, {alpha: 1}, 3);
				FlxTween.tween(conversation.enterButton, {alpha: 0}, 0.5);
				game.inCutscene = false;
			}},
			{time: 6.7, callback: function() {
				conversation.resetOpponentText();
				conversation.playOpponentBubbleAnim("SpikeyClose");
				new FlxTimer().start(1, function(_) conversation.destroy());
			}}
		])
	]);
	conversation.onDialogueSkip = function() {
		conversation.currentDialogueLine = 0;
		conversation.currentConversationEntry = conversation.entries.length - 1;
		conversation.currentDialogueEntry = conversation.data.dialogue.length - 1;
		conversation.start();
		FlxTween.cancelTweensOf(conversation.enterButton);
		FlxTween.tween(conversation.enterButton, {alpha: 0}, 0.5, {ease: FlxEase.quadOut});
	};
}
