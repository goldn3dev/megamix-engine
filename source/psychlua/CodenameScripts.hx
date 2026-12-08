package psychlua;

#if HSCRIPT_ALLOWED
import crowplexus.hscript.Expr;
import crowplexus.hscript.Interp;
import crowplexus.hscript.Parser;
import crowplexus.hscript.Tools;
import flixel.FlxBasic;
import flixel.FlxObject;
import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxRuntimeShader;
import flixel.group.FlxGroup;
import flixel.math.FlxRect;
import flixel.ui.FlxBar;
import flixel.util.FlxAxes;
import haxe.ds.ObjectMap;
import lime.graphics.opengl.GLProgram;
import objects.Character;
import objects.HealthIcon;
import objects.Note;
import objects.StrumNote;
import openfl.display.BlendMode;
import openfl.display.ShaderParameter;
import openfl.display.ShaderParameterType;
import openfl.filters.ShaderFilter;
import openfl.media.Sound;
import psychlua.HScript.CustomFlxColor;

/**
 * Runs the scripts of a mod that was made for Codename Engine (backend.ModConverter puts them in its "codename" folder).
 * Whatever a script asks for that this engine doesn't have is skipped, and the script goes on with the rest.
**/
@:access(states.PlayState)
@:access(backend.MusicBeatState)
@:access(objects.StrumNote)
class CodenameScripts
{
	// Events the converted chart already does
	static final NATIVE_EVENTS:Array<String> = ['Change Character', 'Play Animation', 'Add Camera Zoom', 'Camera Movement', 'BPM Change'];
	static final SKIPPED_SCRIPTS:Array<String> = ['z_script_orderer', 'debug_tools', 'story_progression', 'story_no-hit', 'misc_getrichquick', 'stage_endsongstory', 'stage_gameovers', 'ui_titlecards'];
	static final DIRECTIONS:Array<String> = ['left', 'down', 'up', 'right'];

	public var game:PlayState;
	public var scripts:Array<CodenameScript> = [];
	public var publics:Map<String, CodenameScript> = [];
	public var classes:Map<String, Dynamic> = [];
	public var values:Map<String, Dynamic> = []; // fields of PlayState that only Codename has
	public var strumLines:CodenameStrumLines;
	public var save:Dynamic;

	var folder:String;
	var fields:Map<String, Bool> = [];
	var extras:ObjectMap<Dynamic, Map<String, Dynamic>> = new ObjectMap();
	var events:Array<Dynamic> = [];
	var nextEvent:Int = 0;
	var started:Bool = false;
	var cameraBase:FlxPoint = FlxPoint.get();
	public var lastFollow:FlxPoint = FlxPoint.get();
	var cameraTarget:Int = 0;
	var reported:Map<String, Bool> = [];

	public static function load(game:PlayState):CodenameScripts
	{
		var folder:String = Paths.mods(Mods.currentModDirectory + '/codename');
		var song:String = '$folder/songs/' + Paths.formatToSongPath(PlayState.SONG.song);
		// The chart's file name is the song's, then the difficulty's
		var chart:String = haxe.io.Path.withoutDirectory(haxe.io.Path.withoutExtension(backend.Song.chartPath));
		var path:String = '$song/events${chart.substr(Paths.formatToSongPath(PlayState.SONG.song).length)}.json';
		if(Mods.currentModDirectory == null || Mods.currentModDirectory.length < 1 || !FileSystem.exists(path)) return null;

		// Such a mod's whole game has another size, so nothing its scripts place fits here
		var global:String = '$folder/data/global.hx';
		if(FileSystem.exists(global) && File.getContent(global).contains('resizeGame(')) return null;

		try return new CodenameScripts(game, folder, song, haxe.Json.parse(File.getContent(path)))
		catch(e:haxe.Exception) trace('Codename scripts: ${e.message}');
		return null;
	}

	var songFolder:String;
	var info:Dynamic;
	function new(game:PlayState, folder:String, songFolder:String, info:Dynamic)
	{
		this.game = game;
		this.folder = folder;
		this.songFolder = songFolder;
		this.info = info;
		events = info.events;
		for (field in Type.getInstanceFields(PlayState)) fields.set(field, true);
		game.skipArrowStartTween = true; // scripts set the receptors' transparency themselves
	}

	// ---- From the game ----

	var lastStep:Int = 0;
	var lastBeat:Int = 0;
	public function callback(name:String, args:Array<Dynamic>)
	{
		if(name == 'onCountdownStarted') start();
		if(!started) return;

		switch(name)
		{
			case 'onSongStart':
				call('onStartSong');
				call('onSongStart');
				for (hit in ['stepHit', 'beatHit', 'measureHit']) call(hit, [0]); // Psych starts counting after these
			case 'onUpdate':
				while (nextEvent < events.length && (events[nextEvent].time:Float) <= Conductor.songPosition) runEvent(events[nextEvent++]);
				call('preUpdate', args);
				call('update', args);
			case 'onUpdatePost':
				moveCamera();
				call('postUpdate', args);
			case 'onStepHit':
				for (step in (game.curStep > lastStep ? lastStep + 1 : game.curStep)...game.curStep + 1) call('stepHit', [step]); // Codename also runs the ones a slow frame skipped
				lastStep = game.curStep;
			case 'onBeatHit':
				bop();
				for (beat in (game.curBeat > lastBeat ? lastBeat + 1 : game.curBeat)...game.curBeat + 1) call('beatHit', [beat]);
				lastBeat = game.curBeat;
			case 'onSectionHit': call('measureHit', [game.curSection]);
			case 'onMoveCamera':
				cameraBase.set(game.camFollow.x, game.camFollow.y);
				var slot:String = args[0] == 'boyfriend' ? 'bf' : args[0];
				var current:CodenameStrumLine = cameraTarget < 0 ? null : strumLines.members[cameraTarget];
				if(current == null || current.slot != slot) cameraTarget = strumLines.indexOfSlot(slot); // a Camera Movement event may have picked a later line for this slot
				if(cameraTarget >= 0 && Lambda.exists(scripts, script -> script.has('onCameraMove'))) game.camFollow.setPosition(lastFollow.x, lastFollow.y); // moveCamera() decides, as scripts may cancel it
			case 'goodNoteHitPre': noteHit(args[0], true);
			case 'opponentNoteHitPre': noteHit(args[0], false);
			case 'noteMiss':
				call('onPlayerMiss', [noteEvent(args[0], true)]);
				singExtras(args[0], true, 'miss');
			case 'onPause': call('onGamePause', [newEvent({})]);
			case 'onResume': call('onGameResume', [newEvent({})]);
			case 'onEndSong': call('onSongEnd');
		}
	}

	public function destroy()
	{
		if(started) call('destroy');
		started = false;
		scripts = [];
	}

	public function call(name:String, ?args:Array<Dynamic>):Dynamic
	{
		var result:Dynamic = null;
		for (script in scripts.copy())
		{
			var value:Dynamic = script.call(name, args);
			if(value != null) result = value;
		}
		return result;
	}

	function start()
	{
		if(started) return;
		started = true;
		cameraBase.set(game.camFollow.x, game.camFollow.y);

		strumLines = new CodenameStrumLines(game, info.lines);
		setupSave();
		setupClasses();
		setupValues();
		setupGlobals();

		var used:Array<String> = [];
		for (event in events) if(!used.contains(event.name) && !NATIVE_EVENTS.contains(event.name) && event.name != 'ChangeStage') used.push(event.name);
		// Codename loads events after the song's scripts, but some mods ship a script that puts them first
		var eventsFirst:Bool = FileSystem.exists('$folder/songs/z_script_orderer.hx') || FileSystem.exists('$folder/songs/script_orderer.hx');
		if(eventsFirst) for (event in used) loadScript('$folder/data/events/$event.hx');
		for (prefix in ['util_', 'ui_', ''])
			for (file in hxFiles('$folder/songs'))
				if(prefix == '' ? !file.startsWith('util_') && !file.startsWith('ui_') : file.startsWith(prefix)) loadScript('$folder/songs/$file');
		loadScript('$folder/data/stages/${PlayState.curStage}.hx');
		var types:Array<String> = [];
		for (note in game.unspawnNotes) if(note.noteType != null && note.noteType != '' && !types.contains(note.noteType)) types.push(note.noteType);
		for (type in types) loadScript('$folder/data/notes/$type.hx');
		for (file in hxFiles(songFolder)) loadScript('$songFolder/$file');
		if(!eventsFirst) for (event in used) loadScript('$folder/data/events/$event.hx');

		// Loading a stage mid-song would freeze the game long enough to put its effects out of order
		for (event in events) if(event.name == 'ChangeStage')
		{
			var file:Dynamic = backend.StageData.getStageFile(event.params[0]);
			if(file != null && file.objects != null) for (object in (file.objects : Array<Dynamic>)) if(object.image != null) Paths.image(object.image);
		}

		call('create');
		skinNotes();
		placeStrums();
		call('postCreate');
	}

	static function hxFiles(dir:String):Array<String>
	{
		if(!FileSystem.exists(dir)) return [];
		var files:Array<String> = [for (file in FileSystem.readDirectory(dir)) if(file.endsWith('.hx') && !SKIPPED_SCRIPTS.contains(file.substr(0, file.length - 3))) file];
		files.sort((a, b) -> Reflect.compare(a, b));
		return files;
	}

	public function loadScript(path:String):CodenameScript
	{
		if(!FileSystem.exists(path) || path.endsWith('/windowResize.hx')) return null;
		for (script in scripts) if(script.path == path) return script;

		var script:CodenameScript = null;
		try
		{
			script = new CodenameScript(path, this);
			scripts.push(script);
			script.run();
		}
		catch(e:Dynamic) error(path, e);
		return script;
	}

	public function error(where:String, e:Dynamic)
	{
		var text:String = '$where: $e'.split('\n')[0];
		if(reported.exists(text)) return;
		reported.set(text, true);
		trace('Codename script error: $text');
		#if SMOKE_TEST
		debug.SmokeTest.note('CODENAME ' + text.substr(text.lastIndexOf('/') + 1));
		#end
	}

	public function missing(what:String):Dynamic
	{
		if(!reported.exists(what))
		{
			reported.set(what, true);
			trace('Codename script, skipped: $what');
		}
		return null;
	}

	// ---- Events ----

	public function newEvent(event:Dynamic):Dynamic
	{
		event.cancelled = false;
		event.animCancelled = false;
		event.cancel = event.preventDefault = func(_ -> event.cancelled = true);
		event.preventAnim = event.cancelAnim = func(_ -> event.animCancelled = true);
		return event;
	}

