import flixel.addons.display.FlxBackdrop;
import shaders.RainShader;
import shaders.AdjustColorShader;
import animate.internal.RenderTexture;

var ADD = 0;
var MULTIPLY = 9;
var PATH = 'stages/serviceEnterance/';

var good = !ClientPrefs.data.lowQuality;
var shaders = ClientPrefs.data.shaders;

var mists = [];
var rain = null;
var chroma = null;
var holy = null;
var rainSpeed = 1;
var rainSound = null;
var carSound = null;
var lanes = [];
var resists = [];
var looks = []; // each singer drawn to a texture, for its reflection and rim light
var fade = {rim: 0.0, holy: 0.0};
var redTween = null;
var timer = 0;
var flicker = 0;
var flickerTo = 1;
var swayX = 0;
var swayY = 0;

var lastMist = null;
var CARS = [[1, 1.7, 0, 120], [1.6, 2.4, 30, 65], [1.8, 2.5, 30, 60], [0.6, 1.9, 10, 120]];

function prop(name) return getVar(name);

function behind(obj, other) insert(game.members.indexOf(other), obj);
function inFront(obj, other) insert(game.members.indexOf(other) + 1, obj);

function onCreate()
{
	for (name in ['bgMist1', 'vendingLight']) if(prop(name) != null) prop(name).blend = ADD;
	prop('fgOverlay').blend = MULTIPLY;
	prop('holygrad').visible = false; // an overlay, which blend modes can't do: the holy shader does

	var city = new FlxSprite(-1700, -1300).loadGraphic(Paths.image(PATH + 'city'));
	city.scrollFactor.set(0.6, 0.7);
	city.antialiasing = ClientPrefs.data.antialiasing;
	behind(city, prop('bgMist1'));

	if(good)
	{
		// [image, scroll, alpha, speed, scale, middle y, sine speed, sine height, the prop it's in front of]
		addMist('mistBack', 0.8, 1, 40, 0.7, -120, 0.35, 50, 'bgMist1');
		addMist('mistMid', 0.5, 1, 20, 1.1, -280, 0.08, 100, null);
		addMist('mistMid', 0.95, 0.5, -50, 0.8, 470, 0.3, 70, 'dad');
		addMist('mistMid', 1.2, 0.6, 172, 1, 480, 0.35, 70, 'holygrad');
		addMist('mistMid', 1.1, 0.6, 150, 1, 460, 0.3, 80, null);
		addMist('mistBack', 1.2, 0.8, -80, 1, 476, 0.4, 60, null);

		addLamp();
		inFront(makeAtlas('rain spritemap', -1654, 497), game.boyfriendGroup);
		inFront(makeAtlas('fg boxes', 1140, 588), game.dadGroup);

		lanes = [makeLane('phillyCars', false), makeLane('phillyCars2', true)];
	}

	rainSound = loop('rainAmbience', 0.1);
	carSound = loop('carAmbience', 0.1);
}

function addMist(image, scroll, alpha, speed, scale, y, sine, height, after)
{
	var mist = new FlxBackdrop(Paths.image(PATH + image), 0x01);
	mist.setPosition(-650, y);
	mist.scrollFactor.set(scroll, scroll);
	mist.blend = ADD;
	mist.color = 0xFF5C5C5C;
	mist.alpha = alpha;
	mist.velocity.x = speed;
	mist.scale.set(scale, scale);
	mist.antialiasing = ClientPrefs.data.antialiasing;
	inFront(mist, after == null ? lastMist : after == 'dad' ? game.dadGroup : prop(after));
	mists.push({sprite: mist, y: y, sine: sine, height: height});
	lastMist = mist;
}

function makeAtlas(folder, x, y)
{
	var spr = new FlxAnimate(x, y);
	Paths.loadAnimateAtlas(spr, PATH + folder);
	spr.anim.metadata.skipFilters = true;
	spr.anim.play('', true);
	// so that the drops don't all land at once
	for (layer in spr.library.getSymbol(folder).timeline.layers)
		layer.forEachFrame(function(frame) for (element in frame.elements) if(element.symbol != null) element.symbol.firstFrame = FlxG.random.int(0, 8));
	spr.scrollFactor.set(1.1, 1.1);
	spr.antialiasing = ClientPrefs.data.antialiasing;
	return spr;
}

function addLamp()
{
	var graphic = Paths.image(PATH + 'pillar/spritemap1');
	// [x, y, corner and size in the sheet, alpha]: the post, then its glow, which the original blurs
	for (part in [[97.2, 60.4, 480, 2, 160, 791, 1], [0, 115.6, 2, 2, 477, 808, 0.25]])
	{
		var spr = new FlxSprite(-1320 + part[0], -350 + part[1]).loadGraphic(graphic);
		spr.setPosition(spr.x - part[2], spr.y - part[3]);
		spr.clipRect = new flixel.math.FlxRect(part[2], part[3], part[4], part[5]);
		spr.scrollFactor.set(0.9, 0.9);
		spr.alpha = part[6];
		if(part[6] < 1) spr.blend = ADD;
		spr.antialiasing = ClientPrefs.data.antialiasing;
		behind(spr, prop('stageBG'));
	}
}

