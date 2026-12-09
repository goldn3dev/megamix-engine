// Animania's HUD: health bar, animated icons, score, full combo badge and rating popups.
//
// For song scripts:
// - setVar('animaniaHud', false) in onCreate (not onCreatePost) keeps Psych's own HUD for that song.
// - The health bar and icons are Psych's own, with new art: move and fade game.healthBar, game.iconP1/iconP2.
//   The icons' position comes from the bar, so moving the bar is enough.
// - The score and the badge follow game.scoreTxt's x, y, alpha and visible (it's still there, only without text);
//   the popups game.comboGroup's visible.

var UI = 'ui/ratings/GAMEPLAY_UI_ASSETS';
var NUMBERS = ['zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine'];
var BAR_WIDTH = 728;
// Where the original's stages put the rating popups
var POPUP_PLACES = [
	'mainStageAmTake' => [-35, 100],
	'phoneCallStreet' => [180, 500],
	'xMasCityMallAmTake' => [-450, -150],
	'xMasCityMallAmTakeDark' => [-450, -150],
	'xMasCityMallNastyAmTake' => [-630, -525]
];
var ICON_SIZES = ['parents-amtake' => 1.2, 'komi' => 0.9, 'tadano' => 0.9];
var ICON_PLACES = ['bf-amtake' => [10, -10], 'dad-amtake' => [-10, -20], 'parents-amtake' => [0, -10], 'extra/monster-boss' => [-10, -10], 'komi' => [10, 0], 'tadano' => [-5, -5]];
var FACING_LEFT = ['bf-amtake', 'komi'];

var on = false;
var full = false; // with the score and the ratings
var down = false;
var shownHealth = 1.0;
var smoothHealth = null;
var icons = [];
var digits = [];
var label = null;
var badge = null;
var badgeShade = null;
var badgeGone = false;
var scorePlace = [0.0, 0.0];
var shownScore = 0;
var badgePlace = null;
var popups = [];
var popupCam = null;
var lastCombo = 0;
var otherBlot = true;
var BLOT_COLORS = [[0x66, 0x66, 0xFF], [0xFF, 0x66, 0xCC], [0xFF, 0xCC, 0x99], [0x66, 0xFF, 0x99]];
var BLOT_COMBOS = [0, 50, 100, 200];

function onCreatePost()
{
	var song = game.songName;
	full = ['tutorial', 'bopeebo', 'fresh', 'dadbattle', 'cocoa', 'eggnog', 'winter-horrorland', 'test'].contains(song);
	on = (full || song == 'phone-call') && getVar('animaniaHud') != false;
	if (!on) return;
	down = ClientPrefs.data.downScroll;

	makeBar();
	icons = [makeIcon(game.iconP1, true), makeIcon(game.iconP2, false)];
	game.iconsAnimations = false;
	game.updateIconsScale = function(elapsed) {};
	game.updateIconsPosition = function() {};

	game.updateScoreText = function() {};
	game.scoreTxt.text = '';
	game.showRating = game.showCombo = game.showComboNum = false;
	if (full)
	{
		makeScore();
		makePopupCamera();
	}
}

// HEALTH BAR

function makeBar()
{
	var bar = game.healthBar;
	bar.bg.loadGraphic(Paths.image('ui/healthbar/HEALTHBAR'));
	for (side in [bar.leftBar, bar.rightBar]) side.loadGraphic(Paths.image('ui/healthbar/WHITEBAR'));
	bar.barOffset.set(0, 0);
	bar.barWidth = BAR_WIDTH;
	bar.barHeight = 37;
	for (side in [bar.leftBar, bar.rightBar]) // the bar stretches them to its outline's size
	{
		side.scale.set(1, 1);
		side.updateHitbox();
		side.offset.set(-24, down ? -10 : -5);
		side.flipY = down;
	}
	bar.bg.flipY = down;
	bar.screenCenter(0x01);
	bar.y = FlxG.height * (down ? 0.05 : 0.9);
	colorBar();

	var health = bar.valueFunction;
	shownHealth = health();
	bar.valueFunction = function() return shownHealth;
	smoothHealth = function(elapsed) shownHealth = ease(shownHealth, health(), elapsed, 0.42);
	bar.percent = shownHealth * 50;
	bar.updateBar();
}

function colorBar()
{
	if (full) game.healthBar.setColors(0xFFFF0000, 0xFF66FF33);
	else game.healthBar.setColors(0xFF794F92, 0xFF7D6EC7);
}

