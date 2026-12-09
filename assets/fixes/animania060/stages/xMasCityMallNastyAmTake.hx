// Winter Horrorland's mall
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import psychlua.LuaUtils;
import shaders.AdjustColorShader;
import substates.PauseSubState;

var high = !ClientPrefs.data.lowQuality;

var tvs = [];
var hangers = [];
var creeps = null;
var skull = null;
var swing = 0.0;

var snow = null;
var snowShader = null;
var snowTime = 0.0;
var wind = {speed: 1.0, width: 0.2};

var lastBeat = 0;

function onCreatePost()
{
	PauseSubState.songName = 'breakfast-amtake5/breakfast-amtake5';
	if(game.gf != null) game.gf.visible = false; // behind the wall

	getVar('blend1').blend = LuaUtils.blendModeFromString('overlay');
	getVar('horrorlight').blend = LuaUtils.blendModeFromString('overlay');
	getVar('horrorlight').alpha = 1;
	var dark = getVar('darkLight');
	dark.blend = LuaUtils.blendModeFromString('multiply');
	dark.alpha = 1;
	dark.scale.set(2.15, 2.15);
	dark.updateHitbox();
	getVar('snowfgrad').color = 0xFFC03286;
	getVar('leftRail').flipX = true;

	for (name in ['hangRUNMO', 'hangCRUSHERS', 'hangZONA', 'hangMUFFIN', 'hangDUDE'])
	{
		var hanger = getVar(name);
		if(hanger == null) continue;
		hanger.visible = high;
		hanger.y -= 750;
		hangers.push({spr: hanger, y: hanger.y, speed: FlxG.random.float(0.25, 1.5)});
	}
	for (name in ['candy', 'gust']) getVar(name).visible = high;

	if(high)
	{
		atlas('ceiling', -1815, -2080, 0.75, 'object3', 'ceiling');
		for (i in 0...2)
		{
			var tv = atlas('TV', i == 0 ? -2000 : 625, -915, 0.8, 'blend1', null);
			if(tv == null) continue;
			tv.flipX = i == 0;
			tv.addAnimation('off', 'off', null, 24, true);
			tv.addAnimation('noise', 'noise', null, 24, true);
			tv.anim.play('off', true);
			tvs.push(tv);
		}
		creeps = atlas('bg creeps', -1000, 175, 0.95, 'tree', 'bg creeps');
	}

	skull = new FlxSprite(-200, -300);
	skull.frames = Paths.getSparrowAtlas('stages/xMassCityMallNasty/skull');
	skull.animation.addByPrefix('y', 'skull-troll_gif', 24, false);
	skull.setGraphicSize(750, 700);
	skull.scrollFactor.set(0.9, 0.9);
	skull.flipX = true;
	skull.alpha = 0;
	skull.blend = LuaUtils.blendModeFromString('add');
	game.insert(game.members.indexOf(getVar('tree')) + 1, skull);

	if(!ClientPrefs.data.shaders) return;

	var night = new AdjustColorShader();
	night.hue = -10;
	night.saturation = -20;
	game.boyfriend.shader = night;
	setVar('horrorlandShade', night);

	snow = new FlxSprite(-3120, -2180).makeGraphic(1, 1, 0xFFFFFFFF);
	snow.scale.set(FlxG.width * 4, FlxG.height * 4);
	snow.updateHitbox();
	snow.scrollFactor.set(1.5, 1.5);
	snow.color = 0xFFDEADB9;
	snow.alpha = 0.55;
	snowShader = game.createRuntimeShader('horrorlandSnow');
	snowShader.setFloat('iTime', 0);
	snowShader.setInt('iLayers', 30);
	snowShader.setFloat('iDepth', 0.3);
	snowShader.setFloat('iWidth', 0.2);
	snowShader.setFloat('iSpeed', 0.6);
	snow.shader = snowShader;
	game.insert(game.members.indexOf(getVar('snowman')), snow);
}

function atlas(name, x, y, scroll, behind, symbol)
{
	var spr = new FlxAnimate(x, y);
	spr.showPivot = false;
	Paths.loadAnimateAtlas(spr, 'stages/xMassCityMallNasty/' + name);
	if(spr.anim.curInstance == null) return null;
	spr.antialiasing = ClientPrefs.data.antialiasing;
	spr.scrollFactor.set(scroll, scroll);
	if(symbol != null)
	{
		spr.addAnimation('idle', symbol, null, 24, true);
		spr.anim.play('idle', true);
	}
	game.insert(game.members.indexOf(getVar(behind)), spr);
	return spr;
}

function onUpdate(elapsed)
{
	if(game.isDead) return;

	if(skull.alpha > 0 && skull.animation.curAnim != null && skull.animation.curAnim.finished) skull.alpha = Math.max(0, skull.alpha - elapsed * 0.15 / 0.35);

	if(Conductor.songPosition > Conductor.crochet * 92)
	{
		swing += elapsed;
		for (hanger in hangers) hanger.spr.offset.y = -Math.sin(swing / 1.5 * hanger.speed) * 40;
	}

	if(snow == null) return;
	snowTime += elapsed * wind.speed;
	snowShader.setFloat('iTime', snowTime);
	snowShader.setFloat('iWidth', wind.width);
}

function onBeatHit() // lag or the chart editor can skip some
	while(lastBeat < curBeat) doBeat(++lastBeat);

function doBeat(beat)
{
	switch(beat)
	{
		case 8:
			for (tv in tvs) tv.anim.play('noise', true);

		case 88:
			if(creeps != null) tween(creeps, {y: -325}, 1.95, FlxEase.sineOut);
			for (hanger in hangers) FlxTween.tween(hanger.spr, {y: hanger.y + 700}, 0.85, {ease: FlxEase.cubeInOut, startDelay: FlxG.random.float(0, 0.75)});

		case 148:
			tween(skull, {alpha: 0.15}, 0.15, FlxEase.backOut);
			skull.animation.play('y', true);
	}
	if(snow == null) return;

	switch(beat)
	{
		case 85:
			snow.alpha = 0;
			snow.color = 0xFFEB6083;
		case 86:
			snowShader.setFloat('iSpeed', 0.9);
		case 87:
			tween(snow, {alpha: 1}, 1.6, FlxEase.sineInOut);
			tween(wind, {speed: 5, width: 0.9}, 1.6, FlxEase.sineInOut);
		case 120: blow(4.3, 1);
		case 152: blow(3.8, 1);
		case 184: blow(5.7, 0.3);
		case 216:
			blow(0.4, 0.3);
			tween(snow, {alpha: 0.6}, 1, FlxEase.sineInOut);
		case 240:
			blow(3.2, 3);
			tween(snow, {alpha: 1}, 3, FlxEase.sineInOut);
		case 264: blow(0.3, 3);
		case 280: blow(5, 3);
		case 312: blow(2.4, 3);
		case 344: blow(7, 4);
	}
}

function blow(speed, time)
	tween(wind, {speed: speed}, time, FlxEase.sineInOut);

function tween(object, values, time, ease)
	FlxTween.tween(object, values, time / game.playbackRate, {ease: ease});
