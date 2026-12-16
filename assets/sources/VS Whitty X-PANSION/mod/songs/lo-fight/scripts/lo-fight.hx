// the mod's scripts/songs/lo-fight.hxc: in Story Mode, Whitty's intro and his talk with Boyfriend before the song,
// and the HUD fading out at the end.
var game = PlayState.instance;
var conversation;
var cityNoises;
var hasPlayedCutscene = false;
var ready = false;
var pending = false;

function postCreate() {
	ready = true;
	if (!game.playCutscenes) return;
	conversation = newConversation("lo-fight");
	conversation.onDialogueSkip = function() {
		FlxTween.cancelTweensOf(conversation.enterButton);
		FlxTween.tween(conversation.enterButton, {alpha: 0}, 0.5, {ease: FlxEase.quadOut});
		conversation.resetOpponentText();
		if (dad.getAnimName() == "WhittyTalk-back") dad.playAnim("WhittyTurnAround", true, "LOCK");
		if (!StringTools.endsWith(conversation.opponentBubble.animation.name, "Close")) conversation.playOpponentBubbleAnim("SpeechClose");
		if (conversation.music != null) conversation.music.fadeOut(1, 0);
		if (cityNoises != null) cityNoises.fadeOut(1, 0);
		conversation.setCameraPosition(charFocus(1), 3);
		conversation.setCameraZoom(stageZoom, 3);
		new FlxTimer().start(1, function(_) {
			if (cityNoises != null) cityNoises.stop();
			conversation.finish();
		});
	};
	function bfLine(sound:String, sings:Array<Dynamic>, whittyAt:Float, ?moveBubble:Bool = false) {
		conversation.resetOpponentText();
		conversation.playOpponentBubbleAnim("SpeechClose");
		var steps:Array<Dynamic> = [{time: 0.05, callback: function() {
			conversation.setCameraPosition(charFocus(0), 3);
			conversation.setCameraZoom(0.9, 3);
		}}];
		for (s in sings) {
			var dir = s[1];
			steps.push({time: s[0], callback: function() {
				if (s.length > 2) conversation.cutsceneSounds.push(FlxG.sound.play(Paths.sound("cutscene/lo-fight/" + sound)));
				conversation.playBFSingAnim(dir);
			}});
		}
		steps.push({time: whittyAt, callback: function() {
			if (moveBubble) dad.playAnim("WhittyTurnAround", true, "LOCK");
			var p = charFocus(1);
			conversation.setCameraPosition(FlxPoint.weak(p.x + 100, p.y), 3);
			conversation.setCameraZoom(1.1, 3);
			new FlxTimer().start(5 / 24, function(_) {
				if (moveBubble) { conversation.opponentBubble.setPosition(590, -60); conversation.opponentBubble.flipX = false; }
				conversation.playOpponentBubbleAnim("SpeechOpen");
			});
			new FlxTimer().start(10 / 24, function(_) {
				if (moveBubble) {
					cityNoises.fadeOut(0.5, 0);
					conversation.playMusic("whitty/lo-fight-ringtone", "shared", 0.6, 1);
				}
				conversation.playOpponentBubbleAnim("SpeechBubble");
				conversation.playNextDialogue();
			});
		}});
		runSequence(steps);
	}
	var next = function() conversation.playNextDialogue();
	conversation.setEntry([
		next,
		function() bfLine("skeepdoop", [[0.7, 0, true], [1, 1]], 1.7, true),
		next, next, next,
		function() bfLine("bipboopbeep", [[0.3, 2, true], [0.6, 1], [0.85, 3]], 1.4),
		next,
		function() bfLine("beepobapskeboop", [[0.3, 0, true], [0.6, 1], [0.9, 3], [1.3, 1], [1.45, 2], [1.55, 0]], 2.2),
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
	FlxG.camera.fade(0xFF000000, 1, true);
	runSequence([
		{time: 0, callback: function() {
			camHUD.alpha = 0;
			cityNoises = FlxG.sound.load(Paths.music("whitty/city"), 0, true);
			cityNoises.play();
			cityNoises.fadeIn(1, 0, 1);
			dad.playAnim("WhittyLoFightIntro", true, "LOCK");
			var p = charFocus(1);
			conversation.setCameraPosition(FlxPoint.weak(p.x - 550, p.y - 100), 0);
			conversation.setCameraZoom(0.8, 0);
			conversation.setCameraPosition(FlxPoint.weak(p.x - 450, p.y - 150), 3);
			conversation.setCameraZoom(1.3, 3);
			gf.alpha = 0.01; // so she isn't seen while the camera is close
		}},
		{time: 34 / 24, callback: function() FlxG.sound.play(Paths.sound("cutscene/lo-fight/rip"))},
		{time: 41 / 24, callback: function() FlxG.sound.play(Paths.sound("cutscene/lo-fight/fire"))},
		{time: 147 / 24, callback: function() {
			FlxG.sound.play(Paths.sound("cutscene/lo-fight/beepboop"));
			conversation.playBFSingAnim(2);
			tweenZoomTo(1.2, 1, FlxEase.expoOut);
			gf.alpha = 1;
		}},
		{time: 8.2, callback: function() {
			conversation.opponentBubble.flipX = true;
			conversation.playOpponentBubbleAnim("SpeechOpen");
		}},
		{time: 8.3, callback: function() conversation.start()}
	]);
}

function stepHit(curStep:Int) {
	if (curStep == 880 && PlayState.isStoryMode) FlxTween.tween(camHUD, {alpha: 0}, 2);
}
