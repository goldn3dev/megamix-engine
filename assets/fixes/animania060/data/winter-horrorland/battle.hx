// Hard's battle: press a key when the stripes meet to dodge the roots or hit back. Until it's hit, half of the health bar is the monster's.
import backend.Difficulty;
import backend.InputFormatter;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.effects.FlxFlicker;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import flixel.text.FlxTextBorderStyle;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import Reflect;
import psychlua.LuaUtils;

// [time, what, beats, without moving the camera]
var FIGHTS = [[32642, 'dodge', 4, true], [34057, 'dodge', 4], [35566, 'dodge', 4], [58396, 'attack', 5], [67830, 'dodge', 5], [69528, 'dodge', 2], [70283, 'dodge', 2], [71981, 'dodge', 4],
	[74245, 'dodge', 4], [75566, 'dodge', 2], [76321, 'dodge', 2], [79528, 'attack', 5], [93113, 'dodge', 4], [94434, 'dodge', 4], [95944, 'dodge', 4], [106698, 'attack', 5]];
var EARLY = 0.65; // beats around the last one in which the key counts
var LATE = 0.5;

var on = false;
var next = 0;
var down = ClientPrefs.data.downScroll;

var fight = null; // {dodge, beats, start, target, camera, half}
var side = 'Left';
var sucked = 1.0;

var keys = [];
var keyName = 'SPACE';

var cross = null;
var splash = null;
var counter = null;
var hint = null;
var suckBar = null;
var icon = null; // a copy, in the cross
var marks = [];
var ghost = null;

var view = null; // where the camera is held, and what it goes back to
var hinting = false;
var iconOf = null;
var ACTS = ['dodge1', 'dodge2', 'dodge3', 'parry', 'pre attack', 'attack', 'left hit', 'right hit', 'hit'];

function onCreatePost()
{
	on = Difficulty.getString(null, false).toLowerCase() == 'hard' && !game.opponentPlay;
	if(!on) return;
	findKey();

	suckBar = new FlxSprite().loadGraphic(game.healthBar.leftBar.graphic);
	suckBar.color = 0xFF362B4D;
	suckBar.clipRect = new FlxRect();
	game.healthBar.insert(game.healthBar.members.indexOf(game.healthBar.bg), suckBar);

	cross = hud(new FlxSprite().loadGraphic(Paths.image('mechanincs/FIGHTING_UI')));
	cross.setPosition(540, (down ? 0 : FlxG.height * 0.65) + 35);
	cross.alpha = 0;

	icon = hud(new FlxSprite());
	icon.visible = false;

	splash = hud(new FlxSprite(505, cross.y - 35));
	splash.frames = Paths.getSparrowAtlas('mechanincs/fighting_splash');
	splash.animation.addByPrefix('y', 'splash', 24, false);
	splash.visible = false;

	counter = hud(new FlxText(0, down ? 550 : 150, 0, '', 48));
	counter.setFormat(Paths.font('vcr.ttf'), 48, 0xFFFFFFFF, 'center');
	counter.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2);
	counter.alpha = 0;

	hint = hud(new FlxText(0, FlxG.height - 65, FlxG.width, 'PRESS ' + keyName + ' TO DODGE OR ATTACK', 32));
	hint.setFormat(Paths.font('vcr.ttf'), 32, 0xFFFFC0CB, 'center');
	hint.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2);
	hint.cameras = [game.camOther];
	hint.alpha = 0;

	for (name in ['cowbell', 'dodge', 'parry', 'attack', 'success', 'failed', 'bfhit', 'tentacle 1', 'tentacle 2']) Paths.sound('mechanics/' + name);
	Paths.getSparrowAtlas('mechanincs/ratings');

	if(ClientPrefs.data.lowQuality) return;
	ghost = new Character(0, 0, game.boyfriend.curCharacter, true);
	ghost.skipDance = true;
	ghost.active = false;
	ghost.alpha = 0;
	ghost.color = 0xFF66FFFF;
	ghost.blend = LuaUtils.blendModeFromString('add');
	game.insert(game.members.indexOf(game.boyfriendGroup) + 1, ghost);
}