	public function runEvent(e:Dynamic)
	{
		var event:Dynamic = newEvent({event: e});
		if(e.params == null) e.params = [];
		call('onEvent', [event]);
		if(event.cancelled == true) return;

		var p:Array<Dynamic> = e.params;
		switch('' + e.name)
		{
			case 'HScript Call':
				var args:String = p[1] == null ? '' : '' + p[1];
				call('' + p[0], args.length > 0 ? cast args.split(',') : []);
			case 'Camera Modulo Change' | 'Camera Bop':
				values.set('camZoomingInterval', p[0]);
				if(p[1] != null) values.set('camZoomingStrength', p[1]);
			case 'Camera Flash' if(!FileSystem.exists('$folder/data/events/Camera Flash.hx')):
				var camera:FlxCamera = p[3] == 'camHUD' ? game.camHUD : game.camGame;
				var time:Float = p[2] == null ? 1 : p[2] * Conductor.stepCrochet / 1000;
				if(p[0] == true) camera.fade(p[1], time, false, () -> @:privateAccess camera._fxFadeAlpha = 0, true);
				else if(ClientPrefs.data.flashing) camera.flash(p[1], time, null, true);
			case 'ChangeStage': changeStage(p[0]);
			case 'Camera Movement': if(Std.isOfType(p[0], Int) && p[0] >= 0 && strumLines.members[p[0]] != null) cameraTarget = p[0];
			case 'Alt Animation Toggle':
				var line:CodenameStrumLine = strumLines.members[p[2] == null ? 0 : p[2]];
				if(line == null) return;
				line.animSuffix = p[0] == true ? '-alt' : '';
				for (character in line.characters)
				{
					character.idleSuffix = p[1] == true ? '-alt' : '';
					character.recalculateDanceIdle();
				}
		}
	}

	function changeStage(name:String)
	{
		var file:Dynamic = backend.StageData.getStageFile(name);
		if(file == null) return;

		var stage:Dynamic = values.get('stage');
		for (sprite in (stage.stageSprites : Map<String, Dynamic>)) game.remove(sprite, true);
		var objects:Map<String, FlxSprite> = backend.StageData.addObjectsToState(file.objects, game.gfGroup, game.dadGroup, game.boyfriendGroup);
		var list:Array<FlxSprite> = [for (object in objects) object];
		list.sort((a, b) -> a.ID - b.ID);

		var sprites:Map<String, Dynamic> = [];
		for (object in list) game.remove(object, true);
		for (i => object in list) game.insert(i, object);
		for (key => object in objects)
			if(!['gf', 'dad', 'boyfriend'].contains(key))
			{
				sprites.set(key, object);
				MusicBeatState.getVariables().set(key, object);
			}
		stage.stageSprites = sprites;
		stage.getSprite = func(a -> sprites.get(a[0]));

		PlayState.curStage = name;
		game.defaultCamZoom = file.defaultZoom;
		game.boyfriendGroup.setPosition(file.boyfriend[0], file.boyfriend[1]);
		game.dadGroup.setPosition(file.opponent[0], file.opponent[1]);
		game.gfGroup.setPosition(file.girlfriend[0], file.girlfriend[1]);
		game.boyfriendCameraOffset = file.camera_boyfriend;
		game.opponentCameraOffset = file.camera_opponent;
		game.girlfriendCameraOffset = file.camera_girlfriend;
	}

	// The whole game zooms every few beats there, on a beat scripts can change
	function bop()
	{
		for (char in extraChars.keys())
			if(game.curBeat % Std.int(Math.max(1, char.danceEveryNumBeats)) == 0 && !char.getAnimationName().startsWith('sing') && !char.stunned && game.mayDance(char)) char.dance();

		game.camZoomingMult = 0;
		var interval:Int = Std.int(Math.max(1, values.get('camZoomingInterval')));
		var strength:Float = values.get('camZoomingStrength');
		if(game.camZooming && ClientPrefs.data.camZooms && game.curBeat % interval == 0 && FlxG.camera.zoom < (values.get('maxCamZoom'):Float))
		{
			FlxG.camera.zoom += 0.015 * strength;
			game.camHUD.zoom += 0.03 * strength;
		}
	}

	function moveCamera()
	{
		var line:CodenameStrumLine = cameraTarget < 0 ? null : strumLines.members[cameraTarget];
		if(line == null) return;
		var alone:Bool = line.characters.length == 1 && line.characters[0] == line.list[0] && line.characters[0] == (switch(line.slot) { case 'bf': game.boyfriend; case 'dad': game.dad; default: game.gf; });
		var scripted:Bool = Lambda.exists(scripts, script -> script.has('onCameraMove'));
		if(alone && !scripted && !nodeCams.exists(line.characters[0])) return; // Psych's own camera already does a line with just its main character

		var count:Int = focus(line);
		var at:FlxPoint = count > 0 ? focusPoint : cameraBase;
		var event:Dynamic = newEvent({position: FlxPoint.get(at.x, at.y), strumLine: line, focusedCharacters: count});
		call('onCameraMove', [event]);
		if(event.cancelled != true) game.camFollow.setPosition(event.position.x, event.position.y);
	}

	// Notes from a later strum line for the same slot are tagged with it by the converter
	function lineOf(note:Note, player:Bool):CodenameStrumLine
	{
		if(note.noteType != null && note.noteType.startsWith('cnLine')) return strumLines.members[Std.parseInt(note.noteType.substr(6))];
		return strumLines.members[strumLines.indexOfSlot(note.gfNote ? 'gf' : player ? 'bf' : 'dad')];
	}

