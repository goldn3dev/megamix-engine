package;

#if android
import android.content.Context;
#end

import debug.FPSCounter;

import flixel.graphics.FlxGraphic;
import flixel.FlxGame;
import flixel.FlxState;
import haxe.io.Path;
import openfl.Assets;
import openfl.Lib;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.display.StageScaleMode;
import lime.app.Application;
import states.TitleState;

#if HSCRIPT_ALLOWED
import crowplexus.iris.Iris;
import psychlua.HScript.HScriptInfos;
#end

#if (linux || mac)
import lime.graphics.Image;
#end

#if desktop
import backend.ALSoftConfig; // Just to make sure DCE doesn't remove this, since it's not directly referenced anywhere else.
#end

//crash handler stuff
#if CRASH_HANDLER
import openfl.events.UncaughtErrorEvent;
import haxe.CallStack;
import haxe.io.Path;
#end

import backend.Highscore;

// NATIVE API STUFF, YOU CAN IGNORE THIS AND SCROLL //
#if (linux && !debug)
@:cppInclude('./external/gamemode_client.h')
@:cppFileCode('#define GAMEMODE_AUTO')
#end

// // // // // // // // //
class Main extends Sprite
{
	public static final game = {
		width: 1280, // WINDOW width
		height: 720, // WINDOW height
		initialState: TitleState, // initial game state
		framerate: 60, // default framerate
		skipSplash: true, // if the default flixel splash screen should be skipped
		startFullscreen: false // if the game should start at fullscreen mode
	};

	public static var fpsVar:FPSCounter;

	// You can pretty much ignore everything from here on - your code should go in your states.

	public static function main():Void
	{
		Lib.current.addChild(new Main());
		#if mobile mobile.TouchControls.init(); #end // on-screen buttons, above the game
	}

	public function new()
	{
		super();
		#if CRASH_HANDLER // first, so an error while starting up is caught too
		Lib.current.loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onCrash);
		#end

		#if (cpp && windows)
		backend.Native.allowSeeThrough();
		backend.Native.fixScaling();
		#end

		// Credits to MAJigsaw77 (he's the og author for this code)
		#if android
		Sys.setCwd(Path.addTrailingSlash(Context.getExternalFilesDir()));
		#elseif ios
		backend.IOSFiles.init();
		#elseif mac
		if(!backend.MegaUpdater.writable())
		{
			// macOS runs a downloaded app that wasn't moved from a read-only copy (App Translocation): saving anything fails
			#if SMOKE_TEST Sys.println('READ-ONLY, would alert'); #else // hidden test runs must not show a dialog
			Application.current.window.alert('MegaMix can\'t save files where it is running from.\n\nMove MegaMixEngine.app out of the folder it was unzipped in (for example into Applications, or onto the Desktop) with Finder, then open it again.', 'MegaMix'); #end
			Sys.exit(0);
		}
		backend.MegaUpdater.modsOutside(); // before anything reads the mods
		#end
		#if VIDEOS_ALLOWED
		hxvlc.util.Handle.init(['--file-caching=60', '--avcodec-threads=1']); // more threads hold frames back for longer than that, and late ones are dropped: half of a 15 fps video's
		#end

		#if LUA_ALLOWED
		Mods.pushGlobalMods();
		#end
		Mods.loadTopMod();
		#if sys
		if(!backend.BotPlayer.on)
		{
			backend.LanFiles.restore(); // files another game sent in a LAN match that didn't end (a crash): before the fixes look at the mods
			backend.MegaUpdater.fixMods();
		}
		#end