// What's set as "accept", if it isn't a note or pauses
function findKey()
{
	var taken = [];
	for (name in ['note_left', 'note_down', 'note_up', 'note_right', 'pause', 'reset'])
		for (key in ClientPrefs.keyBinds.get(name)) taken.push(key);
	for (key in ClientPrefs.keyBinds.get('accept').concat([32, 16, 17])) // space, shift, control
		if(key > 0 && !taken.contains(key) && keys.length == 0) keys.push(key);
	keyName = InputFormatter.getKeyName(keys[0]).toUpperCase();
}

function hud(spr)
{
	spr.cameras = [game.camHUD];
	spr.scrollFactor.set();
	spr.antialiasing = ClientPrefs.data.antialiasing;
	game.add(spr);
	return spr;
}

function beatTime()
	return Conductor.songPosition / Conductor.crochet;

function pressed()
	return FlxG.keys.anyJustPressed(keys) || FlxG.gamepads.anyJustPressed(4) || FlxG.gamepads.anyJustPressed(5); // the shoulder buttons

function onUpdate(elapsed)
{
	if(!on || game.isDead || game.startingSong || game.endingSong) return;

	while(next < FIGHTS.length && FIGHTS[next][0] <= Conductor.songPosition)
	{
		var what = FIGHTS[next++];
		if(Conductor.songPosition - what[0] < Conductor.crochet / 2) start(what[1] == 'dodge', what[2], what[3] != true);
	}

	for (name in ['Left', 'Right'])
	{
		var root = getVar('tentacle' + name);
		if(root.animation.curAnim == null || root.animation.curAnim.finished) root.alpha = 0;
		if(name == 'Right') root.offset.x = root.animation.curAnim != null && root.animation.curAnim.name == 'attack' ? 775 : 0;
	}
	if(splash.animation.curAnim != null && splash.animation.curAnim.finished) splash.visible = false;

	if(fight == null) return;
	if(fight.target != null)
	{
		var late = beatTime() - fight.target;
		if(late >= -EARLY && late <= LATE && (game.cpuControlled ? late >= 0 : pressed())) return end(judge(late * Conductor.crochet - ClientPrefs.data.ratingOffset));
	}
	if(beatTime() >= fight.start + fight.beats + 1) end(fight.target == null ? null : 'missed'); // null: there was no time to see it coming
}

function judge(late)
{
	late = Math.abs(late / game.playbackRate);
	return late <= 45 ? 'sick' : late <= 90 ? 'good' : late <= 135 ? 'bad' : late <= 160 ? 'shit' : 'missed';
}

function onUpdatePost(elapsed)
{
	if(!on || game.isDead) return;
	game.health = Math.min(game.health, 2 - sucked);

	var bar = game.healthBar;
	suckBar.scale.set(bar.leftBar.scale.x, bar.leftBar.scale.y);
	suckBar.updateHitbox();
	suckBar.setPosition(bar.leftBar.x, bar.leftBar.y);
	suckBar.offset.set(bar.leftBar.offset.x, bar.leftBar.offset.y);
	suckBar.flipY = bar.leftBar.flipY;
	suckBar.visible = sucked > 0;
	suckBar.clipRect = new FlxRect(bar.barOffset.x, bar.barOffset.y, bar.barWidth / 2 * sucked, bar.barHeight);

	holdCamera(elapsed);
}

// ---- Camera ----

function holdCamera(elapsed)
{
	if(view == null) return;
	if(game.camFollow.x != view.x || game.camFollow.y != view.y) view.follow = [game.camFollow.x, game.camFollow.y];
	if(game.defaultCamZoom != 0.56) view.zoom = game.defaultCamZoom;

	if(fight == null)
	{
		game.camFollow.setPosition(view.follow[0], view.follow[1]);
		game.defaultCamZoom = view.zoom;
		view = null;
		return;
	}
	var part = 1 - Math.exp(-elapsed * 60 * 0.04 * game.playbackRate);
	view.x += (100 - view.x) * part;
	view.y += (-200 - view.y) * part;
	view.now += (0.56 - view.now) * (1 - Math.exp(-elapsed * 3.125 * game.playbackRate));
	game.camFollow.setPosition(view.x, view.y);
	FlxG.camera.snapToTarget();
	FlxG.camera.zoom = view.now;
	game.defaultCamZoom = 0.56;
}