function loop(name, volume)
{
	var file = Paths.sound('gameplay/stages/serviceEnterance/' + name);
	if(file == null) return null;
	var sound = new FlxSound().loadEmbedded(file, true);
	sound.volume = volume;
	FlxG.sound.list.add(sound);
	return sound;
}

function onCreatePost()
{
	if(rainSound != null) rainSound.play(false, FlxG.random.float(0, rainSound.length));
	if(carSound != null) carSound.play(false, FlxG.random.float(0, carSound.length));
	resists = [resisting('skybox', 0.6, 0.7), resisting('fgOverlay', 0.4, 0.5)];
	redTween = FlxTween.tween(prop('fgRedOverlay'), {alpha: 0.5}, 2, {ease: FlxEase.sineInOut, type: 4});

	if(!shaders) return;

	rain = new RainShader();
	rain.scale = FlxG.height / 300;
	rain.intensity = 0.1;
	chroma = game.createRuntimeShader('chromaticAbberation');
	chroma.setFloat('strength', 0.1);
	setFilters();

	for (char in [game.boyfriend, game.dad])
	{
		var tint = new AdjustColorShader();
		tint.hue = -26;
		tint.saturation = -16;
		tint.brightness = -5;
		char.shader = tint;
	}

	makeLook(game.boyfriend, game.boyfriendGroup, [750, 300, 700, 620], 592, 592, 430, [1, 0.96, 0.43]);
	makeLook(game.dad, game.dadGroup, [-600, -250, 1500, 1150], 1130, 1105, 690, [1, 1, 1]);
	FlxG.signals.preDraw.add(drawLooks);
}

function setFilters()
{
	var all = [new ShaderFilter(rain), new ShaderFilter(chroma)];
	if(holy != null) all.push(new ShaderFilter(holy));
	game.camGame.setFilters(all);
}

function makeLane(name, back)
	return {sprite: prop(name), back: back, time: 0, length: 0, sound: loop('car', 0)};

// [seconds at least, seconds at most, offset x, offset y]

function drive(lane)
{
	var kind = FlxG.random.int(0, 3);
	var car = CARS[kind];
	lane.time = 0;
	lane.length = FlxG.random.float(car[0], car[1]) * 1.5;
	lane.sprite.animation.play('car' + (kind + 1), true);
	lane.sprite.offset.set(car[2], car[3]);
	lane.sprite.visible = true;
	if(lane.sound != null) lane.sound.play(true);
}

function moveCar(lane, elapsed)
{
	if(lane.length <= 0) return;
	lane.time += elapsed;
	// the sound goes on for half as long again, getting quieter
	if(lane.sound != null) lane.sound.volume = 0.3 * Math.max(0, Math.min(lane.time / lane.length * 2, 3 - lane.time / lane.length * 2));
	if(lane.time >= lane.length * 1.5)
	{
		lane.length = 0;
		if(lane.sound != null) lane.sound.stop();
		return;
	}

	var t = Math.min(1, lane.time / lane.length);
	lane.sprite.visible = t < 1;
	var tilt = lane.back ? -1 - 19 * Math.max(0, (t - 0.25) / 0.75) : -20 + 19 * Math.min(1, t / 0.7);
	if(lane.back) t = 1 - t;
	var a = (1 - t) * (1 - t), b = 2 * t * (1 - t), c = t * t;
	lane.sprite.setPosition(-1750 * a - 1550 * b + 950 * c, 550 * a + (lane.back ? 350 : 330) * b + 360 * c);
	lane.sprite.angle = tilt;
}

// What the original engine calls zoomFactor: the camera's zoom changes this less
function resistZoom(me)
{
	var spr = me.sprite, cam = game.camGame;
	var size = (me.zoom + (cam.zoom - me.zoom) * me.factor) / cam.zoom;
	spr.scale.set(me.x * size, me.y * size);
	spr.offset.x = me.offsetX - (spr.x - cam.scroll.x * spr.scrollFactor.x + spr.width / 2 - cam.width / 2) * (size - 1);
	spr.offset.y = me.offsetY - (spr.y - cam.scroll.y * spr.scrollFactor.y + spr.height / 2 - cam.height / 2) * (size - 1);
}

function resisting(name, factor, zoom)
{
	var spr = prop(name);
	return {sprite: spr, factor: factor, zoom: zoom, x: spr.scale.x, y: spr.scale.y, offsetX: spr.offset.x, offsetY: spr.offset.y};
}

