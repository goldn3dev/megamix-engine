// The stages xMasCityMallAmTake (cocoa) and xMasCityMallAmTakeDark (eggnog)
import flixel.FlxG;
import flixel.FlxSprite;
import psychlua.LuaUtils;
import Reflect;
import haxe.Json;
import openfl.filters.ShaderFilter;
import substates.PauseSubState;

var dark = PlayState.curStage == 'xMasCityMallAmTakeDark';
var here = dark || PlayState.curStage == 'xMasCityMallAmTake';
var high = !ClientPrefs.data.lowQuality;

var railGuys = [];
var railHome = [];
var railBop = -9999;
var dancers = [];
var tvs = [];
var copsLeft = false;
var copsBusy = false;

var weather = []; // shaders on sprites that cover the screen and zoom less than the rest
var overlay = null;
var overlayShader = null;

function onCreatePost()
{
	if(!here) return;
	PauseSubState.songName = 'breakfast-amtake5/breakfast-amtake5';
	setVar('playCops', playCops);

	for (name in ['far', 'bobby', 'left', 'miku', 'monster', 'right'])
	{
		var guy = getVar('rail-guys-' + name);
		if(guy == null) continue;
		railGuys.push(guy);
		railHome.push(guy.y);
	}
	for (name in ['rail-guys-bobby', 'tree-crushers', 'meat-boy', 'zonet', 'casset', 'gang', 'coolbud', 'bandage_girl', 'santa'])
		if(getVar(name) != null) dancers.push(getVar(name));

	var folder = dark ? 'stages/xMassCityMallDark/' : 'stages/xMassCityMall/';
	if(high)
	{
		atlas('stages/xMassCityMall/ceiling', -1815, -2080, 0.75, 'far-rail');
		atlas(folder + 'freaks', -455, -660, 0.8, 'far-rail');
		for (i in 0...2)
		{
			var tv = atlas(folder + (i == 0 ? 'tvl' : 'tvr'), i == 0 ? -1800 : 980, -690, 0.875, 'blend1');
			if(tv == null) continue;
			tv.bounds = boundsOf([229, 184, 686, 642]); // with its glow, as measured by the original's engine
			tv.flipX = i == 0;
			tv.addAnimation('noise', 'noise', null, 24, false);
			for (frame in 1...(i == 0 ? 7 : 8)) tv.addAnimation('f' + frame, 'f' + frame, null, 24, true);
			if(i == 0) tv.addAnimation('OOGA BOOGA', 'OOGA BOOGA', [0, 0, 0, 0], 24, false);
			tvs.push({spr: tv, anim: '', pictures: i == 0 ? 6 : 7, left: i == 0});
			playTV(tvs[i], i == 0 ? 'OOGA BOOGA' : 'noise');
		}
	}
	var tree = high ? 'tree-crushers' : 'zonet';
	var spr = atlas(folder + 'tree', -650, -1360, 0.9, tree);
	if(spr != null && high) // in front of those on it
	{
		game.remove(spr, true);
		game.insert(game.members.indexOf(getVar(tree)) + 1, spr);
	}

	if(dark) getVar('blend2').blend = LuaUtils.blendModeFromString('add');
	if(!ClientPrefs.data.shaders) return;

	for (name in dark ? ['blend1'] : ['blend1', 'blend2'])
	{
		var fog = getVar(name);
		fog.shader = game.createRuntimeShader('xmasFog');
		fog.shader.setFloat('overDark', dark ? 1 : 0);
		fog.blend = LuaUtils.blendModeFromString(dark ? 'multiply' : 'screen');
	}

	overlay = getVar('overlay');
	overlay.visible = false;
	overlayShader = game.createRuntimeShader('xmasOverlay');
	overlayShader.setSampler2D('picture', overlay.pixels);
	game.camGame.filters = (game.camGame.filters == null ? [] : game.camGame.filters).concat([new ShaderFilter(overlayShader)]);

	if(PlayState.SONG.song.toLowerCase() == 'eggnog')
	{
		var flies = addWeather('xmasFireflies', 0xFF000000, 2.5, 0.75, 'iTime', 0.25);
		flies.blend = LuaUtils.blendModeFromString('add');
		flies.shader.setFloat('iFireflyCount', 20);
		flies.shader.setFloat('iFarFireflyCount', 25);
		flies.shader.setFloat('uFireflySize', 0.01);
		flies.shader.setFloat('uGlowRange', 0.2);
	}
	var snow = addWeather('xmasSnow', dark ? 0xFF99BBFF : 0xFFFFFFFF, 3.5, 1.2, 'uTime', 1);
	snow.shader.setFloatArray('uResolution', [FlxG.width * 3.5, FlxG.height * 3.5]);
	snow.shader.setFloat('uDensity', dark ? 0.35 : 0.175);
	snow.shader.setFloat('uFlakeSize', 2);
	snow.shader.setFloat('uFallSpeed', 0.75);
	snow.shader.setFloat('uWindStrength', dark ? 4 : 2);
	snow.shader.setFloat('uTwinkle', 0.9);
	snow.shader.setFloat('uOpacity', dark ? 0.75 : 0.9);

	if(!dark) return;
	var night = game.createRuntimeShader('xmasDark');
	for (char in [game.dad, game.gf, game.boyfriend])
		if(char != null) char.shader = night;
	for (name in ['tree-crushers', 'meat-boy', 'c-toy-1', 'c-toy-2', 'alien_ship', 'zonet', 'casset', 'gang', 'coolbud', 'cops', 'bandage_girl', 'santa', 'snowfg', 'snowman'])
		if(getVar(name) != null) getVar(name).shader = night;
}

