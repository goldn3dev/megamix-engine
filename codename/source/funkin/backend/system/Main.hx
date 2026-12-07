package funkin.backend.system;

import flixel.addons.transition.FlxTransitionSprite.GraphicTransTileDiamond;
import flixel.addons.transition.FlxTransitionableState;
import flixel.addons.transition.TransitionData;
import flixel.graphics.FlxGraphic;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import funkin.backend.assets.AssetsLibraryList;
import funkin.backend.assets.ModsFolder;
import funkin.backend.system.framerate.SystemInfo;
import funkin.backend.system.modules.*;
import funkin.editors.SaveWarning;
import openfl.Assets;
import openfl.Lib;
import openfl.display.Sprite;
import openfl.utils.AssetLibrary;

#if ALLOW_MULTITHREADING
import sys.thread.Thread;
#end

/**
 * Codename's Main, without the application: that is Psych's Main, and `backend.CodenameRuntime` is what calls this.
 */
class Main
{
	public static var instance(get, never):Sprite;

	public static var forceGPUOnlyBitmapsOff:Bool = true; // needs Codename's fork of openfl
	public static var noTerminalColor:Bool = false;
	public static var verbose:Bool = false;

	public static var scaleMode:FunkinRatioScaleMode;
	public static var framerateSprite:funkin.backend.system.framerate.Framerate;

	public static var game(get, never):flixel.FlxGame;

	/**
	 * The time since the game was focused last time in seconds.
	 */
	public static var timeSinceFocus(get, never):Float;
	public static var time(get, never):Int;

	#if ALLOW_MULTITHREADING
	public static var gameThreads:Array<Thread> = [];
	#end

	@:dox(hide) public static var audioDisconnected:Bool = false;
	public static var changeID:Int = 0;
	public static var pathBack = "";
	public static var startedFromSource:Bool = false;
	public static var noCwdFix:Bool = true;

	private static var __threadCycle:Int = 0;
	public static function execAsync(func:Void->Void) {
		#if ALLOW_MULTITHREADING
		var thread = gameThreads[(__threadCycle++) % gameThreads.length];
		thread.events.run(func);
		#else
		func();
		#end
	}

	/**
	 * Sets Codename up, every time the game switches over to it. What it changes about the game, CodenameRuntime puts back.
	 */
	public static function loadGameSettings(mod:String) {
		WindowUtils.init();
		SaveWarning.init();
		MemoryUtil.init();
		#if ALLOW_MULTITHREADING
		if (gameThreads.length == 0)
			for(i in 0...4)
				gameThreads.push(Thread.createWithEventLoop(function() {Thread.current().events.promise();}));
		#end
		FunkinCache.init();
		Paths.assetsTree = new AssetsLibraryList();

		ShaderResizeFix.init();
		Logs.init();
		Paths.init();

		hscript.Interp.importRedirects = funkin.backend.scripting.Script.getDefaultImportRedirects();

		ModsFolder.onModSwitch.removeAll();
		#if GLOBAL_SCRIPT
		funkin.backend.scripting.GlobalScript.init();
		#end

		var lib = new AssetLibrary();
		@:privateAccess
		lib.__proxy = Paths.assetsTree;
		Assets.registerLibrary('default', lib);

		funkin.options.PlayerSettings.init();
		Options.load();

		FlxG.scaleMode = scaleMode = new FunkinRatioScaleMode();

		Conductor.init();
		EventManager.init();
		FlxG.signals.focusGained.add(onFocus);
		FlxG.signals.preStateSwitch.add(onStateSwitch);
		FlxG.signals.postStateSwitch.add(onStateSwitchPost);

		if (framerateSprite == null) {
			framerateSprite = new funkin.backend.system.framerate.Framerate();
			SystemInfo.init();
		}

		ModsFolder.init();
		Options.lastLoadedMod = ModsFolder.currentModFolder = mod;

		initTransition();
	}

	public static function refreshAssets()
		FunkinCache.instance.clearSecondLayer();

	public static function initTransition() {
		var diamond:FlxGraphic = FlxGraphic.fromClass(GraphicTransTileDiamond);
		diamond.persist = true;
		diamond.destroyOnNoUse = false;

		FlxTransitionableState.defaultTransIn = new TransitionData(FADE, 0xFF000000, 1, new FlxPoint(0, -1), {asset: diamond, width: 32, height: 32},
			new FlxRect(-200, -200, FlxG.width * 1.4, FlxG.height * 1.4));
		FlxTransitionableState.defaultTransOut = new TransitionData(FADE, 0xFF000000, 0.7, new FlxPoint(0, 1),
			{asset: diamond, width: 32, height: 32}, new FlxRect(-200, -200, FlxG.width * 1.4, FlxG.height * 1.4));
	}

	public static function onFocus() {
		_tickFocused = FlxG.game.ticks;
	}

	private static function onStateSwitch() {
		scaleMode.resetSize();
	}

	private static function onStateSwitchPost() {
		MemoryUtil.clearMajor();
	}

	private static function get_instance():Sprite
		return cast FlxG.game.parent;

	private static function get_game():flixel.FlxGame
		return FlxG.game;

	private static function get_time():Int
		return Lib.getTimer();

	private static var _tickFocused:Float = 0;
	public static function get_timeSinceFocus():Float {
		return (FlxG.game.ticks - _tickFocused) / 1000;
	}
}
