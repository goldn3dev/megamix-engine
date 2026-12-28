package psychlua;

import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxRuntimeShader;
import flixel.animation.FlxAnimationController;
import flixel.graphics.frames.FlxFramesCollection;
import flixel.text.FlxText;
import flixel.tweens.FlxTween.FlxTweenType;
import flixel.util.FlxAxes;
import flxanimate.animate.FlxAnim;
import openfl.display.BlendMode;
import openfl.filters.ShaderFilter;
import objects.Character;

/** What the scripts of Vs Sonic.exe (the unofficial version, mods/Vs Sonic) expect of the engine they were made for. **/
class SonicCompat
{
	static final KEPT:Array<Class<Dynamic>> = [backend.EXEAchievements, states.SoundTest, states.stages.Hijacked, minigames.preymini.PreyMini, minigames.preymini.map.SongFloors, minigames.preymini.map.SkyParade,
		minigames.preymini.map.MapLights, animate.internal.elements.FlxSpriteElement, shaders.AdjustColorShader, backend.LineProcess, backend.EXEMouse];

	/** The default note colors of its engine, read from its program: stronger than Psych's. Its pixel ones are Psych's. **/
	public static final NOTE_COLORS:Array<Array<FlxColor>> = [
		[0xFFFF00DC, 0xFFFFFFFF, 0xFF3C1F56],
		[0xFF0026FF, 0xFFFFFFFF, 0xFF1542B7],
		[0xFF00FF21, 0xFFFFFFFF, 0xFF0A4447],
		[0xFFFF0000, 0xFFFFFFFF, 0xFF651038]];

	public static function made(file:String):Bool
		return file != null && file.contains('mods/Vs Sonic/');

