package funkin.backend.system;

import flixel.addons.transition.FlxTransitionSprite.GraphicTransTileDiamond;
import flixel.addons.transition.FlxTransitionableState;
import flixel.addons.transition.TransitionData;
import flixel.graphics.FlxGraphic;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import funkin.backend.system.FakeCamera;
import funkin.backend.system.FakeCamera.FakeCallCamera;
import flixel.system.ui.FlxSoundTray;
import funkin.backend.assets.AssetSource;
import funkin.backend.assets.AssetsLibraryList;
import funkin.backend.assets.ModsFolder;
import funkin.backend.system.console.ConsoleUI;
import funkin.backend.system.framerate.Framerate;
import funkin.backend.system.framerate.SystemInfo;
import funkin.backend.system.modules.*;
import funkin.backend.utils.ThreadUtil;
import funkin.editors.SaveWarning;
import funkin.options.PlayerSettings;
import openfl.Assets;
import openfl.Lib;
import openfl.display.Sprite;
import openfl.text.TextFormat;
import openfl.utils.AssetLibrary;
import sys.FileSystem;
import sys.io.File;
#if android
import extension.androidtools.content.Context;
import extension.androidtools.os.Build;
#end

#if IMGUI_ENABLED
import lime.tools.imgui.ImGuiFlags;
import lime.tools.imgui.ImGuiTypes;
#end

/**
 * Codename's Main, without the application: that is Psych's Main, and `backend.CodenameRuntime` is what calls this.
 */
class Main
{
	public static var instance(get, never):Sprite;

	public static var forceGPUOnlyBitmapsOff:Bool = false;
	public static var noTerminalColor:Bool = false;
	public static var verbose:Bool = false;
	public static var scaleMode:FunkinRatioScaleMode;
	#if !mobile
	public static var framerateSprite:Framerate;
	#end

	public static var game(get, never):flixel.FlxGame;

	/**
	 * The time since the game was focused last time in seconds.
	 */
	public static var timeSinceFocus(get, never):Float;
	public static var time(get, never):Int;

	@:dox(hide)
	public static var audioDisconnected:Bool = false;

	public static var changeID:Int = 0;
	public static var pathBack = "";
	public static var startedFromSource:Bool = false;

	// DEPRECATED
	@:dox(hide) public static function execAsync(func:Void->Void) ThreadUtil.execAsync(func);

	/**
	 * Sets Codename up, every time the game switches over to it. What it changes about the game, CodenameRuntime puts back.
	 */
	public static function loadGameSettings(mod:String) {
		Logs.init();
		if (FakeCamera.instance == null) {
			FakeCamera.instance = new FakeCamera();
			FakeCallCamera.instance = new FakeCallCamera();
			initImGui();
			ConsoleUI.init();
			framerateSprite = new Framerate();
			SystemInfo.init();
		}
		#if IMGUI_ENABLED instance.addChild(ImGuiHandler.instance); #end

		WindowUtils.init();
		SaveWarning.init();
		MemoryUtil.init();
		FunkinCache.init();
		Paths.assetsTree = new AssetsLibraryList();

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

		game.focusLostFramerate = 30;
		FlxG.fixedTimestep = false;
		FlxG.scaleMode = scaleMode = new FunkinRatioScaleMode();
		FlxG.sound.applySoundCurve = applySoundCurve;
		FlxG.sound.reverseSoundCurve = reverseSoundCurve;

		Conductor.init();
		EventManager.init();
		FlxG.signals.focusGained.add(onFocus);
		FlxG.signals.preStateSwitch.add(onStateSwitch);
		FlxG.signals.postStateSwitch.add(onStateSwitchPost);
		FlxG.signals.postUpdate.add(onUpdate);

		FlxG.mouse.useSystemCursor = true;
		ModsFolder.init();
		Options.lastLoadedMod = ModsFolder.currentModFolder = mod;

		initTransition();
	}

	public static function applySoundCurve(volume:Float) {
		return Flags.USE_SOUND_VOLUME_CURVE ? Math.pow(volume, 1.75) : volume;
	}

	public static function reverseSoundCurve(curvedVolume:Float) {
		return Flags.USE_SOUND_VOLUME_CURVE ? Math.pow(curvedVolume, 0.5714285714285714) : curvedVolume;
	}

	static var persistShaderKeys:Map<String, Bool>;

	public static function refreshShaders() @:privateAccess {
		if (persistShaderKeys == null) {
			persistShaderKeys = [for (k in Lib.current.stage.context3D.__programs.keys()) k => true];
		}
		else {
			for (key => program in Lib.current.stage.context3D.__programs) {
				if (persistShaderKeys.get(key) || Type.resolveClass(key) != null) continue;

				program.dispose();
				Lib.current.stage.context3D.__programs.remove(key);
			}
		}
	}

	public static function refreshAssets() @:privateAccess {
		FunkinCache.instance.clearSecondLayer();

		refreshShaders();
	}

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
	public static function onUpdate() {
		#if IMGUI_ENABLED
		if ((ImGuiIO.configFlags & ImGuiConfigFlags.ViewportsEnable) != 0)
		{
			if (ImGui.isAnyWindowMultiViewport()) {
				if (!imGuiActiveLastFrame) {
					imGuiActiveLastFrame = true;
					FlxG.autoPause = false;
					FlxG.game.focusLostFramerate = FlxG.drawFramerate;
				}
			} else {
				if (imGuiActiveLastFrame) {
					imGuiActiveLastFrame = false;
					FlxG.autoPause = Options.autoPause;
					FlxG.game.focusLostFramerate = 30;
				}
			}
		}
		#end

		if (PlayerSettings.solo.controls.FPS_COUNTER && Options.fpsCounter)
			Framerate.debugMode = (Framerate.debugMode + 1) % 3;
	}

