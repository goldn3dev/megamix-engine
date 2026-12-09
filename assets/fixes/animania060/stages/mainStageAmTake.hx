import animate.FlxAnimate as AnimateSprite;
import psychlua.LuaUtils;
import Reflect;

// For the song scripts: getVar('moveStrums')(0 for the opponent's or 1 for the player's, {x, y, scale, alpha}, seconds, ease) moves them from
// where they were and sizes them around their middle. getVar('pulseStrums')(from, to, seconds, ease) is the player's size on top of that.

var CYAN = 0xFF99FFFF;
var COLORS = [0xFF00F9FF, 0xFF2BFF00, 0xFFFF4F00, 0xFFCC00FF, 0xFFFF0064];

var lamps = [];
var smokes = [];
var crowd1 = null;
var crowd2 = null;
var crowd3 = null;

var lightColor = -1;
var colorEvery = 0;
var soloTime = false;
var cameraDance = false;
var angleTo = 0.0;

var high = null;
var trippy = null;
var fx = {high: 0.0, darkness: 0.0, intensity: 0.0, mult: 1.0};
var fxTime = 0.0;

var bfRim = {alpha: 0.0, color: -1};
var dadRim = {alpha: 0.0, color: -1};

var bops = 0;
var lastBeat = -1;

var lines = [{x: 0.0, y: 0.0, scale: 1.0, alpha: 1.0}, {x: 0.0, y: 0.0, scale: 1.0, alpha: 1.0}];
var pulse = {scale: 1.0};
var homes = [null, null];
var noteScale = [1.0, 1.0];

function onCreate()
{
	// Which is which comes from where the original points them
	for (name in ['stoplightLeftRight', 'stoplightLeftLeft', 'stoplightRightRight', 'stoplightRightLeft']) lamps.push(makeLamp(getVar(name)));
	for (name in ['object5', 'object6', 'object16', 'object17']) smokes.push(getVar(name));
	for (smoke in smokes) smoke.alpha = 0.00001;

	getVar('floorLightsBlendy').blend = LuaUtils.blendModeFromString('add');
	for (name in ['vin1', 'vin2']) getVar(name).blend = LuaUtils.blendModeFromString('multiply');
	getVar('vin1').alpha = 1;
	getVar('vin2').alpha = 0;
	lightsOff();

	if (!ClientPrefs.data.lowQuality)
	{
		crowd1 = makeCrowd(-1050, 780, 1.1, 0xFFFFFFFF, 'croud1', 'floorLightsBlendy');
		crowd2 = makeCrowd(-1100, 750, 1.2, 0xFFAAA9B2, 'croud2 bop', 'vin1');
		crowd2.anim.addByFrameLabelIndices('left', 'croud2 dance', [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13], 24, false);
		crowd2.anim.addByFrameLabelIndices('right', 'croud2 dance', [14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27], 24, false);
		crowd3 = makeCrowd(-1050, 600, 1.3, 0xFFA29EAF, 'croud3', 'vin1');
	}

	setVar('moveStrums', moveStrums);
	setVar('pulseStrums', pulseStrums);
}

function makeCrowd(x, y, scroll, color, label, before)
{
	var spr = new AnimateSprite(x, y, Paths.modFolders('images/stages/mainStageAmTake/crowd'));
	spr.anim.addByFrameLabel('y', label, 24, false);
	spr.anim.play('y', true);
	spr.scrollFactor.set(scroll, scroll);
	spr.color = color;
	spr.applyStageMatrix = true;
	spr.antialiasing = ClientPrefs.data.antialiasing;
	game.insert(game.members.indexOf(getVar(before)), spr);
	return spr;
}

// LIGHTS

function makeLamp(prop)
{
	var ring = lampPart(prop, 'ring', 103, 195, 40, -79);
	var ray = lampPart(prop, 'ray', -160, 25, 290, 80);
	ray.blend = LuaUtils.blendModeFromString('add');
	game.insert(game.members.indexOf(prop) + 1, ring);
	game.insert(game.members.indexOf(prop) + 2, ray);
	return {prop: prop, ring: ring, ray: ray, alpha: 0.0, color: -1};
}