// ---- Fights ----

function start(dodge, beats, camera)
{
	if(fight != null) return;
	fight = {dodge: dodge, beats: beats, start: Math.floor(beatTime()), target: null, half: beats == 2};
	if(dodge)
	{
		side = FlxG.random.bool(50) ? 'Left' : 'Right';
		fade(getVar('snowman'), {alpha: 0.4}, 0.25, FlxEase.backOut, 0);
		if(camera) view = {x: FlxG.camera.scroll.x + FlxG.width / 2, y: FlxG.camera.scroll.y + FlxG.height / 2, now: FlxG.camera.zoom, follow: [game.camFollow.x, game.camFollow.y], zoom: game.defaultCamZoom};
	}

	setCounter(Std.string(beats - 1), 0xFFFFFFFF);
	fade(counter, {alpha: 0.9}, 0.5, FlxEase.cubeOut, 0);

	FlxTween.cancelTweensOf(cross);
	FlxTween.cancelTweensOf(cross.scale);
	cross.angle = -55;
	cross.alpha = 0;
	cross.scale.set(1.5, 1.5);
	fade(cross, {angle: 0, alpha: 0.6}, 18 / 24, FlxEase.cubeOut, 0);
	fade(cross.scale, {x: 1, y: 1}, 18 / 24, FlxEase.cubeOut, 0);
	showIcon(dodge ? game.iconP1 : game.iconP2);
}

function setCounter(text, color)
{
	counter.text = text;
	counter.color = color;
	counter.updateHitbox();
	var strums = game.playerStrums.members;
	counter.x = (strums[0].x + strums[3].x + strums[3].width - counter.width) / 2;
}

function onStepHit()
{
	if(fight == null || !fight.half || curStep % 4 != 2) return;
	fight.half = false;
	tick(1.25);
}

function onBeatHit()
{
	if(!on) return;
	if((curBeat >= 8 && curBeat < 16) != hinting) showHint(!hinting);
	if(fight == null) return;

	bopIcon();
	var passed = curBeat - fight.start;
	if(passed < 1 || passed >= fight.beats) return;

	tick(fight.half ? 1.25 : fight.dodge ? 1 : 1.1);
	if(passed < fight.beats - 1)
	{
		setCounter(Std.string(fight.beats - passed - 1), 0xFFFFFFFF);
		spawnMarks('beat-dot', 2, 1.8, 0.5, 1);
	}
	else
	{
		setCounter(keyName, 0xFFFF6D96);
		if(!fight.dodge) act(game.boyfriend, 'pre attack');
		spawnMarks('beat-stripe', 2.3, 2.1, 1, 0.9);
		fight.target = curBeat + 1;
	}
	counter.scale.set(1.2, 1.2);
	fade(counter.scale, {x: 1, y: 1}, 0.25, FlxEase.cubeOut, 0);
}

function showHint(show)
{
	hinting = show;
	fade(hint, {alpha: show ? 1 : 0}, show ? 1.25 : 2.25, show ? FlxEase.cubeOut : FlxEase.sineIn, 0);
	fade(hint.scale, show ? {x: 1.1, y: 1.1} : {x: 0.9, y: 0.9}, show ? 1.25 : 2.25, show ? FlxEase.cubeOut : FlxEase.sineIn, 0);
}

function tick(pitch)
{
	sound('cowbell', 1, pitch);
	if(fight.dodge) root('tick');
}

function root(anim)
{
	var spr = getVar('tentacle' + side);
	spr.alpha = 1;
	spr.animation.play(anim, true);
}