	#if HSCRIPT_ALLOWED
	public static function rewrite(code:String):String
	{
		code = ~/\.animation\.onFinish\.add(Once)?\(/g.replace(code, '.animation.finishCallback = (');
		code = ~/Paths\.mods\((['"])/g.replace(code, "Paths.mods($1Vs Sonic/packs/");
		code = ~/for\s*\(\s*(\w+)\s*=>\s*(\w+)\s+in\s+([\w.]+)\s*\)\s*\{/g.replace(code, "for($1 in 0...$3.length) { var $2 = $3[$1];");
		code = interpolate(code);
		code = ~/function onSectionHit\((\w)/g.replace(code, "function onSectionHit(?$1");
		for (from => to in ['FlxTimer.wait(' => 'sonicWait(', 'FlxG.cameras.insert(' => 'sonicInsertCamera(', 'Language.cjkSize(' => 'sonicTextSize('])
			code = code.replace(from, to);
		return code;
	}

	/** 'a$b' and 'a${b}c', which Iris doesn't know, as 'a' + (b) + 'c' **/
	public static function interpolate(code:String):String
	{
		var out:StringBuf = new StringBuf();
		var i:Int = 0;
		inline function upTo(end:Int) { out.add(code.substring(i, end)); i = end; }
		inline function found(text:String, from:Int):Int { var at:Int = code.indexOf(text, from); return at < 0 ? code.length : at; }
		while(i < code.length)
		{
			var char:String = code.charAt(i);
			var next:String = code.charAt(i + 1);
			if(char == '/' && next == '/') upTo(found('\n', i));
			else if(char == '/' && next == '*') upTo(found('*/', i));
			else if(char == '"' || char == "'")
			{
				var end:Int = i + 1;
				var depth:Int = 0;
				while(end < code.length && (depth > 0 || code.charAt(end) != char))
				{
					if(code.charAt(end) == '\\') end++;
					else if(char == "'" && (code.substr(end, 2) == "${" || (depth > 0 && code.charAt(end) == '{')))
					{
						depth++;
						if(code.charAt(end) == '$') end++;
					}
					else if(depth > 0 && code.charAt(end) == '}') depth--;
					end++;
				}
				var text:String = code.substring(i + 1, end);
				if(char == "'")
				{
					var inner = ~/\$\{([^}]*)\}|\$([A-Za-z_]\w*)/g;
					if(inner.match(text)) text = inner.map(text, r -> "' + (" + (r.matched(1) != null ? r.matched(1) : r.matched(2)) + ") + '");
				}
				out.add(text.contains("' + (") && char == "'" ? "('" + text + "')" : char + text + char);
				i = end + 1;
			}
			else upTo(i + 1);
		}
		return out.toString();
	}

	public static function preset(script:HScript)
	{
		script.set('FlxAnimate', SonicAnimate);
		script.set('makeBackground', makeBackground);
		script.set('sonicWait', function(time:Float, func:Void->Void) return new FlxTimer().start(time, _ -> func()));
		script.set('sonicInsertCamera', function(camera:FlxCamera, index:Int, ?draw:Bool = true) ModCompat.insertCamera(index, camera, draw));
		script.set('sonicTextSize', function(size:Int, ?scale:Float) return size);
		// Fatality's: the system's name, a clock and exit; nothing that runs commands (its only one kills its programs on Mac and Linux)
		script.set('Sys', {systemName: Sys.systemName, time: Sys.time, exit: (code:Int) -> states.PlayState.closeGame(), command: (cmd:String, ?args:Array<String>) -> 1});
		// A name that's imported already stays what it is
		for (pair in ([
			['FlxAnimate', SonicAnimate],
			['VideoSprite', SonicVideo],
			['GameOverSubstate', substates.GameOverSubstate],
			['PauseSubState', substates.PauseSubState],
			['EXEFreeplay', states.FreeplayState],
			['Reflect', Reflect],
			['FlxSpriteGroup', flixel.group.FlxSpriteGroup],
			['FilterPruner', {add: pruneFilter, addStatic: (camera, shader, ?active:Bool = true) -> showFilter(filterOf(camera, shader), active), setActive: (camera, shader, active) -> showFilter(filterOf(camera, shader), active)}],
			['MouseCursor', {ARROW: openfl.ui.MouseCursor.ARROW, AUTO: openfl.ui.MouseCursor.AUTO, BUTTON: openfl.ui.MouseCursor.BUTTON}],
			['FlxAxes', {X: FlxAxes.X, Y: FlxAxes.Y, XY: FlxAxes.XY}],
			['FlxTextAlign', {LEFT: 'left', CENTER: 'center', RIGHT: 'right'}],
			['FlxTextBorderStyle', {NONE: FlxTextBorderStyle.NONE, SHADOW: FlxTextBorderStyle.SHADOW, OUTLINE: FlxTextBorderStyle.OUTLINE, OUTLINE_FAST: FlxTextBorderStyle.OUTLINE_FAST}],
			['FlxCameraFollowStyle', {LOCKON: FlxCameraFollowStyle.LOCKON}],
			['FlxTweenType', {LOOPING: FlxTweenType.LOOPING, PINGPONG: FlxTweenType.PINGPONG, ONESHOT: FlxTweenType.ONESHOT, PERSIST: FlxTweenType.PERSIST, BACKWARD: FlxTweenType.BACKWARD}],
			['BlendMode', {ADD: BlendMode.ADD, MULTIPLY: BlendMode.MULTIPLY, SCREEN: BlendMode.SCREEN, OVERLAY: BlendMode.OVERLAY, NORMAL: BlendMode.NORMAL, SUBTRACT: BlendMode.SUBTRACT, HARDLIGHT: BlendMode.HARDLIGHT, DIFFERENCE: BlendMode.DIFFERENCE, INVERT: BlendMode.INVERT}]
		]:Array<Array<Dynamic>>)) @:privateAccess script.interp.imports.set(pair[0], pair[1]);
	}
	#end

	static function makeBackground(sprites:Array<Dynamic>)
	{
		var game:PlayState = PlayState.instance;
		for (def in sprites)
		{
			inline function pair(values:Array<Float>, i:Int, other:Float):Float return values != null && values.length > i ? values[i] : other;
			var sprite:FlxSprite;
			var anims:Array<Dynamic> = def.animation;
			if(def.backdrop != null)
			{
				var options:Array<Dynamic> = def.backdrop;
				var spacing:Array<Float> = options[2];
				var backdrop:FlxBackdrop = new FlxBackdrop(anims == null ? Paths.image(def.path) : null, options[0] == 'x' ? X : options[0] == 'y' ? Y : XY, Std.int(pair(spacing, 0, 0)), Std.int(pair(spacing, 1, 0)));
				backdrop.velocity.set(pair(options[1], 0, 0), pair(options[1], 1, 0));
				sprite = backdrop;
			}
			else if(def.isAtlas == true)
			{
				sprite = new SonicAnimate();
				sprite.frames = getAnimateAtlas(def.path);
			}
			else sprite = new FlxSprite();
			sprite.setPosition(pair(def.position, 0, 0), pair(def.position, 1, 0));

			if(anims != null)
			{
				if(def.isAtlas != true) sprite.frames = Paths.getSparrowAtlas(def.path);
				for (anim in anims)
				{
					var fps:Float = anim.fps == null ? 24 : anim.fps;
					if(def.isAtlas == true) cast(sprite, SonicAnimate).addAnimation(anim.name, anim.name, anim.indices, fps, anim.looped == true);
					else if(anim.indices != null) sprite.animation.addByIndices(anim.name, anim.name, anim.indices, '', fps, anim.looped == true);
					else sprite.animation.addByPrefix(anim.name, anim.name, fps, anim.looped == true);
					sprite.animation.play(anim.name, true);
				}
			}
			else if(def.backdrop == null && def.isAtlas != true) sprite.loadGraphic(Paths.image(def.path));

			sprite.antialiasing = def.antialiasing == null ? ClientPrefs.data.antialiasing && !(FlxG.state is PlayState && PlayState.isPixelStage) : def.antialiasing;
			sprite.scrollFactor.set(pair(def.scroll, 0, 1), pair(def.scroll, 1, 1));
			if(def.scale != null)
			{
				var scale:Array<Dynamic> = def.scale;
				sprite.scale.set(scale[0], scale[1]);
				if(scale.length < 3 || scale[2] == true) sprite.updateHitbox();
			}
			if(def.flip != null) { sprite.flipX = def.flip[0]; sprite.flipY = def.flip[1]; }
			if(def.flipX == true) sprite.flipX = true;
			if(def.angle != null) sprite.angle = def.angle;
			if(def.color != null) sprite.color = def.color;
			if(def.blend != null) sprite.blend = LuaUtils.blendModeFromString(def.blend);
			if(def.alpha != null) sprite.alpha = def.alpha;
			if(def.visible != null) sprite.visible = def.visible;
			if(def.tag != null) MusicBeatState.getVariables().set(def.tag, sprite);

			if(def.front == true || def.layer == 'top') game.add(sprite);
			else if(def.layer == 'behindgf') game.addBehindGF(sprite);
			else if(Std.isOfType(def.layer, Int)) game.insert(def.layer, sprite);
			else game.insert(game.members.indexOf(LuaUtils.getLowestCharacterGroup()), sprite);
			def.sprite = sprite;
		}
	}

	public static function getAnimateAtlas(path:String):FlxFramesCollection
		return new AnimateFrames(path);

	// Camera filters: "pruned" ones are only there while one of their numbers does something
	static var filters:Array<{camera:FlxCamera, shader:FlxRuntimeShader, filter:ShaderFilter, numbers:Map<String, Float>, on:Bool}> = [];

	static function findFilter(camera:String, tag:String)
	{
		var sprite:FlxSprite = MusicBeatState.getVariables().get(tag);
		if(sprite == null || !Std.isOfType(sprite.shader, FlxRuntimeShader)) return null;

		var cam:FlxCamera = LuaUtils.cameraFromString(camera);
		return cam == null ? null : filterOf(cam, cast sprite.shader);
	}

	static function pruneFilter(camera:FlxCamera, shader:FlxRuntimeShader, number:String, ?neutral:Float = 0)
	{
		var filter = filterOf(camera, shader);
		if(filter.numbers == null) filter.numbers = [];
		filter.numbers.set(number, neutral);
	}

	static function filterOf(cam:FlxCamera, shader:FlxRuntimeShader)
	{
		var found = Lambda.find(filters, f -> f.camera == cam && f.shader == shader);
		if(found == null) filters.push(found = {camera: cam, shader: shader, filter: new ShaderFilter(shader), numbers: null, on: false});
		return found;
	}

	static function showFilter(filter, on:Bool)
	{
		if(filter.on == on) return;
		filter.on = on;
		var list = filter.camera.filters == null ? [] : filter.camera.filters;
		if(on) list.push(filter.filter);
		else list.remove(filter.filter);
		filter.camera.filters = list;
	}

	static function updateFilters()
	{
		for (filter in filters)
			if(filter.numbers != null)
			{
				var on:Bool = false;
				for (number => neutral in filter.numbers)
				{
					var values:Array<Float> = Reflect.field(filter.shader.data, number)?.value;
					if(Math.abs((values == null ? 0 : values[0]) - neutral) > 0.0001) on = true;
				}
				showFilter(filter, on);
			}
	}

	#if LUA_ALLOWED
	static var lyrics:Dynamic;
	static var lyricsOf:String;

	public static function implement(funk:FunkinLua)
	{
		var lua = funk.lua;
		Lua_helper.add_callback(lua, 'addPrunedFilter', function(camera:String, tag:String, number:String, neutral:Float = 0) {
			var filter = findFilter(camera, tag);
			if(filter != null) pruneFilter(filter.camera, filter.shader, number, neutral);
		});
		Lua_helper.add_callback(lua, 'addStaticFilter', function(camera:String, tag:String, ?active:Bool = true) {
			var filter = findFilter(camera, tag);
			if(filter != null) showFilter(filter, active);
		});
		Lua_helper.add_callback(lua, 'setStaticFilterActive', function(camera:String, tag:String, active:Bool) {
			var filter = findFilter(camera, tag);
			if(filter != null) showFilter(filter, active);
		});
		Lua_helper.add_callback(lua, 'setCameraFilterScale', function(camera:String, scale:Float) {});
		Lua_helper.add_callback(lua, 'getLanguage', function() return 'en-US');
		Lua_helper.add_callback(lua, 'getPhrase', function(key:String, ?text:String, ?values:Array<Dynamic>) return Language.getPhrase(key, text, values));
		Lua_helper.add_callback(lua, 'getSongLyric', function(key:String, ?text:String) {
			var song:String = PlayState.instance.songName;
			if(lyricsOf != song)
			{
				lyricsOf = song;
				var file:String = Paths.getTextFromFile('data/$song/lyrics.json');
				lyrics = file == null ? {} : haxe.Json.parse(file);
			}
			var found:Dynamic = Reflect.field(Reflect.field(lyrics, "en-US"), key);
			return found == null ? text : found;
		});
	}
	#end

	public static function startSong()
	{
		filters = [];
		#if LUA_ALLOWED lyricsOf = null; #end
	}

	public static function update()
		if(filters.length > 0) updateFilters();
}

/** The camera of Vs Sonic: where it looks and how near is in data/(song)/cameraSettings.json, and songs change that as they go. **/
@:access(states.PlayState)
@:access(backend.MusicBeatState)
class GameplayCam
{
	public var settings:Dynamic = {BFx: 0, BFy: 0, DADx: 0, DADy: 0, GFx: 0, GFy: 0, MiddleCamera: false, MiddleX: 0, MiddleY: 0, OverrideZoom: false, OGZoom: 1, MiddleZoom: 1,
		OffsetsBF: 25, OffsetsDAD: 25, OffsetsGF: 25, Angle: 0, DADAngle: 0, AutoZoomBump: true};
	public var overrideZoomValue:Float;
	public var customCameraEnabled:Bool;
	public var sonicEngine:Bool; // a Vs Sonic song: its camera decays the zoom at 6.25 whatever the settings
	public var isCameraOnForcedPos:Bool = false;
	public var _targetAlpha:Float = 1;

	var game:PlayState;

	public function new(game:PlayState)
	{
		this.game = game;
		settings.OGZoom = settings.MiddleZoom = game.defaultCamZoom;
		overrideZoomValue = 1; // the original's always starts at 1
		sonicEngine = SonicCompat.made(Paths.mods(Mods.currentModDirectory + '/'));
		var file:String = sonicEngine ? Paths.getTextFromFile('data/${game.songName}/cameraSettings.json') : null;
		customCameraEnabled = file != null && game.songName != 'prey';
		if(file != null) apply(haxe.Json.parse(file));
	}

	function apply(values:Dynamic)
		for (field in Reflect.fields(values)) Reflect.setField(settings, field, Reflect.field(values, field));

	inline function sectionNow():Int return game.curSection;
	inline function stepNow():Int return game.curStep;
	inline function number(name:String):Float
		return Reflect.field(settings, name);

	public function update(elapsed:Float)
	{
		SonicCompat.update();
		if(PlayState.curStage == 'starved') game.boyfriend.alpha = FlxMath.lerp(game.boyfriend.alpha, _targetAlpha, Math.min(1, elapsed * 0.1));
		if(!customCameraEnabled || game.isDead || PlayState.SONG.notes[sectionNow()] == null) return;

		var section = PlayState.SONG.notes[sectionNow()];
		var who:String = (section.gfSection && game.gf != null) ? 'GF' : section.mustHitSection ? 'BF' : 'DAD';
		var char:Character = who == 'GF' ? game.gf : who == 'BF' ? game.boyfriend : game.dad;
		var middle:Bool = settings.MiddleCamera == true;

		var anim:String = char.getAnimationName();
		var away:Float = number('Offsets$who');
		var x:Float = 0;
		var y:Float = 0;
		if(anim != null && anim.startsWith('sing'))
		{
			if(anim.startsWith('singLEFT')) x = -1;
			else if(anim.startsWith('singRIGHT')) x = 1;
			else if(anim.startsWith('singUP')) y = -1;
			else if(anim.startsWith('singDOWN')) y = 1;
		}
		game.camFollow.setPosition((middle ? number('MiddleX') : number(who + 'x')) + x * away, (middle ? number('MiddleY') : number(who + 'y')) + y * away);

		var tilt:Float = x * number(who == 'DAD' ? 'DADAngle' : 'Angle');
		// the original restarts a 0.6 s quadOut angle tween every frame, so the camera keeps chasing the tilt
		game.camGame.angle += (tilt - game.camGame.angle) * FlxEase.quadOut(Math.min(1, elapsed / 0.6));
		game.defaultCamZoom = settings.OverrideZoom == true ? overrideZoomValue : number(middle ? 'MiddleZoom' : 'OGZoom');
	}

	public function event(name:String, value1:String, value2:String)
	{
		if(!customCameraEnabled) return;
		var key:String = value1.trim().toLowerCase();
		var who:String = switch(key) { case 'bf' | 'boyfriend': 'BF'; case 'dad' | 'opponent': 'DAD'; case 'gf' | 'girlfriend': 'GF'; default: 'Middle'; }
		var pos:Array<Float> = [for (part in value2.split(',')) Std.parseFloat(part)];
		inline function set(field:String, value:Float) if(!Math.isNaN(value)) Reflect.setField(settings, field, value);
		switch(name)
		{
			case 'Set customCamera Position':
				set(who == 'Middle' ? 'MiddleX' : who + 'x', pos[0]);
				if(pos.length > 1) set(who == 'Middle' ? 'MiddleY' : who + 'y', pos[1]);
			case 'Set Character Offset': if(who != 'Middle') set('Offsets$who', pos[0]);
			case 'Set customCamera Angle': set(who == 'DAD' ? 'DADAngle' : 'Angle', pos[0]);
			case 'Set customCamera Zoom': set(key == 'middlezoom' ? 'MiddleZoom' : 'OGZoom', pos[0]);
			case 'cameracenter':
				settings.MiddleCamera = key == 'true';
				settings.OverrideZoom = false;
			case 'Tween Camera Zoom':
				var zoom:Float = Std.parseFloat(value1);
				if(Math.isNaN(zoom)) return;
				overrideZoomValue = zoom;
				settings.OverrideZoom = true;
			case 'camSnapToTarget': snap();
			case 'OverrideZoom': settings.OverrideZoom = key == 'true';
			default:
				if(name == 'BGchange' && key == 'jajaja') { deceptionRun = true; lastMine = null; }
				if(name == 'tripletroublebgchange')
				{
					settings.OverrideZoom = false;
					xenoZoom = key.startsWith('xeno');
				}
				var values:Dynamic = EVENTS.get('$name:$key');
				if(values != null) apply(values);
		}
	}

	var xenoZoom:Bool = false;
	var deceptionRun:Bool = false;
	var lastMine:Null<Bool> = null; // the original applies these rules when the side changes, not every section

	public function songStart()
	{
		if(!customCameraEnabled) return;
		if(game.songName == 'chaos') settings.MiddleCamera = false;
		if(PlayState.curStage == 'triple-trouble') settings.OverrideZoom = false;
	}

	function snap()
	{
		update(0);
		game.camGame.snapToTarget();
		game.camGame.zoom = game.defaultCamZoom;
	}

	public function step(step:Int)
	{
		if(!customCameraEnabled) return;
		var stage:String = PlayState.curStage;
		var values:Dynamic = STEPS.get('$stage:$step');
		if(values != null) apply(values);
		if(stage == 'yourself' && step == 768) snap();
		var cuts:Array<Int> = CUTS.get(stage);
		if(cuts != null) game.cameraSpeed = cuts.contains(step) ? 100000 : stage == 'triple-trouble' && step >= 1168 && step < 1264 ? 10 : 1;
	}

	public function section()
	{
		if(!customCameraEnabled || PlayState.SONG.notes[sectionNow()] == null) return;
		var mine:Bool = PlayState.SONG.notes[sectionNow()].mustHitSection;
		var flip:Bool = mine != lastMine;
		lastMine = mine;
		var values:Dynamic = switch(PlayState.curStage)
		{
			case 'triple-trouble' if(xenoZoom): {OGZoom: mine ? 0.75 : 0.6};
			case 'exe': {OGZoom: mine ? 0.65 : 0.45, MiddleZoom: mine ? 0.6 : 0.5, OverrideZoom: false};
			case 'god' if(flip): {OGZoom: mine ? 0.6 : 0.45, OverrideZoom: false};
			case 'forestall': {OGZoom: mine ? 0.55 : 0.67};
			case 'deception' if(deceptionRun && flip): {OGZoom: mine ? 0.9 : 1.5, OverrideZoom: false};
			default: null;
		};
		if(values != null) apply(values);
	}

	static final EVENTS:Map<String, Dynamic> = [
		'BGchange:blackin' => {BFx: 1400, BFy: 1000, DADx: 2100, DADy: 650, GFx: 1400, GFy: 1000},
		'BGchange:jajaja' => {BFx: 1100, BFy: 1250, DADx: 1400, DADy: 1050},
		'fateEvents:part2' => {BFx: 2100, BFy: 1300, DADx: 1650, DADy: 1300, MiddleX: 1830, MiddleY: 1230, OGZoom: 0.5, MiddleZoom: 0.45, OffsetsBF: 25, OffsetsDAD: 25},
		'fateEvents:sad' => {BFx: 2250, BFy: 1450, DADx: 1450, DADy: 1250},
		'fateEvents:part4' => {BFx: 1400, BFy: 800, DADx: 850, DADy: 500, MiddleX: 1200, MiddleY: 720, OGZoom: 0.7, MiddleZoom: 0.58, OffsetsBF: 25, OffsetsDAD: 25},
		'hellbentEvents:changebg' => {BFx: -80, BFy: 1100, DADx: -80, DADy: 1100, MiddleY: 1000, OGZoom: 0.75},
		'sexxxxxx:newbg' => {DADy: 110, MiddleY: 305},
		'slashchangeBG:' => {BFx: 330, BFy: 250, DADx: 330, DADy: 250, OGZoom: 0.71},
		'tripletroublebgchange:egg' => {BFx: 1200, BFy: 850, DADx: 700, DADy: 850},
		'tripletroublebgchange:knux' => {BFx: 650, BFy: 850},
		'tripletroublebgchange:xeno' => {BFx: 1250, BFy: 1000, DADx: 850, DADy: 850},
		'tripletroublebgchange:xeno2' => {BFx: 650, BFy: 1000, DADx: 1200},
		'tripletroublebgchange:xeno3' => {BFx: 1250, BFy: 1000, DADx: 850, DADy: 850},
		'yourselfEvents:changemiddlepos' => {MiddleX: 1730, MiddleY: 1100, DADx: 1350, DADy: 1000, BFx: 2200, BFy: 1150, OGZoom: 1},
		'yourselfEvents:showoffnewstage' => {MiddleX: 1730, MiddleY: 950, DADx: 1350, DADy: 890, BFx: 2090, BFy: 1200, OGZoom: 1.05},
		'yourselfEvents:yourselftime' => {DADx: 1350, DADy: 1000, BFx: 2200, BFy: 1150, OffsetsBF: 10, OffsetsDAD: 10, OffsetsGF: 0},
		'soullesEvents:startcam' => {MiddleY: 480}
	];

	/** Steps at which the camera jumps to its target. **/
	static final CUTS:Map<String, Array<Int>> = [
		'triple-trouble' => [1296, 2828, 2912, 2928, 2944, 3232, 3236, 3240, 3244, 3296, 3300, 3304, 3308],
		'fleetw' => [192, 198, 204, 536, 544, 552, 560, 568, 576, 592, 600, 608, 616, 624, 632, 1624, 1632, 1640, 1648, 1656, 1664, 1680, 1688, 1696, 1704, 1712, 1720]
	];

	static final STEPS:Map<String, Dynamic> = {
		var steps:Map<String, Dynamic> = [
			'triple-trouble:448' => {BFy: 950},
			'triple-trouble:1296' => {BFx: 650, BFy: 850, DADx: 650, DADy: 850},
			'triple-trouble:1360' => {DADx: 1150, DADy: 850},
			'yourself:768' => {OGZoom: 0.65},
			'yourself:1344' => {BFy: 1250},
			'yourself:1472' => {BFx: 2090, BFy: 1190},
			'yourself:1984' => {DADx: 1584.425, DADy: 1264.05}, // the original's own camera code works these out
			'yourself:2048' => {DADx: 1350, DADy: 1150},
			'ncd:160' => {MiddleZoom: 0.75, MiddleX: 950, MiddleY: 570, OverrideZoom: false},
			'hollow:2104' => {BFx: 2270, BFy: 1250, DADx: 2270, DADy: 1250, OverrideZoom: false},
			'hollow:2112' => {DADx: 1450, DADy: 1190, OverrideZoom: false}
		];
		for (stage => centred in ['hollow' => [[1056, 1312], [2064, 2096], [2128]], 'uh-oh' => [[408, 504], [1176, 1240], [1704, 1800], [1960, 2024], [2088]],
			'majin' => [[784, 912], [1184, 1248], [1312, 1376], [2464, 2528], [2592, 2656], [2736]]])
			for (part in centred)
			{
				steps.set('$stage:${part[0]}', {MiddleCamera: true, OverrideZoom: false});
				if(part.length > 1) steps.set('$stage:${part[1]}', {MiddleCamera: false, OverrideZoom: false});
			}
		steps;
	};
}

/** What an atlas character's animation looks like to scripts that expect a normal one. **/
class AtlasAnimation extends flixel.animation.FlxAnimation
{
	var char:Character;

	public function new(char:Character, name:String)
	{
		var anim:FlxAnim = char.atlas.anim;
		super(char.animation, name, [for (i in 0...anim.length) i], anim.framerate, anim.loopType == Loop);
		this.char = char;
		// Some scripts hand char.frame.uv to a shader: the whole sheet, for an atlas
		if(char.frame == null)
		{
			@:privateAccess var whole = new flixel.graphics.frames.FlxFrame(char.atlas.frames?.parent);
			whole.uv = flixel.math.FlxRect.get(0, 0, 1, 1);
			@:bypassAccessor char.frame = whole;
		}
		paused = finished = false;
	}

	override function update(elapsed:Float)
	{
		var anim:FlxAnim = char.atlas.anim;
		if(paused == anim.isPlaying && !anim.finished) anim.isPlaying ? anim.pause() : anim.resume();
		if(curFrame != anim.curFrame)
		{
			@:bypassAccessor curFrame = anim.curFrame;
			if(char.animation.callback != null) char.animation.callback(name, curFrame, curFrame);
		}
		if(anim.finished && !finished)
		{
			finished = true;
			if(char.animation.finishCallback != null) char.animation.finishCallback(name);
		}
	}

	override function set_curFrame(frame:Int):Int
	{
		if(char != null) char.atlas.anim.curFrame = frame;
		return @:bypassAccessor curFrame = frame;
	}
}

/** Stands for an Animate atlas until a SonicAnimate is given it. **/
class AnimateFrames extends FlxFramesCollection
{
	public var path:String;
	public function new(path:String)
	{
		super(Paths.image('$path/spritemap1'));
		this.path = path;
	}
}

class SonicAnimate extends FlxAnimate
{
	public var useRenderTexture:Bool = false;

	public function new(x:Float = 0, y:Float = 0)
	{
		super(x, y);
		anim = new SonicAnim(this);
		animation = new SonicAnimController(this);
	}

	override function set_frames(value:FlxFramesCollection):FlxFramesCollection
	{
		if(!Std.isOfType(value, AnimateFrames)) return super.set_frames(value);
		Paths.loadAnimateAtlas(this, cast(value, AnimateFrames).path);
		return frames;
	}
}

class SonicAnim extends FlxAnim
{
	public var curAnim:{name:String, looped:Bool, finished:Bool};
	public var onFinish:flixel.util.FlxSignal.FlxTypedSignal<String->Void> = new flixel.util.FlxSignal.FlxTypedSignal<String->Void>(); // the original engine's: the name of the animation that finished
	var owner:SonicAnimate;
	var adding:Bool = false;

	public function new(owner:SonicAnimate)
	{
		super(owner);
		this.owner = owner;
		onComplete.add(() -> {
			if(curAnim != null) curAnim.finished = finished;
			if(finished && owner.animation.finishCallback != null && curAnim != null) owner.animation.finishCallback(curAnim.name);
			if(finished && curAnim != null) onFinish.dispatch(curAnim.name);
		});
	}

	override function addBySymbol(Name:String, SymbolName:String, FrameRate:Float = 0, Looped:Bool = true, X:Float = 0, Y:Float = 0)
		if(adding) super.addBySymbol(Name, SymbolName, FrameRate, Looped, X, Y);
		else add(Name, SymbolName, null, FrameRate, Looped);

	override function addBySymbolIndices(Name:String, SymbolName:String, Indices:Array<Int>, FrameRate:Float = 0, Looped:Bool = true, X:Float = 0, Y:Float = 0)
		if(adding) super.addBySymbolIndices(Name, SymbolName, Indices, FrameRate, Looped, X, Y);
		else add(Name, SymbolName, Indices, FrameRate, Looped);

	function add(name:String, symbol:String, indices:Array<Int>, fps:Float, loop:Bool)
	{
		adding = true;
		owner.addAnimation(name, symbol, indices, fps, loop);
		adding = false;
	}

	override function play(?Name:String = "", ?Force:Bool = false, ?Reverse:Bool = false, ?Frame:Int = 0)
	{
		if(Name == '' || !animsMap.exists(Name))
		{
			resume();
			return;
		}
		super.play(Name, Force, Reverse, Frame);
		curAnim = {name: Name, looped: loopType == Loop, finished: false};
	}
}

class SonicAnimController extends FlxAnimationController
{
	override function play(AnimName:String, Force:Bool = false, Reversed:Bool = false, Frame:Int = 0)
	{
		var sprite:SonicAnimate = cast _sprite;
		sprite.anim.play(AnimName, Force, Reversed, Frame);
	}
}

class SonicVideo extends hxvlc.flixel.FlxVideoSprite
{
	public static final ARG_LOOPING:String = ':input-repeat=65535';
	public static final ARG_MUTED:String = ':no-audio';
	public static final ARG_HW_ACCEL:String = ':avcodec-hw=any';
	public static final ARG_DROP_LATE:String = ':drop-late-frames';
	public static final ARG_SKIP_FRAMES:String = ':skip-frames';

	public var canSkip:Bool = false; // scripts set it; these videos are never skipped anyway
	public var video(get, never):SonicVideo;
	function get_video() return this;

	public function new(x:Float = 0, y:Float = 0, ?destroyAtEnd:Bool = true)
	{
		super(x, y);
		antialiasing = ClientPrefs.data.antialiasing;
		bitmap.onEndReached.add(() -> if(destroyAtEnd) kill()); // or its last frame stays
	}

	public function loadVideo(path:String, ?options:Array<String>):Bool
		return FileSystem.exists(path) && load(path, Std.isOfType(options, Array) ? options : null);

	public function precacheVideo(path:String, ?options:Array<String>) {}

	public function playDelayed(delay:Float = 0)
		if(delay > 0) new FlxTimer().start(delay, _ -> play());
		else play();

	public function onFormat(func:Void->Void) bitmap.onFormatSetup.add(func);
	public function onStart(func:Void->Void) bitmap.onOpening.add(func);
	public function onEnd(func:Void->Void) bitmap.onEndReached.add(func);
	public function onComplete(func:Void->Void) bitmap.onEndReached.add(func);
	public function isPlaying():Bool return bitmap != null && bitmap.isPlaying; // scripts ask after destroying it too
	public function seekToSeconds(seconds:Float) bitmap.time = cast seconds * 1000;
	public function setVideoPercent(percent:Float) bitmap.position = percent;

	// a hidden one that's only being loaded: Too Fest's green screen shader would make it all black
	override function draw() if(alpha > 0.001) super.draw();
}
