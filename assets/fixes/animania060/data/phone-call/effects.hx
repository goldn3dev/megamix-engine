// The player is Tadano, on the left, and the opponent Komi, on the right
import Reflect;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;

var lastBeat = 0;
var BEFORE = ['far building', 'far city', 'far wall', 'house', 'bg trees', 'back', 'backPillar', 'road', 'bushes right', 'lightShade', 'introText'];
var AFTER = ['stand-housesFAR', 'stand-houseBACK', 'stand-houseBushesBACK', 'stand-back', 'stand-lamp', 'stand-bushesR'];
var SUBTITLES = [ // seconds
	[8.68, 9.72, 'Komi san?'],
	[10.32, 11.1, 'Hi,'],
	[11.1, 12.1, "I'm listening."],
	[64.7, 66.222, 'Tadano kun...'],
	[132.266, 133, 'Ta-'],
	[133, 134.52, 'Ta-Tadano kun...'],
	[134.52, 136.391, 'Ta-Tadano kun...\nThank you.']
];

var black = null;
var subtitle = null;
var homes = [[], []]; // where the opponent's strums are in the end, and the player's
var size = 0;
var scales = [0.95, 1.05]; // of the opponent's strums and notes, and the player's

function onCreate()
{
	game.skipCountdown = true;
	game.skipArrowStartTween = true;
}

function onCreatePost()
{
	game.addCharacterToList('tadano-stand', 0);
	game.addCharacterToList('komi-stand', 1);

	game.camHUD.alpha = 0;
	if(game.gf != null) game.gf.visible = false;
	game.healthBar.leftToRight = true;
	colorBar();

	var intro = getVar('introText');
	intro.cameras = [game.camOther];
	intro.scale.set(0.8, 0.8);
	intro.updateHitbox();
	intro.screenCenter();

	black = new FlxSprite(FlxG.width / 2, FlxG.height / 2).makeGraphic(1, 1, 0xFF000000);
	black.scale.set(FlxG.width * 1.2, FlxG.height * 1.2);
	black.scrollFactor.set();
	black.cameras = [game.camOther];
	game.insert(game.members.indexOf(intro), black);

	subtitle = new FlxText(0, 0, FlxG.width, '', 26);
	subtitle.setFormat(Paths.font('vcr.ttf'), 26, 0xFFF7E2FF, 'center', game.scoreTxt.borderStyle, 0xFF000000);
	subtitle.scrollFactor.set();
	subtitle.cameras = [game.camOther];
	add(subtitle);
}

function colorBar()
	game.healthBar.setColors(0xFF7D6EC7, 0xFF794F92);

function onEvent(name, value1, value2, time)
	if(name == 'Change Character') colorBar();

function onCountdownStarted()
{
	if(game.playerStrums.members.length < 1) return;
	size = game.playerStrums.members[0].scale.x;
	for (i in 0...game.playerStrums.members.length)
	{
		var me = game.playerStrums.members[i];
		var them = game.opponentStrums.members[i];
		homes[0].push(ClientPrefs.data.middleScroll ? them.x : me.x);
		homes[1].push(ClientPrefs.data.middleScroll ? me.x : them.x);
		me.x = homes[1][i];
		me.alpha = 0;
		them.alpha = 0;
		if(ClientPrefs.data.middleScroll) continue;
		them.x = FlxG.width + homes[1][i];
		them.angle = 360;
	}
}

function strums(group, to, time, delay, ease)
	for (strum in group.members) FlxTween.tween(strum, to, time / game.playbackRate, {startDelay: delay / game.playbackRate, ease: ease});

function opponentAlpha(alpha)
	return ClientPrefs.data.opponentStrums ? (ClientPrefs.data.middleScroll ? 0.35 : alpha) : 0;

function onBeatHit() // a stutter can skip some
{
	while(lastBeat < curBeat)
	{
		lastBeat++;
		beatHit(lastBeat);
	}
}