function onEvent(name, value1, value2, time)
	if (on && name == 'Change Character') colorBar();

// Gets to 1% of the distance in that many seconds
function ease(from, to, elapsed, seconds)
	return to + (from - to) * Math.pow(0.01, elapsed / seconds);

// ICONS

function makeIcon(icon, player)
{
	icon.autoAdjustOffset = false;
	var me = {icon: icon, player: player, char: null, animated: false, size: 125.0, singing: 0.0};
	dressIcon(me);
	me.size = iconSize(me);
	return me;
}

function iconSize(me)
	return 125 * (ICON_SIZES.exists(me.char) ? ICON_SIZES.get(me.char) : 1);

function dressIcon(me)
{
	var icon = me.icon;
	me.char = icon.getCharacter();
	me.animated = Paths.fileExists('images/icons/icon-' + me.char + '.xml', 'TEXT') || Paths.fileExists('images/icons/' + me.char + '.xml', 'TEXT');
	if (!me.animated || me.char == 'face')
	{
		me.animated = false;
		icon.flipX = false;
		return;
	}

	var anims = [
		'idle' => 'basic0', 'winning' => 'win0', 'losing' => 'lose0', 'death' => 'predeath0',
		'toWinning' => 'basic-to-win0', 'fromWinning' => 'win-to-basic0', 'toLosing' => 'basic-to-lose0',
		'fromLosing' => 'lose-to-basic0', 'toDeath' => 'lose-to-predeath0', 'fromDeath' => 'predeath-to-lose0'
	];
	if (me.char == 'komi')
	{
		for (anim in ['winning', 'death', 'toWinning', 'fromWinning', 'toDeath', 'fromDeath']) anims.remove(anim);
		for (i in 0...4)
		{
			var dir = ['right', 'down', 'up', 'left'][i];
			anims.set('sing' + i, dir + '0');
			anims.set('sing' + i + '-alt', 'alt ' + dir + '0');
		}
	}
	for (anim in anims.keys()) icon.animation.addByPrefix(anim, anims.get(anim), 24, false);
	icon.flipX = me.player != FACING_LEFT.contains(me.char);
	icon.animation.play('idle', true);
}

// What each animation leads to, for a health of 0 to 2
function nextAnim(me, health)
{
	var anim = me.icon.animation.curAnim == null ? '' : me.icon.animation.curAnim.name;
	var finished = me.icon.animation.finished;
	switch (anim)
	{
		case 'idle': return health > 1.6 ? 'toWinning' : (health < 0.5 ? 'toLosing' : anim);
		case 'winning': return health < 1.6 ? 'fromWinning' : anim;
		case 'losing': return health < 0.25 ? 'toDeath' : (health > 0.5 ? 'fromLosing' : anim);
		case 'death': return health > 0.5 ? 'idle' : (health > 0.25 ? 'fromDeath' : anim);
		case 'toWinning': return finished ? 'winning' : anim;
		case 'toLosing', 'fromDeath': return finished ? 'losing' : anim;
		case 'toDeath': return finished ? 'death' : anim;
		case 'fromWinning', 'fromLosing': return finished ? 'idle' : anim;
	}
	return 'idle';
}

function updateIcon(me, elapsed)
{
	var icon = me.icon;
	var bar = game.healthBar;
	if (me.char != icon.getCharacter()) dressIcon(me);

	var left = (bar.leftToRight ? bar.percent : 100 - bar.percent) / 100;
	var health = me.player ? bar.percent / 50 : 2 - bar.percent / 50;
	if (!me.animated) icon.showLosing(health < 0.4);
	else if (me.singing > 0) me.singing -= elapsed;
	else
	{
		var anim = nextAnim(me, health);
		if ((icon.animation.curAnim == null || icon.animation.curAnim.name != anim) && icon.animation.getByName(anim) != null) icon.animation.play(anim, true);
	}

	me.size = ease(me.size, iconSize(me), elapsed, 0.512);
	var scale = me.size / Math.max(icon.frameWidth, icon.frameHeight);
	icon.scale.set(scale, scale);
	icon.updateHitbox();

	var dip = Math.cos((bar.percent / 50 - 1) * 2) * 15;
	var y = bar.bg.y + (down ? 28 : 23) - icon.height / 2;
	var place = ICON_PLACES.exists(me.char) ? ICON_PLACES.get(me.char) : [0, 0];
	icon.y = down ? Math.max(y + 20 - dip, bar.bg.y - 36) : Math.min(y - 10 + dip + place[1], bar.bg.y + 72 - icon.height); // on the screen
	icon.x = bar.bg.x + 24 + BAR_WIDTH * left - (me.player ? 20 : icon.width - 20) + place[0];
	icon.angle = Math.max(0, 0.25 - health) * (me.player ? 50 : -30);
}

