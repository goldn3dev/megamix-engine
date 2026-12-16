// WhittyConvoSystem (the mod's scripts/dialogue/WhittyDialogueSystem.hxc): speech bubbles in the game world, with
// typed text, an Enter prompt, ringtone music that the characters bop to, and a list of steps the song's script gives it.
// newConversation(name) returns an object with the same fields and functions the mod's songs use, so their
// cutscenes read almost as they did. runSequence() stands in for funkin.util.Sequence.
import haxe.Json;
import flixel.addons.text.FlxTypeText;
import openfl.utils.Assets;

var game = PlayState.instance;
public var camCutscene:FlxCamera;

var live:Array<Dynamic> = [];
var sequences:Array<Array<FlxTimer>> = [];

public function cutsceneCamera() {
	if (camCutscene != null) return camCutscene;
	camCutscene = new FlxCamera();
	camCutscene.bgColor = 0;
	FlxG.cameras.add(camCutscene, false);
	return camCutscene;
}

/** funkin.util.Sequence: [{time: seconds, callback: function}], from now. Returns the timers, so it can be cancelled. **/
public function runSequence(steps:Array<Dynamic>):Array<FlxTimer> {
	var timers = [];
	for (s in steps) {
		var cb = s.callback;
		if (s.time <= 0) cb();
		else timers.push(new FlxTimer().start(s.time, function(_) cb()));
	}
	sequences.push(timers);
	return timers;
}
public function cancelSequence(timers:Array<FlxTimer>) if (timers != null) for (t in timers) t.cancel();

function textSounds(sound:String, max:Int):Array<FlxSound> {
	var out = [];
	for (i in 1...max) {
		var p = Paths.sound("textSound/" + sound + "/" + sound + "-" + i);
		if (Assets.exists(p)) out.push(FlxG.sound.load(p));
	}
	return out;
}

function addAfter(obj, zAfter) {
	var i = game.members.indexOf(zAfter);
	if (i < 0) game.add(obj); else game.insert(i + 1, obj);
}