	static final SINGS:Array<String> = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];
	function singExtras(note:Note, player:Bool, suffix:String)
	{
		var line:CodenameStrumLine = lineOf(note, player);
		if(line == null) return;
		var main:Character = note.gfNote ? game.gf : player ? game.boyfriend : game.dad;
		if(!note.noAnimation)
			for (char in line.characters)
				if(char != main && char != null)
				{
					var anim:String = SINGS[note.noteData % 4] + suffix;
					if(!char.hasAnimation(anim)) anim = SINGS[note.noteData % 4] + (suffix == note.animSuffix ? '' : 'miss');
					if(!char.hasAnimation(anim)) continue;
					char.playAnim(anim, true);
					char.holdTimer = 0;
				}
		if(!line.characters.contains(main)) note.noAnimation = true;
	}

	function noteEvent(note:Note, player:Bool):Dynamic
	{
		var line:CodenameStrumLine = lineOf(note, player);
		return newEvent({note: note, noteType: note.noteType == '' ? null : note.noteType, direction: note.noteData, strumID: note.noteData, player: player, playerID: player ? 1 : 0,
			character: line == null ? null : line.characters[0], characters: line == null ? [] : line.characters, strumLine: line, animSuffix: note.animSuffix,
			healthGain: player ? note.hitHealth : 0, rating: 'sick', score: 350, accuracy: 1, showRating: true, showSplash: !note.isSustainNote, countAsCombo: true, misses: true,
			strumGlowCancelled: false, enableCamZooming: true, unmuteVocals: true, deleteNote: true, ratingScale: 0.7});
	}

	function noteHit(note:Note, player:Bool)
	{
		var specific:String = player ? 'onPlayerHit' : 'onDadHit';
		var line:CodenameStrumLine = lineOf(note, player);
		if(line != null && line.animSuffix != '' && note.animSuffix == '') note.animSuffix = line.animSuffix;
		if(!Lambda.exists(scripts, script -> script.has('onNoteHit') || script.has(specific))) return singExtras(note, player, note.animSuffix);

		var event:Dynamic = noteEvent(note, player);
		call('onNoteHit', [event]);
		call(specific, [event]);

		if(event.animCancelled == true || event.cancelled == true) note.noAnimation = true;
		if(event.showSplash == false) note.noteSplashData.disabled = true;
		if(event.showRating == false) note.ratingDisabled = true;
		if(event.animSuffix != null) note.animSuffix = event.animSuffix;
		if(player && event.healthGain != null) note.hitHealth = event.healthGain;
		singExtras(note, player, note.animSuffix);
	}

	// Notes and receptors use the mod's own skin, which scripts can change
	function skinNotes()
	{
		for (player => group in [game.opponentStrums, game.playerStrums])
			for (strum in group.members)
			{
				var event:Dynamic = newEvent({strum: strum, strumID: strum.noteData, player: player, playerID: player, sprite: 'game/notes/default', animPrefix: DIRECTIONS[strum.noteData % 4]});
				call('onStrumCreation', [event]);
				strum.useRGBShader = strum.rgbShader.enabled = false;
				if(event.cancelled != true && hasSkin(event.sprite)) strum.texture = event.sprite;
				call('onPostStrumCreation', [event]);
				strum.playAnim('static', true);
			}

		var skinned:Bool = Lambda.exists(scripts, script -> script.has('onNoteCreation') || script.has('onPostNoteCreation'));
		for (note in game.unspawnNotes)
		{
			var event:Dynamic = newEvent({note: note, noteType: note.noteType == '' ? null : note.noteType, strumID: note.noteData, strumLineID: note.mustPress ? 1 : 0, mustHit: note.mustPress,
				noteSprite: 'game/notes/default', noteScale: 0.7, animSuffix: ''});
			if(skinned) call('onNoteCreation', [event]);

			if(event.cancelled == true)
			{
				note.rgbShader.enabled = false;
				for (anim in (note.isSustainNote ? [note.animation.name, 'holdend', 'hold'] : ['scroll'])) if(anim != null && note.animation.exists(anim)) note.animation.play(anim, true);
			}
			else if(hasSkin(event.noteSprite))
			{
				note.texture = event.noteSprite;
				note.rgbShader.enabled = false;
			}
			if(extra(note, 'avoid') == true) note.ignoreNote = true;
			var noteLine:CodenameStrumLine = lineOf(note, note.mustPress);
			if(noteLine != null && noteLine.data.visible == false) note.visible = false;
			if(skinned) call('onPostNoteCreation', [event]);
		}
	}

	var skins:Map<String, Bool> = [];
	function hasSkin(skin:String):Bool
	{
		if(skin == null) return false;
		if(!skins.exists(skin)) skins.set(skin, FileSystem.exists(find('images/$skin.png')) && FileSystem.exists(find('images/$skin.xml')));
		return skins.get(skin);
	}

	// ---- What scripts can use ----

	// hxcpp refuses a call with more arguments than a function has
	public static function func(f:Array<Dynamic>->Dynamic):Dynamic
		return Reflect.makeVarArgs(f);

	// The mod's options start the way its own game sets them
	function setupSave()
	{
		save = {};
		var pattern:EReg = ~/FlxG\.save\.data\.(\w+)\s*(?:\?\?=|==\s*null\)\s*\{?\s*FlxG\.save\.data\.\w+\s*=)\s*(true|false|-?[0-9.]+|\[\])\s*;/;
		if(!FileSystem.exists('$folder/data')) return;
		for (file in FileSystem.readDirectory('$folder/data'))
		{
			if(!file.endsWith('.hx')) continue;
			var code:String = File.getContent('$folder/data/$file');
			while (pattern.match(code))
			{
				Reflect.setField(save, pattern.matched(1), haxe.Json.parse(pattern.matched(2)));
				code = pattern.matchedRight();
			}
		}
		Reflect.setField(save, 'gSwag', false); // Dustin's second, see-through window breaks drawing; off, it shows in the game's own
	}

	// Variables that a mod's menus share with its songs
	function setupGlobals()
	{
		var path:String = '$folder/data/global.hx';
		if(!FileSystem.exists(path)) return;
		var pattern:EReg = ~/static\s+(?:public\s+)?var\s+(\w+)\s*(?::\s*\w+)?\s*=\s*(true|false|-?[0-9.]+|"[^"]*")\s*;/;
		var code:String = File.getContent(path);
		while (pattern.match(code))
		{
			if(!values.exists(pattern.matched(1))) values.set(pattern.matched(1), haxe.Json.parse(pattern.matched(2)));
			code = pattern.matchedRight();
		}
	}

	// Where the chart wants the receptors, how big, and whether they're shown
	var gameWidth:Int = 1280;
	function placeStrums()
	{
		for (i => line in (info.lines : Array<Dynamic>))
		{
			if(strumLines.indexOfSlot(line.slot) != i || (line.strumPos == null && gameWidth == 1280)) continue;
			var isPlayer:Bool = line.slot == 'bf';
			var start:Array<Float> = line.strumPos == null ? [0, 50] : line.strumPos;
			var scale:Float = line.strumScale == null ? 1 : line.strumScale;
			var center:Float = line.strumLinePos == null ? (isPlayer ? 0.75 : 0.25) : line.strumLinePos;
			var gap:Float = Note.swagWidth * scale;
			for (strum in strumLines.members[i].members)
			{
				if(line.visible == false) strum.visible = false;
				strum.scale.scale(scale);
				strum.updateHitbox();
				if(ClientPrefs.data.middleScroll) continue;
				strum.x = (start[0] == 0 ? gameWidth * center - gap * 2 : start[0]) + gap * strum.noteData;
				var y:Float = start[1] == 0 ? 50 : start[1];
				strum.y = ClientPrefs.data.downScroll ? FlxG.height - 100 - y : y;
			}
			for (note in game.unspawnNotes)
			{
				if(note.mustPress != isPlayer || note.gfNote || (line.slot != 'bf' && line.slot != 'dad')) continue;
				if(line.visible == false) note.visible = false;
				if(scale == 1) continue;
				note.scale.x *= scale;
				if(!note.isSustainNote) note.scale.y *= scale;
				note.updateHitbox();
			}
		}
	}

	// Songs that make the window 4:3
	function resizeGame(width:Int, height:Int)
	{
		FlxG.scaleMode = PlayState.getRatioScaleMode();
		FlxG.resizeWindow(width, height);
		var window = FlxG.stage.window;
		window.move(Std.int(window.display.bounds.x + (window.display.bounds.width - width) / 2), Std.int(window.display.bounds.y + (window.display.bounds.height - height) / 2));

		gameWidth = Std.int(Math.min(1280, width * 720 / height));
		for (camera in FlxG.cameras.list) camera.width = gameWidth;
		FlxG.camera.follow(game.camFollow, LOCKON, 0); // its middle is where it was otherwise
		for (object in game.uiGroup.members) if(Std.isOfType(object, FlxObject)) cast(object, FlxObject).x += (gameWidth - 1280) / 2;
	}

	function setupClasses()
	{
		classes = [
			'Math' => Math, 'Std' => Std, 'StringTools' => StringTools, 'Reflect' => Reflect, 'Type' => Type, 'Lambda' => Lambda, 'Date' => Date, 'Json' => haxe.Json,
			'FlxG' => FlxG, 'FlxSprite' => CodenameSprite, 'FunkinSprite' => CodenameSprite, 'FlxText' => FlxText, 'FunkinText' => CodenameText, 'FlxCamera' => FlxCamera, 'HudCamera' => FlxCamera,
			'FlxTween' => FlxTween, 'FlxEase' => FlxEase, 'FlxTimer' => FlxTimer, 'FlxMath' => FlxMath, 'FlxPoint' => flixel.math.FlxPoint.FlxBasePoint, 'FlxBasePoint' => flixel.math.FlxPoint.FlxBasePoint,
			'FlxRect' => FlxRect, 'FlxObject' => FlxObject, 'FlxSound' => FlxSound, 'FlxBackdrop' => FlxBackdrop, 'FlxBar' => FlxBar, 'FlxGroup' => FlxTypedGroup, 'FlxTypedGroup' => FlxTypedGroup,
			'FlxSpriteGroup' => FlxTypedSpriteGroup, 'RotatingSpriteGroup' => CodenameLoopGroup, 'FlxTrail' => flixel.addons.effects.FlxTrail, 'FlxFlicker' => flixel.effects.FlxFlicker,
			'FlxTypedEmitter' => flixel.effects.particles.FlxEmitter.FlxTypedEmitter, 'FlxParticle' => flixel.effects.particles.FlxParticle, 'FlxSimplex' => flixel.addons.util.FlxSimplex,
			'FlxGradient' => flixel.util.FlxGradient, 'FlxStringUtil' => flixel.util.FlxStringUtil, 'FlxSpriteUtil' => flixel.util.FlxSpriteUtil, 'FlxInterpolateColor' => CodenameColor, 'FlxColor' => CustomFlxColor,
			'FlxVideoSprite' => hxvlc.flixel.FlxVideoSprite, 'ShaderFilter' => ShaderFilter, 'Lib' => openfl.Lib, 'BitmapData' => openfl.display.BitmapData, 'Alphabet' => Alphabet,
			'PlayState' => PlayState, 'Character' => Character, 'Note' => Note, 'Strum' => StrumNote, 'HealthIcon' => HealthIcon, 'Conductor' => Conductor, 'CustomShader' => CodenameShader,
			'FlxAxes' => {X: FlxAxes.X, Y: FlxAxes.Y, XY: FlxAxes.XY}, 'FlxTextAlign' => {LEFT: 'left', CENTER: 'center', RIGHT: 'right', JUSTIFY: 'justify'},
			'FlxTextBorderStyle' => {NONE: FlxTextBorderStyle.NONE, SHADOW: FlxTextBorderStyle.SHADOW, OUTLINE: FlxTextBorderStyle.OUTLINE, OUTLINE_FAST: FlxTextBorderStyle.OUTLINE_FAST},
			'BlendMode' => {ADD: BlendMode.ADD, MULTIPLY: BlendMode.MULTIPLY, SCREEN: BlendMode.SCREEN, NORMAL: BlendMode.NORMAL, OVERLAY: BlendMode.OVERLAY, SUBTRACT: BlendMode.SUBTRACT, DARKEN: BlendMode.DARKEN,
				LIGHTEN: BlendMode.LIGHTEN, HARDLIGHT: BlendMode.HARDLIGHT, DIFFERENCE: BlendMode.DIFFERENCE, INVERT: BlendMode.INVERT},
			'FlxBarFillDirection' => {LEFT_TO_RIGHT: FlxBarFillDirection.LEFT_TO_RIGHT, RIGHT_TO_LEFT: FlxBarFillDirection.RIGHT_TO_LEFT, TOP_TO_BOTTOM: FlxBarFillDirection.TOP_TO_BOTTOM, BOTTOM_TO_TOP: FlxBarFillDirection.BOTTOM_TO_TOP},
			'Options' => {gameplayShaders: ClientPrefs.data.shaders, antialiasing: ClientPrefs.data.antialiasing, downscroll: ClientPrefs.data.downScroll, middleScroll: ClientPrefs.data.middleScroll,
				camZoomOnBeat: ClientPrefs.data.camZooms, flashingMenu: ClientPrefs.data.flashing, framerate: ClientPrefs.data.framerate, colorHealthBar: true, splashesEnabled: true, autoPause: ClientPrefs.data.autoPause,
				lowMemoryMode: ClientPrefs.data.lowQuality, ghostTapping: ClientPrefs.data.ghostTapping, songOffset: ClientPrefs.data.noteOffset, devMode: false},
			'CoolUtil' => {fpsLerp: func(fpsLerp), quantize: func(a -> Math.fround(a[0] * a[1]) / a[1]), lerpColor: func(a -> FlxColor.interpolate(a[0], a[1], a[2])), boundTo: func(a -> FlxMath.bound(a[0], a[1], a[2])),
				addZeros: func(a -> StringTools.lpad('' + a[0], '0', a[1])), getFPSRatio: func(a -> FlxMath.bound(a[0] * 60 * FlxG.elapsed, 0, 1))},
			'Capabilities' => {screenResolutionX: openfl.system.Capabilities.screenResolutionX, screenResolutionY: openfl.system.Capabilities.screenResolutionY}, 'WindowUtils' => {winTitle: null, title: null},
			'Application' => {current: openfl.Lib.application}, 'Main' => {instance: FlxG.game.parent}, 'Bitmap' => openfl.display.Bitmap, 'PauseSubState' => {script: null}, 'GameOverSubstate' => {script: null},
			'Assets' => {exists: func(a -> a[0] != null && FileSystem.exists(a[0])), getPath: func(a -> a[0]), getText: func(a -> (a[0] != null && FileSystem.exists(a[0])) ? File.getContent(a[0]) : ''),
				getBytes: func(a -> (a[0] != null && FileSystem.exists(a[0])) ? File.getBytes(a[0]) : null),
				getBitmapData: func(a -> openfl.display.BitmapData.fromFile(a[0]))},
			'Paths' => {
				image: func(a -> find('images/${a[0]}.${a[3] == null ? 'png' : a[3]}')), font: func(a -> find('fonts/${a[0]}')), sound: func(a -> find('sounds/${a[0]}.ogg')), music: func(a -> find('music/${a[0]}.ogg')),
				video: func(a -> find('videos/${a[0]}.mp4')), file: func(a -> find(a[0])), getPath: func(a -> find(a[0])), xml: func(a -> '$folder/data/${a[0]}.xml'), json: func(a -> find('data/${a[0]}.json')), txt: func(a -> '$folder/data/${a[0]}.txt'),
				getSparrowAtlas: func(a -> Paths.getSparrowAtlas(imageKey(a[0]))), getFrames: func(a -> Paths.getAtlas(imageKey(a[0]))), getPackerAtlas: func(a -> Paths.getPackerAtlas(imageKey(a[0])))
			}
		];
	}

	function setupValues()
	{
		var poses:Map<String, Dynamic> = [];
		var xml:Dynamic = null;
		var root:Xml = null;
		var path:String = '$folder/data/stages/${PlayState.curStage}.xml';
		if(FileSystem.exists(path))
			try
			{
				root = Xml.parse(File.getContent(path)).firstElement();
				xml = {exists: func(a -> root.exists(a[0])), get: func(a -> root.get(a[0]))};
				for (name => char in ['dad' => game.dad, 'opponent' => game.dad, 'boyfriend' => game.boyfriend, 'bf' => game.boyfriend, 'player' => game.boyfriend, 'girlfriend' => game.gf, 'gf' => game.gf])
					for (node in root.elementsNamed(name)) if(char != null && node.get('alpha') != null) char.alpha = Std.parseFloat(node.get('alpha'));
			}
			catch(e:haxe.Exception) {}
		for (name => char in ['dad' => game.dad, 'boyfriend' => game.boyfriend, 'girlfriend' => game.gf])
			if(char != null) poses.set(name, {x: char.x, y: char.y, camxoffset: 0, camyoffset: 0});

		var sprites:Map<String, Dynamic> = [for (name => object in MusicBeatState.getVariables()) if(Std.isOfType(object, FlxSprite)) name => object];
		for (node in (root == null ? [] : [for (e in root.elements()) e]))
		{
			var factor:String = node.get('zoomfactor') == null ? node.get('zoomFactor') : node.get('zoomfactor');
			for (property in node.elementsNamed('property')) if(property.get('name') == 'zoomFactor') factor = property.get('value');
			var sprite:Dynamic = sprites.get(node.get('name'));
			if(factor != null && Std.isOfType(sprite, ModchartSprite)) cast(sprite, ModchartSprite).zoomFactor = Std.parseFloat(factor);
		}
		poseSwapIns(root, sprites);
		makeExtraChars(root, sprites);
		values = [
			'stage' => {getSprite: func(a -> sprites.get(a[0])), stageSprites: sprites, stageXML: xml, characterPoses: poses, stageName: PlayState.curStage, isCharFlipped: func(a -> a[1]), applyCharStuff: func(_ -> null)},
			'SONG' => {meta: {name: info.name, displayName: info.name, icon: game.dad.healthIcon, bpm: Conductor.bpm}, events: events, scrollSpeed: PlayState.SONG.speed, stage: PlayState.curStage},
			'strumLines' => strumLines, 'cpu' => strumLines.members[strumLines.indexOfSlot('dad')], 'cpuStrums' => strumLines.members[strumLines.indexOfSlot('dad')],
			'player' => strumLines.members[strumLines.indexOfSlot('bf')], 'playerStrums' => strumLines.members[strumLines.indexOfSlot('bf')],
			'missesTxt' => new FlxText(), 'accuracyTxt' => new FlxText(), 'camZoomingInterval' => 4, 'camZoomingStrength' => 1, 'maxCamZoom' => 1.35, 'maxHealth' => 2, 'hitWindow' => 160, 'camZoomLerp' => 0.05,
			'window' => FlxG.stage.window, 'state' => game, 'difficulty' => Difficulty.getString(), 'downscroll' => ClientPrefs.data.downScroll, 'opponentMode' => false, 'coopMode' => false,
			'iconOffsets' => [], 'introSprites' => [], 'comboRatings' => [], 'doIconBop' => true, 'graphicCache' => {cache: func(_ -> null)},
			'lerp' => func(fpsLerp), 'gameOver' => func(_ -> game.health = 0), 'importScript' => func(a -> loadScript('$folder/${a[0]}' + (('' + a[0]).endsWith('.hx') ? '' : '.hx'))),
			'windowResized' => false, 'resize' => func(a -> {resizeGame(a[0], a[1]); null;}), '__undertaleResize' => func(_ -> {resizeGame(960, 720); null;}),
			'executeEvent' => func(a -> {runEvent(a[0]); null;}),
			'scripts' => {call: func(a -> call(a[0], a[1])), getByName: func(a -> Lambda.find(scripts, script -> script.fileName == a[0])), get: func(a -> resolve(a[0])), scripts: scripts},
			'add' => func(a -> addObject(a[0])), 'insert' => func(a -> game.insert(a[0], real(a[1]))), 'remove' => func(a -> removeObject(a[0], a[1] == true))
		];
	}

	static function fpsLerp(a:Array<Dynamic>):Dynamic
		return FlxMath.lerp(a[0], a[1], FlxMath.bound(a[2] * 60 * FlxG.elapsed, 0, 1));

	public function find(file:String):String
	{
		var mod:String = folder.substr(0, folder.length - 'codename'.length) + file;
		return (!FileSystem.exists(mod) && FileSystem.exists('assets/shared/$file')) ? 'assets/shared/$file' : mod;
	}

	static function imageKey(path:String):String
	{
		if(path == null) return '';
		var start:Int = path.indexOf('/images/');
		if(start >= 0) path = path.substr(start + '/images/'.length);
		return haxe.io.Path.withoutExtension(path);
	}

	// Files are only paths to scripts; flixel gets what's in them
	public function asset(value:Dynamic):Dynamic
	{
		if(!Std.isOfType(value, String)) return value;
		var path:String = value;
		if(path.endsWith('.png') || path.endsWith('.jpg')) return Paths.image(imageKey(path));
		if(path.endsWith('.ogg')) return FileSystem.exists(path) ? Sound.fromFile(path) : null;
		return value;
	}

	// Here characters, the interface and the notes are in groups
	function real(object:Dynamic):Dynamic
	{
		if(object == strumLines || Std.isOfType(object, CodenameStrumLine)) return game.noteGroup;
		for (group in [game.boyfriendGroup, game.dadGroup, game.gfGroup]) if(group.members.contains(object)) return group;
		return object;
	}

	function addObject(object:Dynamic):Dynamic
	{
		if(object == null) return null;
		game.add(real(object));
		return object;
	}

	function removeObject(object:Dynamic, splice:Bool):Dynamic
	{
		if(object == null) return null;
		if(game.uiGroup.members.contains(object)) game.uiGroup.remove(object, true);
		else game.remove(real(object), splice);
		return object;
	}

	function position(object:Dynamic):Int
		return game.members.indexOf(game.uiGroup.members.contains(object) ? game.uiGroup : real(object));

	// ---- Names and fields ----

	public function resolve(name:String):Dynamic
	{
		var owner:CodenameScript = publics.get(name);
		if(owner != null) return owner.get(name);
		if(classes.exists(name)) return classes.get(name);
		if(values.exists(name) || name == 'dad' || name == 'boyfriend' || name == 'gf') return gameGet(name);

		var variables:Map<String, Dynamic> = MusicBeatState.getVariables();
		if(variables.exists(name)) return variables.get(name);
		return gameGet(name);
	}

	public function assign(name:String, value:Dynamic):Bool
	{
		var owner:CodenameScript = publics.get(name);
		if(owner != null) owner.set(name, value);
		else if(!gameSet(name, value)) return false;
		return true;
	}

	function gameGet(name:String):Dynamic
	{
		return switch(name)
		{
			case 'scrollSpeed': game.songSpeed;
			case 'misses': game.songMisses;
			case 'accuracy': game.ratingPercent;
			case 'curMeasure': game.curSection;
			case 'curStepFloat': Reflect.getProperty(game, 'curDecStep');
			case 'curBeatFloat': Reflect.getProperty(game, 'curDecBeat');
			case 'curCameraTarget': cameraTarget;
			case 'this': game;
			default:
				if(values.exists(name)) values.get(name);
				else if(fields.exists(name)) Reflect.getProperty(game, name);
				else missing(name);
		}
	}

	function gameSet(name:String, value:Dynamic):Bool
	{
		switch(name)
		{
			case 'scrollSpeed': game.songSpeed = value;
			case 'misses': game.songMisses = value;
			case 'accuracy':
			case 'curCameraTarget':
				cameraTarget = value;
				var line:CodenameStrumLine = cameraTarget < 0 ? null : strumLines.members[cameraTarget];
				if(line != null && focus(line) > 0) cameraBase.copyFrom(focusPoint);
			default:
				if(values.exists(name)) values.set(name, value);
				else if(fields.exists(name)) try Reflect.setProperty(game, name, value) catch(e:Dynamic) error(name, e);
				else return false;
		}
		return true;
	}

	var focusPoint:FlxPoint = FlxPoint.get();
	function focus(line:CodenameStrumLine):Int
	{
		var count:Int = 0;
		focusPoint.set();
		for (char in line.characters)
			if(char != null && char.visible)
			{
				var pos:FlxPoint = cameraPosition(char);
				focusPoint.add(pos.x, pos.y);
				pos.put();
				count++;
			}
		if(count > 0) focusPoint.scale(1 / count);
		return count;
	}

	var charNodes:Map<String, Xml> = [];
	var slotNodes:Map<String, Xml> = [];
	var nodeCams:ObjectMap<Character, Array<Float>> = new ObjectMap();

	// Codename's applyCharStuff: a character's own <char> node places it, else its slot's node only scales it
	function pose(char:Character, node:Xml, own:Bool):Array<Float>
	{
		if(node == null) return null;
		inline function num(field:String, other:Float):Float
			return node.get(field) == null ? other : Std.parseFloat(node.get(field));
		if(own)
		{
			char.setPosition(num('x', 0) + char.positionArray[0], num('y', 0) + char.positionArray[1]);
			// Codename makes such a character a player only when its node says flip, whatever its strum line
			char.flipX = char.originalFlipX != (node.get('flip') == 'true' || node.get('flipX') == 'true');
			if(node.get('alpha') != null) char.alpha = num('alpha', 1);
		}
		var scale:Float = num('scale', 1);
		var by:Array<Float> = [num('scalex', scale), num('scaley', scale)];
		char.scale.set(char.scale.x * by[0], char.scale.y * by[1]);
		if(char.jsonScale == 1) for (offset in char.animOffsets) // Codename scales the animation offsets too
			for (i in 0...2) offset[i] *= by[i];
		var scroll:Float = num('scroll', 1);
		char.scrollFactor.set(num('scrollx', scroll), num('scrolly', scroll));
		return own ? [num('camxoffset', 0), num('camyoffset', 0)] : null;
	}

	function poseSwapIns(root:Xml, sprites:Map<String, Dynamic>)
	{
		if(root == null) return;
		for (node in root.elements())
			switch(node.nodeName)
			{
				case 'dad' | 'opponent': slotNodes.set('dad', node);
				case 'boyfriend' | 'bf' | 'player': slotNodes.set('bf', node);
				case 'girlfriend' | 'gf': slotNodes.set('gf', node);
				case 'char' | 'character': if(node.get('name') != null && !charNodes.exists(node.get('name'))) charNodes.set(node.get('name'), node);
			}

		// One with its own node is drawn at that node's place in the stage, not with its slot
		var after:FlxBasic = game.dadGroup;
		for (node in root.elements())
		{
			var at:FlxBasic = switch(node.nodeName)
			{
				case 'dad' | 'opponent': game.dadGroup;
				case 'boyfriend' | 'bf' | 'player': game.boyfriendGroup;
				case 'girlfriend' | 'gf': game.gfGroup;
				case 'char' | 'character': null;
				default: sprites.get(node.get('name'));
			}
			if(at != null && game.members.contains(at)) after = at;
			if(charNodes.get(node.get('name')) != node) continue;

			for (slot in [{map: game.boyfriendMap, group: game.boyfriendGroup}, {map: game.dadMap, group: game.dadGroup}, {map: game.gfMap, group: game.gfGroup}])
			{
				var char:Character = slot.map.get(node.get('name'));
				if(char == null || char == game.boyfriend || char == game.dad || char == game.gf) continue;
				slot.group.remove(char, true);
				game.insert(game.members.indexOf(after) + 1, char);
				after = char;
			}
		}
		for (slot => map in ['bf' => game.boyfriendMap, 'dad' => game.dadMap, 'gf' => game.gfMap])
			for (name => char in map)
			{
				if(char == game.boyfriend || char == game.dad || char == game.gf) continue; // the converted stage already placed these
				var own:Bool = charNodes.exists(name);
				var cam:Array<Float> = pose(char, own ? charNodes.get(name) : slotNodes.get(slot), own);
				if(cam != null) nodeCams.set(char, cam);
			}
	}

	// Codename's Change Character: the new one keeps its own alpha, and stands where the old one stood unless it has its own <char> node
	var swapAlphas:ObjectMap<Character, Float> = new ObjectMap();
	public function swapIn(slot:String, old:Character, oldAlpha:Float, now:Character)
	{
		swapAlphas.set(old, oldAlpha);
		var own:Bool = charNodes.exists(now.curCharacter);
		var node:Xml = own ? charNodes.get(now.curCharacter) : slotNodes.get(slot);
		var alpha:String = node == null ? null : node.get('alpha');
		now.alpha = swapAlphas.exists(now) ? swapAlphas.get(now) : alpha == null ? 1 : Std.parseFloat(alpha);
		if(!own) now.setPosition(old.x - old.positionArray[0] + now.positionArray[0], old.y - old.positionArray[1] + now.positionArray[1]);
	}

	// Characters a strum line has beyond its main one, placed where the stage puts them, in its layer order
	var extraChars:ObjectMap<Character, {player:Bool, cam:Array<Float>}> = new ObjectMap();
	function makeExtraChars(root:Xml, sprites:Map<String, Dynamic>)
	{
		var wanted:Map<String, CodenameStrumLine> = [];
		var lines:Array<Dynamic> = info.lines;
		for (i => line in strumLines.members)
		{
			var names:Array<String> = lines[i].characters;
			if(names != null) for (j => name in names) if((j > 0 || line.list.length == 0) && !wanted.exists(name)) wanted.set(name, line);
		}
		if(!wanted.iterator().hasNext()) return;

		var made:Map<String, Character> = [];
		function make(name:String, node:Xml, after:FlxBasic)
		{
			var line:CodenameStrumLine = wanted.get(name);
			var player:Bool = line.slot == 'bf';
			var char:Character = new Character(player ? game.BF_X : line.slot == 'dad' ? game.DAD_X : game.GF_X, player ? game.BF_Y : line.slot == 'dad' ? game.DAD_Y : game.GF_Y, name, player);
			char.x += char.positionArray[0];
			char.y += char.positionArray[1];
			var cam:Array<Float> = pose(char, node, node != null);
			char.isPlayer = false; // so it goes back to idle after singing by itself
			game.insert(game.members.indexOf(after) + 1, char);
			extraChars.set(char, {player: player, cam: cam == null ? [0, 0] : cam});
			made.set(name, char);
			return char;
		}

		var after:FlxBasic = game.dadGroup;
		if(root != null)
			for (node in root.elements())
				switch(node.nodeName)
				{
					case 'dad' | 'opponent': after = game.dadGroup; slotNodes.set('dad', node);
					case 'boyfriend' | 'bf' | 'player': after = game.boyfriendGroup; slotNodes.set('bf', node);
					case 'girlfriend' | 'gf': after = game.gfGroup; slotNodes.set('gf', node);
					case 'char' | 'character':
						var name:String = node.get('name');
						if(name != null && !charNodes.exists(name)) charNodes.set(name, node);
						if(wanted.exists(name) && !made.exists(name)) after = make(name, node, after);
					default:
						var sprite:Dynamic = sprites.get(node.get('name'));
						if(sprite != null) after = sprite;
				}
		for (name => line in wanted)
			if(!made.exists(name)) make(name, null, line.slot == 'bf' ? game.boyfriendGroup : line.slot == 'dad' ? game.dadGroup : game.gfGroup);

		for (i => line in strumLines.members)
		{
			var names:Array<String> = lines[i].characters;
			if(names != null) for (j => name in names) if(made.exists(name) && !line.list.contains(made.get(name))) line.list.push(made.get(name));
		}
		for (char in extraChars.keys()) char.dance();
	}

	function cameraPosition(char:Character):FlxPoint
	{
		var extra:{player:Bool, cam:Array<Float>} = extraChars.get(char);
		var isPlayer:Bool = extra != null ? extra.player : (char == game.boyfriend);
		var offset:Array<Float> = extra != null ? extra.cam : nodeCams.exists(char) ? nodeCams.get(char) : isPlayer ? game.boyfriendCameraOffset : char == game.gf ? game.girlfriendCameraOffset : game.opponentCameraOffset;
		if(offset == null) offset = [0, 0];
		var mid:FlxPoint = char.getMidpoint();
		if(isPlayer) mid.add(-100 - char.cameraPosition[0] + offset[0], -100 + char.cameraPosition[1] + offset[1]);
		else if(char == game.gf) mid.add(char.cameraPosition[0] + offset[0], char.cameraPosition[1] + offset[1]);
		else mid.add(150 + char.cameraPosition[0] + offset[0], -100 + char.cameraPosition[1] + offset[1]);
		return mid;
	}

	function extra(object:Dynamic, field:String):Dynamic
	{
		var map:Map<String, Dynamic> = extras.get(object);
		return map == null ? null : map.get(field);
	}

	function setExtra(object:Dynamic, field:String, value:Dynamic)
	{
		if(!extras.exists(object)) extras.set(object, []);
		extras.get(object).set(field, value);
	}

	public function getField(object:Dynamic, field:String):Dynamic
	{
		if(object == null) return missing('.$field of nothing');
		if(object == game) return gameGet(field);
		if(object == PlayState)
		{
			if(field == 'instance') return game;
			if(field == 'SONG' || field == 'difficulty' || field == 'opponentMode' || field == 'coopMode') return values.get(field);
		}
		else if(object == FlxG && field == 'save') return {data: save, flush: func(_ -> null)};
		else if(object == Conductor && field.startsWith('cur')) return gameGet(field);
		else if(Std.isOfType(object, CodenameShader)) return cast(object, CodenameShader).get(field);
		else if(Std.isOfType(object, FlxCamera))
		{
			if(field == 'downscroll') return ClientPrefs.data.downScroll;
			if(field == 'followLerp' && object == game.camGame) return 0.04 * game.cameraSpeed;
		}
		else if(Std.isOfType(object, Character))
		{
			var char:Character = object;
			switch(field)
			{
				// Codename keeps a character's own offset out of its position, ours is part of it
				case 'x': return char.x - char.positionArray[0];
				case 'y': return char.y - char.positionArray[1];
				case 'cameraOffset': return new CodenameOffset(char);
				case 'iconColor': return FlxColor.fromRGB(char.healthColorArray[0], char.healthColorArray[1], char.healthColorArray[2]);
			}
		}

		var value:Dynamic = null;
		try value = Reflect.getProperty(object, field) catch(e:Dynamic) {}
		if(value == null && Reflect.isObject(object) && !Std.isOfType(object, String))
		{
			value = extra(object, field);
			if(value == null && field == 'extra') setExtra(object, field, value = new Map<String, Dynamic>());
		}
		return value;
	}

	public function setField(object:Dynamic, field:String, value:Dynamic)
	{
		if(object == FlxG.stage.window && ['x', 'y', 'width', 'height'].contains(field)) PlayState.windowResized = true;
		if(object == null) missing('.$field of nothing');
		else if(object == game && gameSet(field, value)) {}
		else if(Std.isOfType(object, CodenameShader)) cast(object, CodenameShader).set(field, value);
		else if(field == 'x' && Std.isOfType(object, Character)) cast(object, Character).x = value + cast(object, Character).positionArray[0];
		else if(field == 'y' && Std.isOfType(object, Character)) cast(object, Character).y = value + cast(object, Character).positionArray[1];
		else if(field == 'followLerp' && object == game.camGame) game.cameraSpeed = value / 0.04;
		else if((field == 'camera' || field == 'cameras') && (value == null || (Std.isOfType(value, Array) && (value : Array<Dynamic>).contains(null)))) missing('a camera');
		else if(object == classes.get('WindowUtils')) FlxG.stage.window.title = '' + value;
		else if(field == 'shader' && Std.isOfType(value, CodenameShader) && cast(value, CodenameShader).broken) {}
		else
			try Reflect.setProperty(object, field, (field == 'frames' || field == 'loadGraphic') ? asset(value) : value)
			catch(e:Dynamic) setExtra(object, field, value);
	}

	public function callMethod(object:Dynamic, name:String, args:Array<Dynamic>):Dynamic
	{
		if(object == null) return missing('.$name() of nothing');

		if(object == game)
		{
			if(values.exists(name)) return Reflect.callMethod(null, values.get(name), args);
		}
		else if(object == game.members && (name == 'indexOf' || name == 'contains'))
			return name == 'indexOf' ? position(args[0]) : position(args[0]) >= 0;
		else if(object == FlxTween && name == 'tween')
		{
			if(args[0] == null) return missing('tween of nothing');
			if(args[0] == FlxG.stage.window) PlayState.windowResized = true;
			if(Std.isOfType(args[0], CodenameShader))
			{
				var shader:CodenameShader = args[0];
				var tween:FlxTween = null;
				for (field in Reflect.fields(args[1]))
					tween = FlxTween.num(shader.get(field), Reflect.field(args[1], field), args[2], args[3], value -> shader.set(field, value));
				return tween;
			}
			if(args[0] == game && Reflect.hasField(args[1], 'scrollSpeed'))
			{
				Reflect.setField(args[1], 'songSpeed', Reflect.field(args[1], 'scrollSpeed'));
				Reflect.deleteField(args[1], 'scrollSpeed');
			}
			if(Std.isOfType(args[0], Character))
			{
				args[1] = Reflect.copy(args[1]);
				for (i => field in ['x', 'y'])
					if(Reflect.hasField(args[1], field)) Reflect.setField(args[1], field, Reflect.field(args[1], field) + cast(args[0], Character).positionArray[i]);
			}
			return CodenameTween.run(args[0], args[1], args[2], args[3]);
		}
		else if(Std.isOfType(object, Character) && name == 'setPosition')
		{
			setField(object, 'x', args[0] == null ? 0 : args[0]);
			setField(object, 'y', args[1] == null ? 0 : args[1]);
			return object;
		}
		else if(object == FlxG.stage.window && (name == 'resize' || name == 'move')) PlayState.windowResized = true;
		else if(object == flixel.math.FlxPoint.FlxBasePoint && name == 'get') return FlxPoint.get(args[0] == null ? 0 : args[0], args[1] == null ? 0 : args[1]);
		else if(object == CustomFlxColor && name == 'interpolate') return (FlxColor.interpolate(args[0], args[1], args[2] == null ? 0.5 : args[2]) : Int);
		else if(Std.isOfType(object, haxe.Constraints.IMap))
		{
			var map:haxe.Constraints.IMap<Dynamic, Dynamic> = cast object;
			switch(name)
			{
				case 'get': return map.get(args[0]);
				case 'set': map.set(args[0], args[1]); return null;
				case 'exists': return map.exists(args[0]);
				case 'remove': return map.remove(args[0]);
				case 'keys': return map.keys();
			}
		}
		else if(Std.isOfType(object, Array) && name == 'contains') return (object : Array<Dynamic>).contains(args[0]);
		else if(object == FlxG.cameras && name == 'insert')
		{
			ModCompat.insertCamera(args[1], args[0], args[2] == true);
			return args[0];
		}
		else if(Std.isOfType(object, FlxCamera) && (name == 'addShader' || name == 'removeShader'))
		{
			var camera:FlxCamera = object;
			var filters = camera.filters == null ? [] : camera.filters.filter(filter -> !Std.isOfType(filter, ShaderFilter) || cast(filter, ShaderFilter).shader != args[0]);
			if(name == 'addShader' && args[0] != null && !(Std.isOfType(args[0], CodenameShader) && cast(args[0], CodenameShader).broken)) filters.push(new ShaderFilter(args[0]));
			camera.filters = filters;
			return null;
		}
		else if(Std.isOfType(object, Character))
		{
			var char:Character = object;
			switch(name)
			{
				case 'playAnim':
					if(char.hasAnimation(args[0])) char.playAnim(args[0], args[1] == true, args[3] == true, args[4] == null ? 0 : args[4]);
					if(args[2] == 'LOCK' || (args[2] == null && !('' + args[0]).startsWith('sing') && !('' + args[0]).startsWith('idle'))) char.specialAnim = true;
					return null;
				case 'getAnimName': return char.getAnimationName();
				case 'hasAnim' | 'animExists': return char.hasAnimation(args[0]);
				case 'getIcon': return char.healthIcon;
				case 'getCameraPosition': return cameraPosition(char);
			}
		}
		else if(Std.isOfType(object, HealthIcon) && name == 'setIcon')
		{
			cast(object, HealthIcon).changeIcon(args[0]);
			return null;
		}
		else if(Std.isOfType(object, FlxSprite) && !Std.isOfType(object, CodenameSprite))
		{
			var sprite:FlxSprite = object;
			switch(name)
			{
				case 'playAnim':
					var played:Dynamic = Reflect.getProperty(object, 'playAnim');
					if(played != null) Reflect.callMethod(object, played, [args[0], args[1] == true]);
					else if(sprite.animation.exists(args[0])) sprite.animation.play(args[0], args[1] == true);
					return null;
				case 'getAnimName': return sprite.animation.name;
				case 'hasAnim': return sprite.animation.exists(args[0]);
			}
		}

		var method:Dynamic = getField(object, name);
		if(method == null) return missing('.$name() of ' + (Std.isOfType(object, Class) ? Type.getClassName(object) : Type.getClassName(Type.getClass(object))));

		if(Std.isOfType(object, FlxBasic) || object == FlxG.sound)
		{
			var isGraphic:Bool = (name == 'loadGraphic' || name == 'loadRotatedGraphic');
			args = [for (arg in args) asset(arg)];
			if(isGraphic && args[0] == null) // flixel would show its logo
				return cast(object, FlxSprite).makeGraphic(1, 1, FlxColor.TRANSPARENT);
			if(object == FlxG.sound && args[0] == null) return null;
			if(object == FlxG.sound || isGraphic) for (i in 1...args.length) if(args[i] != null && Std.isOfType(args[i], Float) && isGraphic) args[i] = Std.int(args[i]);
		}
		return Reflect.callMethod(object, method, args);
	}
}