	private static function onStateSwitchPost() {
		// manual asset clearing since base openfl one does'nt clear lime one
		// does'nt clear bitmaps since flixel fork does it auto

		MemoryUtil.clearMajor();
	}

	private static function get_instance():Sprite
		return cast FlxG.game.parent;

	private static function get_game():flixel.FlxGame
		return FlxG.game;

	private static function get_time():Int
		return Std.int(Lib.getTimer());

	private static var _tickFocused:Float = 0;
	public static function get_timeSinceFocus():Float {
		return (FlxG.game.ticks - _tickFocused) / 1000;
	}

	#if IMGUI_ENABLED
	private static var imGuiActiveLastFrame:Bool = true;
	#end
	private static function initImGui() {
		#if IMGUI_ENABLED
		//codename styled
		var vcrFont = ImGuiIO.fonts.addFontFromFileTTF("assets/codename/fonts/vcr.ttf");
		ImGuiIO.fontDefault = vcrFont;
		var style = ImGui.getStyle();
		style.windowBorderSize = 2;
		style.childBorderSize = 2;
		style.popupBorderSize = 2;
		style.frameBorderSize = 2;
		style.windowRounding = 6;
		style.childRounding = 6;
		style.popupRounding = 6;
		style.frameRounding = 6;
		style.scrollbarRounding = 6;
		style.grabRounding = 6;
		style.setColor(ImGuiCol.WindowBg,               new ImVec4(0.11, 0.00, 0.16, 0.8));
		style.setColor(ImGuiCol.Border,                 new ImVec4(0.59, 0.59, 0.59, 0.50));
		style.setColor(ImGuiCol.FrameBg,                new ImVec4(0.13, 0.00, 0.19, 0.54));
		style.setColor(ImGuiCol.FrameBgHovered,         new ImVec4(0.33, 0.15, 0.42, 0.40));
		style.setColor(ImGuiCol.FrameBgActive,          new ImVec4(0.33, 0.15, 0.42, 0.67));
		style.setColor(ImGuiCol.TitleBg,                new ImVec4(0.38, 0.36, 0.40, 0.32));
		style.setColor(ImGuiCol.TitleBgActive,          new ImVec4(0.38, 0.36, 0.40, 0.72));
		style.setColor(ImGuiCol.CheckMark,              new ImVec4(0.80, 0.60, 1.00, 1.00));
		style.setColor(ImGuiCol.SliderGrab,             new ImVec4(0.33, 0.30, 0.35, 1.00));
		style.setColor(ImGuiCol.SliderGrabActive,       new ImVec4(0.80, 0.60, 1.00, 1.00));
		style.setColor(ImGuiCol.Button,                 new ImVec4(0.14, 0.13, 0.13, 0.99));
		style.setColor(ImGuiCol.ButtonHovered,          new ImVec4(0.39, 0.00, 0.59, 1.00));
		style.setColor(ImGuiCol.ButtonActive,           new ImVec4(0.76, 0.00, 1.00, 1.00));
		style.setColor(ImGuiCol.Header,                 new ImVec4(0.15, 0.13, 0.13, 0.8));
		style.setColor(ImGuiCol.HeaderHovered,          new ImVec4(0.39, 0.00, 0.59, 0.80));
		style.setColor(ImGuiCol.HeaderActive,           new ImVec4(0.76, 0.00, 1.00, 1.00));
		style.setColor(ImGuiCol.SeparatorHovered,       new ImVec4(0.39, 0.00, 0.59, 0.78));
		style.setColor(ImGuiCol.SeparatorActive,        new ImVec4(0.76, 0.00, 1.00, 1.00));
		style.setColor(ImGuiCol.ResizeGrip,             new ImVec4(0.15, 0.13, 0.13, 0.20));
		style.setColor(ImGuiCol.ResizeGripHovered,      new ImVec4(0.39, 0.00, 0.59, 0.67));
		style.setColor(ImGuiCol.ResizeGripActive,       new ImVec4(0.76, 0.00, 1.00, 0.95));
		style.setColor(ImGuiCol.InputTextCursor,        new ImVec4(0.68, 0.13, 0.96, 1.00));
		style.setColor(ImGuiCol.TabHovered,             new ImVec4(0.39, 0.00, 0.59, 0.80));
		style.setColor(ImGuiCol.Tab,                    new ImVec4(0.21, 0.19, 0.19, 0.86));
		style.setColor(ImGuiCol.TabSelected,            new ImVec4(0.76, 0.00, 1.00, 1.00));
		style.setColor(ImGuiCol.TabSelectedOverline,    new ImVec4(0.76, 0.00, 1.00, 1.00));
		style.setColor(ImGuiCol.TabDimmed,              new ImVec4(0.36, 0.18, 0.41, 1.00));
		style.setColor(ImGuiCol.TabDimmedSelected,      new ImVec4(0.46, 0.21, 0.54, 1.00));
		style.setColor(ImGuiCol.DockingPreview,         new ImVec4(0.56, 0.11, 0.71, 1.00));

		ImGuiHandler.instance.addCallback(function() {
			var ui = ConsoleUI.instance;
			if (ui == null || !ui.uiVisible) return;
			ImGui.dockSpaceOverViewport(0, null, ImGuiDockNodeFlags.PassthruCentralNode);
		});
		#end
	}
}
