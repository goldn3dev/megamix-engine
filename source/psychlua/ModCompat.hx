package psychlua;

import backend.ClientPrefs.SaveVariables;
import flixel.FlxBasic;
import flixel.addons.display.FlxBackdrop;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import flixel.ui.FlxBar;
import flixel.util.FlxAxes;
import openfl.display.BlendMode;
import openfl.filters.ShaderFilter;
import objects.StrumNote;
import substates.GameOverSubstate;
#if funkin.vis
import funkin.vis.dsp.SpectralAnalyzer;
#end

/**
 * Functions that mods expect because the engine they were made for had them built in:
 * Lua functions of Wii Funkin' and VS Sonic, and the scripts of the NightmareVision engine.
**/
class ModCompat
{
	public static final HSCRIPT_EXTENSIONS:Array<String> = ['.hx', '.hxs', '.hscript'];

	// Scripts only reach these by name, so nothing else would make them part of the game
	static final KEPT:Array<Class<Dynamic>> = [SonicCompat, hxcodec.flixel.FlxVideo, states.CustomState, FlxRect, flixel.effects.FlxFlicker, shaders.ColorSwap, vlc.MP4Handler];

	public static function isHScript(file:String):Bool
		return Lambda.exists(HSCRIPT_EXTENSIONS, ext -> file.toLowerCase().endsWith(ext));

	#if LUA_ALLOWED
	#if funkin.vis
	static var analyzer:SpectralAnalyzer;
	#end

	static function runningScript(funk:FunkinLua, file:String):FunkinLua
	{
		var path:String = @:privateAccess funk.findScript(file);
		return path == null ? null : Lambda.find(PlayState.instance.luaArray, script -> script.scriptName == path);
	}

	public static function implement(funk:FunkinLua)
	{
		var lua = funk.lua;
		funk.set('windowFuckery', true); // Vs. Rewrite's setting: songs may move the window

		// Psych Engine 0.6
		Lua_helper.add_callback(lua, 'getGlobalFromScript', function(file:String, name:String):Dynamic {
			var script = runningScript(funk, file);
			if(script == null || script.lua == null) return null;

			Lua.getglobal(script.lua, name);
			var value:Dynamic = Convert.fromLua(script.lua, -1);
			Lua.pop(script.lua, 1);
			return value;
		});
		Lua_helper.add_callback(lua, 'setGlobalFromScript', function(file:String, name:String, value:Dynamic) {
			var script = runningScript(funk, file);
			if(script != null) script.set(name, value);
		});

		Lua_helper.add_callback(lua, 'makeLuaBackdrop', function(tag:String, image:String, ?axes:String = 'XY', ?x:Float = 0, ?y:Float = 0) {
			LuaUtils.destroyObject(tag);
			var backdrop:FlxBackdrop = new FlxBackdrop(Paths.image(image), switch(axes.toUpperCase()) { case 'X': X; case 'Y': Y; default: XY; });
			backdrop.setPosition(x, y);
			MusicBeatState.getVariables().set(tag, backdrop);
		});
		Lua_helper.add_callback(lua, 'addLuaBackdrop', function(tag:String, ?inFront:Bool = false) {
			var backdrop:FlxBackdrop = MusicBeatState.getVariables().get(tag);
			if(backdrop == null) return;

			var instance = LuaUtils.getTargetInstance();
			if(inFront) instance.add(backdrop);
			else instance.insert(Std.int(Math.max(0, instance.members.indexOf(LuaUtils.getLowestCharacterGroup()))), backdrop);
		});

		Lua_helper.add_callback(lua, 'makeLuaWiiText', function(tag:String, ?text:String = '', ?width:Int = 0, ?x:Float = 0, ?y:Float = 0) {
			LuaUtils.destroyObject(tag);
			var wiiText:WiiText = new WiiText(x, y, width, text);
			wiiText.cameras = [PlayState.instance.camHUD];
			MusicBeatState.getVariables().set(tag, wiiText);
		});
		Lua_helper.add_callback(lua, 'getMultikeyNoteIndex', function(note:Int) return Std.int(Math.abs(note)) % 4);
		Lua_helper.add_callback(lua, 'setCameraShaders', function(camera:String, tags:Array<String>) {
			var filters:Array<openfl.filters.BitmapFilter> = [];
			for (tag in tags)
			{
				var sprite:FlxSprite = MusicBeatState.getVariables().get(tag);
				if(sprite != null && sprite.shader != null) filters.push(new ShaderFilter(sprite.shader));
			}
			LuaUtils.cameraFromString(camera).filters = filters;
		});
		Lua_helper.add_callback(lua, 'initAnalyzer', function(bars:Int, maxDelta:Float, peakHold:Int) {
			#if funkin.vis
			@:privateAccess
			analyzer = new SpectralAnalyzer(FlxG.sound.music._channel.__audioSource, bars, maxDelta, peakHold);
			analyzer.fftN = 256;
			#end
		});
		Lua_helper.add_callback(lua, 'getAudioLevels', function():Array<Float> {
			#if funkin.vis
			if(analyzer != null) return [for (bar in analyzer.getLevels()) bar.value];
			#end
			return [];
		});
	}
	#end