class CodenameScript
{
	public var path:String;
	public var fileName:String;
	public var active:Bool = true;
	public var didLoad:Bool = true;

	var interp:CodenameInterp;
	var program:Expr;

	public function new(path:String, owner:CodenameScripts)
	{
		this.path = path;
		fileName = haxe.io.Path.withoutDirectory(path);

		var publics:Array<String> = [];
		var code:String = prepare(File.getContent(path), publics);
		var parser:Parser = new Parser();
		parser.allowTypes = parser.allowJSON = parser.allowMetadata = true;
		for (flag in ['desktop', 'windows', 'sys', 'cpp']) parser.preprocesorValues.set(flag, true);
		program = parser.parseString(code, fileName);

		interp = new CodenameInterp(owner, fileName);
		for (name in publics) owner.publics.set(name, this);
		interp.variables.set('__script__', this);
		interp.variables.set('disableScript', CodenameScripts.func(_ -> active = false));
	}

	public function run()
		interp.run(program);

	public function has(name:String):Bool
		return active && interp.variables.exists(name);

	public function get(name:String):Dynamic
		return interp.variables.get(name);

	public function set(name:String, value:Dynamic)
		interp.variables.set(name, value);

	public function call(name:String, ?args:Array<Dynamic>):Dynamic
	{
		var method:Dynamic = has(name) ? interp.variables.get(name) : null;
		return Reflect.isFunction(method) ? Reflect.callMethod(null, method, args == null ? [] : args) : null;
	}