function lampPart(prop, part, x, y, originX, originY)
{
	var spr = new FlxSprite(prop.x + x, prop.y + y);
	spr.frames = Paths.getSparrowAtlas('stages/mainStageAmTake/spotlight');
	spr.animation.addByPrefix('y', 'spotlight ' + part, 1, true);
	spr.animation.play('y', true);
	spr.updateHitbox();
	spr.origin.set(originX, originY); // turns with the lamp
	spr.scrollFactor.set(prop.scrollFactor.x, prop.scrollFactor.y);
	spr.antialiasing = ClientPrefs.data.antialiasing;
	spr.alpha = 0;
	return spr;
}

function turn(lamp, angle, time)
{
	FlxTween.cancelTweensOf(lamp.prop);
	FlxTween.tween(lamp.prop, {angle: angle}, time, {ease: FlxEase.circOut});
}

function lampsPlay(anim)
	for (lamp in lamps) lamp.prop.animation.play(anim, true);

function lightsOff()
{
	colorEvery = 0;
	getVar('floorLightBged').animation.play('off', true);
	getVar('floorLights').alpha = 0.00001;
	getVar('floorLightsBlendy').alpha = 0.00001;
	lampsPlay('off');
	rim(bfRim, null, 0);
	rim(dadRim, null, 0);
}

function setLight(color)
{
	if (color == null)
	{
		var old = lightColor;
		while (lightColor == old) lightColor = COLORS[FlxG.random.int(0, COLORS.length - 1)];
	}
	else lightColor = color;

	projectors(lightColor, 1);
	if (soloTime) return;

	getVar('floorLightBged').animation.play('on', true);
	for (name in ['floorLights', 'floorLightsBlendy'])
	{
		getVar(name).alpha = 0.9;
		getVar(name).color = lightColor;
	}
}

// Each is [lamp, alpha, angle]
function aim(how)
{
	lampsPlay('on');
	for (one in how)
	{
		var lamp = lamps[one[0]];
		lamp.alpha = one[1];
		lamp.color = CYAN;
		turn(lamp, one[2], FlxG.random.float(0.25, 0.5));
	}
}

function projectors(color, alpha)
{
	if (soloTime) // on Boyfriend
	{
		aim([[0, 0.45, -35], [1, 0, 0], [2, 0.45, 15], [3, 0.45, -20]]);
		rim(bfRim, CYAN, 0.6);
		dadRim.color = CYAN;
		return;
	}

	lampsPlay('on');
	for (lamp in lamps)
	{
		lamp.alpha = alpha;
		lamp.color = color;
		turn(lamp, FlxG.random.float(-18, 18), FlxG.random.float(0.5, 1.5) * 0.2);
	}
	for (light in [bfRim, dadRim])
	{
		rim(light, color, 0.8);
		FlxTween.tween(light, {alpha: 0}, 0.4, {ease: FlxEase.circOut});
	}
}

// shortcut: a tint instead of a lit edge, which needs an atlas character drawn as one picture first
function rim(light, color, alpha)
{
	FlxTween.cancelTweensOf(light);
	if (color != null) light.color = color;
	light.alpha = alpha;
}

function shine(char, light)
{
	if (char == null || char.colorTransform == null) return;
	var by = ClientPrefs.data.shaders ? light.alpha * 0.2 : 0;
	char.colorTransform.redOffset = ((light.color >> 16) & 255) * by;
	char.colorTransform.greenOffset = ((light.color >> 8) & 255) * by;
	char.colorTransform.blueOffset = (light.color & 255) * by;
}