		// on iOS the app may only write inside its own folders, so the save sits in Application Support
		backend.SaveFile.init(Path.normalize(#if ios lime.system.System.applicationStorageDirectory #else '${lime.system.System.applicationStorageDirectory}/../../../${CoolUtil.getSavePath()}' #end));
		FlxG.save.bind('funkin', CoolUtil.getSavePath());
		backend.BotPlayer.start();
		Highscore.load();

		#if HSCRIPT_ALLOWED
		Iris.warn = function(x, ?pos:haxe.PosInfos) {
			Iris.logLevel(WARN, x, pos);
			var newPos:HScriptInfos = cast pos;
			if (newPos.showLine == null) newPos.showLine = true;
			var msgInfo:String = (newPos.funcName != null ? '(${newPos.funcName}) - ' : '')  + '${newPos.fileName}:';
			#if LUA_ALLOWED
			if (newPos.isLua == true) {
				msgInfo += 'HScript:';
				newPos.showLine = false;
			}
			#end
			if (newPos.showLine == true) {
				msgInfo += '${newPos.lineNumber}:';
			}
			msgInfo += ' $x';
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug('WARNING: $msgInfo', FlxColor.YELLOW);
		}
		Iris.error = function(x, ?pos:haxe.PosInfos) {
			Iris.logLevel(ERROR, x, pos);
			var newPos:HScriptInfos = cast pos;
			if (newPos.showLine == null) newPos.showLine = true;
			var msgInfo:String = (newPos.funcName != null ? '(${newPos.funcName}) - ' : '')  + '${newPos.fileName}:';
			#if LUA_ALLOWED
			if (newPos.isLua == true) {
				msgInfo += 'HScript:';
				newPos.showLine = false;
			}
			#end
			if (newPos.showLine == true) {
				msgInfo += '${newPos.lineNumber}:';
			}
			msgInfo += ' $x';
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug('ERROR: $msgInfo', FlxColor.RED);
		}
		Iris.fatal = function(x, ?pos:haxe.PosInfos) {
			Iris.logLevel(FATAL, x, pos);
			var newPos:HScriptInfos = cast pos;
			if (newPos.showLine == null) newPos.showLine = true;
			var msgInfo:String = (newPos.funcName != null ? '(${newPos.funcName}) - ' : '')  + '${newPos.fileName}:';
			#if LUA_ALLOWED
			if (newPos.isLua == true) {
				msgInfo += 'HScript:';
				newPos.showLine = false;
			}
			#end
			if (newPos.showLine == true) {
				msgInfo += '${newPos.lineNumber}:';
			}
			msgInfo += ' $x';
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug('FATAL: $msgInfo', 0xFFBB0000);
		}
		#end

		#if LUA_ALLOWED Lua.set_callbacks_function(cpp.Callable.fromStaticFunction(psychlua.CallbackHandler.call)); #end
		#if SMOKE_TEST
		debug.SmokeTest.installFromArgs();
		#end
		Controls.instance = new Controls();
		ClientPrefs.loadDefaultKeys();
		#if ACHIEVEMENTS_ALLOWED Achievements.load(); #end
		var flxGame:FlxGame = new FlxGame(game.width, game.height, game.initialState, game.framerate, game.framerate, game.skipSplash, game.startFullscreen);
		// as in flixel 5; Codename turns these on and off by what its mod is made for
		flixel.sound.FlxSound.defaultTimeScaledPitch = false;
		flixel.addons.effects.FlxTrail.defaultDelayBackwardCompatibility = true;
		FlxG.sound.applySoundCurve = FlxG.sound.reverseSoundCurve = volume -> volume;
		addChild(flxGame);
		#if MODS_ALLOWED states.ModInstallState.listen(); #end
		#if SMOKE_TEST debug.SmokeTest.start(); #end
		#if RUNTIME_LOG debug.RuntimeLog.start(); #end

		#if !mobile
		fpsVar = new FPSCounter(10, 3, 0xFFFFFF);
		addChild(fpsVar);
		Lib.current.stage.align = "tl";
		Lib.current.stage.scaleMode = StageScaleMode.NO_SCALE;
		if(fpsVar != null) {
			fpsVar.visible = ClientPrefs.data.showFPS;
		}
		#end

		#if (linux || mac) // fix the app icon not showing up on the Linux Panel / Mac Dock
		var icon = Image.fromFile("icon.png");
		Lib.current.stage.window.setIcon(icon);
		#end

		#if html5
		FlxG.autoPause = false;
		FlxG.mouse.visible = false;
		#end

		Lib.application.window.framePacerMode = OFF; // the framerate setting alone decides
		FlxG.fixedTimestep = false;
		FlxG.game.focusLostFramerate = 60;
		FlxG.keys.preventDefaultKeys = [TAB];
		
		#if DISCORD_ALLOWED
		DiscordClient.prepare();
		#end

		// shader coords fix
		if(!backend.BotPlayer.on) backend.FreezeLog.start();

		FlxG.signals.gameResized.add(function (w, h) {
		     if (FlxG.cameras != null) {
			   for (cam in FlxG.cameras.list) {
				if (cam != null && cam.filters != null)
					resetSpriteCache(cam.flashSprite);
			   }
			}

			if (FlxG.game != null)
			resetSpriteCache(FlxG.game);
		});

		#if desktop
		var window = Application.current.window;
		// A song that resizes the window breaks if the player then changes it
		lime.ui.Window.onResizing = function()
		{
			var psych:Bool = FlxG.state is PlayState;
			if(backend.Native.sizeLocked || !(psych #if CODENAME_ALLOWED || FlxG.state is funkin.game.PlayState #end)) return;
			if(window.fullscreen) window.fullscreen = false;
			if(window.maximized) window.maximized = false;
			if(psych) @:privateAccess PlayState.windowResized = true;
			backend.Native.lockSize(true);
		};
		window.onKeyDown.add((key, modifier) -> if(backend.Native.sizeLocked && key == RETURN && modifier.altKey) window.onKeyDown.cancel(), false, 1000);

		#if lime_openal
		// No OpenAL calls when quitting: the process ending frees the device. lime's ALC wrappers live in a table the GC can leave
		// pointing at freed objects (lime_alc_create_context even files the context under the device's key), so asking it for the
		// current context and destroying it crashed some Mac quits after playing a while, and lime's own AudioManager.shutdown
		// crashed every one. Its shutdown does nothing without a context
		Application.current.onExit.add(function(_) if(!Application.current.onExit.canceled) lime.media.AudioManager.context = null, false, -999);
		#end
		#if sys Application.current.onExit.add(_ -> backend.MegaUpdater.stopDownloads()); #end
		#if mac FlxG.signals.preUpdate.add(backend.Native.macUpdate); #end

		// And what songs did to the window is undone after them. This is once the last state is gone, so a new song's scripts come later
		var title:String = window.title;
		FlxG.signals.preStateCreate.add(function(_)
		{
			backend.Native.lockSize(false);
			#if CODENAME_ALLOWED if(backend.CodenameRuntime.mod != null) return; #end // names the window itself until it's closed
			window.title = title;
			backend.Native.resetIcon();
		});
		#end
	}

	static function resetSpriteCache(sprite:Sprite):Void {
		@:privateAccess {
		        sprite.__cacheBitmap = null;
			sprite.__cacheBitmapData = null;
		}
	}

	// Code was entirely made by sqirra-rng for their fnf engine named "Izzy Engine", big props to them!!!
	// very cool person for real they don't get enough credit for their work
	#if CRASH_HANDLER
	function onCrash(e:UncaughtErrorEvent):Void
	{
		var errMsg:String = "";
		var path:String;
		var callStack:Array<StackItem> = CallStack.exceptionStack(true);
		var dateNow:String = Date.now().toString();

		dateNow = dateNow.replace(" ", "_");
		dateNow = dateNow.replace(":", "'");

		path = "./crash/" + "PsychEngine_" + dateNow + ".txt";

		for (stackItem in callStack)
		{
			switch (stackItem)
			{
				case FilePos(s, file, line, column):
					errMsg += file + " (line " + line + ")\n";
				default:
					Sys.println(stackItem);
			}
		}

		errMsg += "\nUncaught Error: " + e.error;
		#if CODENAME_ALLOWED if(backend.CodenameRuntime.mod != null) errMsg += "
Playing the Codename Engine mod: " + backend.CodenameRuntime.mod; #end
		// remove if you're modding and want the crash log message to contain the link
		// please remember to actually modify the link for the github page to report the issues to.
		#if officialBuild
		errMsg += "\nPlease report this error to the GitHub page: https://github.com/ShadowMario/FNF-PsychEngine";
		#end
		errMsg += "\n\n> Crash Handler written by: sqirra-rng";

		Sys.println(errMsg);
		try // a read-only folder must not stop the alert below
		{
			if (!FileSystem.exists("./crash/"))
				FileSystem.createDirectory("./crash/");
			File.saveContent(path, errMsg + "\n");
			Sys.println("Crash dump saved in " + Path.normalize(path));
		}
		catch(_:Dynamic) {}

		#if SMOKE_TEST debug.SmokeTest.crashed(errMsg); #end
		Application.current.window.alert(errMsg, "Error!");
		#if DISCORD_ALLOWED
		DiscordClient.shutdown();
		#end
		Sys.exit(1);
	}
	#end
}