	// Rewrites what this engine's parser doesn't know
	static function prepare(code:String, publics:Array<String>):String
	{
		code = ~/^([ \t]*)((?:(?:public|static|override|private|inline)[ \t]+)+)(var|function|final)([ \t]+)(\w+)/gm.map(code, function(r) {
			if(r.matched(2).contains('public') || r.matched(2).contains('static')) publics.push(r.matched(5));
			return r.matched(1) + r.matched(3) + r.matched(4) + r.matched(5);
		});

		var pairs:EReg = ~/for\s*\(\s*(\w+)\s*=>\s*(\w+)\s+in\s+/;
		while (pairs.match(code))
		{
			var rest:String = pairs.matchedRight();
			var depth:Int = 1, end:Int = 0;
			while (end < rest.length && depth > 0)
			{
				switch(rest.charAt(end++))
				{
					case '(': depth++;
					case ')': depth--;
				}
			}
			code = pairs.matchedLeft() + 'for (${pairs.matched(2)} in __pairs(' + rest.substr(0, end - 1) + ', function(__key) ${pairs.matched(1)} = __key))' + rest.substr(end);
		}
		return code;
	}
}

/**
 * hscript where a mistake skips one call instead of stopping the whole script, with what it lacks: top-level variables that every function sees,
 * default arguments, array comprehensions, "case a | b", and "i++" on a local variable.
**/
class CodenameInterp extends Interp
{
	var owner:CodenameScripts;
	var fileName:String;