function opponentNoteHit(note)
{
	if (!on) return;
	for (me in icons)
		if (me.char == 'komi' && me.animated && !note.isSustainNote)
		{
			me.icon.animation.play('sing' + note.noteData + (game.healthBar.percent > 75 ? '-alt' : ''), true);
			me.singing = 0.67;
		}
}

// SCORE AND FULL COMBO BADGE

function hudSprite(anims)
{
	var spr = new FlxSprite();
	spr.frames = Paths.getSparrowAtlas(UI);
	for (i in 0...anims.length) spr.animation.addByPrefix('a' + i, anims[i], 24, false);
	spr.animation.play('a0', true);
	spr.antialiasing = ClientPrefs.data.antialiasing;
	spr.scrollFactor.set();
	return spr;
}

function makeScore()
{
	scorePlace = [game.scoreTxt.x, game.scoreTxt.y];
	var prefix = down ? 'downscroll ' : '';

	label = hudSprite([prefix + 'score']);
	label.scale.set(0.55, 0.55);
	label.updateHitbox();
	label.setPosition(FlxG.width - label.width - 5, down ? 64 : FlxG.height - label.height - 62);
	game.uiGroup.insert(0, label);

	var scale = 0.75;
	var right = FlxG.width - 5.0;
	for (i in 0...9)
	{
		var num = hudSprite([for (name in NUMBERS) prefix + name]);
		num.scale.set(scale, scale);
		num.updateHitbox();
		var x = right - num.width;
		var y = down ? 5 : FlxG.height - num.height - 5;
		num.visible = i == 0;
		game.uiGroup.insert(0, num);
		digits.push({spr: num, x: x, y: y, scale: scale, shown: i == 0});
		right = x + 10;
		scale *= 0.8825;
	}

	badgeShade = hudSprite(['full combo']);
	badge = hudSprite(['full combo']);
	for (spr in [badgeShade, badge]) game.uiGroup.add(spr);
	badge.setPosition(20, down ? 20 : FlxG.height - badge.height);
	badgePlace = {x: 20.0, angle: 0.0, alpha: 0.0, scale: 0.8};
}

function updateScoreSprites()
{
	var txt = game.scoreTxt;
	var x = txt.x - scorePlace[0];
	var y = txt.y - scorePlace[1];

	var score = Std.int(Math.max(0, game.songScore));
	if (score != shownScore)
	{
		shownScore = score;
		var text = Std.string(score);
		for (i in 0...digits.length)
		{
			var num = digits[i];
			num.shown = i < text.length;
			if (num.shown) num.spr.animation.play('a' + text.charAt(text.length - 1 - i), true);
		}
	}

	// It wobbles more the higher the score is
	var time = Conductor.songPosition * 0.001;
	var wild = Math.min(1.5, Math.max(0, score - 10000) / 90000);
	var tilt = down ? -3 : 0;
	for (i in 0...digits.length)
	{
		var num = digits[i];
		var spr = num.spr;
		var phase = i * 0.55;
		spr.visible = txt.visible && num.shown;
		spr.alpha = txt.alpha;
		spr.angle = tilt;
		spr.setPosition(num.x + x, num.y + y);
		if (wild <= 0) continue;
		spr.x -= Math.cos(time * 2 + phase) * (0.12 + wild * 0.55);
		spr.y -= Math.sin(time * 2.6 + phase) * (0.25 + wild * 1.2);
		var scale = num.scale + Math.sin(time * 3.2 + phase) * (0.002 + wild * 0.01);
		spr.scale.set(scale, scale);
		spr.angle += Math.sin(time * 1.8 + phase) * (0.2 + wild * 0.8);
	}
	label.visible = txt.visible;
	label.alpha = txt.alpha;
	label.setPosition(FlxG.width - label.width - 5 + x, (down ? 64 : FlxG.height - label.height - 62) + y);
	label.angle = down ? -3.25 : 0;
	if (wild > 0)
	{
		label.x -= Math.cos(time * 1.7) * (0.08 + wild * 0.35);
		label.y += Math.sin(time * 2) * (0.15 + wild * 0.65);
		label.angle += Math.sin(time * 1.4) * (0.15 + wild * 0.5);
	}

	for (spr in [badge, badgeShade])
	{
		spr.visible = txt.visible && badgePlace.alpha > 0.01;
		spr.setPosition(badgePlace.x + x, (down ? 20 : FlxG.height - badge.height) + y);
		spr.angle = badgePlace.angle;
		spr.scale.set(badgePlace.scale, badgePlace.scale);
	}
	badge.alpha = txt.alpha * badgePlace.alpha;
	badgeShade.x -= 5;
	badgeShade.y -= 5;
	var alpha = badge.alpha * 0.9;
	if (badgeGone) badgeShade.visible = false;
	else if (perfect()) badgeShade.setColorTransform(1, 1, 0, alpha, 255, 255, 0, 0);
	else badgeShade.setColorTransform(1, 0, 1, alpha, 255, 0, 255, 0);
}

