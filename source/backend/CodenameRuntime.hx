package backend;

#if CODENAME_ALLOWED
import flixel.FlxState;
import flixel.addons.transition.FlxTransitionableState;
import flixel.input.keyboard.FlxKey;
import flixel.util.FlxSave;
import funkin.backend.assets.ModsFolder;
import funkin.backend.system.MainState;
import funkin.options.Options;
import funkin.savedata.FunkinSave;
import lime.app.Application;

/**
 * Switches the game between Psych and Codename. Both are in the one program and take turns: entering keeps what Codename
 * is about to change about the game, leaving puts it back. See docs/CODENAME_RUNTIME.md
 */
@:access(flixel.FlxG)
@:access(flixel.FlxGame)
@:access(lime.utils.Assets)
class CodenameRuntime
{
	/** The Codename mod that is running, null while Psych is. **/
	public static var mod(default, null):String = null;

	/** The only song to play, before going back to Psych: {name, difficulty} **/
	public static var song(default, null):{name:String, difficulty:String, ?variation:String} = null;

	/** Leaves Codename from anywhere, for mods whose menus have no way out. **/
	public static inline final EXIT_KEY:FlxKey = F10;

	static inline final SAVE_PATH:String = 'ShadowMario/MegaMixEngine-Codename';

	/** Goes back to the mod that MegaMix's options were opened from, or to its own options. Null if they weren't opened from one. **/
	public static var resume:(ownOptions:Bool)->Void = null;

	/** Whether that mod has options of its own. **/
	public static var hasOwnOptions(default, null):Bool = false;

	/** Makes what Codename starts with, instead of the mod's title screen or the song. **/
	public static var first:Void->FlxState = null;

	/** How that song went, once it was played to its end. **/
	public static var results:states.ResultsState.Results = null;

	static var undo:Array<Void->Void> = [];
	static var back:Void->FlxState;
	static var ownOptions:FlxState;

	/** Plays a mod, from its title screen unless there's a song. `back` makes the state to go back to after. **/
	public static function start(mod:String, ?song:{name:String, difficulty:String, ?variation:String}, ?back:Void->FlxState, ?first:Void->FlxState)
	{
		if(CodenameRuntime.mod != null) return;
		if(!FileSystem.exists('assets/codename/data'))
		{
			showError('The folder assets/codename is missing from the game, and Codename Engine mods need it.', 'Cannot start $mod');
			Lan.cantLoad(song != null ? song.name : mod);
			return;
		}

		CodenameRuntime.back = back == null ? () -> new states.ModsMenuState(mod) : back;
		CodenameRuntime.song = song;
		CodenameRuntime.first = first;
		resume = null;
		results = null;
		if(FlxG.sound.music != null) FlxG.sound.music.stop();
		MusicBeatState.switchState(new CodenameSwitchState(mod));
	}

	public static function stop()
		if(mod != null) FlxG.game._nextState = new CodenameSwitchState(null); // not FlxG.switchState(), which a mod's script could refuse

	/** What Codename should switch to when it wants to switch to `state`. **/
	public static function redirect(state:FlxState):FlxState
	{
		if(Type.getClass(state) == funkin.options.OptionsMenu && state != ownOptions)
		{
			openOptions(state);
			return new CodenameSwitchState(null);
		}
		if(song == null) return state;
		switch(Type.getClass(state))
		{
			case funkin.menus.FreeplayState | funkin.menus.StoryMenuState | funkin.menus.MainMenuState | funkin.menus.TitleState:
				return new CodenameSwitchState(null);
			default:
				return state;
		}
	}

	/** MegaMix's options, instead of Codename's: `menu` **/
	static function openOptions(menu:FlxState)
	{
		// a page in its options, keys, a script for the menu, or another menu instead of it
		var requested:Dynamic = FlxG.game._nextState;
		hasOwnOptions = requested != menu || funkin.backend.system.Flags.MOD_REDIRECT_STATES.exists('OptionsMenu') || modsHave('options') || modsHave('controls')
			|| Lambda.exists(ModsFolder.getLoadedMods(), mod -> openfl.utils.Assets.exists(funkin.backend.assets.Paths.script('data/states/OptionsMenu/LIB_$mod')));

		var mod:String = CodenameRuntime.mod;
		var song = CodenameRuntime.song;
		var inSong:Bool = FlxG.state is funkin.game.PlayState;
		resume = own -> start(mod, song, back, function():FlxState
		{
			if(own) return ownOptions = new funkin.options.OptionsMenu(inSong ? _ -> FlxG.switchState(new funkin.game.PlayState()) : null);
			if(inSong) return new funkin.game.PlayState(); // it still knows the song, and the rest of the week
			return new funkin.menus.MainMenuState();
		});
	}