	public function new(owner:CodenameScripts, fileName:String)
	{
		super();
		this.owner = owner;
		this.fileName = fileName;
		variables.set('trace', CodenameScripts.func(a -> { #if SMOKE_TEST Sys.println('script: ' + a.join(' ')); #end return null; }));
		variables.set('__pairs', CodenameScripts.func(a -> pairs(a[0], a[1])));
	}

	public function run(program:Expr)
	{
		locals = [];
		declared = [];
		depth = 0;
		inTry = true;

		var list:Array<Expr> = switch(Tools.expr(program)) { case EBlock(exprs): exprs; default: [program]; }
		for (e in list) if(isFunction(e)) expr(e);
		for (e in list)
		{
			if(isFunction(e)) continue;
			try
			{
				switch(Tools.expr(e))
				{
					case EVar(name, type, value, _): variables.set(name, value == null ? null : (type != null && isEmptyMap(type, value)) ? emptyMap(type) : expr(value));
					default: expr(e);
				}
			}
			catch(error:Dynamic)
			{
				if('' + error == 'SReturn') return;
				fail(error);
			}
		}
	}

	// "[]" is an empty list unless it's written to be a map
	static function isEmptyMap(type:CType, value:Expr):Bool
		return switch(type) { case CTPath({name: 'Map'}): switch(Tools.expr(value)) { case EArrayDecl([]): true; default: false; } default: false; }

	static function emptyMap(type:CType):Dynamic
		return switch(type) { case CTPath({params: [CTPath({name: 'String'}), _]}): new Map<String, Dynamic>(); case CTPath({params: [CTPath({name: 'Int'}), _]}): new Map<Int, Dynamic>(); default: new ObjectMap<Dynamic, Dynamic>(); }

	static function isFunction(e:Expr):Bool
		return switch(Tools.expr(e)) { case EFunction(_, _, name, _): name != null; default: false; }

	function fail(error:Dynamic)
		owner.error('$fileName:' + (curExpr == null ? 0 : curExpr.line), error);

	static function pairs(list:Dynamic, setKey:Dynamic):Iterator<Dynamic>
	{
		var keys:Array<Dynamic> = [], items:Array<Dynamic> = [];
		if(Std.isOfType(list, haxe.Constraints.IMap))
			for (key => value in (cast list : haxe.Constraints.IMap<Dynamic, Dynamic>))
			{
				keys.push(key);
				items.push(value);
			}
		else if(list != null)
		{
			var array:Array<Dynamic> = list;
			for (i in 0...array.length)
			{
				keys.push(i);
				items.push(array[i]);
			}
		}

		var i:Int = 0;
		return {hasNext: () -> i < items.length, next: function() {
			Reflect.callMethod(null, setKey, [keys[i]]);
			return items[i++];
		}};
	}

	override function resolve(id:String):Dynamic
	{
		var local = locals.get(id);
		if(local != null) return local.r;
		if(variables.exists(id)) return variables.get(id);
		if(imports.exists(id)) return imports.get(id);
		return owner.resolve(id);
	}

	function setIdent(id:String, value:Dynamic)
	{
		var local = locals.get(id);
		if(local != null) local.r = value;
		else if(variables.exists(id) || !owner.assign(id, value)) variables.set(id, value);
	}

	override function get(o:Dynamic, f:String):Dynamic
		return owner.getField(o, f);

	override function set(o:Dynamic, f:String, v:Dynamic):Dynamic
	{
		owner.setField(o, f, v);
		return v;
	}

	override function fcall(o:Dynamic, f:String, args:Array<Dynamic>):Dynamic
	{
		try return owner.callMethod(o, f, args)
		catch(e:Dynamic) fail('$f(): $e');
		return null;
	}

	override function cnew(cl:String, args:Array<Dynamic>):Dynamic
	{
		var c:Dynamic = resolve(cl.split('.').pop());
		if(c == null) return owner.missing('new $cl()');
		// Codename's FunkinSprite takes a sheet's png path and loads it as frames when the xml is there
		if(c == CodenameSprite && Std.isOfType(args[2], String) && FileSystem.exists(haxe.io.Path.withoutExtension(args[2]) + '.xml'))
			try return cast(Type.createInstance(c, [args[0], args[1]]), CodenameSprite).loadSprite(args[2])
			catch(e:Dynamic) fail('new $cl(): $e');
		try
		{
			var made:Dynamic = Type.createInstance(c, [for (arg in args) owner.asset(arg)]);
			if(Std.isOfType(made, Character)) owner.callMethod(made, 'setPosition', [args[0], args[1]]);
			return made;
		}
		catch(e:Dynamic) fail('new $cl(): $e');
		return null;
	}

	override function makeIterator(v:Dynamic):Iterator<Dynamic>
	{
		if(v == null) return [].iterator();
		if(Std.isOfType(v, CodenameStrumLines)) v = cast(v, CodenameStrumLines).members;
		else if(Std.isOfType(v, CodenameStrumLine)) v = cast(v, CodenameStrumLine).members;
		else if(Std.isOfType(v, FlxTypedGroup)) v = (cast v : FlxTypedGroup<FlxBasic>).members;
		if(Std.isOfType(v, Array)) return (cast v : Array<Dynamic>).copy().iterator();
		return super.makeIterator(v);
	}

	function store(target:Expr, change:Dynamic->Dynamic):{old:Dynamic, now:Dynamic}
	{
		var old:Dynamic = null, now:Dynamic = null;
		switch(Tools.expr(target))
		{
			case EIdent(id):
				old = resolve(id);
				setIdent(id, now = change(old));
			case EParent(e): return store(e, change);
			case EField(e, f, _):
				var o:Dynamic = expr(e);
				if(o != null) old = get(o, f);
				now = change(old);
				set(o, f, now);
			case EArray(e, index):
				var o:Dynamic = expr(e), i:Dynamic = expr(index);
				if(Std.isOfType(o, haxe.Constraints.IMap))
				{
					old = getMapValue(o, i);
					setMapValue(o, i, now = change(old));
				}
				else if(o != null)
				{
					old = o[i];
					o[i] = now = change(old);
				}
			default:
		}
		return {old: old, now: now};
	}

	override function assign(e1:Expr, e2:Expr):Dynamic
	{
		var value:Dynamic = expr(e2);
		switch(Tools.expr(e1)) // without reading the old value first
		{
			case EIdent(id): setIdent(id, value);
			case EField(e, f, _): set(expr(e), f, value);
			default: store(e1, _ -> value);
		}
		return value;
	}

	override function evalAssignOp(op, fop, e1, e2):Dynamic
		return store(e1, old -> fop(old, expr(e2))).now;

	override function increment(e:Expr, prefix:Bool, delta:Int):Dynamic
	{
		var result = store(e, old -> old + delta);
		return prefix ? result.now : result.old;
	}

	override public function expr(e:Expr):Dynamic
	{
		switch(Tools.expr(e))
		{
			case ECall(f, params):
				curExpr = e;
				switch(Tools.expr(f))
				{
					case EField(object, name, _):
						var o:Dynamic = expr(object);
						var args:Array<Dynamic> = [for (p in params) expr(p)];
						curExpr = e;
						return fcall(o, name, args);
					default:
						var method:Dynamic = expr(f);
						var args:Array<Dynamic> = [for (p in params) expr(p)];
						curExpr = e;
						if(!Reflect.isFunction(method)) return null;
						try return Reflect.callMethod(null, method, args)
						catch(error:Dynamic) fail(error);
						return null;
				}

			case EFunction(params, _, name, _):
				var method:Dynamic = super.expr(e);
				var safe:Dynamic = CodenameScripts.func(function(args) {
					var full:Array<Dynamic> = [for (i => p in params) (args[i] == null && p.value != null) ? expr(p.value) : args[i]];
					var oldLocals = locals, oldDepth = depth, oldDeclared = declared.length;
					try return Reflect.callMethod(null, method, full)
					catch(error:Dynamic)
					{
						fail(error);
						locals = oldLocals;
						depth = oldDepth;
						while (declared.length > oldDeclared) declared.pop();
					}
					return null;
				});
				if(name != null)
				{
					if(depth == 0) variables.set(name, safe);
					else locals.get(name).r = safe;
				}
				return safe;

			case ESwitch(v, cases, def):
				var value:Dynamic = expr(v);
				for (c in cases)
					for (option in c.values)
						if(matches(option, value) && (c.ifExpr == null || expr(c.ifExpr) == true)) return expr(c.expr);
				return def == null ? null : expr(def);

			case EArrayDecl([only]):
				switch(Tools.expr(only))
				{
					case EFor(_, _, _) | EWhile(_, _):
						var list:Array<Dynamic> = [];
						var keys:Array<Dynamic> = [];
						collect(only, keys, list);
						if(keys.length < 1) return list;
						var map:Map<String, Dynamic> = [];
						for (i => key in keys) map.set('' + key, list[i]);
						return map;
					default: return super.expr(e);
				}

			case EArrayDecl([]): return super.expr(e);
			case EVar(name, type, value, _) if(value != null && type != null && isEmptyMap(type, value)):
				super.expr(e);
				locals.get(name).r = emptyMap(type);
				return null;
			case EArray(a, i):
				var o:Dynamic = expr(a), index:Dynamic = expr(i);
				if(o == null || index == null) return null;
				if(Std.isOfType(o, haxe.Constraints.IMap)) return getMapValue(o, index);
				return o[index];

			case EImport(path, alias):
				var short:String = path.split('.').pop();
				if(!owner.classes.exists(short))
				{
					var c:Dynamic = Type.resolveClass(path);
					if(c == null) c = Type.resolveEnum(path);
					if(c != null) imports.set(short, c);
				}
				if(alias != null) imports.set(alias, resolve(short));
				return null;

			default: return super.expr(e);
		}
	}

	function matches(option:Expr, value:Dynamic):Bool
	{
		return switch(Tools.expr(option))
		{
			case EBinop('|', a, b): matches(a, value) || matches(b, value);
			case EParent(e): matches(e, value);
			case EIdent('_'): false;
			default: expr(option) == value;
		}
	}

	function collect(e:Expr, keys:Array<Dynamic>, out:Array<Dynamic>)
	{
		switch(Tools.expr(e))
		{
			case EFor(name, list, body):
				var old:Int = declared.length;
				declared.push({n: name, old: locals.get(name)});
				for (item in makeIterator(expr(list)))
				{
					locals.set(name, {r: item, const: false});
					collect(body, keys, out);
				}
				restore(old);
			case EWhile(cond, body): while (expr(cond) == true) collect(body, keys, out);
			case EIf(cond, yes, no):
				if(expr(cond) == true) collect(yes, keys, out);
				else if(no != null) collect(no, keys, out);
			case EParent(inner) | EBlock([inner]): collect(inner, keys, out);
			case EBinop('=>', key, value):
				keys.push(expr(key));
				out.push(expr(value));
			default: out.push(expr(e));
		}
	}
}

class CodenameStrumLines
{
	public var members:Array<CodenameStrumLine> = [];
	public var length(get, never):Int;
	function get_length() return members.length;

	var slots:Array<String> = [];

	public function new(game:PlayState, lines:Array<Dynamic>)
	{
		for (line in lines)
		{
			var first:Bool = !slots.contains(line.slot);
			slots.push(line.slot);
			members.push(new CodenameStrumLine(game, line.slot, line, first));
		}
	}

	public function indexOfSlot(slot:String):Int
		return slots.indexOf(slot);

	public function iterator()
		return members.iterator();
}

class CodenameStrumLine
{
	public var data:Dynamic;
	public var animSuffix:String = '';
	public var opponentSide:Bool;
	public var characters(get, never):Array<Character>;
	public var members(get, never):Array<StrumNote>;
	public var length(get, never):Int;
	public var notes:CodenameNotes;
	public var vocals(get, never):FlxSound;
	public var cpu(get, set):Bool;
	public var visible(default, set):Bool = true;
	public var cameras(default, set):Array<FlxCamera>;
	public var camera(default, set):FlxCamera;

	var game:PlayState;
	public var slot:String;
	public var list:Array<Character>;
	var main:Character;

	public function new(game:PlayState, slot:String, data:Dynamic, first:Bool = true)
	{
		this.game = game;
		this.slot = slot;
		this.data = data;
		main = slotCharacter();
		list = (first && main != null) ? [main] : []; // a later line for the same slot only has its own characters
		opponentSide = slot != 'bf';
		notes = new CodenameNotes(game, slot);
	}

	function slotCharacter():Character
		return switch(slot) { case 'bf': game.boyfriend; case 'dad': game.dad; default: game.gf; };

	function get_characters():Array<Character>
	{
		var now:Character = slotCharacter();
		if(now != main) // Change Character swapped it
		{
			var i:Int = list.indexOf(main);
			if(i >= 0 && now != null) list[i] = now;
			main = now;
		}
		return list;
	}
	function get_members():Array<StrumNote>
		return switch(slot) { case 'bf': game.playerStrums.members; case 'dad': game.opponentStrums.members; default: []; }
	function get_length() return members.length;
	function get_vocals() return (slot == 'bf' || game.opponentVocals == null) ? game.vocals : game.opponentVocals;
	function get_cpu() return slot != 'bf' || game.cpuControlled;
	function set_cpu(value:Bool) return slot == 'bf' ? game.cpuControlled = value : value;
	function set_visible(value:Bool)
	{
		for (strum in members) strum.visible = value;
		return visible = value;
	}
	function set_cameras(value:Array<FlxCamera>)
	{
		for (strum in members) strum.cameras = value;
		return cameras = value;
	}
	function set_camera(value:FlxCamera)
	{
		cameras = [value];
		return camera = value;
	}

	public function forEach(f:Dynamic)
		for (strum in members) Reflect.callMethod(null, f, [strum]);
	public function forEachAlive(f:Dynamic) forEach(f);
	public function iterator() return members.iterator();
	public function deleteNote(note:Note) if(note != null) game.invalidateNote(note);
}

class CodenameNotes
{
	public var members(get, never):Array<Note>;
	public var length(get, never):Int;

	var game:PlayState;
	var slot:String;

	public function new(game:PlayState, slot:String)
	{
		this.game = game;
		this.slot = slot;
	}

	function get_members():Array<Note>
		return [for (note in game.notes.members) if(note != null && note.alive && (note.gfNote ? 'gf' : note.mustPress ? 'bf' : 'dad') == slot) note];
	function get_length() return members.length;

	public function forEach(f:Dynamic)
		for (note in members) Reflect.callMethod(null, f, [note]);
	public function forEachAlive(f:Dynamic) forEach(f);
	public function iterator() return members.iterator();
}

class CodenameSprite extends FlxSprite
{
	public var onDraw:Dynamic;
	public var zoomFactor:Float = 1;
	public var animOffsets:Map<String, FlxPoint> = [];
	var drawing:Bool = false;

	public function makeSolid(width:Float, height:Float, color:FlxColor = FlxColor.WHITE):CodenameSprite
	{
		makeGraphic(1, 1, color);
		scale.set(width, height);
		updateHitbox();
		return this;
	}

	public function loadSprite(path:String):CodenameSprite
	{
		var start:Int = path.indexOf('/images/');
		if(start >= 0) path = haxe.io.Path.withoutExtension(path.substr(start + '/images/'.length));
		frames = Paths.getAtlas(path);
		return this;
	}

	public function addAnim(name:String, prefix:String, fps:Float = 24, loop:Bool = false, ?forced:Bool, ?indices:Array<Int>, x:Float = 0, y:Float = 0)
	{
		if(indices != null && indices.length > 0) animation.addByIndices(name, prefix, indices, '', fps, loop);
		else animation.addByPrefix(name, prefix, fps, loop);
		addOffset(name, x, y);
	}

	public function addOffset(name:String, x:Float = 0, y:Float = 0)
		animOffsets.set(name, FlxPoint.get(x, y));

	public function playAnim(name:String, force:Bool = false, ?context:Dynamic, reversed:Bool = false, frame:Int = 0)
	{
		if(!animation.exists(name)) return;
		animation.play(name, force, reversed, frame);
		if(animOffsets.exists(name)) offset.copyFrom(animOffsets.get(name));
	}

	public function getAnimName():String return animation.name;
	public function hasAnim(name:String):Bool return animation.exists(name);

	override function draw()
	{
		if(onDraw == null || drawing)
		{
			try
			{
				var before:Array<Float> = zoomFactor == 1 ? null : ModchartSprite.zoom(this, zoomFactor);
				super.draw();
				if(before != null) ModchartSprite.unzoom(this, before);
			}
			catch(e:Dynamic) visible = false; // destroyed, or on a camera that was
			return;
		}
		drawing = true;
		try Reflect.callMethod(null, onDraw, [this]) catch(e:Dynamic) {}
		drawing = false;
	}
}

// Leaves out what the object doesn't have, where flixel would stop the game
class CodenameTween extends flixel.tweens.misc.VarTween
{
	public static function run(object:Dynamic, values:Dynamic, duration:Float, ?options:TweenOptions):FlxTween
	{
		var tween:CodenameTween = new CodenameTween(options, FlxTween.globalManager);
		tween.tween(object, values, duration);
		@:privateAccess FlxTween.globalManager._tweens.push(tween);
		return tween;
	}

	override function setStartValues()
	{
		_propertyInfos = _propertyInfos.filter(info -> Std.isOfType(Reflect.getProperty(info.object, info.field), Float));
		if(_propertyInfos.length < 1) _propertyInfos.push({object: {x: 0.0}, field: 'x', startValue: Math.NaN, range: 1});
		super.setStartValues();
	}

	override function update(elapsed:Float)
	{
		try super.update(elapsed) catch(e:Dynamic) cancel();
	}
}

class CodenameText extends FlxText
{
	public function new(x:Float = 0, y:Float = 0, width:Float = 0, ?text:String, size:Int = 16, border:Bool = true)
	{
		super(x, y, width, text, size);
		setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE);
		if(border)
		{
			borderStyle = OUTLINE;
			borderSize = 1;
			borderColor = FlxColor.BLACK;
		}
	}
}

class CodenameLoopGroup extends FlxTypedGroup<FlxSprite>
{
	public function recycleLoop(?type:Dynamic, ?factory:Dynamic):FlxSprite
	{
		var sprite:FlxSprite = getFirstAvailable();
		if(sprite == null) sprite = members[0];
		if(sprite == null) return null;

		remove(sprite, true);
		add(sprite);
		sprite.revive();
		return sprite;
	}
}

class CodenameColor
{
	public var color:FlxColor;
	public function new(color:FlxColor) this.color = color;
	public function lerpTo(to:FlxColor, ratio:Float) color = FlxColor.interpolate(color, to, ratio);
	public function fpsLerpTo(to:FlxColor, ratio:Float) lerpTo(to, FlxMath.bound(ratio * 60 * FlxG.elapsed, 0, 1));
}

// Where the camera looks at a character
class CodenameOffset
{
	public var x(get, set):Float;
	public var y(get, set):Float;
	var char:Character;

	public function new(char:Character) this.char = char;
	public function set(x:Float = 0, y:Float = 0)
	{
		this.x = x;
		this.y = y;
	}
	function get_x() return char.cameraPosition[0];
	function get_y() return char.cameraPosition[1];
	function set_x(value:Float) return char.cameraPosition[0] = value;
	function set_y(value:Float) return char.cameraPosition[1] = value;
}

class CodenameShader extends FlxRuntimeShader
{
	public var broken:Bool = false;
	var values:Map<String, Dynamic> = [];
	var name:String;

	// Codename gives shaders these for when the camera isn't the whole picture, which here it is
	static final CAMERA_FUNCTIONS:String = 'vec2 getCamPos(vec2 pos) {return pos;} vec2 camToOg(vec2 pos) {return pos;} vec4 textureCam(sampler2D bitmap, vec2 pos) {return flixel_texture2D(bitmap, pos);}';

	public function new(name:String, ?version:Dynamic)
	{
		this.name = name;
		var frag:String = read('$name.frag'), vert:String = read('$name.vert');
		broken = (frag == null && vert == null);
		if(frag != null) frag = frag.replace('#pragma header', '#pragma header
$CAMERA_FUNCTIONS');
		super(frag, vert);
		try @:privateAccess __init() catch(e:Dynamic) broken = true; // so a faulty one is known before it's shown

		// OpenFL sets these to 0
		var pattern:EReg = ~/uniform\s+\w+\s+(\w+)\s*=\s*(?:vec[234]\s*\()?([-0-9., truefals]+)\)?\s*;/;
		while (frag != null && pattern.match(frag))
		{
			var list:Array<Dynamic> = [for (value in pattern.matched(2).split(',')) value.trim() == 'true' ? (true : Dynamic) : Std.parseFloat(value)];
			set(pattern.matched(1), list.length == 1 ? list[0] : list);
			frag = pattern.matchedRight();
		}
	}

	static function read(file:String):String
	{
		var path:String = Paths.modFolders('shaders/$file');
		return FileSystem.exists(path) ? File.getContent(path) : null;
	}

	override function __createGLProgram(vertexSource:String, fragmentSource:String):GLProgram
	{
		try return super.__createGLProgram(vertexSource, fragmentSource)
		catch(e:Dynamic)
		{
			broken = true;
			trace('Shader "$name" does not work: ' + Std.string(e).substr(0, 300));
		}
		return null;
	}

	public function get(field:String):Dynamic
		return field == 'broken' ? broken : field == 'data' ? data : values.get(field);

	public function set(field:String, value:Dynamic)
	{
		values.set(field, value);
		if(broken || value == null) return;

		var param:Dynamic = Reflect.field(data, field);
		if(param == null) return;
		if(Std.isOfType(value, openfl.display.BitmapData)) setSampler2D(field, value);
		else
		{
			var list:Array<Dynamic> = Std.isOfType(value, Array) ? value : [value];
			switch((Reflect.getProperty(param, 'type') : ShaderParameterType))
			{
				case BOOL: setBool(field, list[0] == true);
				case INT: setInt(field, Std.int(list[0]));
				case INT2 | INT3 | INT4: setIntArray(field, [for (v in list) Std.int(v)]);
				case FLOAT: setFloat(field, list[0] == true ? 1 : list[0]);
				default: setFloatArray(field, [for (v in list) (v : Float)]);
			}
		}
	}
}
#end