public function newConversation(path:String, ?opponentSpeaker, ?usePlayerBubble:Bool = false, ?playerSpeaker) {
	var data:Dynamic = null;
	var file = Paths.json("dialogue/whitty-conversations/" + path);
	if (Assets.exists(file)) data = Json.parse(Assets.getText(file));
	var c:Dynamic = {};
	c.data = data;
	c.opponentSpeaker = opponentSpeaker != null ? opponentSpeaker : dad;
	c.playerSpeaker = playerSpeaker != null ? playerSpeaker : boyfriend;
	c.canContinue = false; c.dialogueAvailable = false;
	c.cutsceneSounds = []; c.music = null; c.onDialogueSkip = null;
	c.allowDialogueSkipping = true; c.allowFastForwarding = true;
	c.gfBopping = true; c.playerBopping = true;
	c.entries = null;
	c.currentConversationEntry = 0; c.currentDialogueEntry = 0; c.currentDialogueLine = 0;
	c.beatTimer = null;
	c.shakeOpponentText = false; c.shakePlayerText = false;

	function side(name) return data == null ? null : Reflect.field(data, name);
	function sub(o, name) return o == null ? null : Reflect.field(o, name);
	function or(v, d) return v == null ? d : v;

	function createBubble(bubbleData) {
		var position = or(sub(bubbleData, "position"), [0, 0]);
		var type = sub(bubbleData, "type");
		var sheet = type == null ? "TextBoxes" : "TextBoxes" + type.charAt(0).toUpperCase() + type.substr(1);
		var bubble = new FunkinSprite(position[0], position[1]);
		bubble.frames = Paths.getFrames("whitty/" + sheet);
		if (type == null) {
			for (kind in ["Speech", "Spikey", "Pissed", "Glitch"]) for (anim in ["Open", "Close", "Bubble"])
				bubble.animation.addByPrefix(kind + anim, kind + anim, 24, anim == "Bubble");
		} else if (sub(bubbleData, "animations") != null) {
			for (a in sub(bubbleData, "animations")) bubble.animation.addByPrefix(a.name, a.prefix, a.frameRate == null ? 24 : a.frameRate, a.looped == true);
		}
		bubble.animation.addByPrefix("Blank", "Blank", 24, false);
		bubble.animation.play("Blank");
		bubble.antialiasing = true;
		var z = sub(bubbleData, "zIndex");
		// zIndex 300+ in the mod is in front of everything on the stage
		if (z != null && z >= 300) game.add(bubble); else addAfter(bubble, c.opponentSpeaker);
		return bubble;
	}
	function createText(bubble, textData) {
		var offsets = or(sub(textData, "offsets"), [440, 240]);
		var t = new FlxTypeText(bubble.x + offsets[0], bubble.y + offsets[1], Std.int(or(sub(textData, "textWidth"), 550)), "", Std.int(or(sub(textData, "size"), 25)));
		t.setFormat(Paths.font("PhantomMuff 1.5.ttf"), Std.int(or(sub(textData, "size"), 25)), 0xFF000000, "center");
		t.antialiasing = true;
		t.sounds = textSounds(or(sub(textData, "sound"), "whitty"), 7);
		addAfter(t, bubble);
		return t;
	}

	c.opponentBubble = createBubble(sub(side("opponent"), "bubble"));
	c.opponentText = createText(c.opponentBubble, sub(side("opponent"), "text"));
	c.playerBubble = null; c.playerText = null;
	if (usePlayerBubble) {
		c.playerBubble = createBubble(sub(side("player"), "bubble"));
		c.playerText = createText(c.playerBubble, sub(side("player"), "text"));
	}
	c.shakeOpponentText = sub(sub(side("opponent"), "text"), "shakey") == true;
	c.shakePlayerText = sub(sub(side("player"), "text"), "shakey") == true;
	c.opponentTextPos = FlxPoint.get(c.opponentText.x, c.opponentText.y);
	c.playerTextPos = c.playerText == null ? null : FlxPoint.get(c.playerText.x, c.playerText.y);

	c.enterButton = new FunkinSprite();
	c.enterButton.frames = Paths.getFrames("whitty/enterButton");
	c.enterButton.animation.addByPrefix("pressEnter", "pressEnter", 24, false);
	c.enterButton.animation.addByPrefix("EnterPressed", "EnterPressed", 24, false);
	c.enterButton.animation.play("pressEnter");
	c.enterButton.antialiasing = true;
	c.enterButton.cameras = [cutsceneCamera()];
	c.enterButton.setPosition(0, FlxG.height - c.enterButton.height);
	c.enterButton.alpha = 0;
	game.add(c.enterButton);

	c.currentDialogueEntryData = function() {
		var d = sub(data, "dialogue");
		if (d == null || c.currentDialogueEntry < 0 || c.currentDialogueEntry >= d.length) return null;
		return d[c.currentDialogueEntry];
	};

	function showPrompt() {
		c.canContinue = true;
		c.enterButton.animation.play("pressEnter");
		FlxTween.cancelTweensOf(c.enterButton);
		FlxTween.tween(c.enterButton, {alpha: 1}, 0.5, {ease: FlxEase.quadOut});
	}
	function typingComplete(entry, speaker, talkPrefix) {
		var endsDialogue = or(entry.endsDialogue, true);
		var isEndLine = entry.autoAdvanceLine != null && entry == c.currentDialogueEntryData() && or(entry.autoLineStarts, 0) <= c.currentDialogueLine - 1;
		var isEndEntry = entry.autoAdvanceEntry != null && entry != c.currentDialogueEntryData();
		if (endsDialogue && !isEndLine && !isEndEntry) showPrompt();
		var name = speaker.getAnimName();
		if (name != null && StringTools.startsWith(name, talkPrefix) && speaker.animation.curAnim != null) speaker.animation.curAnim.looped = false;
		if (isEndLine) new FlxTimer().start(entry.autoAdvanceLine, function(_) { c.currentConversationEntry++; c.playNextDialogue(); });
		else if (isEndEntry) new FlxTimer().start(entry.autoAdvanceEntry, function(_) { c.currentConversationEntry++; c.proceed(); });
	}
	function talk(speaker, anim:String) {
		if (!speaker.hasAnimation(anim)) return;
		speaker.playAnim(anim, true, "LOCK");
		if (speaker.animation.curAnim != null) speaker.animation.curAnim.looped = true;
	}
	function applyTextData(t, bubble, pos, entry, isPlayer:Bool) {
		var td = entry.textData, bd = entry.bubbleData;
		if (sub(td, "alignment") != null) t.alignment = td.alignment;
		if (sub(td, "textWidth") != null) t.fieldWidth = td.textWidth;
		if (sub(td, "size") != null) t.size = Std.int(td.size);
		if (sub(td, "shakey") != null) { if (isPlayer) c.shakePlayerText = td.shakey; else c.shakeOpponentText = td.shakey; }
		if (sub(td, "sound") != null) t.sounds = textSounds(td.sound, or(td.maxSounds, 7));
		if (sub(bd, "position") != null) bubble.setPosition(bd.position[0], bd.position[1]);
		if (sub(bd, "flipX") != null) bubble.flipX = bd.flipX;
		if (sub(bd, "position") != null || sub(td, "offsets") != null) {
			var o = or(sub(td, "offsets"), [0, 0]);
			pos.set(bubble.x + o[0], bubble.y + o[1]);
			t.setPosition(pos.x, pos.y);
		}
	}

	c.setOpponentText = function(text:String, entry) {
		c.opponentText.prefix = "";
		c.opponentText.resetText(text);
		applyTextData(c.opponentText, c.opponentBubble, c.opponentTextPos, entry, false);
		c.opponentText.start(0.04 * or(entry.speed, 1));
		c.opponentText.completeCallback = function() typingComplete(entry, c.opponentSpeaker, "WhittyTalk");
		talk(c.opponentSpeaker, "WhittyTalk" + or(entry.talkSuffix, ""));
	};
	c.appendOpponentText = function(text:String, entry) {
		c.opponentText.prefix = c.opponentText.text;
		c.opponentText.resetText(text);
		c.opponentText.start(0.04 * or(entry.speed, 1));
		c.opponentText.completeCallback = function() typingComplete(entry, c.opponentSpeaker, "WhittyTalk");
		talk(c.opponentSpeaker, "WhittyTalk" + or(entry.talkSuffix, ""));
	};
	c.setPlayerText = function(text:String, entry) {
		c.playerText.prefix = "";
		c.playerText.resetText(text);
		applyTextData(c.playerText, c.playerBubble, c.playerTextPos, entry, true);
		c.playerText.start(0.04 * or(entry.speed, 1));
		c.playerText.completeCallback = function() typingComplete(entry, c.playerSpeaker, "picoTalk");
		talk(c.playerSpeaker, "picoTalk" + or(entry.talkSuffix, ""));
	};
	c.appendPlayerText = function(text:String, entry) {
		c.playerText.prefix = c.playerText.text;
		c.playerText.resetText(text);
		c.playerText.start(0.04 * or(entry.speed, 1));
		c.playerText.completeCallback = function() typingComplete(entry, c.playerSpeaker, "picoTalk");
		talk(c.playerSpeaker, "picoTalk" + or(entry.talkSuffix, ""));
	};
	c.resetOpponentText = function() { c.opponentText.prefix = ""; c.opponentText.resetText(""); };
	c.resetPlayerText = function() { if (c.playerText != null) { c.playerText.prefix = ""; c.playerText.resetText(""); } };

	c.playNextDialogue = function() {
		var entry = c.currentDialogueEntryData();
		if (entry == null) return;
		var line = entry.text[c.currentDialogueLine];
		var player = entry.speaker == "player";
		if (c.currentDialogueLine > 0) { if (player) c.appendPlayerText(line, entry); else c.appendOpponentText(line, entry); }
		else { if (player) c.setPlayerText(line, entry); else c.setOpponentText(line, entry); }
		c.currentDialogueLine++;
		if (c.currentDialogueLine >= entry.text.length) { c.currentDialogueLine = 0; c.currentDialogueEntry++; }
	};
	c.setEntry = function(entries) c.entries = entries;
	c.start = function() {
		if (c.entries == null) { c.playNextDialogue(); return; }
		if (Std.isOfType(c.entries, Array)) {
			if (c.currentConversationEntry >= c.entries.length) return;
			c.canContinue = false; c.dialogueAvailable = true;
			c.entries[c.currentConversationEntry]();
		} else {
			c.canContinue = false; c.dialogueAvailable = true;
			if (c.entries.exists(c.currentConversationEntry)) c.entries.get(c.currentConversationEntry)();
			else c.playNextDialogue();
		}
	};
	c.proceed = function() {
		c.enterButton.animation.play("EnterPressed");
		FlxTween.cancelTweensOf(c.enterButton);
		FlxTween.tween(c.enterButton, {alpha: 0}, 0.5, {ease: FlxEase.quadOut});
		c.start();
	};
	c.playMusic = function(path:String, ?library, ?volume:Float = 1, ?fadeLength:Float = 0) {
		c.music = FlxG.sound.load(Paths.music(path), 0, true);
		c.music.play();
		if (fadeLength == 0) c.music.volume = volume; else c.music.fadeIn(fadeLength, 0, volume);
		var bpm = 100.0;
		var meta = Paths.file("music/" + path + ".json");
		if (Assets.exists(meta)) { var m = Json.parse(Assets.getText(meta)); if (m.timeChanges != null) bpm = m.timeChanges[0].bpm; }
		if (c.beatTimer != null) c.beatTimer.cancel();
		c.beatTimer = new FlxTimer().start(60 / bpm, function(_) c.onCutsceneBeatHit(), 0);
	};
	c.setCameraPosition = function(pos, ?duration:Float = 0, ?ease) tweenCameraTo(pos.x, pos.y, duration, ease == null ? FlxEase.expoOut : ease);
	c.setCameraZoom = function(value:Float, ?duration:Float = 0, ?ease) tweenZoomTo(value, duration, ease == null ? FlxEase.expoOut : ease);
	c.playOpponentBubbleAnim = function(name:String, ?callback) {
		c.opponentBubble.animation.play(name, true);
		if (StringTools.endsWith(name, "Close")) {
			c.resetOpponentText();
			c.opponentBubble.animation.finishCallback = function(_) { c.opponentBubble.animation.finishCallback = null; c.opponentBubble.animation.play("Blank"); if (callback != null) callback(); };
		} else if (callback != null)
			c.opponentBubble.animation.finishCallback = function(_) { c.opponentBubble.animation.finishCallback = null; callback(); };
	};
	c.playPlayerBubbleAnim = function(name:String, ?callback) {
		if (c.playerBubble == null) return;
		c.playerBubble.animation.play(name, true);
		if (StringTools.endsWith(name, "Close")) {
			c.resetPlayerText();
			c.playerBubble.animation.finishCallback = function(_) { c.playerBubble.animation.finishCallback = null; c.playerBubble.animation.play("Blank"); if (callback != null) callback(); };
		} else if (callback != null)
			c.playerBubble.animation.finishCallback = function(_) { c.playerBubble.animation.finishCallback = null; callback(); };
	};
	c.playBFSingAnim = function(dir:Int) c.playerSpeaker.playSingAnim(dir, "", "SING", true);
	c.onCutsceneBeatHit = function() {
		if (c.gfBopping && gf != null) gf.dance();
		var name = c.playerSpeaker.getAnimName();
		if (c.playerBopping && (name == null || !StringTools.startsWith(name, "picoTalk") || c.playerSpeaker.isAnimFinished())) c.playerSpeaker.dance();
	};
	c.hideDialogueStuff = function() {
		FlxTween.cancelTweensOf(c.enterButton);
		FlxTween.tween(c.enterButton, {alpha: 0}, 0.5, {ease: FlxEase.quadOut});
		for (pair in [[c.opponentBubble, c.playOpponentBubbleAnim], [c.playerBubble, c.playPlayerBubbleAnim]]) {
			var bubble = pair[0];
			if (bubble == null || bubble.animation.name == null || StringTools.endsWith(bubble.animation.name, "Close")) continue;
			var type = bubble.animation.name;
			for (t in ["Open", "Close", "Bubble"]) type = StringTools.replace(type, t, "");
			if (type != "Blank") pair[1](type + "Close");
		}
	};
	c.skipDialogue = function() {
		c.hideDialogueStuff();
		if (c.music != null) c.music.fadeOut(1, 0, function(_) c.finish()); else c.finish();
	};
	c.finish = function() {
		game.inCutscene = false;
		game.startCountdown();
		FlxTween.cancelTweensOf(camHUD);
		FlxTween.tween(camHUD, {alpha: 1}, 1);
		c.opponentSpeaker.dance();
		c.playerSpeaker.dance();
		c.destroy();
	};
	c.destroy = function() {
		live.remove(c);
		if (c.beatTimer != null) c.beatTimer.cancel();
		if (c.music != null) { c.music.stop(); c.music = null; }
		for (o in [c.opponentBubble, c.opponentText, c.playerBubble, c.playerText, c.enterButton]) if (o != null) { game.remove(o, true); o.destroy(); }
		c.opponentBubble = c.opponentText = c.playerBubble = c.playerText = null;
	};
	c.update = function(elapsed:Float) {
		// IntervalShake on the text, when "shakey"
		if (c.opponentText != null) {
			if (c.shakeOpponentText) c.opponentText.setPosition(c.opponentTextPos.x + FlxG.random.float(-1, 1) * 0.01 * c.opponentText.width, c.opponentTextPos.y + FlxG.random.float(-1, 1) * 0.01 * c.opponentText.height);
			else c.opponentText.setPosition(c.opponentTextPos.x, c.opponentTextPos.y);
		}
		if (c.playerText != null) {
			if (c.shakePlayerText) c.playerText.setPosition(c.playerTextPos.x + FlxG.random.float(-1, 1) * 0.01 * c.playerText.width, c.playerTextPos.y + FlxG.random.float(-1, 1) * 0.01 * c.playerText.height);
			else c.playerText.setPosition(c.playerTextPos.x, c.playerTextPos.y);
		}
		if (!c.dialogueAvailable || game.paused) return;
		if (game.controls.ACCEPT) {
			if (c.canContinue) { c.currentConversationEntry++; c.proceed(); }
			else if (c.allowFastForwarding) {
				if (c.opponentText != null && c.opponentText._typing) c.opponentText.skip();
				else if (c.playerText != null && c.playerText._typing) c.playerText.skip();
			}
		}
		if (game.controls.BACK && c.canContinue && c.allowDialogueSkipping) {
			c.canContinue = c.dialogueAvailable = false;
			if (c.onDialogueSkip != null) c.onDialogueSkip(); else c.skipDialogue();
		}
	};
	live.push(c);
	return c;
}

function update(elapsed:Float) for (c in live.copy()) c.update(elapsed);

// the Escape key that skips a conversation must not pause the game as well
function onGamePause(e) {
	for (c in live) if (c.dialogueAvailable) { e.cancel(); return; }
}

function destroy() {
	for (s in sequences) cancelSequence(s);
	for (c in live.copy()) c.destroy();
	if (camCutscene != null && FlxG.cameras.list.contains(camCutscene)) FlxG.cameras.remove(camCutscene, true);
}