	// ---- NightmareVision ----

	public static function isNightmareVision(file:String, code:String):Bool
		return file.endsWith('.hxs') || file.endsWith('.hscript') || (file.endsWith('.hx') && (code.contains('function onLoad(') || code.contains('modManager.')));

	#if HSCRIPT_ALLOWED
	/** Run before the script itself is. **/
	public static function presetNightmareVision(script:HScript)
	{
		var game:PlayState = PlayState.instance;
		if(game == null) return;

		game.nightmareVision = true;
		script.set('modManager', game.modManager);
		script.set('foreground', game.foreground);
		script.set('newShader', function(name:String) return game.createRuntimeShader(name));
		script.set('PsychVideoSprite', PsychVideoSprite);
		script.set('SpriteFromSheet', SpriteFromSheet);
		script.set('FNFSprite', FlxSprite);
		script.set('Yoshi', Yoshi);
		script.set('FlxAnimate', NightmareAnimate);
		script.set('FlxBar', FlxBar);
		script.set('GameOverSubstate', GameOverSubstate);
		script.set('KUTValueHandler', {getYoshi: () -> false});
		script.set('SuperStructureConnector', {hasPlayedGarn: () -> true, loadGarn47: () -> {}});
		script.set('ExUtils', {addShader: addShader, insertFlxCamera: insertCamera});
		script.set('ApplyFunkDistortionShader', function(camera:FlxCamera) {});
		script.set('ApplyFunkDistortionShaderToGame', function() {});
		script.set('makeSprite', function(x:Float, y:Float, image:String) return new FlxSprite(x, y, Paths.image(image)));
		script.set('makeAnimatedSprite', function(x:Float, y:Float, image:String) {
			var sprite:FlxSprite = new FlxSprite(x, y);
			sprite.frames = Paths.getSparrowAtlas(image);
			return sprite;
		});
		script.set('setTxtFormat', function(text:FlxText, font:String, size:Int, color:FlxColor, ?align:String, ?border:FlxTextBorderStyle, ?borderColor:FlxColor)
			text.setFormat(font, size, color, align, border == null ? NONE : border, borderColor == null ? FlxColor.TRANSPARENT : borderColor));
		script.set('addObjectBlend', function(sprite:FlxSprite, blend:String) sprite.blend = LuaUtils.blendModeFromString(blend));

		// Abstracts and enums have no class a script could use
		script.set('FlxAxes', {X: FlxAxes.X, Y: FlxAxes.Y, XY: FlxAxes.XY});
		script.set('FlxTextAlign', {LEFT: 'left', CENTER: 'center', RIGHT: 'right'});
		script.set('FlxTextBorderStyle', {NONE: FlxTextBorderStyle.NONE, SHADOW: FlxTextBorderStyle.SHADOW, OUTLINE: FlxTextBorderStyle.OUTLINE});
		script.set('FlxCameraFollowStyle', {LOCKON: FlxCameraFollowStyle.LOCKON});
		script.set('BlendMode', {ADD: BlendMode.ADD, MULTIPLY: BlendMode.MULTIPLY, SCREEN: BlendMode.SCREEN});
		script.set('LEFT_TO_RIGHT', FlxBarFillDirection.LEFT_TO_RIGHT);
		script.set('RIGHT_TO_LEFT', FlxBarFillDirection.RIGHT_TO_LEFT);

		// That engine never had ClientPrefs.data
		var prefs:Dynamic = {loadPrefs: ClientPrefs.loadPrefs, globalAntialiasing: ClientPrefs.data.antialiasing, noteSkin: ClientPrefs.data.noteSkin};
		for (field in Type.getInstanceFields(SaveVariables))
			if(!Reflect.hasField(prefs, field)) Reflect.setField(prefs, field, Reflect.field(ClientPrefs.data, field));
		script.set('ClientPrefs', prefs);
	}