// From both sides to the cross
function spawnMarks(image, left, right, alpha, beats)
{
	for (i in 0...2)
	{
		var mark = hud(new FlxSprite().loadGraphic(Paths.image('mechanincs/' + image)));
		mark.flipX = i == 1;
		mark.alpha = 0;
		mark.setPosition(cross.x + cross.width / 2 + 180 * (i == 0 ? -left : right), cross.y + (cross.height - mark.height) / 2);
		fade(mark, {alpha: alpha}, 0.1, FlxEase.quadOut, 0);
		FlxTween.tween(mark, {x: cross.x + (cross.width - mark.width) / 2}, Conductor.crochet / 1000 * beats / game.playbackRate, {onComplete: function(_) mark.visible = false});
		marks.push(mark);
	}
}

function end(rating)
{
	var dodge = fight.dodge;
	fight = null;
	fade(counter, {alpha: 0}, 0.5, FlxEase.cubeOut, 0);
	if(dodge) fade(getVar('snowman'), {alpha: 1}, 0.25, FlxEase.backOut, 0.8);

	for (mark in marks)
	{
		FlxTween.cancelTweensOf(mark);
		game.remove(mark, true);
		mark.destroy();
	}
	marks = [];
	cross.scale.set(0.9, 0.9);
	fade(cross, {alpha: 0}, 7 / 24, FlxEase.quartOut, 1 / 24);
	fade(cross.scale, {x: 1.4, y: 1.4}, 7 / 24, FlxEase.quartOut, 1 / 24);
	returnIcon();
	if(rating == null) return;

	popUp(rating);
	if(rating == 'missed')
	{
		if(dodge) getHit();
		else
		{
			sound('failed', 1, 1);
			act(game.boyfriend, 'singLEFTmiss');
		}
		return;
	}
	splash.angle = FlxG.random.float(-50, 50);
	splash.animation.play('y', true);
	splash.visible = true;
	if(dodge) dodged();
	else attacked(rating);
}

function dodged()
{
	root('attack');
	sound('tentacle ' + FlxG.random.int(1, 2), 1, 1);
	if(game.health <= 0.5)
	{
		sound('parry', 1, 1);
		act(game.boyfriend, 'parry');
		after(0.5, function() game.health += 0.45);
		return;
	}
	sound('dodge', 1, 1);
	act(game.boyfriend, 'dodge' + (FlxG.random.bool(50) ? 1 : side == 'Left' ? 2 : 3));
	if(ghost == null) return;
	ghost.setPosition(game.boyfriend.x, game.boyfriend.y);
	ghost.playAnim(game.boyfriend.getAnimationName(), true);
	ghost.shader = game.boyfriend.shader;
	ghost.alpha = 0.8;
	fade(ghost, {x: ghost.x + (side == 'Left' ? 230.5 : -230.5), alpha: 0}, 1, FlxEase.cubeOut, 0);
}

function attacked(rating)
{
	sound('attack', 1, FlxG.random.float(0.9, 1.1));
	sound('success', 0.8, 1);
	act(game.boyfriend, 'attack');
	game.health += 0.35;
	var less = rating == 'sick' ? 0.5 : rating == 'good' ? 0.335 : rating == 'shit' ? 0.15 : 0.05;
	after(0.15, function() {
		act(game.dad, 'hit');
		game.camGame.shake(0.005, 0.15);
		FlxTween.num(sucked, Math.max(0, sucked - less), 0.25, {ease: FlxEase.sineInOut}, function(value) sucked = value);
		flicker(game.iconP2);
	});
	after(0.6, function() if(game.dad.getAnimationName() == 'hit') game.dad.specialAnim = false);
}

function getHit()
{
	root('attack');
	sound('bfhit', 1, 1);
	sound('tentacle ' + FlxG.random.int(1, 2), 1, 1);
	act(game.boyfriend, side.toLowerCase() + ' hit');
	game.health -= 0.4;
	after(0.1, function() game.camGame.shake(0.005, 0.15));
	after(0.15, function() {
		flicker(game.boyfriend);
		flicker(game.iconP1);
	});
}

function flicker(spr)
{
	if(ClientPrefs.data.flashing) FlxFlicker.flicker(spr, 1.5, 1 / 30);
}