function onGameOverStart()
{
	if(overlayShader != null) game.camGame.filters = [];
}

function boundsOf(all)
{
	var bounds = {};
	Reflect.setField(bounds, '#', all);
	return bounds;
}

function atlas(folder, x, y, scroll, behind)
{
	if(!Paths.fileExists('images/' + folder + '/Animation.json', 'TEXT')) return null;
	var spr = new FlxAnimate(x, y);
	spr.showPivot = false;
	// Without blurs, which take 600 MB for the tree's lights alone, and blended layers, which come out opaque
	var json = Json.parse(Paths.getTextFromFile('images/' + folder + '/Animation.json'));
	plain(json.AN.TL);
	for (symbol in json.SD.S) plain(symbol.TL);
	spr.loadAtlasEx(Paths.image(folder + '/spritemap1'), Paths.getTextFromFile('images/' + folder + '/spritemap1.json'), Json.stringify(json));
	spr.antialiasing = ClientPrefs.data.antialiasing;
	spr.scrollFactor.set(scroll, scroll);
	spr.anim.play();
	game.insert(game.members.indexOf(getVar(behind)), spr);
	return spr;
}

function plain(timeline)
{
	for (layer in timeline.L)
		for (frame in layer.FR)
		{
			if(frame.E == null) continue;
			frame.E = frame.E.filter(function(element) return element.SI == null || element.SI.B == null);
			for (element in frame.E)
				if(element.SI != null) Reflect.deleteField(element.SI, 'F');
		}
}

function addWeather(shader, color, size, scroll, time, speed)
{
	var spr = new FlxSprite().makeGraphic(1, 1, color);
	spr.scrollFactor.set();
	spr.shader = game.createRuntimeShader(shader);
	game.insert(game.members.indexOf(getVar('snowman')), spr);
	weather.push({spr: spr, size: size, scroll: scroll, time: time, speed: speed, at: 0});
	placeWeather(0);
	return spr;
}

function placeWeather(elapsed)
{
	var camera = FlxG.camera;
	var part = (1 + (camera.zoom - 1) * 0.35) / camera.zoom;
	for (w in weather)
	{
		w.at += elapsed * w.speed;
		w.spr.shader.setFloat(w.time, w.at);
		w.spr.scale.set(FlxG.width * w.size * part, FlxG.height * w.size * part);
		w.spr.setPosition(FlxG.width / 2 - camera.scroll.x * w.scroll * part, FlxG.height / 2 - camera.scroll.y * w.scroll * part);
	}
	if(overlayShader != null)
	{
		var width = FlxG.width / camera.zoom;
		var height = FlxG.height / camera.zoom;
		overlayShader.setFloatArray('view', [(camera.scroll.x + (FlxG.width - width) / 2 - overlay.x) / overlay.width, (camera.scroll.y + (FlxG.height - height) / 2 - overlay.y) / overlay.height,
			width / overlay.width, height / overlay.height]);
	}
}

function playTV(tv, anim)
{
	tv.anim = anim;
	tv.spr.anim.play(anim, true);
}

function onUpdate(elapsed)
{
	if(!here) return;

	for (tv in tvs)
	{
		if(!tv.spr.anim.finished || (tv.anim != 'noise' && tv.anim != 'OOGA BOOGA')) continue;
		if(tv.anim != 'noise') playTV(tv, 'noise');
		else playTV(tv, tv.left && FlxG.random.bool(15) ? 'OOGA BOOGA' : 'f' + FlxG.random.int(1, tv.pictures));
	}

	var frame = Math.floor((Conductor.songPosition - railBop) / 1000 * 12);
	for (i in 0...railGuys.length)
		railGuys[i].y = railHome[i] + (frame >= 0 && frame < 3 ? [10, 7.5, 2.5][frame] : 0);

	for (name in ['casset', 'gang'])
	{
		var spr = getVar(name);
		if(spr != null && spr.animation.curAnim != null && spr.animation.curAnim.name == 'idle' && spr.animation.curAnim.finished) spr.playAnim('idle-loop', true);
	}
}

function onUpdatePost(elapsed)
{
	if(here) placeWeather(elapsed);
}

function onBeatHit()
{
	if(!here) return;
	for (tv in tvs)
		if(FlxG.random.bool(10)) playTV(tv, 'noise');
	dance(curBeat);
}

function onCountdownTick(tick, counter)
{
	if(here) dance(counter);
}


function dance(beat)
{
	if(beat % 2 != 0) return;
	railBop = Conductor.songPosition;
	for (spr in dancers) spr.playAnim('idle', true);

	var cops = getVar('cops');
	if(cops == null || (copsBusy && !cops.animation.curAnim.finished)) return;
	copsBusy = false;
	copsLeft = !copsLeft;
	cops.playAnim(copsLeft ? 'danceLeft' : 'danceRight', true);
}

function playCops(anim)
{
	var cops = getVar('cops');
	if(cops == null || (copsBusy && !cops.animation.curAnim.finished && cops.animation.curAnim.name != anim)) return;
	copsBusy = true;
	cops.playAnim(anim, true);
}

function noteMiss(note)
{
	if(here && note.noteType != 'solotime') playCops('laugh');
}

function noteMissPress(direction)
{
	if(here) playCops('laugh');
}

function goodNoteHit(note)
{
	if(here && !note.isSustainNote && (note.rating == 'bad' || note.rating == 'shit')) playCops('laugh');
}