	/** Run right after the script was. **/
	public static function startNightmareVision(script:HScript)
	{
		var game:PlayState = PlayState.instance;
		for (old => current in ['update' => 'onUpdate', 'onSpawnNotePost' => 'onSpawnNote'])
			if(script.exists(old) && !script.exists(current)) script.set(current, script.get(old));

		if(!script.exists('onLoad')) return;

		// What a stage adds while loading belongs behind the characters
		var loading:Bool = true;
		script.set('add', function(object:FlxBasic) {
			if(!loading) return object is PsychVideoSprite ? game.insert(game.members.indexOf(game.noteGroup), object) : game.add(object); // videos go behind the notes
			var index:Int = game.members.length;
			for (group in [game.gfGroup, game.dadGroup, game.boyfriendGroup])
				if(game.members.contains(group)) index = Std.int(Math.min(index, game.members.indexOf(group)));
			return game.insert(index, object);
		});
		script.call('onLoad');
		loading = false;
	}
	#end

	/** The events that engine has and this one doesn't. **/
	public static function nightmareEvent(game:PlayState, name:String, value1:String, value2:String)
	{
		var number:Float = Std.parseFloat(value1);
		if(Math.isNaN(number)) return;
		var options:Array<String> = value2.split(',');
		var time:Float = Std.parseFloat(options[0]);
		if(Math.isNaN(time)) time = 0;

		switch(name)
		{
			case 'HUD Fade' | 'Goodbye Hud':
				FlxTween.cancelTweensOf(game.camHUD, ['alpha']);
				FlxTween.tween(game.camHUD, {alpha: number}, time / game.playbackRate);
			case 'Camera Zoom':
				FlxTween.num(game.defaultCamZoom, game.defaultCamZoom * number, time / game.playbackRate, {ease: LuaUtils.getTweenEaseByString(options[1] == null ? 'linear' : options[1].trim())},
					zoom -> game.defaultCamZoom = zoom);
		}
	}

	static function addShader(shader:flixel.system.FlxAssets.FlxShader, camera:FlxCamera)
	{
		var filters = camera.filters == null ? [] : camera.filters;
		filters.push(new ShaderFilter(shader));
		camera.filters = filters;
	}

	public static function insertCamera(index:Int, camera:FlxCamera, defaultDraw:Bool)
	{
		@:privateAccess
		var all = [for (cam in FlxG.cameras.list) {cam: cam, draw: FlxG.cameras.defaults.contains(cam)}];
		for (item in all) FlxG.cameras.remove(item.cam, false);
		all.insert(index, {cam: camera, draw: defaultDraw});
		for (item in all) FlxG.cameras.add(item.cam, item.draw);
	}
}

/**
 * The note modifiers of NightmareVision's "modManager". Player 0 is Boyfriend, 1 the opponent.
 * shortcut: only the modifiers Silly Billy needs (it's the one song with them). Upgrade if another song has more.
**/
class ModManager
{
	var values:Map<String, Array<Float>> = [];
	var queue:Array<{start:Float, end:Float, name:String, value:Float, ease:Float->Float, player:Int, from:Array<Float>, func:Float->Float->Void}> = [];
	var home:Array<FlxPoint> = null;
	var homeScale:Float = 0.7;

	public function new() {}

	public function getValue(name:String, player:Int):Float
		return values.exists(name) ? values.get(name)[player] : 0;

	static final MODIFIERS:EReg = ~/^(opponentSwap|flip|reverse|drunk|tipsy|tipsySpeed|alpha|sudden|boost|transform[0-3]?[XYZ])$/;

	public function setValue(name:String, value:Float, player:Int = -1)
	{
		if(!values.exists(name))
		{
			if(!MODIFIERS.match(name)) trace('Note modifier "$name" is not supported: it does nothing here');
			values.set(name, [0, 0]);
		}
		for (i in 0...2) if(player < 0 || player == i) values.get(name)[i] = value;
	}

	public function queueEase(start:Float, end:Float, name:String, value:Float, ease:String = 'linear', player:Int = -1)
		queue.push({start: start, end: end, name: name, value: value, ease: LuaUtils.getTweenEaseByString(ease), player: player, from: null, func: null});