	/** Whether the mod has this file in data/config **/
	public static function modsHave(xml:String):Bool
		return Lambda.exists(ModsFolder.getLoadedMods(), mod -> funkin.backend.assets.Paths.assetsTree.existsSpecific(funkin.backend.assets.Paths.xml('config/$xml/LIB_$mod'), 'TEXT'));

	@:allow(backend.CodenameSwitchState)
	static function enter(mod:String)
	{
		CodenameRuntime.mod = mod;
		undo = [];
		keep();
		FlxG.codename = true;
		FlxG.game.onError = failed;
		undo.push(() -> FlxG.game.onError = null);

		ModsFolder.modsPath = './mods/';
		funkin.backend.system.Main.loadGameSettings(mod);
		syncSettings();

		Main.fpsVar.visible = false;
		Main.fpsVar.parent.addChild(funkin.backend.system.Main.framerateSprite);
		#if DISCORD_ALLOWED
		DiscordClient.changePresence('Playing a Codename Engine mod', mod);
		#if SMOKE_TEST
		if(Sys.getEnv('SMOKE_PICTURE') != null) // tests: a file instead of the player's Discord picture
		{
			var picture = openfl.display.BitmapData.fromFile(Sys.getEnv('SMOKE_PICTURE'));
			funkin.backend.utils.DiscordUtil.user = {getAvatar: Reflect.makeVarArgs(_ -> picture)};
		}
		else
		#end
		if(mod == 'bikini-horrors' && ClientPrefs.data.discordRPC && DiscordClient.avatar != null) // Made in China shows the player's picture: they get that, but not who it is
			MegaUpdater.fetch(DiscordClient.avatar, _ -> {}, function(bytes, error)
			{
				var picture = bytes == null ? null : openfl.display.BitmapData.fromBytes(bytes);
				if(picture == null || CodenameRuntime.mod != mod) return;
				funkin.backend.utils.DiscordUtil.user = {getAvatar: Reflect.makeVarArgs(_ -> picture)};
				undo.push(() -> funkin.backend.utils.DiscordUtil.user = null);
			});
		#end
		FlxG.signals.preStateSwitch.add(foxlite.FoxCache.cleanup); // Foxlite adds it only once
		FlxG.signals.postUpdate.add(function()
		{
			if(!FlxG.keys.checkStatus(EXIT_KEY, JUST_PRESSED)) return;
			if(funkin.editors.SaveWarning.showWarning && FlxG.state.subState == null) funkin.editors.SaveWarning.triggerWarning(); // the chart editor, with changes; again to leave anyway
			else stop();
		});
	}

	@:allow(backend.CodenameSwitchState)
	static function leave():FlxState
	{
		var what:String = song != null ? song.name : mod;
		closeMod();
		try
		{
			Options.save();
			FunkinSave.flush();
		}
		catch(e:haxe.Exception) trace('Codename\'s saves: ${e.message}');

		// what its scripts and caches still hold on to
		undo.push(() -> funkin.backend.system.modules.FunkinCache.instance.clear());
		undo.push(() -> funkin.backend.assets.Paths.assetsTree.unloadLibraries());
		undo.push(() -> funkin.backend.assets.ModsFolder.onModSwitch.removeAll());
		undo.push(() -> funkin.backend.scripting.Script.staticVariables.clear());
		undo.push(() -> funkin.backend.scripting.GlobalScript.destroy());
		states.PlayState.skipTarget = -1; // in case it was left while restarting a song for Skip Time
		SongSkip.hide();
		while(undo.length > 0) // one that fails, such as for what a script broke, doesn't keep the others from being put back
		{
			var step = undo.pop();
			try step() catch(e:haxe.Exception) trace('Codename\'s cleanup: ${e.details()}');
		}
		funkin.backend.utils.MemoryUtil.disableCount = 0;
		funkin.backend.utils.MemoryUtil.enable();
		FlxG.codename = false;
		mod = null;
		song = null;

		clearCaches();
		Mods.loadTopMod();
		Lan.cantLoad(what); // LAN: back before its song opened (an error, or no chart): the other player isn't left waiting
		FlxG.sound.playMusic(Paths.music('freakyMenu'), 0.7);
		if(resume == null) return results == null ? back() : states.ResultsState.open(results, back);
		options.OptionsState.onPlayState = false;
		return new options.OptionsState();
	}