function perfect()
	return game.songMisses == 0 && game.ratingsData[1].hits + game.ratingsData[2].hits + game.ratingsData[3].hits == 0;

function badgeTween(to, time, easing)
{
	FlxTween.cancelTweensOf(badgePlace);
	FlxTween.tween(badgePlace, to, time / game.playbackRate, {ease: easing});
}

// RATING POPUPS

// They're in the stage, but zoom half as much as it does
function makePopupCamera()
{
	popupCam = new FlxCamera();
	popupCam.bgColor = 0x00000000;
	FlxG.cameras.insert(popupCam, FlxG.cameras.list.indexOf(game.camHUD), false);
	Paths.getSparrowAtlas(UI);
}

function updatePopupCamera()
{
	var cam = game.camGame;
	popupCam.scroll.set(cam.scroll.x, cam.scroll.y);
	popupCam.zoom = 1 + (cam.zoom - 1) * 0.5;
	popupCam.angle = cam.angle;
	popupCam.alpha = cam.alpha;
	popupCam.visible = cam.visible && game.comboGroup.visible;
}

function mix(a, b, t)
	return FlxColor.fromRGB(Std.int(FlxMath.lerp(a[0], b[0], t)), Std.int(FlxMath.lerp(a[1], b[1], t)), Std.int(FlxMath.lerp(a[2], b[2], t)));

function clearPopups()
{
	for (spr in popups)
	{
		FlxTween.cancelTweensOf(spr);
		game.remove(spr, true);
		spr.destroy();
	}
	popups = [];
}

function popupSprite(anim)
{
	var spr = new FlxSprite();
	spr.frames = Paths.getSparrowAtlas(UI);
	if (anim != null)
	{
		spr.animation.addByPrefix('y', anim, 24, false);
		spr.animation.play('y');
	}
	popups.push(spr);
	return spr;
}

