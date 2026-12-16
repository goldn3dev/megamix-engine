// the mod's scripts/songs/overhead.hxc: the arrows appear two at a time on beats 12-15, both idles restart on every beat
// in the fast parts, and in Story Mode Whitty's talk before the song and his Ballistic turn after it.
var game = PlayState.instance;
var conversation;
var hasPlayedCutscene = false;
var hasPlayedEndCutscene = false;
var ready = false;
var pending = false;
var whittysCrack:FunkinSprite;
var thefunnyeffect:FunkinSprite;
var waitAsecondImWhite:FlxSprite;

function postCreate() {
	ready = true;
	for (line in [strumLines.members[0], strumLines.members[1]]) for (s in line.members) s.visible = false;
	if (!game.playCutscenes) return;
	makeEndCutsceneProps();
	conversation = newConversation("overhead");
	conversation.onDialogueSkip = function() {
		FlxTween.cancelTweensOf(conversation.enterButton);
		FlxTween.tween(conversation.enterButton, {alpha: 0}, 0.5, {ease: FlxEase.quadOut});
		conversation.resetOpponentText();
		if (!StringTools.endsWith(conversation.opponentBubble.animation.name, "Close")) conversation.playOpponentBubbleAnim("SpeechClose");
		if (conversation.music != null) conversation.music.fadeOut(1, 0);
		var p = charFocus(1);
		conversation.setCameraPosition(FlxPoint.weak(p.x + 100, p.y), 3);
		conversation.setCameraZoom(stageZoom, 3);
		new FlxTimer().start(1, function(_) conversation.finish());
	};
	// Boyfriend's beeps, then back to Whitty for his next line
	function bfLine(sound:String, soundAt:Float, sings:Array<Dynamic>, whittyAt:Float, bubbleAt:Float, ?whittyAnim:String, ?animAt:Float) {
		conversation.resetOpponentText();
		conversation.playOpponentBubbleAnim("SpeechClose");
		var steps:Array<Dynamic> = [{time: 0, callback: function() {
			conversation.setCameraPosition(charFocus(0), 3);
			conversation.setCameraZoom(0.9, 3);
		}}, {time: soundAt, callback: function() conversation.cutsceneSounds.push(FlxG.sound.play(Paths.sound("cutscene/overhead/" + sound)))}];
		for (s in sings) { var dir = s[1]; steps.push({time: s[0], callback: function() conversation.playBFSingAnim(dir)}); }
		steps.push({time: whittyAt, callback: function() {
			if (whittyAnim != null && animAt == null) dad.playAnim(whittyAnim, true, "LOCK");
			var p = charFocus(1);
			conversation.setCameraPosition(FlxPoint.weak(p.x + 100, p.y), 3);
			conversation.setCameraZoom(1.1, 3);
		}});
		steps.push({time: bubbleAt + 5 / 24, callback: function() {
			if (whittyAnim != null && animAt != null) dad.playAnim(whittyAnim, true, "LOCK");
			conversation.playOpponentBubbleAnim("SpeechOpen");
		}});
		steps.push({time: bubbleAt + 10 / 24, callback: function() {
			conversation.playOpponentBubbleAnim("SpeechBubble");
			conversation.playNextDialogue();
		}});
		runSequence(steps);
	}
	conversation.setEntry([
		function() conversation.playNextDialogue(),
		function() bfLine("brepbappityboop", 1, [[1, 0], [1.32, 2], [1.5, 1], [1.6, 0], [1.85, 3]], 2.2 + 5 / 24, 2.2),
		function() bfLine("bipbepskoodeboop", 1, [[1, 3], [1.2, 0], [1.5, 1], [1.65, 3], [1.8, 2], [1.95, 1]], 2.2, 2.45, "WhittyFuckYou", 1),
		function() bfLine("bepoobeeskoop", 0.8, [[0.8, 0], [1.02, 1], [1.15, 3], [1.45, 1], [1.6, 2], [1.75, 0]], 2.2, 2.8, "WhittyFingerAway"),
		function() conversation.onDialogueSkip()
	]);
	if (pending) new FlxTimer().start(0.001, function(_) whittyCutIntro()); // after the other scripts have placed the characters
}

function onStartCountdown(e) {
	if (!game.playCutscenes || hasPlayedCutscene) return;
	hasPlayedCutscene = true;
	e.cancel();
	if (ready) whittyCutIntro(); else pending = true;
}

function whittyCutIntro() {
	game.inCutscene = true;
	conversation.playMusic("whitty/overhead-ringtone", "shared", 0.6, 1);
	var g = charFocus(2);
	tweenCameraTo(g.x, g.y - 90, 0, null);
	tweenZoomTo(0.8 * 0.8, 0, null);
	camHUD.alpha = 0;
	runSequence([
		{time: 0, callback: function() {
			var p = charFocus(1);
			conversation.setCameraPosition(FlxPoint.weak(p.x + 100, p.y), 3);
			conversation.setCameraZoom(1.1, 3);
		}},
		{time: 0.5, callback: function() conversation.playOpponentBubbleAnim("SpeechOpen", function() {
			conversation.playOpponentBubbleAnim("SpeechBubble");
			conversation.start();
		})}
	]);
}

function rebop(c) {
	if (c != null && c.getAnimName() == "idle" + c.idleSuffix) c.playAnim("idle" + c.idleSuffix, true, "DANCE");
}