function onUpdate(elapsed)
{
	var fade = Conductor.crochet / 1000 * elapsed;
	for (name in ['floorLights', 'floorLightsBlendy'])
		if (getVar(name).alpha > 0.0001) getVar(name).alpha = Math.max(getVar(name).alpha - fade * 2.2, 0.00001);

	for (lamp in lamps)
	{
		if (!soloTime && lamp.alpha > 0) lamp.alpha = Math.max(lamp.alpha - fade * 3.3, 0);
		lamp.ring.angle = lamp.ray.angle = lamp.prop.angle;
		lamp.ring.color = lamp.ray.color = lamp.color;
		lamp.ring.alpha = lamp.alpha;
		lamp.ray.alpha = lamp.alpha * 0.9;
	}

	shine(game.boyfriend, bfRim);
	shine(game.dad, dadRim);

	if (angleTo != 0 || game.camGame.angle != 0)
	{
		game.camGame.angle = FlxMath.lerp(angleTo, game.camGame.angle, Math.exp(-elapsed * 6.125));
		if (angleTo == 0 && Math.abs(game.camGame.angle) < 0.01) game.camGame.angle = 0;
	}

	if (trippy != null)
	{
		fxTime += elapsed * fx.mult;
		high.setFloat('iTime', fxTime);
		high.setFloat('effectiveness', fx.high);
		trippy.setFloat('iTime', fxTime);
		trippy.setFloat('darkness', fx.darkness);
		trippy.setFloat('intensity', fx.intensity);
	}

	updateStrums();
}

function onGameOver()
{
	bfRim.alpha = dadRim.alpha = 0;
	shine(game.boyfriend, bfRim);
	game.camGame.angle = 0;
}

// BEATS

function onBeatHit()
{
	for (name in ['boomBoxStageLeft', 'boomBoxStageRight', 'gfBoomBoxSpeakers']) getVar(name).animation.play('idle', true);
	if (curBeat % 2 == 0) for (name in ['boomBoxFramesLeft', 'boomBoxFramesRight']) getVar(name).animation.play('idle', true);

	if (colorEvery > 0 && curBeat % colorEvery == 0) setLight(null);
	angleTo = cameraDance ? (angleTo > 0 ? -0.5 : 0.5) : 0;

	if (crowd1 != null)
	{
		var dancing = (game.songName == 'bopeebo' && curBeat > 95 && curBeat < 129) || (game.songName == 'fresh' && curBeat > 145 && curBeat < 175);
		FlxTween.cancelTweensOf(crowd1);
		crowd1.y = 780;
		FlxTween.tween(crowd1, {y: 770}, 0.5, {ease: FlxEase.backOut});
		bops++;
		crowd2.anim.play(dancing ? (bops % 2 == 0 ? 'left' : 'right') : 'y', true);
		crowd3.anim.play('y', true);
	}

	if (game.songName != 'fresh') return;
	while (lastBeat < curBeat) // beats can be skipped when the game lags
	{
		lastBeat++;
		freshBeat(lastBeat);
	}
}