function popup(rating, combo)
{
	if (!full || ClientPrefs.data.hideHud) return;
	clearPopups();
	var fail = rating == 'fuck up';
	var place = POPUP_PLACES.exists(PlayState.curStage) ? POPUP_PLACES.get(PlayState.curStage) : [0, 0];
	var offsets = ClientPrefs.data.comboOffset;

	var blot = popupSprite(null);
	blot.animation.addByPrefix('blot1', 'blot0', 24, false);
	blot.animation.addByPrefix('blot2', 'blot 2', 24, false);
	blot.setPosition(FlxG.width * 0.474 + place[0] + offsets[0], FlxG.height * 0.45 - 60 + place[1] - offsets[1]);
	blot.setGraphicSize(Std.int(blot.width * 0.6));
	blot.updateHitbox();
	blot.offset.x += 15;
	otherBlot = !otherBlot;
	blot.animation.play(otherBlot ? 'blot1' : 'blot2');
	if (!otherBlot) blot.offset.y += 15;
	blot.origin.set(blot.frameWidth * 0.4, blot.frameHeight * 0.4);

	var rgb = [128, 128, 128];
	if (!fail)
	{
		var step = combo < 50 ? 0 : (combo < 100 ? 1 : 2);
		var t = Math.min(1, (combo - BLOT_COMBOS[step]) / (BLOT_COMBOS[step + 1] - BLOT_COMBOS[step]));
		rgb = [for (i in 0...3) FlxMath.lerp(BLOT_COLORS[step][i], BLOT_COLORS[step + 1][i], t)];
	}
	blot.color = mix(rgb, rgb, 0);
	game.timeBar.leftBar.color = blot.color;

	var word = popupSprite(null);
	word.animation.addByPrefix('y', rating, 24, false);
	word.setPosition(blot.x - 100, blot.y + 35);
	word.setGraphicSize(Std.int(word.width * 0.55));
	word.updateHitbox();
	word.animation.play('y');
	if (rating == 'good') word.offset.set(-10, -10);
	else word.offset.set(0, 0);

	if (combo >= 25)
	{
		var comboSpr = popupSprite('combo');
		comboSpr.setGraphicSize(Std.int(comboSpr.width * 0.55));
		comboSpr.updateHitbox();
		comboSpr.setPosition(word.x + word.width - comboSpr.width / 1.5, word.y + word.height);
	}
	if (combo >= 15)
	{
		var text = StringTools.lpad(Std.string(combo), '0', 3);
		var last = null;
		for (i in 0...text.length)
		{
			var num = popupSprite(NUMBERS[Std.parseInt(text.charAt(i))]);
			num.scale.set(0.45 + i * 0.1, 0.45 + i * 0.1);
			num.updateHitbox();
			if (last == null) num.setPosition(blot.x + blot.width * 0.65 + offsets[2], blot.y + blot.height * 1.25 - num.height / 2 * num.scale.y - offsets[3]);
			else num.setPosition(last.x + last.frameWidth * 0.75 * last.scale.x, last.y + last.height / 2 * last.scale.y - num.height / 1.725 * num.scale.y);
			num.angularVelocity = FlxG.random.int(-15, 15);
			last = num;
		}
	}
	else
	{
		word.x += 50;
		word.y += 50 - blot.offset.y / 2;
	}

	var rate = game.playbackRate;
	var beat = Conductor.crochet * 0.001 * (fail ? 1.25 : 1) / rate;
	var white = [255, 255, 255];
	var colored = perfect() && !fail;
	for (spr in popups)
	{
		spr.cameras = [popupCam];
		spr.scrollFactor.set(0.85, 0.85);
		spr.antialiasing = ClientPrefs.data.antialiasing;
		spr.acceleration.y = 650 * rate * rate;
		spr.velocity.y -= FlxG.random.int(160, 175) * rate;
		spr.velocity.x -= FlxG.random.int(0, 10) * rate;
		spr.angle = FlxG.random.int(-5, 5);
		spr.angularVelocity += FlxG.random.int(-5, 5);
		if (spr != blot)
		{
			if (fail && spr != word) spr.color = FlxColor.GRAY;
			if (colored) FlxTween.color(spr, beat, mix(rgb, white, 0.75), mix(rgb, white, 0.25), {ease: FlxEase.sineOut});
		}
		game.add(spr);
		FlxTween.tween(spr, {alpha: 0, angle: spr.angle + FlxG.random.float(-16, 16)}, Conductor.crochet * 0.001 / 1.5 / rate, {ease: FlxEase.cubeOut, startDelay: beat});
	}
}

// CALLBACKS

function goodNoteHit(note)
{
	if (!full || !on || note.isSustainNote || note.hitCausesMiss) return;
	lastCombo = game.combo;
	if (badgePlace.alpha < 0.1 && !badgeGone)
	{
		badgePlace.scale = 0.55;
		badgePlace.angle = -45;
		badgeTween({scale: 0.8, angle: 0, alpha: 1}, 0.25, FlxEase.linear);
	}
	popup(note.rating, game.combo);
}

function noteMiss(note)
{
	if (!full || !on) return;
	if (!badgeGone)
	{
		badgeGone = true;
		badgeTween({x: badgePlace.x - 150, angle: -95, alpha: 0}, 0.2, FlxEase.linear);
	}
	if (lastCombo > 1) popup('fuck up', lastCombo);
	lastCombo = 0;
}

function noteMissPress(direction) noteMiss(null);

function onBeatHit()
{
	if (!on) return;
	for (me in icons) me.size += 30 * iconSize(me) / 125;
	if (full && !badgeGone && badgePlace.alpha == 1)
	{
		badgePlace.scale = 0.825;
		badgeTween({scale: 0.9}, Conductor.crochet / 2000, FlxEase.linear);
	}
}

function onUpdatePost(elapsed)
{
	if (!on) return;
	smoothHealth(elapsed);
	for (me in icons) updateIcon(me, elapsed);
	if (!full) return;
	updateScoreSprites();
	updatePopupCamera();
}

function onGameOver()
	if (on && full) popupCam.visible = false;