function popUp(rating)
{
	var spr = hud(new FlxSprite());
	spr.frames = Paths.getSparrowAtlas('mechanincs/ratings');
	spr.animation.addByPrefix('y', rating, 24, false);
	spr.animation.play('y');
	spr.updateHitbox();
	spr.x = (FlxG.width - spr.width) / 2;
	spr.y = down ? cross.y + cross.height + 10 : cross.y - spr.height - 10;
	spr.acceleration.y = 550;
	spr.velocity.set(-FlxG.random.int(0, 10), -FlxG.random.int(140, 175));
	spr.angle = FlxG.random.int(-5, 5);
	spr.angularVelocity = FlxG.random.int(-5, 5);
	spr.scale.set(0.85, 0.85);
	fade(spr.scale, {x: 1, y: 1}, Conductor.crochet / 2000, FlxEase.bounceOut, 0);
	FlxTween.tween(spr, {alpha: 0}, 0.1, {startDelay: Conductor.crochet / 1000, onComplete: function(_) {
		game.remove(spr, true);
		spr.destroy();
	}});
}

// ---- The icon in the cross ----

function showIcon(of)
{
	if(iconOf != null) iconOf.visible = !ClientPrefs.data.hideHud;
	iconOf = of;
	FlxTween.cancelTweensOf(icon);
	FlxTween.cancelTweensOf(icon.scale);
	icon.frames = of.frames;
	icon.animation.addByPrefix('idle', 'basic0', 24, true);
	icon.animation.play('idle', true);
	icon.flipX = of.flipX;
	icon.scale.set(of.scale.x, of.scale.y);
	icon.updateHitbox();
	icon.setPosition(of.x, of.y);
	icon.visible = !ClientPrefs.data.hideHud;
	of.visible = false;
	var size = 125 / Math.max(icon.frameWidth, icon.frameHeight);
	icon.scale.set(size, size);
	icon.updateHitbox();
	fade(icon, {x: cross.x + (cross.width - icon.width) / 2, y: cross.y + (cross.height - icon.height) / 2}, 9 / 24, FlxEase.quartIn, 0);
}

function bopIcon()
{
	if(icon.frames == null) return;
	var size = 125 / Math.max(icon.frameWidth, icon.frameHeight);
	icon.scale.set(size * 1.2, size * 1.2);
	fade(icon.scale, {x: size * 0.9, y: size * 0.9}, 0.2, FlxEase.sineOut, 0);
}

function returnIcon()
{
	var of = iconOf;
	FlxTween.cancelTweensOf(icon);
	FlxTween.tween(icon, {x: of.x + (of.width - icon.width) / 2, y: of.y + (of.height - icon.height) / 2}, 9 / 24 / game.playbackRate, {ease: FlxEase.quartIn, onComplete: function(_) {
		icon.visible = false;
		if(iconOf == of) iconOf = null;
		of.visible = !ClientPrefs.data.hideHud;
	}});
}

// ---- Animations that notes don't interrupt ----

function act(char, anim)
{
	if(!char.hasAnimation(anim)) return;
	char.playAnim(anim, true);
	char.specialAnim = true;
}

function acting(char)
	return char.specialAnim && ACTS.contains(char.getAnimationName()) && !char.isAnimationFinished();

function goodNoteHitPre(note)
	if(on && !note.gfNote && acting(game.boyfriend)) note.noAnimation = true;

function opponentNoteHitPre(note)
	if(on && acting(game.dad)) note.noAnimation = true;

// ---- Helpers ----

function fade(object, values, time, ease, delay)
{
	FlxTween.cancelTweensOf(object, Reflect.fields(values));
	FlxTween.tween(object, values, time / game.playbackRate, {ease: ease, startDelay: delay});
}

function after(time, what)
	new FlxTimer().start(time / game.playbackRate, function(_) if(!game.isDead) what());

function sound(name, volume, pitch)
{
	var snd = FlxG.sound.play(Paths.sound('mechanics/' + name), volume);
	if(snd != null) snd.pitch = pitch;
}

function onGameOver()
{
	game.boyfriend.visible = true; // it may be flickering
	return Function_Continue;
}