	/** An error that a mod's scripts and files caused goes back to Psych, rather than out of the game. **/
	static function failed(e:haxe.Exception)
	{
		FlxG.game.onError = null;
		trace(e.details());

		for (signal in signals()) Reflect.setProperty(signal, 'handlers', []); // none of the mod's runs until leave() puts these back

		// the state may be half made
		try FlxG.state.destroy() catch(e:haxe.Exception) trace(e.message);
		FlxG.game._state = new FlxState();
		FlxG.game._nextState = new CodenameSwitchState(null);

		showError('$mod had an error, so it was closed:

${e.details()}', 'Codename Engine mod');
	}

	@:allow(backend.CodenameSwitchState)
	static function showError(error:String, title:String)
	{
		#if SMOKE_TEST
		debug.SmokeTest.codenameError('$title: $error');
		#else
		Application.current.window.alert(error, title);
		#end
	}

	/** Neither engine can use what the other has loaded: Codename resets the whole cache of graphics. **/
	static function clearCaches()
	{
		FlxG.sound.destroy(true);
		FlxG.sound.music = null;
		FlxG.sound.resetCache();
		FlxG.game.setFilters([]);
		FlxG.bitmap.reset();
		Paths.currentTrackedAssets.clear();
		Paths.currentTrackedSounds.clear();
		Paths.localTrackedAssets = [];
		openfl.Assets.cache.clear();
	}

	/** Every Codename mod has a part of the save file for itself. Codename's settings, which are opened before, are for all of them. **/
	public static function openSave(mod:String)
	{
		FlxG.save.flush();
		if(FunkinSave.save != null) FunkinSave.flush();
		FunkinSave.highscores.clear();
		if(mod != null) CodenameRuntime.mod = mod; // Codename can go from a mod to another by itself
		FlxSave.room = 'mods/$mod';
		FlxG.save.bind('mods', SAVE_PATH);
		if(mod == 'bikini-horrors') FlxG.save.data.adUnlocked = true; // Made in China's skip button, which the song has to be played through for otherwise
	}

	/** What runs when the game closes, without what a mod's scripts add: Event's three lists **/
	static var onExit:Array<Array<Dynamic>> = null;
	static final EVENT_FIELDS:Array<String> = ['__listeners', '__repeat', '__priorities'];

	/** Before a mod's scripts load. Not earlier: Codename adds its own two just once, and those are to stay. **/
	public static function keepExit()
		onExit = [for (field in EVENT_FIELDS) (Reflect.field(Application.current.onExit, field):Array<Dynamic>).copy()];

	/** For a mod, leaving it is the game closing: Gorefield saves the week's progress then. While the save is still its own. **/
	public static function closeMod()
	{
		if(onExit == null) return;
		var own = onExit;
		var added:Array<Dynamic> = [for (listener in (cast Application.current.onExit.__listeners:Array<Dynamic>)) if(!own[0].contains(listener)) listener];
		onExit = null;
		for (i => field in EVENT_FIELDS) Reflect.setField(Application.current.onExit, field, own[i]);
		for (listener in added)
			try listener(0) catch(e:haxe.Exception) trace('What $mod does when the game closes: ${e.message}');
	}

	static function signals():Array<Dynamic>
		return [FlxG.signals.preStateSwitch, FlxG.signals.postStateSwitch, FlxG.signals.preStateCreate, FlxG.signals.gameResized,
			FlxG.signals.preUpdate, FlxG.signals.postUpdate, FlxG.signals.preDraw, FlxG.signals.postDraw, FlxG.signals.focusGained, FlxG.signals.focusLost,
			FlxG.signals.preGameReset, FlxG.signals.postGameReset, FlxG.signals.preGameStart, FlxG.signals.postGameStart,
			FlxG.cameras.cameraAdded, FlxG.cameras.cameraRemoved, FlxG.cameras.cameraResized, FlxG.cameras.preCameraResized,
			FlxG.sound.onVolumeChange];

	/** Remembers everything that Codename changes about the game. **/
	static function keep()
	{
		clearCaches();
		ClientPrefs.saveSettings();

		// Codename's save is another one, under the name that mods know it by
		var save:FlxSave = FlxG.save;
		save.flush();
		FlxG.save = new FlxSave();
		FlxG.save.bind('mods', SAVE_PATH);
		undo.push(() ->
		{
			FlxG.save.flush();
			FlxG.save = save;
			FlxSave.room = null;
		});

		var window = Application.current.window;
		var title:String = window.title;
		var resizable:Bool = window.resizable, borderless:Bool = window.borderless, fullscreen:Bool = window.fullscreen, maximized:Bool = window.maximized;
		var opacity:Float = window.opacity, x:Int = window.x, y:Int = window.y, w:Int = window.width, h:Int = window.height;
		var pacer = window.framePacerMode;
		undo.push(() ->
		{
			window.title = title;
			window.framePacerMode = pacer;
			// setting these, even to what they are, can change the window's size
			if(window.opacity != opacity) window.opacity = opacity;
			if(window.borderless != borderless) window.borderless = borderless;
			if(window.resizable != resizable) window.resizable = resizable;
			if((fullscreen || maximized) && (window.width != w || window.height != h)) window.fullscreen = window.maximized = false; // resized in it
			if(fullscreen || maximized) states.PlayState.normalWindow();
			if(window.fullscreen != fullscreen) window.fullscreen = fullscreen;
			if(window.maximized != maximized) window.maximized = maximized;
			if(!fullscreen && !maximized)
			{
				if(window.width != w || window.height != h) window.resize(w, h);
				if(window.x != x || window.y != y) window.move(x, y);
			}
			FlxG.mouse.load(); // the cursor that a mod's script put
			#if IMGUI_ENABLED
			var imgui = lime.tools.imgui.ImGuiHandler.instance;
			if(imgui.parent != null) imgui.parent.removeChild(imgui);
			#end
		});

		for (field in ['defaultTransIn', 'defaultTransOut', 'skipNextTransIn', 'skipNextTransOut'])
			keepField(FlxTransitionableState, field);
		for (field in ['autoPause', 'enableAntialiasing', 'fixedTimestep', 'timeScale', 'animationTimeScale', 'maxElapsed'])
			keepField(FlxG, field);
		for (field in ['volume', 'muted', 'volumeUpKeys', 'volumeDownKeys', 'muteKeys', 'soundTrayEnabled', 'keysAllowed', 'applySoundCurve', 'reverseSoundCurve'])
			keepField(FlxG.sound, field);
		keepField(FlxG.sound.defaultMusicGroup, 'volume');
		keepField(FlxG.sound.defaultSoundGroup, 'volume');
		keepField(FlxG.mouse, 'useSystemCursor');
		keepField(FlxG.mouse, 'visible');
		keepField(FlxG.keys, 'preventDefaultKeys', true);
		keepField(FlxG.keys, 'enabled');
		keepField(FlxG.mouse, 'enabled');
		keepField(FlxG.stage, 'quality');
		keepField(Main.fpsVar, 'visible');
		keepField(FlxG.stage, 'color');
		keepField(flixel.FlxSprite, 'defaultAntialiasing');
		keepField(flixel.FlxObject, 'defaultPixelPerfectPosition');
		keepField(flixel.FlxCamera, 'defaultZoom');
		keepField(flixel.system.FlxAssets, 'FONT_DEFAULT');
		keepField(flixel.sound.FlxSound, 'defaultTimeScaledPitch');
		keepField(flixel.sound.FlxSoundData, 'allowStreaming');
		keepField(flixel.addons.effects.FlxTrail, 'defaultDelayBackwardCompatibility');
		keepField(FlxG.game, 'focusLostFramerate');
		keepField(haxe.Log, 'trace');

		var scaleMode = FlxG.scaleMode;
		undo.push(() -> FlxG.scaleMode = scaleMode);
		var width:Int = FlxG.initialWidth;
		var height:Int = FlxG.initialHeight;
		undo.push(() ->
		{
			funkin.backend.utils.WindowUtils.setResolution(width, height);
		});

		// each of the two can't be lower than the other, so the order depends
		var update:Int = FlxG.updateFramerate;
		var draw:Int = FlxG.drawFramerate;
		undo.push(() ->
		{
			if(draw > FlxG.drawFramerate)
			{
				FlxG.updateFramerate = update;
				FlxG.drawFramerate = draw;
			}
			else
			{
				FlxG.drawFramerate = draw;
				FlxG.updateFramerate = update;
			}
		});

		var plugins:Array<flixel.FlxBasic> = FlxG.plugins.list.copy();
		undo.push(() -> for (plugin in FlxG.plugins.list.copy()) if(!plugins.contains(plugin)) FlxG.plugins.remove(plugin));

		// videos that a mod's script took out of its state without destroying them, which would play on
		var children = [for (i in 0...FlxG.game.numChildren) FlxG.game.getChildAt(i)];
		undo.push(() ->
		{
			for (child in [for (i in 0...FlxG.game.numChildren) FlxG.game.getChildAt(i)])
			{
				if(children.contains(child) || child is objects.AchievementPopup) continue;
				#if hxvlc
				if(child is hxvlc.openfl.Video)
					try (cast child:hxvlc.openfl.Video).dispose() catch(e:haxe.Exception) trace('A Codename video: ${e.message}');
				#end
				FlxG.game.removeChild(child);
			}
		});

		// not registerLibrary(), that unloads the one that was there
		var library = lime.utils.Assets.libraries.get('default');
		var cache = openfl.Assets.cache;
		undo.push(() ->
		{
			lime.utils.Assets.libraries.set('default', library);
			openfl.Assets.cache = cache;
			flixel.system.frontEnds.LogFrontEnd.onLogs = null;

			var fps = funkin.backend.system.Main.framerateSprite;
			if(fps != null && fps.parent != null) fps.parent.removeChild(fps);
		});

		// everything that was listened to: whatever either Codename or a mod's script adds goes away again. Last here, so that it's
		// undone first: what the others change doesn't call a mod's scripts any more
		for (signal in signals()) keepField(signal, 'handlers', true);

		var events:Array<Dynamic> = [window.onClose, window.onFocusIn, window.onFocusOut, window.onResize, window.onMove, window.onKeyDown, window.onKeyUp,
			window.onMouseMove, window.onMouseDown, window.onMouseUp, window.onMouseWheel, window.onTextInput, window.onDropFile, window.onFullscreen];
		for (event in events)
			for (field in EVENT_FIELDS)
				keepField(event, field, true);
	}

	static function keepField(object:Dynamic, field:String, copy:Bool = false)
	{
		var value:Dynamic = Reflect.getProperty(object, field);
		if(copy && value != null) value = value.copy();
		undo.push(() -> Reflect.setProperty(object, field, value));
	}

	/** Psych's settings count for both engines, where both have them. **/
	static function syncSettings()
	{
		var data = ClientPrefs.data;
		Options.downscroll = data.downScroll;
		Options.ghostTapping = data.ghostTapping;
		Options.flashingMenu = data.flashing;
		Options.camZoomOnBeat = data.camZooms;
		Options.fpsCounter = data.showFPS;
		Options.autoPause = data.autoPause;
		Options.splashesEnabled = data.splashAlpha > 0;
		Options.songOffset = data.noteOffset;
		Options.framerate = data.framerate;
		Options.framePacerMode = 0; // not the display's rate instead of that one
		Options.quality = 2; // lets the next three be what they are
		Options.antialiasing = data.antialiasing;
		Options.lowMemoryMode = data.lowQuality;
		Options.gameplayShaders = data.shaders;
		Options.devMode = false; // its console and editors (but the chart editor)
		Options.charterAutoSavesSeparateFolder = true; // it writes over the mod's chart every 5 minutes otherwise

		var volume:Float = FlxG.sound.volume;
		for (keys in [['note_left', 'NOTE_LEFT'], ['note_down', 'NOTE_DOWN'], ['note_up', 'NOTE_UP'], ['note_right', 'NOTE_RIGHT'],
			['ui_left', 'LEFT'], ['ui_down', 'DOWN'], ['ui_up', 'UP'], ['ui_right', 'RIGHT'], ['accept', 'ACCEPT'], ['back', 'BACK'], ['pause', 'PAUSE'],
			['reset', 'RESET'], ['volume_up', 'VOLUME_UP'], ['volume_down', 'VOLUME_DOWN'], ['volume_mute', 'VOLUME_MUTE']])
		{
			var bound:Array<FlxKey> = ClientPrefs.keyBinds.get(keys[0]);
			for (player in 0...2)
			{
				var key:Null<FlxKey> = bound == null ? null : bound[player];
				Reflect.setProperty(Options, 'P${player + 1}_${keys[1]}', key == null || key == NONE ? [] : [key]);
			}
		}
		Options.applySettings();
		Options.volume = FlxG.sound.volume = volume;
		funkin.backend.system.framerate.Framerate.debugMode = data.showFPS ? 1 : 0;
	}
}

/** In between the two engines, with nothing of either on screen. **/
class CodenameSwitchState extends FlxState
{
	var mod:Null<String>;
	var next:FlxState;

	public function new(mod:Null<String>)
	{
		super();
		this.mod = mod;
	}

	override function create()
	{
		super.create();
		if(mod == null)
		{
			next = CodenameRuntime.leave();
			return;
		}

		try
		{
			CodenameRuntime.enter(mod);
			next = new MainState();
		}
		catch(e:haxe.Exception)
		{
			trace(e.details());
			next = CodenameRuntime.leave();
			CodenameRuntime.showError(e.message, 'Cannot start $mod');
		}
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		FlxG.switchState(next);
	}
}
#end