	public function queueSet(step:Float, name:String, value:Float, player:Int = -1)
		queueEase(step, step, name, value, 'linear', player);

	public function queueFuncOnce(step:Float, func:Float->Float->Void)
		queue.push({start: step, end: step, name: null, value: 0, ease: null, player: -1, from: null, func: func});

	public function update(game:PlayState)
	{
		@:privateAccess var step:Float = game.curDecStep;
		for (item in queue.copy())
		{
			if(step < item.start) continue;
			if(step >= item.end) queue.remove(item);

			if(item.func != null) item.func(step, step);
			else
			{
				if(item.from == null) item.from = [getValue(item.name, 0), getValue(item.name, 1)];
				var progress:Float = step >= item.end ? 1 : item.ease((step - item.start) / (item.end - item.start));
				for (i in 0...2)
					if(item.player < 0 || item.player == i) setValue(item.name, FlxMath.lerp(item.from[i], item.value, progress), i);
			}
		}

		var strums:Array<Array<StrumNote>> = [game.playerStrums.members, game.opponentStrums.members];
		if(!values.iterator().hasNext() || strums[0].length < 4 || strums[1].length < 4) return;
		if(home == null)
		{
			home = [for (side in strums) for (i in 0...4) FlxPoint.get(side[i].x, side[i].y)];
			homeScale = strums[1][0].scale.x;
		}

		var time:Float = Conductor.songPosition / 1000;
		for (player in 0...2) for (lane in 0...4)
		{
			if(leavesAlone(game, player)) continue;
			var strum:StrumNote = strums[player][lane];
			var mine:FlxPoint = home[player * 4 + lane];
			var flipped:FlxPoint = home[player * 4 + 3 - lane];
			var other:FlxPoint = home[(1 - player) * 4 + lane];
			inline function mod(name:String) return getValue(name, player);

			strum.x = FlxMath.lerp(mine.x, other.x, mod('opponentSwap')) + (flipped.x - mine.x) * mod('flip') + mod('transformX') + mod('transform${lane}X')
				+ mod('drunk') * Math.cos(time + lane * 0.2) * 56;
			strum.y = FlxMath.lerp(mine.y, FlxG.height - mine.y - strum.height, mod('reverse')) + mod('transformY') + mod('transform${lane}Y')
				+ mod('tipsy') * Math.cos(time * 1.2 * (1 + mod('tipsySpeed')) + lane * 1.8) * 45;
			strum.downScroll = ClientPrefs.data.downScroll != (mod('reverse') >= 0.5);
			if(values.exists('alpha')) strum.alpha = 1 - mod('alpha');

			var size:Float = perspective(player); // from the middle of the screen
			strum.x = FlxG.width / 2 + (strum.x + strum.width / 2 - FlxG.width / 2) * size - strum.width / 2;
			strum.y = FlxG.height / 2 + (strum.y + strum.height / 2 - FlxG.height / 2) * size - strum.height / 2;
			if(size != 1) strum.scale.set(homeScale * size, homeScale * size);

			// there, a side's camera is its arrows' too
			var cams = @:privateAccess (player == 0 ? game.playerStrums : game.opponentStrums)._cameras;
			if(cams != null) strum.cameras = cams;
		}
	}

	// Play as Opponent: their arrows stay on the HUD, where they can be played
	function leavesAlone(game:PlayState, player:Int):Bool
		return player == 1 && @:privateAccess game.opponentPlay;

	// how much bigger things look at this side's transformZ
	function perspective(player:Int):Float
		return 1 / (1 - Math.min(getValue('transformZ', player), 0.9));

	// how far from its receptor a note looks, that'd be this far
	function boosted(distance:Float, player:Int):Float
	{
		if(distance <= 0) return distance;
		return distance + FlxMath.bound(getValue('boost', player) * (distance * 1.5 * 500 / (distance + 500 / 1.2) - distance), -400, 400);
	}