function beatHit(beat)
{
	var rate = game.playbackRate;
	switch(beat)
	{
		case 1:
			FlxTween.tween(getVar('introText'), {alpha: 1}, 2.5 / rate, {ease: FlxEase.backOut});
		case 11:
			FlxTween.cancelTweensOf(getVar('introText'));
			FlxTween.tween(getVar('introText'), {alpha: 0}, 2.5 / rate, {ease: FlxEase.backOut});
		case 13:
			FlxTween.tween(black, {alpha: 0}, 2.5 / rate, {ease: FlxEase.backOut});
			var bf = game.boyfriend;
			var x = bf.x;
			bf.x += 380;
			FlxTween.tween(bf, {x: x + 30}, 1.45 / rate, {onComplete: function(_) FlxTween.tween(bf, {x: x}, 0.5 / rate, {ease: FlxEase.cubeOut})});
			bf.playAnim('intro', true);
			bf.specialAnim = true;
		case 16, 19, 23:
			game.camGame.shake(0.0005, 0.8 / rate);
			game.camHUD.shake(0.001, 0.8 / rate);
		case 31:
			game.camHUD.zoom = 1.1;
			FlxTween.tween(game.camHUD, {alpha: 1, zoom: 1}, 0.35 / rate);
			strums(game.playerStrums, {alpha: 1}, 0.35, 0, FlxEase.linear);
		case 166:
			for (i in 0...game.opponentStrums.members.length)
				FlxTween.tween(game.opponentStrums.members[i], {angle: 0, alpha: opponentAlpha(0.5), x: homes[0][i]}, 1.35 / rate, {startDelay: 2 / rate, ease: FlxEase.cubeOut});
		case 168:
			FlxTween.tween(game.boyfriend, {x: game.boyfriend.x + 800}, 1.35 / rate, {ease: FlxEase.cubeOut});
		case 232:
			strums(game.opponentStrums, {alpha: opponentAlpha(1)}, 1.35, 0, FlxEase.cubeOut);
			standUp();
		case 332:
			var away = ClientPrefs.data.downScroll ? -250 : 250;
			var ease = FlxEase.smootherStepIn;
			FlxTween.tween(game.healthBar, {y: game.healthBar.y + away}, 1.75 / rate, {ease: ease, startDelay: 0.25 / rate});
			for (obj in [game.healthBar, game.iconP1, game.iconP2, game.scoreTxt, game.timeBar, game.timeTxt])
				FlxTween.tween(obj, {alpha: 0}, 1.75 / rate, {ease: ease, startDelay: 0.25 / rate});
			for (group in [game.playerStrums, game.opponentStrums])
				for (strum in group.members) FlxTween.tween(strum, {y: strum.y - away, alpha: 0}, 1.75 / rate, {ease: ease, startDelay: 0.5 / rate});
		case 348:
			game.camGame.fade(0xFF000000, 3 / rate, false, null, true);
	}
}

function standUp()
{
	FlxTween.cancelTweensOf(game.boyfriend);
	game.triggerEvent('Change Character', 'bf', 'tadano-stand', Conductor.songPosition);
	game.triggerEvent('Change Character', 'dad', 'komi-stand', Conductor.songPosition);
	game.boyfriend.setPosition(-175, 325);
	game.dad.setPosition(300, 325);
	game.dad.scrollFactor.set(0.9, 0.95);

	for (name in BEFORE) if(getVar(name) != null) getVar(name).visible = false;
	for (name in AFTER) if(getVar(name) != null) getVar(name).visible = true;
	if(ClientPrefs.data.flashing) game.camGame.flash(0xFFFFFFFF, 1.5 / game.playbackRate);

	var focus = getVar('vsliceFocus');
	if(focus == null) return;
	var bf = game.boyfriend.getMidpoint();
	var dad = game.dad.getMidpoint();
	Reflect.setField(focus, '0', [bf.x + 120, bf.y - 100]);
	Reflect.setField(focus, '1', [dad.x - 250, dad.y - 100]);
	game.camFollow.setPosition(dad.x - 150, dad.y - 100); // the chart's event at this beat has already looked at the old one
	FlxG.camera.snapToTarget();
}

function onSpawnNote(note)
	note.extraData.set('size', note.scale.x);

function onUpdatePost(elapsed)
{
	var time = Conductor.songPosition / 1000;
	var text = '';
	for (line in SUBTITLES) if(time >= line[0] && time < line[1]) text = line[2];
	if(subtitle != null && subtitle.text != text)
	{
		subtitle.text = text;
		subtitle.y = FlxG.height - 90 - subtitle.height;
	}

	flipIcons();
	if(size == 0) return;

	if(curBeat >= 234) // every two beats they shrink again
	{
		var left = 1 - FlxEase.sineOut(Math.min(1, Math.max(0, (Conductor.songPosition / Conductor.crochet) % 2)));
		scales = [1 + 0.05 * left, 0.95 + 0.1 * left];
	}
	for (strum in game.opponentStrums.members) strum.scale.set(size * scales[0], size * scales[0]);
	for (strum in game.playerStrums.members) strum.scale.set(size * scales[1], size * scales[1]);
	for (note in game.notes.members)
	{
		if(note == null || !note.alive || note.isSustainNote || !note.extraData.exists('size')) continue;
		var scale = note.extraData.get('size') * scales[note.mustPress ? 1 : 0];
		note.scale.set(scale, scale);
	}
}

// Where the HUD's script has just put them, but on the other sides of the bar's middle
function flipIcons()
{
	var p1 = game.iconP1;
	var p2 = game.iconP2;
	p1.flipX = p2.flipX = false;
	p1.x -= p1.width - 40;
	p2.x += p2.width - 40;
}