function freshBeat(beat)
{
	switch (beat)
	{
		case 48:
			soloTime = true;
			aim([[0, 0.45, 15], [1, 0.45, -20], [3, 0.45, 40]]); // on Daddy Dearest
			lamps[2].alpha = 0;
			lamps[2].prop.animation.play('off', true);
			rim(bfRim, null, 0);
			rim(dadRim, CYAN, 0.6);
		case 56:
			setLight(null);
			rim(dadRim, null, 0);
		case 65:
			aim([[0, 0.3, -25], [1, 0.3, -20], [2, 0.3, 15], [3, 0.3, 25]]); // on Girlfriend
			rim(bfRim, CYAN, 0.3);
			rim(dadRim, CYAN, 0.3);
		case 72:
			projectors(CYAN, 0.7);
			rim(dadRim, null, 0);
		case 74, 75, 76:
			soloTime = false;
			projectors(CYAN, FlxG.random.float(0.4, 0.8));
		case 80:
			lampsPlay('off');
		case 110:
			game.comboGroup.visible = false;
		case 112:
			soloTime = true;
			setLight(FlxColor.WHITE);
			for (smoke in smokes) smoke.alpha = 1;
			startTrip();
			fx.mult = 0.75;
			fxTo({high: 0.2, darkness: 0.5, intensity: 2}, 10, FlxEase.sineInOut);
		case 144:
			game.comboGroup.visible = true;
			soloTime = false;
			colorEvery = 1;
			cameraDance = true;
			setLight(null);
			for (smoke in smokes) FlxTween.tween(smoke, {alpha: 0}, 6, {ease: FlxEase.smootherStepInOut});
			fx.mult = 2;
			fxTo({high: 0}, 0.25, FlxEase.cubeOut);
			FlxTween.tween(fx, {darkness: 0.4, intensity: 0.95}, 2, {ease: FlxEase.sineInOut});
			FlxTween.tween(fx, {mult: 0.9}, 0.75, {ease: FlxEase.sineInOut});
		case 176:
			colorEvery = 2;
			cameraDance = false;
			setLight(null);
		case 206:
			lightsOff();
		case 208:
			soloTime = true;
			setLight(FlxColor.WHITE);
			FlxTween.tween(getVar('vin2'), {alpha: 0.5}, 3, {ease: FlxEase.cubeOut});
			fxTo({darkness: 0, intensity: 0, mult: 0}, 1, FlxEase.sineInOut);
	}
}

function startTrip()
{
	if (!ClientPrefs.data.shaders || trippy != null) return;
	high = game.createRuntimeShader('animaniaHigh');
	trippy = game.createRuntimeShader('trippy');
	game.camGame.setFilters([new ShaderFilter(high), new ShaderFilter(trippy)]);
}

function fxTo(values, time, ease)
{
	FlxTween.cancelTweensOf(fx);
	FlxTween.tween(fx, values, time, {ease: ease});
}

// STRUMS

function moveStrums(side, to, time, ease)
{
	if (homes[side] == null)
	{
		homes[side] = [];
		for (strum in strumsOf(side).members) homes[side].push({x: strum.x, y: strum.y, scaleX: strum.scale.x, scaleY: strum.scale.y, alpha: strum.alpha});
	}
	if (ClientPrefs.data.middleScroll) Reflect.deleteField(to, 'x');
	FlxTween.cancelTweensOf(lines[side]);
	FlxTween.tween(lines[side], to, time, {ease: ease});
}

function pulseStrums(from, to, time, ease)
{
	FlxTween.cancelTweensOf(pulse);
	pulse.scale = from;
	FlxTween.tween(pulse, {scale: to}, time, {ease: ease});
}

function strumsOf(side)
	return side == 0 ? game.opponentStrums : game.playerStrums;

function sideOf(note)
	return note.mustPress ? 1 : 0;

function scaleNote(note, by)
{
	note.scale.x *= by;
	if (!note.isSustainNote) note.scale.y *= by;
}

function updateStrums()
{
	if (game.noModcharts) return;
	for (side in 0...2)
	{
		var home = homes[side];
		if (home == null) continue;
		var line = lines[side];
		var strums = strumsOf(side).members;
		var scale = line.scale * (side == 1 ? pulse.scale : 1);
		var middle = (home[0].x + home[home.length - 1].x) / 2;
		for (i in 0...strums.length)
		{
			strums[i].x = middle + (home[i].x - middle) * line.scale + line.x;
			strums[i].y = home[i].y + line.y;
			strums[i].scale.set(home[i].scaleX * scale, home[i].scaleY * scale);
			strums[i].alpha = home[i].alpha * line.alpha;
		}
		if (scale == noteScale[side]) continue;
		for (note in game.notes.members) if (note != null && sideOf(note) == side) scaleNote(note, scale / noteScale[side]);
		noteScale[side] = scale;
	}
}

function onSpawnNote(note)
	if (noteScale[sideOf(note)] != 1) scaleNote(note, noteScale[sideOf(note)]);