function beatHit(beat:Int) {
	if ((beat > 176 && beat < 240) || (beat > 304 && beat < 368)) { rebop(dad); rebop(boyfriend); }
	switch (beat) {
		case 12: strumLines.members[0].members[0].visible = strumLines.members[0].members[1].visible = true;
		case 13: strumLines.members[0].members[2].visible = strumLines.members[0].members[3].visible = true;
		case 14: strumLines.members[1].members[0].visible = strumLines.members[1].members[1].visible = true;
		case 15: strumLines.members[1].members[2].visible = strumLines.members[1].members[3].visible = true;
	}
}

// ---------------- Story Mode: after the song ----------------

function makeEndCutsceneProps() {
	whittysCrack = new FunkinSprite(-980, -130);
	whittysCrack.frames = Paths.getSparrowAtlas("whitty/whittyCrack");
	for (a in ["blank", "whittySharted", "theCrack"]) whittysCrack.animation.addByPrefix(a, a, 24, false);
	whittysCrack.animation.play("blank");
	// shortcut: the mod draws the crack with the hardlight blend, which Codename doesn't have, so it is drawn normally
	insert(members.indexOf(gf), whittysCrack); // the mod's zIndex 11: above the alley floor, under the characters
	thefunnyeffect = new FunkinSprite();
	thefunnyeffect.frames = Paths.getSparrowAtlas("whitty/thefunnyeffect");
	thefunnyeffect.animation.addByPrefix("RoaringKnightAhOverlay", "RoaringKnightAhOverlay", 12, true);
	thefunnyeffect.animation.play("RoaringKnightAhOverlay");
	thefunnyeffect.cameras = [cutsceneCamera()];
	thefunnyeffect.alpha = 0;
	thefunnyeffect.blend = 9; // multiply
	thefunnyeffect.scrollFactor.set(0, 0);
	thefunnyeffect.setGraphicSize(FlxG.width, FlxG.height);
	thefunnyeffect.updateHitbox();
	add(thefunnyeffect);
	waitAsecondImWhite = new FlxSprite(-100, -100).makeGraphic(FlxG.width * 2, FlxG.height * 2, 0xFFFFFFFF);
	waitAsecondImWhite.cameras = [cutsceneCamera()];
	waitAsecondImWhite.alpha = 0;
	add(waitAsecondImWhite);
}

function onSongEnd(e) {
	if (!game.playCutscenes || hasPlayedEndCutscene) return;
	hasPlayedEndCutscene = true;
	e.cancel();
	game.canPause = false;
	whittyEndCutscene();
}

function whittyEndCutscene() {
	game.inCutscene = true;
	var w = charFocus(1);
	var wx = w.x, wy = w.y;
	function snd(name) FlxG.sound.play(Paths.sound("cutscene/overhead/ending/" + name));
	runSequence([
		{time: 0, callback: function() {
			tweenCameraTo(wx - 100, wy, 4, FlxEase.cubeInOut);
			tweenZoomTo(1, 4, FlxEase.cubeInOut);
			dad.playAnim("WhittyBallisticCutscene", true, "LOCK");
			snd("windLmao");
			FlxTween.tween(thefunnyeffect, {alpha: 0.5}, 6, {ease: FlxEase.quadOut});
			FlxTween.tween(camHUD, {alpha: 0}, 3);
		}},
		{time: 52 / 24, callback: function() snd("micBreak")},
		{time: 56 / 24, callback: function() tweenZoomTo(1.2, 1, FlxEase.expoOut)},
		{time: 86 / 24, callback: function() snd("slammin")},
		{time: 87 / 24, callback: function() {
			snd("micThrow");
			tweenCameraTo(wx - 160, wy + 100, 1, FlxEase.expoOut);
			tweenZoomTo(0.8, 1, FlxEase.expoOut);
			FlxG.camera.shake(0.0075, 0.1);
		}},
		{time: 100 / 24, callback: function() {
			tweenCameraTo(wx - 100, wy, 3.5, FlxEase.cubeInOut);
			tweenZoomTo(1.3, 3.5, FlxEase.cubeInOut);
		}},
		{time: 123 / 24, callback: function() snd("rumb")},
		{time: 128 / 24, callback: function() {
			snd("souljaboyCrank");
			whittysCrack.animation.play("whittySharted");
			FlxG.camera.shake(0.01, 0.1);
		}},
		{time: 158 / 24, callback: function() {
			snd("ouchMyToe");
			tweenCameraTo(wx - 100, wy + 20, 1, FlxEase.expoOut);
			tweenZoomTo(0.8, 1, FlxEase.expoOut);
			FlxG.camera.shake(0.01, 3);
			cutsceneCamera().shake(0.005, 3);
			FlxTween.tween(thefunnyeffect, {alpha: 1}, 1, {ease: FlxEase.expoOut});
		}},
		{time: 158 / 24 + 1, callback: function() FlxTween.tween(waitAsecondImWhite, {alpha: 1}, 2)},
		{time: 158 / 24 + 3, callback: function() {
			thefunnyeffect.alpha = 0;
			FlxTween.tween(waitAsecondImWhite, {alpha: 0}, 2);
			FlxG.camera.fade(0xFF000000, 0.01, false);
		}},
		{time: 158 / 24 + 6, callback: function() game.endSong()}
	]);
}