// Where a singer stands [x, y, width, height] and the ground under its left and right foot, from the top of that
function makeLook(char, group, box, left, right, height, color)
{
	var texture = new RenderTexture(box[2], box[3]);
	texture.antialiasing = ClientPrefs.data.antialiasing;

	var top = Math.min(left, right);
	var length = height * 0.3;
	var tall = Math.abs(left - right) + length;
	var mirror = new FlxSprite(box[0], box[1] + top).loadGraphic(texture.graphic);
	mirror.scale.y = tall / box[3];
	mirror.updateHitbox();
	mirror.antialiasing = texture.antialiasing;
	var shader = game.createRuntimeShader('animaniaReflection');
	var values = ['texHeight' => box[3], 'quadTop' => top, 'quadHeight' => tall, 'groundLeft' => left, 'groundRight' => right, 'fadeLength' => length];
	for (key in values.keys()) shader.setFloat(key, values.get(key));
	mirror.shader = shader;
	behind(mirror, group);

	var rim = new FlxSprite(box[0], box[1]).loadGraphic(texture.graphic);
	rim.blend = ADD;
	rim.visible = false;
	rim.antialiasing = texture.antialiasing;
	rim.shader = game.createRuntimeShader('animaniaRim');
	rim.shader.setFloat('red', color[0]);
	rim.shader.setFloat('green', color[1]);
	rim.shader.setFloat('blue', color[2]);
	inFront(rim, group);

	looks.push({char: char, box: box, texture: texture, mirror: mirror, rim: rim});
}

function drawLooks()
	if(!game.isDead && FlxG.state == game) for (look in looks) updateLook(look);

function updateLook(look)
{
	look.texture.init(look.box[2], look.box[3]);
	var cam = look.texture._camera;
	cam.scroll.set(look.box[0], look.box[1]);
	look.char.cameras = [cam];
	look.char.draw();
	look.char.cameras = [game.camGame];
	look.texture.render();
	look.mirror.shader.setFloat('iTime', timer);
	look.rim.visible = fade.rim > 0;
	look.rim.shader.setFloat('strength', fade.rim);
}

function onUpdate(elapsed)
{
	if(game.paused) return;
	timer += elapsed;

	var x = Math.sin(timer * 0.15) * 25, y = Math.sin(timer * 0.05) * 10;
	game.camGame.targetOffset.x += x - swayX;
	game.camGame.targetOffset.y += y - swayY;
	swayX = x;
	swayY = y;

	for (mist in mists) mist.sprite.y = mist.y + Math.sin(timer * mist.sine) * mist.height;
	for (lane in lanes) moveCar(lane, elapsed);

	if(good)
	{
		prop('fgMist').x = -1650 + Math.sin(timer * 0.85) * 15;
		flicker += Math.min(elapsed, 0.1);
		if(flicker > 0.05)
		{
			flickerTo = FlxG.random.float(0.75, 1.2);
			flicker -= 0.05;
		}
		var light = prop('vendingLight');
		if(FlxG.game.ticks % 100 > 50) light.alpha = FlxMath.lerp(flickerTo, light.alpha, Math.exp(-elapsed * 50));
	}
}

function onUpdatePost(elapsed)
{
	for (me in resists) resistZoom(me);
	if(!shaders || rain == null) return;
	if(holy != null)
	{
		holy.setFloat('iTime', timer);
		holy.setFloat('amount', fade.holy);
	}
	rain.intensity = Conductor.songPosition > 0 && game.songLength > 0 ? 0.1 + 0.2 * Math.min(1, Conductor.songPosition / game.songLength) : 0.1;
	rain.updateViewInfo(FlxG.width, FlxG.height, game.camGame);
	rain.update(elapsed * rainSpeed);
	chroma.setFloat('strength', prop('fgRedOverlay').alpha / 8);
}

function onBeatHit()
{
	for (lane in lanes) if(lane.length <= 0 && FlxG.random.bool(15)) drive(lane);

	if(!shaders) return;
	if(curBeat == 284)
	{
		rainSpeed = 0.4;
		FlxTween.tween(fade, {rim: 0.33}, 3, {startDelay: 2, ease: FlxEase.sineInOut});
	}
	if(curBeat == 348) FlxTween.tween(fade, {rim: 0}, 4, {ease: FlxEase.sineInOut});
}

// Called by the song's script
function onDadbattleVideoEnd()
{
	if(redTween != null) redTween.cancel();
	FlxTween.tween(prop('fgRedOverlay'), {alpha: 0}, 8, {startDelay: 1, ease: FlxEase.sineInOut});
	if(!shaders) return;

	holy = game.createRuntimeShader('animaniaHoly');
	holy.setFloat('amount', 0);
	setFilters();
	FlxTween.tween(fade, {holy: 1}, 3, {startDelay: 2, ease: FlxEase.sineInOut});
	FlxTween.tween(fade, {holy: 0}, 6, {startDelay: 20.75, ease: FlxEase.sineInOut, onComplete: function(_)
	{
		holy = null;
		setFilters();
	}});
}

function stopSounds(pause)
{
	var all = [rainSound, carSound];
	for (lane in lanes) all.push(lane.sound);
	for (sound in all) if(sound != null) pause ? sound.pause() : sound.stop();
}

function onPause() stopSounds(true);

function onResume()
{
	for (sound in [rainSound, carSound]) if(sound != null) sound.resume();
	for (lane in lanes) if(lane.sound != null && lane.length > 0) lane.sound.resume();
}

function onGameOver()
{
	stopSounds(false);
	game.boyfriend.shader = null;
}

function onDestroy()
{
	stopSounds(false);
	FlxG.signals.preDraw.remove(drawLooks);
	for (look in looks) look.texture.destroy();
	looks = [];
}