	/** After the note followed its strum, before a hold is clipped to it **/
	public function placeNote(game:PlayState, note:objects.Note, strum:StrumNote)
	{
		var player:Int = note.mustPress ? 0 : 1;
		var size:Float = perspective(player), sudden:Float = getValue('sudden', player);
		if((size == 1 && sudden == 0 && getValue('boost', player) == 0) || leavesAlone(game, player)) return;

		var base:FlxPoint = note.extraData.get('modScale');
		if(base == null) note.extraData.set('modScale', base = FlxPoint.get(note.scale.x, note.scale.y));
		var way:Int = strum.downScroll ? -1 : 1;
		var distance:Float = note.distance * way;
		note.y += (boosted(distance, player) * size - distance) * way;

		if(note.isSustainNote)
		{
			var length:Float = note.frameHeight * base.y, was:Float = note.scale.y;
			var stretch:Float = note.animation.curAnim != null && note.animation.curAnim.name.endsWith('end') ? 1 : (boosted(distance + length, player) - boosted(distance, player)) / length;
			note.scale.set(base.x, base.y * size * stretch);
			note.updateHitbox();
			if(strum.downScroll) note.y += note.frameHeight * (was - note.scale.y);
		}
		else note.scale.y = base.y * size;
		note.scale.x = base.x * size;

		var appears:Float = FlxG.height / 2 * (1 + getValue('suddenOffset', player)); // fades in over 120 pixels
		note.alpha *= FlxMath.bound((1 - sudden * FlxMath.bound((distance + 50 - appears) / 120, 0, 1)) * 2, 0, 1);
	}

	public static function selfTest()
	{
		var mods:ModManager = new ModManager();
		mods.setValue('boost', 1, 1);
		mods.setValue('transformZ', 0.25, 1);
		if(mods.perspective(0) != 1 || Math.abs(mods.perspective(1) - 4 / 3) > 0.001 || mods.boosted(-5, 1) != -5 || mods.boosted(100, 0) != 100 || Math.abs(mods.boosted(1000 / 3, 1) - 1000 / 3) > 0.001) throw 'ModManager places';
		mods.setValue('alpha', 1, 1);
		if(mods.getValue('alpha', 0) != 0 || mods.getValue('alpha', 1) != 1 || mods.getValue('nothing', 0) != 0) throw 'ModManager values';
	}
}

class PsychVideoSprite extends hxvlc.flixel.FlxVideoSprite
{
	public static final muted:String = ':no-audio';

	public function new()
	{
		super();
		bitmap.onEndReached.add(kill); // or its last frame stays in front of everything
	}

	public function addCallback(event:String, func:Void->Void)
	{
		switch(event)
		{
			case 'onFormat': bitmap.onFormatSetup.add(func);
			case 'onEnd': bitmap.onEndReached.add(func);
		}
	}
}

class SpriteFromSheet extends FlxSprite
{
	public function new(x:Float, y:Float, sheet:String, anim:String)
	{
		super(x, y);
		frames = Paths.getSparrowAtlas(sheet);
		animation.addByPrefix('idle', anim, 24);
		animation.play('idle');
		antialiasing = ClientPrefs.data.antialiasing;
	}
}

// A hidden easter egg character in its own engine; here only so that scripts making one keep going
class Yoshi extends FlxSprite
{
	public var canWalk:Bool = false;
	public var colorSwap:shaders.ColorSwap = new shaders.ColorSwap();

	public function new(range:Array<Float>, y:Float, scale:Float)
	{
		super();
		visible = false;
	}
}

class NightmareAnimate extends FlxAnimate
{
	public function new(x:Float, y:Float, path:String)
	{
		super(x, y);
		Paths.loadAnimateAtlas(this, path.replace('assets/images/', ''));
	}
}

class WiiText extends FlxText
{
	public var spaceGap:Float = 0;
	public var newlineGap:Float = 0;

	public function new(x:Float, y:Float, width:Float, text:String)
	{
		super(x, y, width, text, 24);
		setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		scrollFactor.set();
	}

	// The size of Wii text is a scale
	override function set_size(value:Int):Int
		return super.set_size(value < 8 ? value * 24 : value);
}

/** FlxSound with Vs Sonic's engine's load(), which its game overs call **/
class Sound extends flixel.sound.FlxSound
{
	public function load(asset:flixel.system.FlxAssets.FlxSoundAsset, looped:Bool = false, autoDestroy:Bool = false, ?onComplete:Void->Void):Sound
	{
		loadEmbedded(asset, looped, autoDestroy, onComplete);
		return this;
	}
}

/** Psych Engine 0.6's class of the player **/
class Boyfriend extends objects.Character
{
	public function new(x:Float, y:Float, ?character:String = 'bf')
		super(x, y, character, true);
}
