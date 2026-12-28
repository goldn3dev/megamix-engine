package states;

import backend.Highscore;
import backend.StageData;
import backend.WeekData;
import backend.Song;
import backend.Rating;

import flixel.FlxBasic;
import flixel.FlxObject;
import flixel.FlxSubState;
import flixel.util.FlxSort;
import flixel.util.FlxStringUtil;
import flixel.util.FlxSave;
import flixel.input.keyboard.FlxKey;
import flixel.animation.FlxAnimationController;
import lime.utils.Assets;
import openfl.utils.Assets as OpenFlAssets;
import openfl.events.KeyboardEvent;
import haxe.Json;

import cutscenes.DialogueBoxPsych;

import states.StoryMenuState;
import states.FreeplayState;
import states.editors.ChartingState;
import states.editors.CharacterEditorState;

import substates.PauseSubState;
import substates.GameOverSubstate;

#if !flash
import openfl.filters.ShaderFilter;
#end

import shaders.ErrorHandledShader;

import objects.VideoSprite;
import objects.Note.EventNote;
import objects.*;
import states.stages.*;
import states.stages.objects.*;

#if LUA_ALLOWED
import psychlua.*;
#else
import psychlua.LuaUtils;
import psychlua.HScript;
#end

#if HSCRIPT_ALLOWED
import psychlua.HScript.HScriptInfos;
import crowplexus.iris.Iris;
import crowplexus.hscript.Expr.Error as IrisError;
import crowplexus.hscript.Printer;
#end

/**
 * This is where all the Gameplay stuff happens and is managed
 *
 * here's some useful tips if you are making a mod in source:
 *
 * If you want to add your stage to the game, copy states/stages/Template.hx,
 * and put your stage code there, then, on PlayState, search for
 * "switch (curStage)", and add your stage to that list.
 *
 * If you want to code Events, you can either code it on a Stage file or on PlayState, if you're doing the latter, search for:
 *
 * "function eventPushed" - Only called *one time* when the game loads, use it for precaching events that use the same assets, no matter the values
 * "function eventPushedUnique" - Called one time per event, use it for precaching events that uses different assets based on its values
 * "function eventEarlyTrigger" - Used for making your event start a few MILLISECONDS earlier
 * "function triggerEvent" - Called when the song hits your event's timestamp, this is probably what you were looking for
**/
class PlayState extends MusicBeatState
{
	public static var STRUM_X = 42;
	public static var STRUM_X_MIDDLESCROLL = -278;

	public static var ratingStuff:Array<Dynamic> = [
		['You Suck!', 0.2], //From 0% to 19%
		['Shit', 0.4], //From 20% to 39%
		['Bad', 0.5], //From 40% to 49%
		['Bruh', 0.6], //From 50% to 59%
		['Meh', 0.69], //From 60% to 68%
		['Nice', 0.7], //69%
		['Good', 0.8], //From 70% to 79%
		['Great', 0.9], //From 80% to 89%
		['Sick!', 1], //From 90% to 99%
		['Perfect!!', 1] //The value on this one isn't used actually, since Perfect is always "1"
	];

	//event variables
	private var isCameraOnForcedPos:Bool = false;

	public var boyfriendMap:Map<String, Character> = new Map<String, Character>();
	public var dadMap:Map<String, Character> = new Map<String, Character>();
	public var gfMap:Map<String, Character> = new Map<String, Character>();

	#if HSCRIPT_ALLOWED
	public var hscriptArray:Array<HScript> = [];
	#end

	public var BF_X:Float = 770;
	public var BF_Y:Float = 100;
	public var DAD_X:Float = 100;
	public var DAD_Y:Float = 100;
	public var GF_X:Float = 400;
	public var GF_Y:Float = 130;

	public var songSpeedTween:FlxTween;
	public var songSpeed(default, set):Float = 1;
	public var songSpeedType:String = "multiplicative";
	public var noteKillOffset:Float = 350;
	public var breakTimer:backend.BreakTimer;

	public var playbackRate(default, set):Float = 1;

	public var boyfriendGroup:FlxSpriteGroup;
	public var dadGroup:FlxSpriteGroup;
	public var gfGroup:FlxSpriteGroup;
	public static var curStage:String = '';
	public static var stageUI(default, set):String = "normal";
	public static var uiPrefix:String = "";
	public static var uiPostfix:String = "";
	public static var isPixelStage(get, set):Bool;

	@:noCompletion
	static function set_stageUI(value:String):String
	{
		uiPrefix = uiPostfix = "";
		if (value != "normal")
		{
			uiPrefix = value.split("-pixel")[0].trim();
			if (value == "pixel" || value.endsWith("-pixel")) uiPostfix = "-pixel";
		}
		return stageUI = value;
	}

	@:noCompletion
	static function get_isPixelStage():Bool
		return stageUI == "pixel" || stageUI.endsWith("-pixel");

	@:noCompletion
	static function set_isPixelStage(value:Bool):Bool // Psych 0.7 scripts set it, as setPropertyFromClass('PlayState', 'isPixelStage', true)
	{
		if(value != isPixelStage) stageUI = value ? "pixel" : "normal";
		return value;
	}

	public static var SONG:SwagSong = null;
	public static var storyMode:Bool = false; // picked from Story Mode, not Freeplay or multiplayer: the game goes by this
	// What mods see: every song plays as in Story Mode, so its cutscenes and dialogue play in Freeplay and multiplayer too (not in a chart editor playtest)
	public static var isStoryMode(get, set):Bool;
	public static final cutscenesEverywhere:Bool = #if SMOKE_TEST Sys.getEnv('SMOKE_CUTSCENES') != null #else true #end; // test runs can't click through dialogue
	static function get_isStoryMode():Bool return storyMode || (cutscenesEverywhere && Std.isOfType(FlxG.state, PlayState) && !chartingMode);
	static function set_isStoryMode(v:Bool):Bool return storyMode = v;
	public static var storyWeek:Int = 0;
	public static var storyPlaylist:Array<String> = [];
	public static var storyDifficulty:Int = 1;

	public var spawnTime:Float = 2000;

	public var inst:FlxSound;
	public var vocals:FlxSound;
	public var opponentVocals:FlxSound;

	public var dad:Character = null;
	public var gf:Character = null;
	public var boyfriend:Character = null;

	public var notes:FlxTypedGroup<Note>;
	public var unspawnNotes:Array<Note> = [];
	public var eventNotes:Array<EventNote> = [];
	public var allEvents:Array<EventNote> = []; // these too once they've happened

	public var camFollow:FlxObject;
	private static var prevCamFollow:FlxObject;

	public var strumLineNotes:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var opponentStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var playerStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var grpNoteSplashes:FlxTypedGroup<NoteSplash> = new FlxTypedGroup<NoteSplash>();

	public var camZooming:Bool = false;
	public var camZoomingMult:Float = 1;
	public var camZoomingDecay:Float = 1;
	private var curSong:String = "";

	public var gfSpeed:Int = 1;
	public var health(default, set):Float = 1;
	public var combo:Int = 0;

	// Names that scripts made for older or other engines use
	public var healthBarBG:FlxSprite;
	public var timeBarBG:FlxSprite;
	public var camFollowPos:FlxObject;
	public var camOverlay:FlxCamera;
	// Cameras Vs. Rewrite's engine has: videos behind the HUD, and backgrounds behind the characters. Only songs that use them have them
	public var camVideo(get, null):FlxCamera;
	function get_camVideo():FlxCamera
	{
		if(camVideo == null)
		{
			camVideo = new FlxCamera(0, 0, camGame.width, camGame.height);
			camVideo.bgColor = FlxColor.TRANSPARENT;
			FlxG.cameras.insert(camVideo, FlxG.cameras.list.indexOf(camHUD), false);
		}
		return camVideo;
	}
	public var camFX(get, null):FlxCamera;
	function get_camFX():FlxCamera
	{
		if(camFX == null)
		{
			if(psychlua.SonicCompat.made(Paths.mods(Mods.currentModDirectory + '/'))) return camOther;
			camFX = new FlxCamera(0, 0, camGame.width, camGame.height);
			FlxG.cameras.insert(camFX, FlxG.cameras.list.indexOf(camGame), false);
			camGame.bgColor = FlxColor.TRANSPARENT;
		}
		return camFX;
	}
	public var whosTurn:String = 'dad';
	public var displayName:String;
	public var countdownDelay:Float = 0;
	public var allowedToUpdateScoreTXT:Bool = true;
	public var defaultHudZoom:Float = 1;
	public var defaultCamZoomAdd:Float = 0;
	public var foreground:FlxTypedGroup<FlxBasic> = new FlxTypedGroup<FlxBasic>();
	public var modManager:psychlua.ModCompat.ModManager = new psychlua.ModCompat.ModManager();
	public var nightmareVision:Bool = false; // the song's scripts were made for that engine
	public var beatsPerZoom:Int = 4;
	public var stage:Dynamic;
	public var modchartSprites:Map<String, Dynamic>;
	public var modchartTexts:Map<String, Dynamic>;
	public var modchartTweens:Map<String, Dynamic> = [];
	public var modchartTimers:Map<String, Dynamic> = [];
	public var modchartSounds:Map<String, Dynamic> = [];
	public var modchartSaves:Map<String, Dynamic> = [];
	public static var checkpointTime:Float = 0;

	// Vs Sonic.exe
	public var disableMobileComboOffset:Bool; // Vs Sonic sets it
	public var gameplayCam:psychlua.SonicCompat.GameplayCam;
	public var tweenCamZoom:Bool = false;
	public var canPress:Bool = true;
	public var opponentStrumOffsetY:Float = 0;
	public var closeOpponentStrumGap:Bool = false;
	public var defaultCamHUD(get, set):Float;
	function get_defaultCamHUD() return defaultHudZoom;
	function set_defaultCamHUD(value:Float) return defaultHudZoom = value;
	public static var firstPlay:Bool = true;
	public static var hasRestarted:Bool = false;
	public static var prevWindowTitle:String = "MegaMix Engine";
	public static var hitboxesHeld:Array<Bool> = [false, false, false, false];
	public static function resetSunkyHelp() {}
	public function updateStrumDefaults() {}
	public function checkSavedSongs(song:String) {}
	/** Behind everything; for "Flash" of Vs Sonic. **/
	public var camBack(get, null):FlxCamera;
	function get_camBack():FlxCamera
	{
		if(camBack == null)
		{
			camGame.bgColor.alpha = 0;
			psychlua.ModCompat.insertCamera(0, camBack = new FlxCamera(), false);
		}
		return camBack;
	}

	public function slideBlocked(char:Character, note:Note):Bool return false;
	// A part of the song that plays itself
	public var cpuAssist(default, set):Bool = false;
	var cpuBefore:Bool = false;
	function set_cpuAssist(value:Bool):Bool
	{
		if(value != cpuAssist)
		{
			if(value) cpuBefore = cpuControlled;
			cpuControlled = value || cpuBefore;
		}
		return cpuAssist = value;
	}
	// 4:3, in a window of that shape or with bars at its sides
	public static var isFixedAspectRatio(default, set):Bool = false;
	public static var isLetterboxedAspectRatio(default, set):Bool = false;
	static function set_isFixedAspectRatio(value:Bool):Bool
	{
		if(value != isFixedAspectRatio) makeNarrow(value, true);
		return isFixedAspectRatio = value;
	}
	static function set_isLetterboxedAspectRatio(value:Bool):Bool
	{
		if(value != isLetterboxedAspectRatio) makeNarrow(value, false);
		return isLetterboxedAspectRatio = value;
	}
	static function makeNarrow(narrow:Bool, resize:Bool)
	{
		if(instance == null) return;
		if(narrow)
		{
			if(resize) getCroppedScaleMode(); // out of fullscreen and maximized
			FlxG.scaleMode = new FourThreeScaleMode();
			if(resize)
			{
				FlxG.resizeWindow(960, 720);
				var window = FlxG.stage.window;
				window.move(Std.int(window.display.bounds.x + (window.display.bounds.width - 960) / 2), Std.int(window.display.bounds.y + (window.display.bounds.height - 720) / 2));
			}
		}
		else instance.restoreWindow();

		for (camera in FlxG.cameras.list) camera.width = FlxG.width;
		if(instance.camFollow != null) FlxG.camera.follow(instance.camFollow, LOCKON, FlxG.camera.followLerp);
	}

	#if HSCRIPT_ALLOWED public var codename:psychlua.CodenameScripts; #end

	public function triggerEventNote(eventName:String, value1:String, value2:String)
		triggerEvent(eventName, value1, value2, Conductor.songPosition);

	// Filling the window is what makes a narrower one cut off the sides instead of shrinking the game
	public static function getCroppedScaleMode():flixel.system.scaleModes.RatioScaleMode
	{
		windowResized = true;
		FlxG.fullscreen = false;
		FlxG.stage.window.maximized = false;
		return new flixel.system.scaleModes.RatioScaleMode(true);
	}
	// The next two are for VS Sonic's scripts, which make the game as wide as the window and back
	public static function getRatioScaleMode():NarrowScaleMode
	{
		getCroppedScaleMode();
		return new NarrowScaleMode();
	}
	public static function getStageSizeScaleMode():flixel.system.scaleModes.RatioScaleMode
	{
		@:privateAccess FlxG.width = FlxG.initialWidth;
		return new flixel.system.scaleModes.RatioScaleMode();
	}

	/** Before a song's end makes the window fullscreen again: the next song that leaves fullscreen gets the window's usual size, not this one's **/
	public static function normalWindow()
	{
		var window = FlxG.stage.window;
		if(window.fullscreen || window.maximized) return;
		window.resize(FlxG.initialWidth, FlxG.initialHeight);
		var bounds = window.display.bounds;
		window.move(Std.int(bounds.x + (bounds.width - FlxG.initialWidth) / 2), Std.int(bounds.y + (bounds.height - FlxG.initialHeight) / 2));
	}

	static var windowResized:Bool = false;
	/** A script sets this of the window: it's put back after the song, unlike where the player moves it **/
	public static function scriptSets(object:Dynamic, field:String)
		if(object == FlxG.stage.window && ['x', 'y', 'width', 'height', 'move', 'resize'].contains(field)) windowResized = true;

	// Songs may move, resize or rename the window, but not for the rest of the game
	var windowBefore:{x:Int, y:Int, width:Int, height:Int, title:String, borderless:Bool, opacity:Float, fullscreen:Bool, maximized:Bool, scaleMode:flixel.system.scaleModes.BaseScaleMode};
	function restoreWindow()
	{
		if(windowBefore == null) return;
		@:bypassAccessor isFixedAspectRatio = isLetterboxedAspectRatio = false; // so the next song can be narrow again
		var window = FlxG.stage.window;
		@:privateAccess FlxG.width = FlxG.initialWidth;
		if(FlxG.scaleMode != windowBefore.scaleMode) FlxG.scaleMode = windowBefore.scaleMode;
		if(window.title != windowBefore.title) window.title = windowBefore.title;
		if(window.borderless != windowBefore.borderless) window.borderless = windowBefore.borderless;
		if(window.opacity != windowBefore.opacity) window.opacity = windowBefore.opacity;
		if(windowBefore.fullscreen && ClientPrefs.data.startFullscreen && !FlxG.fullscreen) windowResized = true;
		if(windowResized)
		{
			if(windowBefore.fullscreen || windowBefore.maximized) normalWindow();
			FlxG.fullscreen = windowBefore.fullscreen;
			if(windowBefore.maximized && !windowBefore.fullscreen) window.maximized = true;
			else if(!windowBefore.fullscreen)
			{
				window.resize(windowBefore.width, windowBefore.height);
				window.move(windowBefore.x, windowBefore.y);
			}
			windowResized = false; // resizing sets it (Main)
		}
	}
	public var healthBar:Bar;
	public var timeBar:Bar;
	var songPercent:Float = 0;

	public var ratingsData:Array<Rating> = Rating.loadDefault();

	private var generatedMusic:Bool = false;
	public var endingSong:Bool = false;
	public var startingSong:Bool = false;
	private var updateTime:Bool = true;
	public static var changedDifficulty:Bool = false;
	public static var chartingMode:Bool = false;

	//Gameplay settings
	public var healthGain:Float = 1;
	public var healthLoss:Float = 1;

	public var guitarHeroSustains:Bool = false;
	public var instakillOnMiss:Bool = false;
	public var opponentPlay(default, set):Bool = false; // gameplay modifier: the opponent's notes are yours. Scripts aren't told: playerStrums, mustPress and goodNoteHit stay Boyfriend's
	function set_opponentPlay(value:Bool):Bool return opponentPlay = Note.opponentPlay = value;
	public var opponentSide:Bool = false; // and the opponent's strums are where yours would be
	public var noModcharts:Bool = false; // gameplay modifier: strums stay where the song put them when it started
	var strumHome:Array<Array<Float>> = null;
	public inline function playerChar():Character return opponentPlay ? dad : boyfriend;
	public inline function opponentChar():Character return opponentPlay ? boyfriend : dad;
	public inline function myStrums():FlxTypedGroup<StrumNote> return opponentPlay ? opponentStrums : playerStrums;
	inline function myVocals():FlxSound return opponentPlay && opponentVocals.length > 0 ? opponentVocals : vocals; // the voice that goes quiet on a miss

	/**
		Tells scripts and stages of a note, by whose it is and not by who plays them, as they're made for Boyfriend: 'Hit' is goodNoteHit for his and opponentNoteHit for
		the opponent's, 'HitPre' the same, and 'Miss' is noteMiss for his (opponentNoteMiss for the opponent's). To them the health is his too.
		Custom ratings, combos and HUDs, going by their names, are told of this player's notes instead.
	**/
	function noteScripts(what:String, note:Note):Dynamic
	{
		if(what == 'Hit') stagesFunc(stage -> note.mustPress ? stage.goodNoteHit(note) : stage.opponentNoteHit(note));
		else if(what == 'Miss' && note.mustPress) stagesFunc(stage -> stage.noteMiss(note));

		var args:Array<Dynamic> = [notes.members.indexOf(note), Math.round(Math.abs(note.noteData)), note.noteType, note.isSustainNote];
		if(what != 'HitPre') args.push(note.mustPress ? 'boyfriend' : 'dad'); // as Psych Online does

		function tell(player:Bool, skip:Array<String>):Dynamic
		{
			var func:String = what == 'Miss' ? (player ? 'noteMiss' : 'opponentNoteMiss') : (player ? 'goodNote' : 'opponentNote') + what;
			var result:Dynamic = callOnLuas(func, args, false, skip);
			if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) result = callOnHScript(func, [note], false, skip);
			return result;
		}
		if(!opponentPlay) return tell(note.mustPress, null);

		var hud:Array<String> = [], others:Array<String> = [];
		#if LUA_ALLOWED for (script in luaArray) (isHudScript(script.scriptName) ? hud : others).push(script.scriptName); #end
		#if HSCRIPT_ALLOWED for (script in hscriptArray) if(script != null && script.origin != null) (isHudScript(script.origin) ? hud : others).push(script.origin); #end
		health = 2 - health;
		var result:Dynamic = tell(note.mustPress, hud);
		health = 2 - health;
		if(hud.length > 0) tell(note.mine, others);
		return result;
	}
	static var hudScript:EReg = ~/(rating|combo|hud)[^\/]*$/i;
	static function isHudScript(path:String):Bool return hudScript.match(path);
	public var cpuControlled:Bool = false;
	public var practiceMode:Bool = false;
	public var pressMissDamage:Float = 0.05;

	public var botplaySine:Float = 0;
	public var botplayTxt:FlxText;

	public var iconP1:HealthIcon;
	public var iconP2:HealthIcon;
	public var camHUD:FlxCamera;
	public var camGame:FlxCamera;
	public var camOther:FlxCamera;
	#if mobile public var camNotes:FlxCamera; public var camOpp:FlxCamera; #end // the phone layout's: your notes zoomed in, the opponent's out
	public var cameraSpeed:Float = 1;

	public var songScore:Int = 0;
	public var songHits:Int = 0;
	public var songMisses:Int = 0;
	public var maxCombo:Int = 0;
	public var scoreTxt:FlxText;
	var timeTxt:FlxText;
	var scoreTxtTween:FlxTween;

	public static var campaignScore:Int = 0;
	public static var campaignMisses:Int = 0;
	public static var campaignResults:ResultsState.Results = null;
	public static var seenCutscene:Bool = false;
	public static var deathCounter:Int = 0;

	public var defaultCamZoom:Float = 1.05;

	// how big to stretch the pixel art assets
	public static var daPixelZoom:Float = 6;
	private var singAnimations:Array<String> = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];

	public var inCutscene:Bool = false;
	public var skipCountdown:Bool = false;
	var songLength:Float = 0;

	public var boyfriendCameraOffset:Array<Float> = null;
	public var opponentCameraOffset:Array<Float> = null;
	public var girlfriendCameraOffset:Array<Float> = null;

	#if DISCORD_ALLOWED
	// Discord RPC variables
	var storyDifficultyText:String = "";
	var detailsText:String = "";
	var detailsPausedText:String = "";
	#end

	//Achievement shit
	var keysPressed:Array<Int> = [];
	var boyfriendIdleTime:Float = 0.0;
	var boyfriendIdled:Bool = false;

	// Lua shit
	public static var instance:PlayState;
	#if LUA_ALLOWED public var luaArray:Array<FunkinLua> = []; #end

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	private var luaDebugGroup:FlxTypedGroup<psychlua.DebugLuaText>;
	#end
	public var introSoundsSuffix:String = '';

	// Less laggy controls
	private var keysArray:Array<String>;
	public var songName:String;

	// Callbacks for stages
	public var startCallback:Void->Void = null;
	public var endCallback:Void->Void = null;

	private static var _lastLoadedModDirectory:String = '';
	public static var nextReloadAll:Bool = false;
	override public function create()
	{
		//trace('Playback Rate: ' + playbackRate);
		_lastLoadedModDirectory = Mods.currentModDirectory;
		Note.skinFrames.clear();
		Paths.clearStoredMemory();
		if(nextReloadAll)
		{
			Paths.clearUnusedMemory();
			Language.reloadPhrases();
		}
		nextReloadAll = false;

		startCallback = startCountdown;
		endCallback = endSong;

		// for lua
		instance = this;
		ClientPrefs.keepForSong();

		PauseSubState.songName = null; //Reset to default
		playbackRate = backend.Lan.connected ? backend.Lan.matchSpeed : ClientPrefs.getGameplaySetting('songspeed'); // LAN: the match's speed, the same for both

		keysArray = [
			'note_left',
			'note_down',
			'note_up',
			'note_right'
		];

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();

		// Gameplay settings
		var lan:Bool = backend.Lan.connected; // LAN: no gameplay changers in a match, and nobody dies, whatever takes their health
		healthGain = lan ? 1 : ClientPrefs.getGameplaySetting('healthgain');
		healthLoss = lan ? 1 : ClientPrefs.getGameplaySetting('healthloss');
		instakillOnMiss = !lan && ClientPrefs.getGameplaySetting('instakill');
		practiceMode = lan || ClientPrefs.getGameplaySetting('practice');
		cpuControlled = lan ? backend.Lan.spectating : ClientPrefs.getGameplaySetting('botplay'); // LAN: whoever watches presses nothing (BF's player's hits play BF's notes)
		opponentPlay = backend.Lan.connected ? backend.Lan.opponent : ClientPrefs.getGameplaySetting('opponentplay'); // LAN: the side picked in the lobby
		opponentSide = opponentPlay && !ClientPrefs.data.middleScroll; // their notes are on the left, or where the song has the opponent's
		noModcharts = ClientPrefs.getGameplaySetting('nomodcharts');
		guitarHeroSustains = ClientPrefs.data.guitarHeroSustains;

		// var gameCam:FlxCamera = FlxG.camera;
		camGame = initPsychCamera();
		camHUD = new FlxCamera();
		camOther = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		camOther.bgColor.alpha = 0;

		FlxG.cameras.add(camHUD, false);
		#if mobile
		if(ClientPrefs.data.middleScroll && ClientPrefs.data.downScroll) // the phone layout: see mobileStrum
		{
			camOpp = new FlxCamera();
			camNotes = new FlxCamera();
			camOpp.bgColor.alpha = 0;
			camNotes.bgColor.alpha = 0;
			FlxG.cameras.add(camOpp, false);
			FlxG.cameras.add(camNotes, false);
		}
		#end
		if(opponentPlay #if mobile && camNotes == null #end) FlxG.cameras.add(camMine = new backend.NotesCamera(), false);
		FlxG.cameras.add(camOther, false);

		persistentUpdate = true;
		persistentDraw = true;

		Conductor.mapBPMChanges(SONG);
		Conductor.bpm = SONG.bpm;

		#if DISCORD_ALLOWED
		// String that contains the mode defined here so it isn't necessary to call changePresence for each mode
		storyDifficultyText = Difficulty.getString();

		if (storyMode)
			detailsText = "Story Mode: " + WeekData.getCurrentWeek().weekName;
		else
			detailsText = "Freeplay";

		// String for when the game is paused
		detailsPausedText = "Paused - " + detailsText;
		#end

		GameOverSubstate.resetVariables();
		songName = Paths.formatToSongPath(SONG.song);
		if(SONG.stage == null || SONG.stage.length < 1)
			SONG.stage = StageData.vanillaSongStage(Paths.formatToSongPath(Song.loadedSongName));

		curStage = SONG.stage;

		var stageData:StageFile = StageData.getStageFile(curStage);
		defaultCamZoom = stageData.defaultZoom;

		stageUI = "normal";
		if (stageData.stageUI != null && stageData.stageUI.trim().length > 0)
			stageUI = stageData.stageUI;
		else if (stageData.isPixelStage == true) //Backward compatibility
			stageUI = "pixel";

		BF_X = stageData.boyfriend[0];
		BF_Y = stageData.boyfriend[1];
		GF_X = stageData.girlfriend[0];
		GF_Y = stageData.girlfriend[1];
		DAD_X = stageData.opponent[0];
		DAD_Y = stageData.opponent[1];

		if(stageData.camera_speed != null)
			cameraSpeed = stageData.camera_speed;

		psychlua.SonicCompat.startSong();
		gameplayCam = new psychlua.SonicCompat.GameplayCam(this);

		boyfriendCameraOffset = stageData.camera_boyfriend;
		if(boyfriendCameraOffset == null) //Fucks sake should have done it since the start :rolling_eyes:
			boyfriendCameraOffset = [0, 0];

		opponentCameraOffset = stageData.camera_opponent;
		if(opponentCameraOffset == null)
			opponentCameraOffset = [0, 0];

		girlfriendCameraOffset = stageData.camera_girlfriend;
		if(girlfriendCameraOffset == null)
			girlfriendCameraOffset = [0, 0];

		boyfriendGroup = new FlxSpriteGroup(BF_X, BF_Y);
		dadGroup = new FlxSpriteGroup(DAD_X, DAD_Y);
		gfGroup = new FlxSpriteGroup(GF_X, GF_Y);

		if(stageData.objects == null || stageData.objects.length < 1) switch (curStage) // a mod may have its own stage by that name
		{
			case 'ghill' if(psychlua.SonicCompat.made(Paths.mods(Mods.currentModDirectory + '/'))): new states.stages.Hijacked();
			case 'stage' if(Mods.currentModDirectory != psychlua.HypnoCompat.FOLDER): new StageWeek1(); 			//Week 1
			case 'spooky': new Spooky();				//Week 2
			case 'philly': new Philly();				//Week 3
			case 'limo': new Limo();					//Week 4
			case 'mall': new Mall();					//Week 5 - Cocoa, Eggnog
			case 'mallEvil': new MallEvil();			//Week 5 - Winter Horrorland
			case 'school': new School();				//Week 6 - Senpai, Roses
			case 'schoolEvil': new SchoolEvil();		//Week 6 - Thorns
			case 'tank': new Tank();					//Week 7 - Ugh, Guns, Stress
			case 'phillyStreets': new PhillyStreets(); 	//Weekend 1 - Darnell, Lit Up, 2Hot
			case 'phillyBlazin': new PhillyBlazin();	//Weekend 1 - Blazin
		}
		if(isPixelStage) introSoundsSuffix = '-pixel';

		modchartSprites = modchartTexts = variables;
		camOverlay = camOther;
		stage = this;
		var window = FlxG.stage.window;
		windowBefore = {x: window.x, y: window.y, width: window.width, height: window.height, title: window.title, borderless: window.borderless, opacity: window.opacity, fullscreen: FlxG.fullscreen, maximized: window.maximized, scaleMode: FlxG.scaleMode};

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		luaDebugGroup = new FlxTypedGroup<psychlua.DebugLuaText>();
		luaDebugGroup.cameras = [camOther];
		add(luaDebugGroup);
		#end

		if (!stageData.hide_girlfriend)
		{
			if(SONG.gfVersion == null || SONG.gfVersion.length < 1) SONG.gfVersion = 'gf'; //Fix for the Chart Editor
			gf = new Character(0, 0, SONG.gfVersion);
			startCharacterPos(gf);
			gfGroup.scrollFactor.set(0.95, 0.95);
			gfGroup.add(gf);
		}

		psychlua.HypnoCompat.start(this);
		dad = psychlua.HypnoCompat.dad();
		startCharacterPos(dad, true);
		dadGroup.add(dad);

		boyfriend = psychlua.HypnoCompat.boyfriend();
		startCharacterPos(boyfriend);
		boyfriendGroup.add(boyfriend);
		
		if(stageData.objects != null && stageData.objects.length > 0)
		{
			var list:Map<String, FlxSprite> = StageData.addObjectsToState(stageData.objects, !stageData.hide_girlfriend ? gfGroup : null, dadGroup, boyfriendGroup, this);
			for (key => spr in list)
				if(!StageData.reservedNames.contains(key))
					variables.set(key, spr);
		}
		else
		{
			add(gfGroup);
			add(dadGroup);
			add(boyfriendGroup);
		}
		add(foreground);
		if(psychlua.HypnoCompat.current != null) psychlua.HypnoCompat.current.addGroups();

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// "SCRIPTS FOLDER" SCRIPTS
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'scripts/'))
			for (file in FileSystem.readDirectory(folder))
			{
				#if LUA_ALLOWED
				if(file.toLowerCase().endsWith('.lua'))
					new FunkinLua(folder + file);
				#end

				#if HSCRIPT_ALLOWED
				if(psychlua.ModCompat.isHScript(file))
					initHScript(folder + file);
				#end
			}
		#end
			
		var camPos:FlxPoint = FlxPoint.get(girlfriendCameraOffset[0], girlfriendCameraOffset[1]);
		if(gf != null)
		{
			camPos.x += gf.getGraphicMidpoint().x + gf.cameraPosition[0];
			camPos.y += gf.getGraphicMidpoint().y + gf.cameraPosition[1];
		}

		if(dad.curCharacter.startsWith('gf')) {
			dad.setPosition(GF_X, GF_Y);
			if(gf != null)
				gf.visible = false;
		}
		
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// STAGE SCRIPTS
		var stageScript:String = 'stages/' + curStage;
		if(SONG.variant != null && (Paths.fileExists('$stageScript-${SONG.variant}.lua', TEXT) || Paths.fileExists('$stageScript-${SONG.variant}.hx', TEXT))) stageScript += '-${SONG.variant}';
		#if LUA_ALLOWED startLuasNamed(stageScript + '.lua'); #end
		#if HSCRIPT_ALLOWED startHScriptsNamed(stageScript + '.hx'); #end

		// CHARACTER SCRIPTS
		if(gf != null) startCharacterScripts(gf.curCharacter);
		startCharacterScripts(dad.curCharacter);
		startCharacterScripts(boyfriend.curCharacter);
		#end

		uiGroup = new FlxSpriteGroup();
		comboGroup = new FlxSpriteGroup();
		noteGroup = new FlxTypedGroup<FlxBasic>();
		add(comboGroup);
		add(uiGroup);
		add(noteGroup);

		Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
		var showTime:Bool = (ClientPrefs.data.timeBarType != 'Disabled');
		timeTxt = new FlxText(STRUM_X + (FlxG.width / 2) - 248, 19, 400, "", 32);
		timeTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		timeTxt.scrollFactor.set();
		timeTxt.alpha = 0;
		timeTxt.borderSize = 2;
		timeTxt.visible = updateTime = showTime;
		if(ClientPrefs.data.downScroll) timeTxt.y = FlxG.height - 44;
		if(ClientPrefs.data.timeBarType == 'Song Name') timeTxt.text = SONG.song;

		timeBar = new Bar(0, timeTxt.y + (timeTxt.height / 4), 'timeBar', function() return songPercent, 0, 1);
		timeBar.scrollFactor.set();
		timeBarBG = timeBar.bg;
		timeBar.screenCenter(X);
		timeBar.alpha = 0;
		timeBar.visible = showTime;
		uiGroup.add(timeBar);
		uiGroup.add(timeTxt);

		noteGroup.add(strumLineNotes);

		if(ClientPrefs.data.timeBarType == 'Song Name')
		{
			timeTxt.size = 24;
			timeTxt.y += 3;
		}

		generateSong();
		uiGroup.add(breakTimer = new backend.BreakTimer([for (note in unspawnNotes) if (note.mine && !note.isSustainNote && !note.ignoreNote) note.strumTime]));
		if(backend.Lan.connected)
		{
			uiGroup.add(backend.Lan.scoreboard());
			// each player's name over the character they play, whichever that is by then
			lanTrio = backend.Lan.trio;
			if(!lanTrio) // a 3-way song's, once its players picked their parts: lanTrioBar
			{
			add(lanMyTag = new objects.LanNameTag(backend.Lan.spectating ? backend.Lan.sideNames(0) : backend.Lan.myName(), 0xFFFFD84A, () -> opponentPlay ? dad : boyfriend));
			add(lanRivalTag = new objects.LanNameTag(backend.Lan.rivalName, FlxColor.WHITE, () -> opponentPlay ? boyfriend : dad));
			}
			backend.Lan.onRivalNote = lanRivalNote;
			backend.Lan.leaveSong = function() // as the pause menu's Exit to menu, but back to the lobby
			{
				#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
				deathCounter = 0;
				seenCutscene = false;
				canResync = false;
				Mods.loadTopMod();
				MusicBeatState.switchState(backend.Lan.connected || backend.Lan.hosting ? new LobbyState() : new FreeplayState());
				FlxG.sound.playMusic(Paths.music('freakyMenu'));
				changedDifficulty = false;
				chartingMode = false;
				FlxG.camera.followLerp = 0;
			};
		}

		noteGroup.add(grpNoteSplashes);

		camFollow = new FlxObject();
		camFollow.setPosition(camPos.x, camPos.y);
		camPos.put();

		if (prevCamFollow != null)
		{
			camFollow = prevCamFollow;
			prevCamFollow = null;
		}
		add(camFollow);
		camFollowPos = camFollow;

		FlxG.camera.follow(camFollow, LOCKON, 0);
		FlxG.camera.zoom = defaultCamZoom;
		FlxG.camera.snapToTarget();

		FlxG.worldBounds.set(0, 0, FlxG.width, FlxG.height);
		moveCameraSection();

		healthBar = new Bar(0, FlxG.height * (!ClientPrefs.data.downScroll ? 0.89 : 0.11), 'healthBar', function() return opponentPlay ? 2 - health : health, 0, 2); // the bar fills toward whoever is winning
		healthBar.screenCenter(X);
		healthBarBG = healthBar.bg;
		healthBar.leftToRight = false;
		healthBar.scrollFactor.set();
		healthBar.visible = !ClientPrefs.data.hideHud;
		healthBar.alpha = ClientPrefs.data.healthBarAlpha;
		reloadHealthBarColors();
		uiGroup.add(healthBar);

		iconP1 = new HealthIcon(boyfriend.healthIcon, true);
		iconP1.y = healthBar.y - 75;
		iconP1.visible = !ClientPrefs.data.hideHud;
		iconP1.alpha = ClientPrefs.data.healthBarAlpha;
		uiGroup.add(iconP1);

		iconP2 = new HealthIcon(dad.healthIcon, false);
		iconP2.y = healthBar.y - 75;
		iconP2.visible = !ClientPrefs.data.hideHud;
		iconP2.alpha = ClientPrefs.data.healthBarAlpha;
		uiGroup.add(iconP2);

		scoreTxt = new FlxText(0, healthBar.y + 40, FlxG.width, "", 20);
		scoreTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		scoreTxt.scrollFactor.set();
		scoreTxt.borderSize = 1.25;
		scoreTxt.visible = !ClientPrefs.data.hideHud;
		uiGroup.add(scoreTxt);

		botplayTxt = new FlxText(400, healthBar.y - 90, FlxG.width - 800, Language.getPhrase("Botplay").toUpperCase(), 32);
		botplayTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		botplayTxt.scrollFactor.set();
		botplayTxt.borderSize = 1.25;
		botplayTxt.visible = cpuControlled;
		if(backend.Lan.spectating) botplayTxt.text = 'WATCHING'; // LAN: as BF's player plays
		uiGroup.add(botplayTxt);
		if(ClientPrefs.data.downScroll)
			botplayTxt.y = healthBar.y + 70;
		#if mobile
		if(camNotes != null) // your notes take the bottom: the time goes on top, then the health bar, and the score under its right end
		{
			timeTxt.y -= FlxG.height - 63;
			timeBar.y -= FlxG.height - 63;
			healthBar.y = 125; // the icons (150 high, centred on it) clear the time bar
			iconP1.y = iconP2.y = healthBar.y - 75;
			scoreTxt.alignment = RIGHT;
			scoreTxt.setPosition(healthBar.x + healthBar.width - scoreTxt.fieldWidth, healthBar.y + 78); // below the icons
			botplayTxt.y = healthBar.y + 105;
		}
		#end

		uiGroup.cameras = [camHUD];
		noteGroup.cameras = [camHUD];
		comboGroup.cameras = [camHUD];
		#if mobile if(camNotes != null) grpNoteSplashes.cameras = [camNotes]; #end // splashes only come on your strums

		startingSong = true;

		#if LUA_ALLOWED
		for (notetype in noteTypes)
			startLuasNamed('custom_notetypes/' + notetype + '.lua');
		for (event in eventsPushed)
			startLuasNamed('custom_events/' + event + '.lua');
		#end

		#if HSCRIPT_ALLOWED
		for (notetype in noteTypes)
			startHScriptsNamed('custom_notetypes/' + notetype + '.hx');
		for (event in eventsPushed)
			startHScriptsNamed('custom_events/' + event + '.hx');
		#end
		noteTypes = null;
		eventsPushed = null;

		// SONG SPECIFIC SCRIPTS
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'data/${SONG.variant == null ? songName : Paths.formatToSongPath(Song.files(SONG))}/'))
			for (file in FileSystem.readDirectory(folder))
			{
				#if LUA_ALLOWED
				if(file.toLowerCase().endsWith('.lua'))
					new FunkinLua(folder + file);
				#end

				#if HSCRIPT_ALLOWED
				if(psychlua.ModCompat.isHScript(file))
					initHScript(folder + file);
				#end
			}
		#end

		if(eventNotes.length > 0)
		{
			for (event in eventNotes) event.strumTime -= eventEarlyTrigger(event);
			eventNotes.sort(sortByTime);
		}

		#if HSCRIPT_ALLOWED codename = psychlua.CodenameScripts.load(this); #end
		startCallback();
		RecalculateRating(false, false);

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

		//PRECACHING THINGS THAT GET USED FREQUENTLY TO AVOID LAGSPIKES
		if(ClientPrefs.data.hitsoundVolume > 0) Paths.sound('hitsound');
		if(!ClientPrefs.data.ghostTapping) for (i in 1...4) Paths.sound('missnote$i');
		Paths.image('alphabet');

		if (PauseSubState.songName != null)
			Paths.music(PauseSubState.songName);
		else if(Paths.formatToSongPath(ClientPrefs.data.pauseMusic) != 'none')
			Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic));

		resetRPC();

		stagesFunc(function(stage:BaseStage) stage.createPost());
		if(psychlua.HypnoCompat.current != null) psychlua.HypnoCompat.current.ready();
		if((isLetterboxedAspectRatio || isFixedAspectRatio) && FlxG.width == FlxG.initialWidth) makeNarrow(true, isFixedAspectRatio); // a 4:3 song's script asked before this could take it
		callOnScripts('onCreatePost');
		
		var splash:NoteSplash = new NoteSplash();
		grpNoteSplashes.add(splash);
		splash.alpha = 0.000001; //cant make it invisible or it won't allow precaching

		super.create();
		Paths.clearUnusedMemory();

		cacheCountdown();
		cachePopUpScore();

		if(eventNotes.length < 1) checkEventNote();
		if(skipTarget >= 0) skipTime(skipTarget);
		skipTarget = -1;
	}

	function set_songSpeed(value:Float):Float
	{
		if(generatedMusic)
		{
			var ratio:Float = value / songSpeed; //funny word huh
			if(ratio != 1)
			{
				for (note in notes.members) note.resizeByRatio(ratio);
				for (note in unspawnNotes) note.resizeByRatio(ratio);
			}
		}
		songSpeed = value;
		noteKillOffset = Math.max(Conductor.stepCrochet, 350 / songSpeed * playbackRate);
		return value;
	}

	function set_playbackRate(value:Float):Float
	{
		#if FLX_PITCH
		if(generatedMusic)
		{
			vocals.pitch = value;
			opponentVocals.pitch = value;
			FlxG.sound.music.pitch = value;

			var ratio:Float = playbackRate / value; //funny word huh
			if(ratio != 1)
			{
				for (note in notes.members) note.resizeByRatio(ratio);
				for (note in unspawnNotes) note.resizeByRatio(ratio);
			}
		}
		playbackRate = value;
		FlxG.animationTimeScale = value;
		Conductor.offset = Reflect.hasField(PlayState.SONG, 'offset') ? (PlayState.SONG.offset / value) : 0;
		Conductor.safeZoneOffset = (ClientPrefs.data.safeFrames / 60) * 1000 * value;
		#if VIDEOS_ALLOWED
		if(videoCutscene != null && videoCutscene.videoSprite != null && videoCutscene.videoSprite.bitmap != null) videoCutscene.videoSprite.bitmap.rate = value; // a video that finished is destroyed, its bitmap gone
		#end
		setOnScripts('playbackRate', playbackRate);
		#else
		playbackRate = 1.0; // ensuring -Crow
		#end
		return playbackRate;
	}

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	public function addTextToDebug(text:String, color:FlxColor) {
		var newText:psychlua.DebugLuaText = luaDebugGroup.recycle(psychlua.DebugLuaText);
		newText.text = text;
		newText.color = color;
		newText.disableTime = 6;
		newText.alpha = 1;
		newText.setPosition(10, 8 - newText.height);

		luaDebugGroup.forEachAlive(function(spr:psychlua.DebugLuaText) {
			spr.y += newText.height + 2;
		});
		luaDebugGroup.add(newText);

		Sys.println(text);
		#if SMOKE_TEST debug.SmokeTest.note(text); #end
	}
	#end

	public function reloadHealthBarColors() {
		healthBar.setColors(FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]),
			FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]));
	}

	public function addCharacterToList(newCharacter:String, type:Int) {
		switch(type) {
			case 0:
				if(!boyfriendMap.exists(newCharacter)) {
					var newBoyfriend:Character = new Character(0, 0, newCharacter, true);
					boyfriendMap.set(newCharacter, newBoyfriend);
					boyfriendGroup.add(newBoyfriend);
					startCharacterPos(newBoyfriend);
					newBoyfriend.alpha = 0.00001;
					startCharacterScripts(newBoyfriend.curCharacter);
				}

			case 1:
				if(!dadMap.exists(newCharacter)) {
					var newDad:Character = new Character(0, 0, newCharacter);
					dadMap.set(newCharacter, newDad);
					dadGroup.add(newDad);
					startCharacterPos(newDad, true);
					newDad.alpha = 0.00001;
					startCharacterScripts(newDad.curCharacter);
				}

			case 2:
				if(gf != null && !gfMap.exists(newCharacter)) {
					var newGf:Character = new Character(0, 0, newCharacter);
					newGf.scrollFactor.set(0.95, 0.95);
					gfMap.set(newCharacter, newGf);
					gfGroup.add(newGf);
					startCharacterPos(newGf);
					newGf.alpha = 0.00001;
					startCharacterScripts(newGf.curCharacter);
				}
		}
	}

	function startCharacterScripts(name:String)
	{
		// Lua
		#if LUA_ALLOWED
		var doPush:Bool = false;
		var luaFile:String = 'characters/$name.lua';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(luaFile);
		if(FileSystem.exists(replacePath))
		{
			luaFile = replacePath;
			doPush = true;
		}
		else
		{
			luaFile = Paths.getSharedPath(luaFile);
			if(FileSystem.exists(luaFile))
				doPush = true;
		}
		#else
		luaFile = Paths.getSharedPath(luaFile);
		if(Assets.exists(luaFile)) doPush = true;
		#end

		if(doPush)
		{
			for (script in luaArray)
			{
				if(script.scriptName == luaFile)
				{
					doPush = false;
					break;
				}
			}
			if(doPush) new FunkinLua(luaFile);
		}
		#end

		// HScript
		#if HSCRIPT_ALLOWED
		var doPush:Bool = false;
		var scriptFile:String = 'characters/' + name + '.hx';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(scriptFile);
		if(FileSystem.exists(replacePath))
		{
			scriptFile = replacePath;
			doPush = true;
		}
		else
		#end
		{
			scriptFile = Paths.getSharedPath(scriptFile);
			if(FileSystem.exists(scriptFile))
				doPush = true;
		}

		if(doPush)
		{
			if(Iris.instances.exists(scriptFile))
				doPush = false;

			if(doPush) initHScript(scriptFile);
		}
		#end
	}

	public function getLuaObject(tag:String):Dynamic
		return variables.get(tag);

	function startCharacterPos(char:Character, ?gfCheck:Bool = false) {
		if(gfCheck && char.curCharacter.startsWith('gf')) { //IF DAD IS GIRLFRIEND, HE GOES TO HER POSITION
			char.setPosition(GF_X, GF_Y);
			char.scrollFactor.set(0.95, 0.95);
			char.danceEveryNumBeats = 2;
		}
		char.x += char.positionArray[0];
		char.y += char.positionArray[1];
	}

	public var videoCutscene:VideoSprite = null;
	public function startVideo(name:String, forMidSong:Bool = false, canSkip:Bool = true, loop:Bool = false, playOnLoad:Bool = true)
	{
		#if VIDEOS_ALLOWED
		inCutscene = !forMidSong;
		canPause = forMidSong;

		var foundFile:Bool = false;
		var fileName:String = Paths.video(name);

		#if sys
		if (FileSystem.exists(fileName))
		#else
		if (OpenFlAssets.exists(fileName))
		#end
		foundFile = true;

		if (foundFile)
		{
			videoCutscene = new VideoSprite(fileName, forMidSong, canSkip, loop);
			if(forMidSong) videoCutscene.videoSprite.bitmap.rate = playbackRate;

			// Finish callback
			if (!forMidSong)
			{
				function onVideoEnd()
				{
					if (!isDead && generatedMusic && PlayState.SONG.notes[Std.int(curStep / 16)] != null && !endingSong && !isCameraOnForcedPos)
					{
						moveCameraSection();
						FlxG.camera.snapToTarget();
					}
					videoCutscene = null;
					canPause = true;
					inCutscene = false;
					startAndEnd();
				}
				videoCutscene.finishCallback = onVideoEnd;
				videoCutscene.onSkip = onVideoEnd;
			}
			if (GameOverSubstate.instance != null && isDead) GameOverSubstate.instance.add(videoCutscene);
			else add(videoCutscene);

			if (playOnLoad)
				videoCutscene.play();
			return videoCutscene;
		}
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		else addTextToDebug("Video not found: " + fileName, FlxColor.RED);
		#else
		else FlxG.log.error("Video not found: " + fileName);
		#end
		#else
		FlxG.log.warn('Platform not supported!');
		startAndEnd();
		#end
		return null;
	}

	function startAndEnd()
	{
		if(endingSong)
			endSong();
		else
			startCountdown();
	}

	var dialogueCount:Int = 0;
	public var psychDialogue:DialogueBoxPsych;
	//You don't have to add a song, just saying. You can just do "startDialogue(DialogueBoxPsych.parseDialogue(Paths.json(songName + '/dialogue')))" and it should load dialogue.json
	public function startDialogue(dialogueFile:DialogueFile, ?song:String = null):Void
	{
		// TO DO: Make this more flexible, maybe?
		if(psychDialogue != null) return;

		if(dialogueFile.dialogue.length > 0) {
			inCutscene = true;
			psychDialogue = new DialogueBoxPsych(dialogueFile, song);
			psychDialogue.scrollFactor.set();
			if(endingSong) {
				psychDialogue.finishThing = function() {
					psychDialogue = null;
					endSong();
				}
			} else {
				psychDialogue.finishThing = function() {
					psychDialogue = null;
					startCountdown();
				}
			}
			psychDialogue.nextDialogueThing = startNextDialogue;
			psychDialogue.skipDialogueThing = skipDialogue;
			psychDialogue.cameras = [camHUD];
			add(psychDialogue);
		} else {
			FlxG.log.warn('Your dialogue file is badly formatted!');
			startAndEnd();
		}
	}

	var startTimer:FlxTimer;
	var finishTimer:FlxTimer = null;

	// For being able to mess with the sprites on Lua
	// songs whose original release had no 3, 2, 1, Go (assets/shared/data/megaNoCountdown.txt, "mod folder/song"): it still takes its time, unseen and silent
	var silentCountdown:Bool = false;
	public var countdownReady:FlxSprite;
	public var countdownSet:FlxSprite;
	public var countdownGo:FlxSprite;
	public static var startOnTime:Float = 0;

	function cacheCountdown()
	{
		var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
		var introImagesArray:Array<String> = switch(stageUI) {
			case "pixel": ['pixelUI/ready-pixel', 'pixelUI/set-pixel', 'pixelUI/date-pixel'];
			case "normal": ["ready", "set" ,"go"];
			default: ['${uiPrefix}UI/ready${uiPostfix}', '${uiPrefix}UI/set${uiPostfix}', '${uiPrefix}UI/go${uiPostfix}'];
		}
		introAssets.set(stageUI, introImagesArray);
		var introAlts:Array<String> = introAssets.get(stageUI);
		for (asset in introAlts) Paths.image(asset);

		Paths.sound('intro3' + introSoundsSuffix);
		Paths.sound('intro2' + introSoundsSuffix);
		Paths.sound('intro1' + introSoundsSuffix);
		Paths.sound('introGo' + introSoundsSuffix);
	}

	var lanGo:Bool = false;
	var madeArrows:Bool = false;
	public function startCountdown()
	{
		if(startedCountdown) {
			callOnScripts('onStartCountdown');
			return false;
		}

		seenCutscene = true;
		inCutscene = false;
		var ret:Dynamic = lanGo ? null : callOnScripts('onStartCountdown', null, true); // LAN: the scripts were asked before it waited
		lanGo = false;
		if(ret != LuaUtils.Function_Stop && !madeArrows) // before LAN's wait: scripts move them in onCreatePost
		{
			madeArrows = true;
			if (skipCountdown || startOnTime > 0) skipArrowStartTween = true;
			generateStaticArrows(0);
			generateStaticArrows(1);
			for (i in 0...playerStrums.length) {
				setOnScripts('defaultPlayerStrumX' + i, playerStrums.members[i].x);
				setOnScripts('defaultPlayerStrumY' + i, playerStrums.members[i].y);
			}
			for (i in 0...opponentStrums.length) {
				setOnScripts('defaultOpponentStrumX' + i, opponentStrums.members[i].x);
				setOnScripts('defaultOpponentStrumY' + i, opponentStrums.members[i].y);
				//if(ClientPrefs.data.middleScroll) opponentStrums.members[i].visible = false;
			}
		}
		if(ret != LuaUtils.Function_Stop && backend.Lan.holdStart(() -> { lanGo = true; startCountdown(); })) return false; // LAN: until both have loaded, and the host says go
		if(ret != LuaUtils.Function_Stop) {
			#if sys
			var list:String = 'assets/shared/data/megaNoCountdown.txt';
			var song:String = '${Mods.currentModDirectory}/${Paths.formatToSongPath(SONG.song)}';
			silentCountdown = FileSystem.exists(list) && Lambda.exists([for (line in File.getContent(list).split(String.fromCharCode(10))) line.trim()], line -> line == song || (line.endsWith('/*') && song.startsWith(line.substr(0, line.length - 1)))); // "mod/*": every song of that mod
			#end

			canPause = true;
			startedCountdown = true;
			Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
			setOnScripts('startedCountdown', true);
			callOnScripts('onCountdownStarted');

			var swagCounter:Int = 0;
			if (startOnTime > 0) {
				clearNotesBefore(startOnTime);
				setSongTime(startOnTime - 350);
				return true;
			}
			else if (skipCountdown)
			{
				setSongTime(0);
				return true;
			}
			if(!isCameraOnForcedPos) moveCameraSection(); // LAN's wait: a script may have put it somewhere meanwhile

			startTimer = new FlxTimer().start(Conductor.crochet / 1000 / playbackRate, function(tmr:FlxTimer)
			{
				characterBopper(tmr.loopsLeft);

				var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
				var introImagesArray:Array<String> = switch(stageUI) {
					case "pixel": ['pixelUI/ready-pixel', 'pixelUI/set-pixel', 'pixelUI/date-pixel'];
					case "normal": ["ready", "set" ,"go"];
					default: ['${uiPrefix}UI/ready${uiPostfix}', '${uiPrefix}UI/set${uiPostfix}', '${uiPrefix}UI/go${uiPostfix}'];
				}
				introAssets.set(stageUI, introImagesArray);

				var introAlts:Array<String> = introAssets.get(stageUI);
				var antialias:Bool = (ClientPrefs.data.antialiasing && !isPixelStage);
				var tick:Countdown = THREE;

				switch (swagCounter)
				{
					case 0:
						if(!silentCountdown) FlxG.sound.play(Paths.sound('intro3' + introSoundsSuffix), 0.6);
						tick = THREE;
					case 1:
						countdownReady = createCountdownSprite(introAlts[0], antialias);
						if(!silentCountdown) FlxG.sound.play(Paths.sound('intro2' + introSoundsSuffix), 0.6);
						tick = TWO;
					case 2:
						countdownSet = createCountdownSprite(introAlts[1], antialias);
						if(!silentCountdown) FlxG.sound.play(Paths.sound('intro1' + introSoundsSuffix), 0.6);
						tick = ONE;
					case 3:
						countdownGo = createCountdownSprite(introAlts[2], antialias);
						if(!silentCountdown) FlxG.sound.play(Paths.sound('introGo' + introSoundsSuffix), 0.6);
						tick = GO;
					case 4:
						tick = START;
				}

				if(!skipArrowStartTween)
				{
					notes.forEachAlive(function(note:Note) {
						if(ClientPrefs.data.opponentStrums || note.mine)
						{
							note.copyAlpha = false;
							note.alpha = note.multAlpha;
							if(ClientPrefs.data.middleScroll && !note.mine)
								note.alpha *= 0.35;
						}
					});
				}

				stagesFunc(function(stage:BaseStage) stage.countdownTick(tick, swagCounter));
				callOnLuas('onCountdownTick', [swagCounter]);
				callOnHScript('onCountdownTick', [tick, swagCounter]);

				swagCounter += 1;
			}, 5);
		}
		return true;
	}

	inline private function createCountdownSprite(image:String, antialias:Bool):FlxSprite
	{
		var spr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(image));
		spr.cameras = [camHUD];
		spr.scrollFactor.set();
		spr.updateHitbox();

		if (PlayState.isPixelStage)
			spr.setGraphicSize(Std.int(spr.width * daPixelZoom));

		spr.screenCenter();
		spr.antialiasing = antialias;
		spr.visible = !silentCountdown;
		insert(members.indexOf(noteGroup), spr);
		FlxTween.tween(spr, {/*y: spr.y + 100,*/ alpha: 0}, Conductor.crochet / 1000, {
			ease: FlxEase.cubeInOut,
			onComplete: function(twn:FlxTween)
			{
				remove(spr);
				spr.destroy();
			}
		});
		return spr;
	}

	public function addBehindGF(obj:FlxBasic)
	{
		insert(members.indexOf(gfGroup), obj);
	}
	public function addBehindBF(obj:FlxBasic)
	{
		insert(members.indexOf(boyfriendGroup), obj);
	}
	public function addBehindDad(obj:FlxBasic)
	{
		insert(members.indexOf(dadGroup), obj);
	}

	public function clearNotesBefore(time:Float)
	{
		var i:Int = unspawnNotes.length - 1;
		while (i >= 0) {
			var daNote:Note = unspawnNotes[i];
			if(daNote.strumTime - 350 < time)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.ignoreNote = true;

				daNote.kill();
				unspawnNotes.remove(daNote);
				daNote.destroy();
			}
			--i;
		}

		i = notes.length - 1;
		while (i >= 0) {
			var daNote:Note = notes.members[i];
			if(daNote.strumTime - 350 < time)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.ignoreNote = true;
				invalidateNote(daNote);
			}
			--i;
		}
	}

	// fun fact: Dynamic Functions can be overriden by just doing this
	// `updateScore = function(miss:Bool = false) { ... }
	// its like if it was a variable but its just a function!
	// cool right? -Crow
	public dynamic function updateScore(miss:Bool = false, scoreBop:Bool = true)
	{
		var ret:Dynamic = callOnScripts('preUpdateScore', [miss], true);
		if (ret == LuaUtils.Function_Stop)
			return;

		updateScoreText();
		if (!miss && !cpuControlled && scoreBop)
			doScoreBop();

		callOnScripts('onUpdateScore', [miss]);
	}

	public dynamic function updateScoreText()
	{
		var str:String = Language.getPhrase('rating_$ratingName', ratingName);
		if(totalPlayed != 0)
		{
			var percent:Float = CoolUtil.floorDecimal(ratingPercent * 100, 2);
			str += ' (${percent}%) - ' + Language.getPhrase(ratingFC);
		}

		var tempScore:String;
		if(!instakillOnMiss) tempScore = Language.getPhrase('score_text', 'Score: {1} | Misses: {2} | Rating: {3}', [songScore, songMisses, str]);
		else tempScore = Language.getPhrase('score_text_instakill', 'Score: {1} | Rating: {2}', [songScore, str]);
		scoreTxt.text = tempScore;
	}

	public dynamic function fullComboFunction()
	{
		var sicks:Int = ratingsData[0].hits;
		var goods:Int = ratingsData[1].hits;
		var bads:Int = ratingsData[2].hits;
		var shits:Int = ratingsData[3].hits;

		ratingFC = "";
		if(songMisses == 0)
		{
			if (bads > 0 || shits > 0) ratingFC = 'FC';
			else if (goods > 0) ratingFC = 'GFC';
			else if (sicks > 0) ratingFC = 'SFC';
		}
		else {
			if (songMisses < 10) ratingFC = 'SDCB';
			else ratingFC = 'Clear';
		}
	}

	var scoreTxtBase:Float = 1;
	public function doScoreBop():Void {
		if(!ClientPrefs.data.scoreZoom)
			return;

		if(scoreTxtTween != null)
			scoreTxtTween.cancel();
		else scoreTxtBase = scoreTxt.scale.x; // scripts can shrink the text; bop around their size

		scoreTxt.scale.x = scoreTxt.scale.y = scoreTxtBase * 1.075;
		scoreTxtTween = FlxTween.tween(scoreTxt.scale, {x: scoreTxtBase, y: scoreTxtBase}, 0.2, {
			onComplete: function(twn:FlxTween) {
				scoreTxtTween = null;
			}
		});
	}

	public function setSongTime(time:Float)
	{
		FlxG.sound.music.pause();
		vocals.pause();
		opponentVocals.pause();

		FlxG.sound.music.time = time - Conductor.offset;
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		FlxG.sound.music.play();

		if (time - Conductor.offset < vocals.length)
		{
			vocals.time = time - Conductor.offset;
			#if FLX_PITCH vocals.pitch = playbackRate; #end
			vocals.play();
		}
		else vocals.pause();

		if (time - Conductor.offset < opponentVocals.length)
		{
			opponentVocals.time = time - Conductor.offset;
			#if FLX_PITCH opponentVocals.pitch = playbackRate; #end
			opponentVocals.play();
		}
		else opponentVocals.pause();
		Conductor.songPosition = time;
	}

	public function startNextDialogue() {
		dialogueCount++;
		callOnScripts('onNextDialogue', [dialogueCount]);
	}

	public function skipDialogue() {
		callOnScripts('onSkipDialogue', [dialogueCount]);
	}

	function startSong():Void
	{
		startingSong = false;
		MegaAchievements.psychStart(this);

		@:privateAccess
		FlxG.sound.playMusic(inst._sound, 1, false);
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		FlxG.sound.music.onComplete = finishSong.bind();
		vocals.play();
		opponentVocals.play();

		setSongTime(Math.max(backend.Lan.connected && startOnTime <= 0 ? Math.max(0, Conductor.songPosition - Conductor.offset) : 0, startOnTime - 500) + Conductor.offset); // LAN: from where the countdown got to, not up to a frame back
		startOnTime = 0;

		if(paused) {
			//trace('Oopsie doopsie! Paused sound');
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}

		stagesFunc(function(stage:BaseStage) stage.startSong());

		// Song duration in a float, useful for the time left feature
		songLength = FlxG.sound.music.length;
		FlxTween.tween(timeBar, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
		FlxTween.tween(timeTxt, {alpha: 1}, 0.5, {ease: FlxEase.circOut});

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence (with Time Left)
		if(autoUpdateRPC) DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength);
		#end
		setOnScripts('songLength', songLength);
		callOnScripts('onSongStart');
		gameplayCam.songStart();
	}

	private var noteTypes:Array<String> = [];
	private var eventsPushed:Array<String> = [];
	private var totalColumns: Int = 4;

	private function generateSong():Void
	{
		// FlxG.log.add(ChartParser.parse());
		songSpeed = PlayState.SONG.speed;
		songSpeedType = ClientPrefs.getGameplaySetting('scrolltype');
		switch(songSpeedType)
		{
			case "multiplicative":
				songSpeed = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed');
			case "constant":
				songSpeed = ClientPrefs.getGameplaySetting('scrollspeed');
		}

		var songData = SONG;
		Conductor.bpm = songData.bpm;

		curSong = songData.song;

		vocals = new FlxSound();
		opponentVocals = new FlxSound();
		try
		{
			if (songData.needsVoices)
			{
				var playerVocals = Paths.voices(Song.files(songData), (boyfriend.vocalsFile == null || boyfriend.vocalsFile.length < 1) ? 'Player' : boyfriend.vocalsFile);
				vocals.loadEmbedded(playerVocals != null ? playerVocals : Paths.voices(Song.files(songData)));
				
				var oppVocals = Paths.voices(Song.files(songData), (dad.vocalsFile == null || dad.vocalsFile.length < 1) ? 'Opponent' : dad.vocalsFile);
				if(oppVocals != null && oppVocals.length > 0) opponentVocals.loadEmbedded(oppVocals);
			}
		}
		catch (e:Dynamic) {}

		#if FLX_PITCH
		vocals.pitch = playbackRate;
		opponentVocals.pitch = playbackRate;
		#end
		FlxG.sound.list.add(vocals);
		FlxG.sound.list.add(opponentVocals);

		inst = new FlxSound();
		try
		{
			inst.loadEmbedded(Paths.inst(Song.files(songData)));
		}
		catch (e:Dynamic) {}
		FlxG.sound.list.add(inst);

		notes = new FlxTypedGroup<Note>();
		noteGroup.add(notes);

		try
		{
			var eventsChart:SwagSong = Song.getChart('events', SONG.variant == null ? songName : Song.files(SONG));
			if(eventsChart != null)
				for (event in eventsChart.events) //Event Notes
					for (i in 0...event[1].length)
						makeEvent(event, i);
		}
		catch(e:Dynamic) {}

		var oldNote:Note = null;
		var sectionsData:Array<SwagSection> = PlayState.SONG.notes;
		var ghostNotesCaught:Int = 0;
		var daBpm:Float = Conductor.bpm;
	
		for (section in sectionsData)
		{
			if (section.changeBPM != null && section.changeBPM && section.bpm != null && daBpm != section.bpm)
				daBpm = section.bpm;

			for (i in 0...section.sectionNotes.length)
			{
				final songNotes: Array<Dynamic> = section.sectionNotes[i];
				if(songNotes[1] < 0) continue;
				var spawnTime: Float = songNotes[0];
				var noteColumn: Int = Std.int(songNotes[1] % totalColumns);
				var holdLength: Float = songNotes[2];
				var noteType: String = !Std.isOfType(songNotes[3], String) ? Note.defaultNoteTypes[songNotes[3]] : songNotes[3];
				if (Math.isNaN(holdLength))
					holdLength = 0.0;

				var gottaHitNote:Bool = (songNotes[1] < totalColumns);
				var mine:Bool = gottaHitNote != opponentPlay;
				var right:Bool = opponentSide ? gottaHitNote : mine;

				if (i != 0) {
					// CLEAR ANY POSSIBLE GHOST NOTES
					for (evilNote in unspawnNotes) {
						var matches: Bool = (noteColumn == evilNote.noteData && gottaHitNote == evilNote.mustPress && evilNote.noteType == noteType);
						if (matches && Math.abs(spawnTime - evilNote.strumTime) < flixel.math.FlxMath.EPSILON) {
							if (evilNote.tail.length > 0)
								for (tail in evilNote.tail)
								{
									tail.destroy();
									unspawnNotes.remove(tail);
								}
							evilNote.destroy();
							unspawnNotes.remove(evilNote);
							ghostNotesCaught++;
							//continue;
						}
					}
				}

				var swagNote:Note = new Note(spawnTime, noteColumn, oldNote, false, false, null, mine);
				var isAlt: Bool = section.altAnim && !gottaHitNote;
				swagNote.gfNote = (section.gfSection && gottaHitNote == section.mustHitSection);
				swagNote.animSuffix = isAlt ? "-alt" : "";
				swagNote.mustPress = gottaHitNote;
				swagNote.sustainLength = holdLength;
				swagNote.noteType = noteType;
	
				swagNote.scrollFactor.set();
				unspawnNotes.push(swagNote);

				var curStepCrochet:Float = 60 / daBpm * 1000 / 4.0;
				final roundSus:Int = Math.round(swagNote.sustainLength / curStepCrochet);
				if(roundSus > 0)
				{
					for (susNote in 0...roundSus)
					{
						oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

						var sustainNote:Note = new Note(spawnTime + (curStepCrochet * susNote), noteColumn, oldNote, true, false, null, mine);
						sustainNote.animSuffix = swagNote.animSuffix;
						sustainNote.mustPress = swagNote.mustPress;
						sustainNote.gfNote = swagNote.gfNote;
						sustainNote.noteType = swagNote.noteType;
						sustainNote.scrollFactor.set();
						sustainNote.parent = swagNote;
						unspawnNotes.push(sustainNote);
						swagNote.tail.push(sustainNote);

						sustainNote.correctionOffset = swagNote.height / 2;
						if(!PlayState.isPixelStage)
						{
							if(oldNote.isSustainNote)
							{
								oldNote.scale.y *= Note.SUSTAIN_SIZE / oldNote.frameHeight;
								oldNote.scale.y /= playbackRate;
								oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
							}

							if(ClientPrefs.data.downScroll)
								sustainNote.correctionOffset = 0;
						}
						else if(oldNote.isSustainNote)
						{
							oldNote.scale.y /= playbackRate;
							oldNote.resizeByRatio(curStepCrochet / Conductor.stepCrochet);
						}

						if (right) sustainNote.x += FlxG.width / 2; // general offset
						else if(ClientPrefs.data.middleScroll)
						{
							sustainNote.x += 310;
							if(noteColumn > 1) //Up and Right
								sustainNote.x += FlxG.width / 2 + 25;
						}
					}
				}

				if (right)
				{
					swagNote.x += FlxG.width / 2; // general offset
				}
				else if(ClientPrefs.data.middleScroll)
				{
					swagNote.x += 310;
					if(noteColumn > 1) //Up and Right
					{
						swagNote.x += FlxG.width / 2 + 25;
					}
				}
				if(!noteTypes.contains(swagNote.noteType))
					noteTypes.push(swagNote.noteType);

				oldNote = swagNote;
			}
		}
		trace('["${SONG.song.toUpperCase()}" CHART INFO]: Ghost Notes Cleared: $ghostNotesCaught');
		for (event in songData.events) //Event Notes
			for (i in 0...event[1].length)
				makeEvent(event, i);

		unspawnNotes.sort(sortByTime);
		generatedMusic = true;
	}

	// called only once per different event (Used for precaching)
	function eventPushed(event:EventNote) {
		eventPushedUnique(event);
		if(eventsPushed.contains(event.event)) {
			return;
		}

		stagesFunc(function(stage:BaseStage) stage.eventPushed(event));
		eventsPushed.push(event.event);
	}

	// called by every event with the same name
	function eventPushedUnique(event:EventNote) {
		if(psychlua.HypnoCompat.current != null) return;
		switch(event.event) {
			case "Change Character":
				var charType:Int = 0;
				switch(event.value1.toLowerCase()) {
					case 'gf' | 'girlfriend':
						charType = 2;
					case 'dad' | 'opponent':
						charType = 1;
					default:
						var val1:Int = Std.parseInt(event.value1);
						if(Math.isNaN(val1)) val1 = 0;
						charType = val1;
				}

				var newCharacter:String = event.value2;
				addCharacterToList(newCharacter, charType);

			case 'Play Sound':
				Paths.sound(event.value1); //Precache sound
		}
		stagesFunc(function(stage:BaseStage) stage.eventPushedUnique(event));
	}

	function eventEarlyTrigger(event:EventNote):Float {
		var returnedValue:Null<Float> = callOnScripts('eventEarlyTrigger', [event.event, event.value1, event.value2, event.strumTime], true);
		if(returnedValue != null && returnedValue != 0) {
			return returnedValue;
		}

		switch(event.event) {
			case 'Kill Henchmen': //Better timing so that the kill sound matches the beat intended
				return 280; //Plays 280ms before the actual position
		}
		return 0;
	}

	public static function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);

	function makeEvent(event:Array<Dynamic>, i:Int)
	{
		var subEvent:EventNote = {
			strumTime: event[0] + ClientPrefs.data.noteOffset,
			event: event[1][i][0],
			value1: event[1][i][1],
			value2: event[1][i][2]
		};
		eventNotes.push(subEvent);
		allEvents.push(subEvent);
		eventPushed(subEvent);
		callOnScripts('onEventPushed', [subEvent.event, subEvent.value1 != null ? subEvent.value1 : '', subEvent.value2 != null ? subEvent.value2 : '', subEvent.strumTime]);
	}

	public var skipArrowStartTween:Bool = false; //for lua
	private function generateStaticArrows(player:Int):Void
	{
		var strumLineX:Float = ClientPrefs.data.middleScroll ? STRUM_X_MIDDLESCROLL : STRUM_X;
		var strumLineY:Float = ClientPrefs.data.downScroll ? (FlxG.height - 150) : 50;
		var bf:Bool = player == 1; // whose strums these are; from here on 'player' is whether they're this player's
		player = bf != opponentPlay ? 1 : 0;
		if(closeOpponentStrumGap && !ClientPrefs.data.middleScroll) strumLineX = -34; // both fit on a 4:3 screen
		for (i in 0...4)
		{
			// FlxG.log.add(i);
			var targetAlpha:Float = 1;
			if (player < 1)
			{
				if(!ClientPrefs.data.opponentStrums) targetAlpha = 0;
				else if(ClientPrefs.data.middleScroll) targetAlpha = 0.35;
			}

			var babyArrow:StrumNote = new StrumNote(strumLineX, strumLineY, i, player);
			babyArrow.downScroll = ClientPrefs.data.downScroll;
			if (!storyMode && !skipArrowStartTween)
			{
				//babyArrow.y -= 10;
				babyArrow.alpha = 0;
				FlxTween.tween(babyArrow, {/*y: babyArrow.y + 10,*/ alpha: targetAlpha}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i)});
			}
			else babyArrow.alpha = targetAlpha;

			if (player != 1 && ClientPrefs.data.middleScroll)
			{
				babyArrow.x += 310;
				if(i > 1) { //Up and Right
					babyArrow.x += FlxG.width / 2 + 25;
				}
			}
			(bf ? playerStrums : opponentStrums).add(babyArrow);

			strumLineNotes.add(babyArrow);
			babyArrow.playerPosition();
			if(opponentSide) babyArrow.x += FlxG.width / 2 * (player == 1 ? -1 : 1);
			#if mobile if(camNotes != null) mobileStrum(babyArrow, player, i); #end
			if(player == 1) lanHomes[i] = {x: babyArrow.x, y: babyArrow.y, scale: babyArrow.scale.x};
		}
	}

	#if mobile
	// Phone middlescroll, as in FNF's mobile version: your strums centred near the bottom, spread wide (TouchControls.LANE_PITCH),
	// each over its touch lane; the opponent's small in the top left with their notes rising to them.
	// Zoomed cameras size them, so the notes (put on the same cameras by mobileNote) move just as they always do.
	static inline final NOTES_ZOOM:Float = 1.0;
	static inline final OPP_ZOOM:Float = 0.5;
	function mobileStrum(strum:StrumNote, player:Int, i:Int)
	{
		var zoom:Float = player == 1 ? NOTES_ZOOM : OPP_ZOOM;
		var w:Float = strum.width * zoom, h:Float = strum.height * zoom; // as seen
		var x:Float, y:Float; // its centre on screen
		if(player == 1)
		{
			x = FlxG.width / 2 + (i - 1.5) * mobile.TouchControls.LANE_PITCH;
			y = (FlxG.height - h) * 0.95 - 24 + h / 2; // FNF mobile's height
		}
		else
		{
			x = 12 + w / 2 + i * (w + 4);
			y = 12 + h / 2;
			strum.downScroll = false;
		}
		strum.cameras = [player == 1 ? camNotes : camOpp];
		strum.x = FlxG.width / 2 + (x - FlxG.width / 2) / zoom - strum.width / 2; // a camera zooms about its middle
		strum.y = FlxG.height / 2 + (y - FlxG.height / 2) / zoom - strum.height / 2;
	}

	function mobileNote(note:Note)
	{
		note.cameras = [note.mine ? camNotes : camOpp];
		if(!note.mine && note.isSustainNote && note.parent != null) // the opponent's scroll up, so their holds are made as for upscroll
		{
			note.flipY = false;
			note.correctionOffset = note.parent.height / 2;
		}
	}
	#end

	override function openSubState(SubState:FlxSubState)
	{
		stagesFunc(function(stage:BaseStage) stage.openSubState(SubState));
		if (paused)
		{
			if (FlxG.sound.music != null)
			{
				FlxG.sound.music.pause();
				vocals.pause();
				opponentVocals.pause();
			}
			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = false);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = false);
		}

		super.openSubState(SubState);
	}

	public var canResync:Bool = true;
	override function closeSubState()
	{
		super.closeSubState();
		
		stagesFunc(function(stage:BaseStage) stage.closeSubState());
		if (paused)
		{
			if (FlxG.sound.music != null && !startingSong && canResync)
			{
				resyncVocals();
			}
			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = true);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = true);
			pauseVideos(false);

			paused = false;
			callOnScripts('onResume');
			resetRPC(startTimer != null && startTimer.finished);
		}
	}

	#if DISCORD_ALLOWED
	override public function onFocus():Void
	{
		super.onFocus();
		if (!paused && health > 0)
		{
			resetRPC(Conductor.songPosition > 0.0);
		}
	}

	override public function onFocusLost():Void
	{
		super.onFocusLost();
		if (!paused && health > 0 && autoUpdateRPC)
		{
			DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		}
	}
	#end

	// Updating Discord Rich Presence.
	public var autoUpdateRPC:Bool = true; //performance setting for custom RPC things
	function resetRPC(?showTime:Bool = false)
	{
		#if DISCORD_ALLOWED
		if(!autoUpdateRPC) return;

		if (showTime)
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength - Conductor.songPosition - ClientPrefs.data.noteOffset);
		else
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		#end
	}

	function resyncVocals():Void
	{
		if(finishTimer != null || skip != null) return;

		trace('resynced vocals at ' + Math.floor(Conductor.songPosition));

		FlxG.sound.music.play();
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;

		var checkVocals = [vocals, opponentVocals];
		for (voc in checkVocals)
		{
			if (FlxG.sound.music.time < vocals.length)
			{
				voc.time = FlxG.sound.music.time;
				#if FLX_PITCH voc.pitch = playbackRate; #end
				voc.play();
			}
			else voc.pause();
		}
	}

	public var paused:Bool = false;
	public var canReset:Bool = true;
	var startedCountdown:Bool = false;
	var canPause:Bool = true;
	var freezeCamera:Bool = false;
	var allowDebugKeys:Bool = true;

	public static var skipTarget:Float = -1; // where to skip to once the song has restarted
	public var skip:backend.SongSkip = null;
	public var timeSkipped:Bool = false; // so there's no score to save
	public function skipTime(target:Float)
	{
		timeSkipped = changedDifficulty = true;
		MegaAchievements.disqualify();
		skip = new backend.SongSkip.PsychSkip(this, target);
	}

	override function tryUpdate(elapsed:Float)
	{
		if(skip != null && skip.running()) skip.update();
		else updateOnce(elapsed);
	}

	function updateOnce(elapsed:Float) super.tryUpdate(elapsed);


	override public function update(elapsed:Float)
	{
		// The middle of the game stays in the middle of the window, however wide a script makes that or wherever it moves the cameras
		if(FlxG.scaleMode is NarrowScaleMode) FlxG.game.x = (FlxG.stage.window.width * FlxG.stage.window.scale - camGame.width * FlxG.scaleMode.scale.x) / 2 - camGame.x * FlxG.scaleMode.scale.x;

		if(breakTimer != null) breakTimer.tick(Conductor.songPosition, elapsed);
		if(!inCutscene && !paused && !freezeCamera) {
			FlxG.camera.followLerp = 0.04 * cameraSpeed * playbackRate;
			var idleAnim:Bool = (boyfriend.getAnimationName().startsWith('idle') || boyfriend.getAnimationName().startsWith('danceLeft') || boyfriend.getAnimationName().startsWith('danceRight'));
			if(!startingSong && !endingSong && idleAnim) {
				boyfriendIdleTime += elapsed;
				if(boyfriendIdleTime >= 0.15) { // Kind of a mercy thing for making the achievement easier to get as it's apparently frustrating to some playerss
					boyfriendIdled = true;
				}
			} else {
				boyfriendIdleTime = 0;
			}
		}
		else FlxG.camera.followLerp = 0;
		callOnScripts('onUpdate', [elapsed]);

		super.update(elapsed);

		setOnScripts('curDecStep', curDecStep);
		setOnScripts('curDecBeat', curDecBeat);

		if(botplayTxt != null && botplayTxt.visible) {
			botplaySine += 180 * elapsed;
			botplayTxt.alpha = 1 - Math.sin((Math.PI * botplaySine) / 180);
		}

		if (startedCountdown && canPause && skip == null && (backend.Lan.connected ? backend.Lan.holdToPause(controls.pressed('pause')) || backend.Lan.takePause() : controls.PAUSE)) // LAN: held 2 seconds, or the other player paused
		{
			var ret:Dynamic = callOnScripts('onPause', null, true);
			if(ret != LuaUtils.Function_Stop || backend.Lan.connected) { // LAN: always the pause both share; a mod's own pause menu (Hypno's) could never resume the match, and opening this one replaces it
				openPauseMenu();
			}
		}

		if(!endingSong && !inCutscene && allowDebugKeys && !backend.Lan.connected && !backend.Lan.hosting) // no editors in multiplayer
		{
			if (controls.justPressed('debug_1'))
				openChartEditor();
			else if (controls.justPressed('debug_2'))
				openCharacterEditor();
		}

		if(backend.Lan.connected) health = backend.Lan.health;
		if (healthBar.bounds.max != null && health > healthBar.bounds.max)
			health = healthBar.bounds.max;

		updateIconsScale(elapsed);
		updateIconsPosition();

		if (startedCountdown && !paused)
		{
			Conductor.songPosition += elapsed * 1000 * playbackRate;
			if (Conductor.songPosition >= Conductor.offset && skip == null)
			{
				Conductor.songPosition = FlxMath.lerp(FlxG.sound.music.time + Conductor.offset, Conductor.songPosition, Math.exp(-elapsed * 5));
				var timeDiff:Float = (FlxG.sound.music.time + Conductor.offset) - Conductor.songPosition;
				if (Math.abs(timeDiff) > 1000 * playbackRate)
					Conductor.songPosition = Conductor.songPosition + 1000 * FlxMath.signOf(timeDiff);
			}
			// LAN: a script that pauses the song (Fatality does, before it closes the game) would stop this player's match; it plays on
			if ((backend.Lan.connected || backend.LineProcess.forceLan) && !startingSong && !endingSong && FlxG.sound.music != null && !FlxG.sound.music.playing
				&& FlxG.sound.music.time > 0 && FlxG.sound.music.time < FlxG.sound.music.length - 500)
				resyncVocals();
		}

		if (startingSong)
		{
			if (startedCountdown && Conductor.songPosition >= Conductor.offset)
				startSong();
			else if(!startedCountdown)
				Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
		}
		else if (!paused && updateTime)
		{
			var curTime:Float = Math.max(0, Conductor.songPosition - ClientPrefs.data.noteOffset);
			songPercent = (curTime / songLength);

			var songCalc:Float = (songLength - curTime);
			if(ClientPrefs.data.timeBarType == 'Time Elapsed') songCalc = curTime;

			var secondsTotal:Int = Math.floor(songCalc / 1000);
			if(secondsTotal < 0) secondsTotal = 0;

			if(ClientPrefs.data.timeBarType != 'Song Name')
				timeTxt.text = FlxStringUtil.formatTime(secondsTotal, false);
		}

		if (camZooming)
		{
			var decay:Float = (gameplayCam.sonicEngine ? 6.25 : 3.125) * camZoomingDecay * playbackRate;
			FlxG.camera.zoom = FlxMath.lerp(defaultCamZoom + defaultCamZoomAdd, FlxG.camera.zoom, Math.exp(-elapsed * decay));
			camHUD.zoom = FlxMath.lerp(defaultHudZoom, camHUD.zoom, Math.exp(-elapsed * decay));
		}
		gameplayCam.update(elapsed); // after the above, which would otherwise undo a script's zoom tween

		FlxG.watch.addQuick("secShit", curSection);
		FlxG.watch.addQuick("beatShit", curBeat);
		FlxG.watch.addQuick("stepShit", curStep);

		// RESET = Quick Game Over Screen
		if (!ClientPrefs.data.noReset && controls.RESET && canReset && !backend.Lan.connected && !inCutscene && startedCountdown && !endingSong)
		{
			health = 0;
			trace("RESET = True");
		}
		doDeathCheck();

		if (unspawnNotes[0] != null)
		{
			var time:Float = spawnTime * playbackRate;
			if(songSpeed < 1) time /= songSpeed;
			if(unspawnNotes[0].multSpeed < 1) time /= unspawnNotes[0].multSpeed;

			while (unspawnNotes.length > 0 && unspawnNotes[0].strumTime - Conductor.songPosition < time)
			{
				var dunceNote:Note = unspawnNotes[0];
				notes.insert(0, dunceNote);
				dunceNote.spawned = true;
				#if mobile if(camNotes != null) mobileNote(dunceNote); #end

				callOnLuas('onSpawnNote', [notes.members.indexOf(dunceNote), dunceNote.noteData, dunceNote.noteType, dunceNote.isSustainNote, dunceNote.strumTime]);
				callOnHScript('onSpawnNote', [dunceNote]);

				var index:Int = unspawnNotes.indexOf(dunceNote);
				unspawnNotes.splice(index, 1);
				if(backend.Lan.connected && (!dunceNote.mine || backend.Lan.spectating) && (dunceNote.noteType != backend.Lan.cpuPart || dunceNote.noteType == ''))
				{
					dunceNote.lanLate = dunceNote.isSustainNote && dunceNote.parent != null ? dunceNote.parent.lanLate : backend.Lan.late();
					dunceNote.strumTime += dunceNote.lanLate;
				}
			}
		}

		keepPlayable(); // before the notes follow the strums

		if (generatedMusic)
		{
			if(!inCutscene)
			{
				if(!cpuControlled)
					keysCheck();
				else
					playerDance();

				if(notes.length > 0)
				{
					if(startedCountdown)
					{
						var fakeCrochet:Float = (60 / SONG.bpm) * 1000;
						var i:Int = 0;
						while(i < notes.length)
						{
							var daNote:Note = notes.members[i];
							if(daNote == null || !daNote.exists) // killed by a script; staying on it would freeze the game
							{
								if(daNote == null) i++;
								else notes.remove(daNote, true);
								continue;
							}

							var strumGroup:FlxTypedGroup<StrumNote> = playerStrums;
							if(!daNote.mustPress) strumGroup = opponentStrums;

							var strum:StrumNote = strumGroup.members[daNote.noteData];
							daNote.followStrumNote(strum, fakeCrochet, songSpeed / playbackRate);
							if(!noModcharts) modManager.placeNote(this, daNote, strum);

							// LAN: the other player's character sings along with the song, only their notes wait for word of a hit
							if(daNote.lanLate > 0 && !daNote.lanSang && !daNote.lanMissed && !daNote.wasGoodHit && !daNote.ignoreNote && !daNote.hitCausesMiss && !lanOwnAnims
								&& daNote.strumTime - daNote.lanLate <= Conductor.songPosition)
							{
								daNote.lanSang = true;
								if(daNote.mine) playerSing(daNote);
								else opponentSing(daNote);
							}

							if(daNote.mine)
							{
								if(cpuControlled && !daNote.blockHit && daNote.canBeHit && (daNote.isSustainNote || daNote.strumTime <= Conductor.songPosition)
									&& (!backend.Lan.spectating || (!backend.Lan.watching && !daNote.lanMissed) || (daNote.isSustainNote && daNote.parent != null && daNote.parent.wasGoodHit && !daNote.lanMissed))) // LAN, watching: BF's player hits the heads
									goodNoteHit(daNote);
							}
							else if (daNote.wasGoodHit && !daNote.hitByOpponent && !daNote.ignoreNote)
								opponentNoteHit(daNote);

							if(daNote.isSustainNote && strum.sustainReduce) daNote.clipToStrumNote(strum);

							// Kill extremely late notes and cause misses
							if (Conductor.songPosition - daNote.strumTime > noteKillOffset + (backend.Lan.watching && !daNote.mine && !daNote.hitByOpponent ? 300 * playbackRate : 0)) // LAN: the other player's miss comes a moment later, and is seen
							{
								if (daNote.mine && !cpuControlled && !daNote.ignoreNote && !endingSong && (daNote.tooLate || !daNote.wasGoodHit))
									noteMiss(daNote);

								daNote.active = daNote.visible = false;
								invalidateNote(daNote);
							}
							if(daNote.exists) i++;
						}
					}
					else
					{
						notes.forEachAlive(function(daNote:Note)
						{
							daNote.canBeHit = false;
							daNote.wasGoodHit = false;
						});
					}
				}
			}
			checkEventNote();
		}

		#if debug
		if(!endingSong && !startingSong) {
			if (FlxG.keys.justPressed.ONE) {
				KillNotes();
				FlxG.sound.music.onComplete();
			}
			if(FlxG.keys.justPressed.TWO) { //Go 10 seconds into the future :O
				setSongTime(Conductor.songPosition + 10000);
				clearNotesBefore(Conductor.songPosition);
			}
		}
		#end

		setOnScripts('botPlay', cpuControlled);
		if(!noModcharts) modManager.update(this);
		callOnScripts('onUpdatePost', [elapsed]);
		if(lanTrio) lanTrioBar();
		if(noModcharts) holdStrums();
		keepPlayable(); // after the scripts, as it's drawn
		if(camMine != null) camMine.copy(camHUD, myNotesDue, opponentStrums.members, playerStrums.members);
		#if mobile
		if(camNotes != null) // the notes' cameras do what the HUD's does: beat zooms, fades, hiding
			for (cam in [camNotes, camOpp])
			{
				cam.zoom = camHUD.zoom * (cam == camNotes ? NOTES_ZOOM : OPP_ZOOM);
				cam.angle = camHUD.angle;
				cam.alpha = camHUD.alpha;
				cam.visible = camHUD.visible;
			}
		#end
	}

	// While this player has notes to hit, no script hides their arrows (Too Slow parks both sides' off the screen until each first sings)
	// or takes their keys away: in LAN, and in Play as Opponent, as mods often hide the opponent's. Anything else scripts do is left alone,
	// and so is all of it in the breaks between their notes.
	function keepPlayable()
	{
		myNotesDue = false;
		if(!backend.Lan.connected && !opponentPlay) return;
		if(!opponentPlay && songName == 'monochrome') // every Hypno's Lullaby's: Boyfriend's player doesn't see what's coming for the other
		{
			var duet:Bool = bloodPart(); // they sing it together
			for (i => strum in opponentStrums.members)
			{
				strum.visible = duet;
				if(!duet) continue;
				strum.x = playerStrums.members[i].x - FlxG.width / 2; // the mod keeps them off the screen
				strum.alpha = playerStrums.members[i].alpha;
			}
			for (note in notes.members) if(note != null && !note.mine) note.visible = duet;
		}

		// shortcut: undoes any speed a script gives the opponent's notes, also a deliberate one; mods use it to scatter notes nobody plays (Godspeed)
		if(opponentPlay) for (note in notes.members) if(note != null && note.exists && note.mine && note.multSpeed != 1) note.multSpeed = 1;
		var ownCameras:Bool = opponentPlay #if mobile && camNotes == null #end; // on top, whichever camera the mod put them on
		for (note in notes.members)
			if(note != null && note.exists && note.mine && (!note.ignoreNote || (opponentPlay && (note.noteType == null || note.noteType == ''))) && !note.wasGoodHit && !note.tooLate && note.strumTime - Conductor.songPosition < 1500 * playbackRate)
			{
				myNotesDue = true;
				note.visible = true;
				var least:Float = note.isSustainNote ? (opponentPlay ? 0.5 : 0.2) : (opponentPlay ? 0.8 : 0.3);
				if(note.alpha < least) note.alpha = least;
				if(ownCameras) note.cameras = null;
				if(ownCameras && lanScene[note.noteData]) // and the size it had there, with holds in one piece
				{
					var size:Float = lanHomes[note.noteData].scale;
					var piece:Bool = note.isSustainNote && note.animation.name != null && !note.animation.name.endsWith('end');
					note.scale.set(size, piece ? 0.46 * Conductor.stepCrochet * songSpeed / playbackRate / note.frameHeight : size);
				}
			}
		if(ownCameras) for (i => strum in myStrums().members) // a mod that put the opponent's arrows in its scene keeps moving them to places there (Gamebreaker)
		{
			if(strum == null || lanHomes[i] == null) continue;
			if(@:privateAccess strum._cameras != null) lanScene[i] = strum.camera != camHUD && strum.camera != camOther;
			if(!lanScene[i]) continue;
			var home = lanHomes[i];
			strum.setPosition(home.x, home.y);
			strum.scale.set(home.scale, home.scale);
			strum.direction = 90;
			strum.downScroll = ClientPrefs.data.downScroll;
			strum.cameras = null;
		}
		if(!myNotesDue) return;

		if(backend.Lan.connected && !backend.Lan.spectating) cpuControlled = false;
		boyfriend.stunned = false;
		canPress = true;
		if(strumsBlocked.contains(true)) strumsBlocked = [];
		noteGroup.visible = strumLineNotes.visible = notes.visible = true;
		if(ownCameras) for (group in [(strumLineNotes:FlxBasic), notes]) group.cameras = noteGroup.members.contains(group) ? null : [camHUD]; // one a mod took out of it has no other camera
		for (i => strum in myStrums().members)
		{
			if(strum == null) continue;
			var home = lanHomes[i];
			if(ownCameras) strum.cameras = null;
			if(!ownCameras) for (cam in [camHUD, strum.camera]) // the opponent's own camera stays by itself
			{
				if(cam == null || cam == camGame) continue;
				cam.visible = true;
				if(cam.alpha < 0.5) cam.alpha = 0.5;
				if(Math.abs(cam.x) > FlxG.width / 2) cam.x = 0;
				if(Math.abs(cam.y) > FlxG.height / 2) cam.y = 0;
			}
			strum.visible = true;
			var least:Float = opponentPlay ? 0.8 : 0.4;
			if(strum.alpha < least) strum.alpha = least;
			if(home == null) continue;
			var x:Float = strum.x + strum.width / 2, y:Float = strum.y + strum.height / 2;
			var cam:FlxCamera = ownCameras ? camMine : strum.camera;
			if(cam != null && cam != camGame) x = backend.NotesCamera.screenX(cam, x);
			if(x < 0 || x > FlxG.width) strum.x = home.x;
			if(y < 0 || y > FlxG.height) strum.y = home.y;
		}
	}
	var myNotesDue:Bool = false;

	// Hypno's Lullaby REBOOT's Monochrome: its blood part, where a shader on the HUD finds the notes by the blue the mod gives them and colours them
	inline function bloodPart():Bool
		return songName == 'monochrome' && Conductor.songPosition > 297090 && Conductor.songPosition < 329709 && Mods.currentModDirectory == "Hypno's Lullaby REBOOT Demo";

	// Playing the opponent, while there are notes to hit: above everything, and without Boyfriend's where a mod has both in one place
	override function draw()
	{
		if(skip != null && skip.running()) return;
		if(camMine == null || (!myNotesDue && !camMine.moved) || paused || bloodPart() || subState is CustomFadeTransition) // a mod's own substate goes on with the song
		{
			super.draw();
			return;
		}

		var hidden:Array<FlxSprite> = [];
		if(camMine.moved || backend.NotesCamera.overlap(opponentStrums.members, playerStrums.members, camMine.x - camHUD.x))
		{
			for (strum in playerStrums.members) if(strum != null && strum.visible) hidden.push(strum);
			for (note in notes.members) if(note != null && !note.mine && note.visible) hidden.push(note);
		}
		for (spr in hidden) spr.visible = false;
		var was = @:privateAccess noteGroup._cameras;
		noteGroup.cameras = [camMine];
		var moved:Array<FlxBasic> = [for (group in [(strumLineNotes:FlxBasic), notes]) if(group != null && !noteGroup.members.contains(group)) group]; // a mod can take them out of noteGroup, to put them behind something (Gamebreaker)
		for (group in moved) group.cameras = [camMine];
		super.draw();
		for (group in moved) group.cameras = [camHUD];
		noteGroup.cameras = was;
		for (spr in hidden) spr.visible = true;
	}
	var camMine:backend.NotesCamera = null;

	var lanHomes:Array<{x:Float, y:Float, scale:Float}> = []; // where this player's strums started
	var lanScene:Array<Bool> = []; // which of them a mod put in its scene

	// LAN: the other player hit or missed this note of theirs. line -2: BF's player's, for one watching, whose own notes those are.
	// -10 and below: a 3-way song's part (-10 - its slot), whose notes have its name as their type, on whichever lanes its script put them
	function lanRivalNote(hit:Bool, time:Float, lane:Int, line:Int)
	{
		if(lane < 0 || lane >= singAnimations.length) return;
		var part:String = line <= -10 ? backend.LanProto.TRIO_PARTS[-10 - line] : null;
		var bfSide:Bool = line == -2;
		var found:Note = null;
		for (note in notes.members)
		{
			if(note == null || !note.exists || (part != null ? note.noteType != part : note.mine != bfSide) || (part != null ? note.noteData % 4 : note.noteData) != lane) continue;
			if(Math.abs(note.strumTime - note.lanLate - time) < 2)
			{
				if(hit && (note.isSustainNote || note.hitByOpponent || (note.mine && note.wasGoodHit))) continue;
				found = note;
				if(!note.isSustainNote) break;
			}
			else if(!hit && note.isSustainNote && !note.lanMissed && note.parent != null && note.parent.strumTime - note.parent.lanLate < time + 2 && note.strumTime - note.lanLate > time) found = note; // what's left of a hold whose start was hit here, before word of the miss
		}
		if(part != null) bfSide = found != null && found.mine; // the part one watching sees as theirs
		if(hit)
		{
			if(found == null) return;
			if(bfSide)
			{
				goodNoteHit(found);
				return;
			}
			found.wasGoodHit = true; // and the notes' update plays it
			if(found.ignoreNote) opponentNoteHit(found); // except the ones a computer would leave
			return;
		}
		var tag:objects.LanNameTag = part != null ? lanTrioTags[-10 - line] : bfSide ? lanMyTag : lanRivalTag;
		if(tag != null) tag.missed();
		var char:Character = part != null ? trioChar(-10 - line) : bfSide ? playerChar() : opponentChar();
		if(found != null)
		{
			var head:Note = found.isSustainNote && found.parent != null ? found.parent : found;
			for (note in [found].concat(head.tail))
				if(note != null && note.exists)
				{
					note.lanMissed = true;
					note.multAlpha = 0.3;
				}
			if(found.gfNote) char = gf;
			noteScripts('Miss', found);
		}
		else for (note in lanHits) if(note.noteData == lane && Math.abs(note.strumTime - note.lanLate - time) < 2 && note.gfNote) char = gf;
		if(char == null || !char.hasMissAnimations || (found != null && found.noMissAnimation)) return;
		char.playAnim(char.singAnim(singAnimations[lane] + 'miss' + (found == null ? '' : found.animSuffix)), true);
		char.holdTimer = 0;
	}
	var lanOwnAnims:Bool = false; // a script picks their character's animations when a note is hit: they wait for that then
	var lanHits:Array<Note> = []; // the last ones the other side hit, which are destroyed by now: they may turn out to be missed
	var lanRivalTag:objects.LanNameTag;
	var lanMyTag:objects.LanNameTag;
	var lanTrioTags:Array<objects.LanNameTag> = [];

	// a 3-way song's characters, by slot (LanProto.TRIO_PARTS: Lord X, MX, Hypno)
	function trioChar(slot:Int):Character
		return slot == 0 ? gf : slot == 1 ? dad : boyfriend;

	var lanTrio:Bool = false; // this song is played 3-way; Lan.trio stays after it
	// a 3-way song's health bar: each part's share (Lan.shares) in its character's colour, mine on the right, each icon over the middle of its own
	function lanTrioBar()
	{
		if(healthBar == null || gf == null || !backend.Lan.selectDone) return;
		if(lanTrioTags.length == 0) // three parts: Lord X is GF here, MX the opponent, Hypno BF
			for (slot in 0...3)
			{
				var mine:Bool = backend.Lan.part == backend.LanProto.TRIO_PARTS[slot] && !backend.Lan.spectating;
				add(lanTrioTags[slot] = new objects.LanNameTag(backend.Lan.cpuPart == backend.LanProto.TRIO_PARTS[slot] ? 'CPU' : backend.Lan.sideNames(slot), mine ? 0xFFFFD84A : FlxColor.WHITE, () -> trioChar(slot)));
			}
		var mySlot:Int = backend.LanProto.TRIO_PARTS.indexOf(backend.Lan.part);
		var order:Array<Int> = [for (slot in [1, 0, 2]) if(slot != mySlot) slot].concat([mySlot]);
		if(lanTrioSegs.length == 0)
		{
			healthBar.leftBar.visible = healthBar.rightBar.visible = false;
			for (slot in 0...3)
			{
				var seg:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
				seg.origin.set();
				healthBar.insert(healthBar.members.indexOf(healthBar.bg), seg);
				lanTrioSegs.push(seg);
			}
		}
		var shares:Array<Float> = backend.Lan.shares, total:Float = shares[0] + shares[1] + shares[2];
		var x:Float = healthBar.x + healthBar.barOffset.x;
		var icon3:Dynamic = MusicBeatState.getVariables().get('iconP3');
		var icons:Array<HealthIcon> = [iconP1, iconP2];
		if(icon3 is HealthIcon) icons.push(icon3);
		for (slot in order)
		{
			var seg:FlxSprite = lanTrioSegs[slot], char:Character = trioChar(slot);
			var cpu:Bool = backend.Lan.cpuPart == backend.LanProto.TRIO_PARTS[slot]; // the computer's part has no share: its icon waits left of the bar
			var width:Float = cpu ? 0 : healthBar.barWidth * (total > 0 ? shares[slot] / total : 1 / 3);
			seg.visible = !cpu;
			seg.scale.set(Math.max(1, width), healthBar.barHeight);
			seg.setPosition(x, healthBar.y + healthBar.barOffset.y);
			seg.color = FlxColor.fromRGB(char.healthColorArray[0], char.healthColorArray[1], char.healthColorArray[2]);
			for (icon in icons)
				if(icon != null && icon.getCharacter() == char.healthIcon)
				{
					icon.x = cpu ? healthBar.x - icon.width - 40 : x + width / 2 - icon.width / 2;
					icon.y = healthBar.y + healthBar.height / 2 - icon.height / 2;
					if(icon.animation.curAnim != null && icon.animation.curAnim.numFrames > 1) icon.animation.curAnim.curFrame = !cpu && shares[slot] / total < 0.2 ? 1 : 0;
				}
			x += width;
		}
	}
	var lanTrioSegs:Array<FlxSprite> = [];

	// "Disable modcharts": the strums stay where they were when the song started, upright and unscaled by scripts
	function holdStrums()
	{
		if(startingSong) return;
		if(strumHome == null) strumHome = [for (strum in strumLineNotes) [strum.x, strum.y, strum.scale.x, strum.scale.y]];
		for (i => strum in strumLineNotes.members)
		{
			if(strum == null || i >= strumHome.length) continue;
			strum.x = strumHome[i][0];
			strum.y = strumHome[i][1];
			strum.scale.set(strumHome[i][2], strumHome[i][3]);
			strum.angle = 0;
			strum.direction = 90;
		}
		camHUD.angle = 0;
	}

	// Health icon updaters
	public dynamic function updateIconsScale(elapsed:Float)
	{
		var mult:Float = FlxMath.lerp(1, iconP1.scale.x, Math.exp(-elapsed * 9 * playbackRate));
		iconP1.scale.set(mult, mult);
		iconP1.updateHitbox();

		var mult:Float = FlxMath.lerp(1, iconP2.scale.x, Math.exp(-elapsed * 9 * playbackRate));
		iconP2.scale.set(mult, mult);
		iconP2.updateHitbox();
	}

	public dynamic function updateIconsPosition()
	{
		var iconOffset:Int = 26;
		iconP1.x = healthBar.barCenter + (150 * iconP1.scale.x - 150) / 2 - iconOffset;
		iconP2.x = healthBar.barCenter - (150 * iconP2.scale.x) / 2 - iconOffset * 2;
	}

	var iconsAnimations:Bool = true;
	function set_health(value:Float):Float // You can alter how icon animations work here
	{
		if(backend.Lan.connected) value = backend.Lan.health; // whatever the notes and scripts do
		value = FlxMath.roundDecimal(value, 5); //Fix Float imprecision
		if(!iconsAnimations || healthBar == null || !healthBar.enabled || healthBar.valueFunction == null)
		{
			health = value;
			return health;
		}

		// update health bar
		health = value;
		var newPercent:Null<Float> = FlxMath.remapToRange(FlxMath.bound(healthBar.valueFunction(), healthBar.bounds.min, healthBar.bounds.max), healthBar.bounds.min, healthBar.bounds.max, 0, 100);
		healthBar.percent = (newPercent != null ? newPercent : 0);

		iconP1.showLosing(healthBar.percent < 20);
		iconP2.showLosing(healthBar.percent > 80);
		return health;
	}

	// Videos that scripts play mid-song (any kind: they all run on hxvlc's Video) keep going under the pause menu by themselves
	var pausedVideos:Array<Dynamic> = [];
	function pauseVideos(pause:Bool)
	{
		#if VIDEOS_ALLOWED
		if(!pause)
		{
			for (video in pausedVideos) video.resume();
			pausedVideos = [];
			return;
		}
		for (video in backend.SongSkip.playingVideos())
		{
			video.pause();
			pausedVideos.push(video);
		}
		#end
	}

	function openPauseMenu()
	{
		MegaAchievements.pause(Conductor.songPosition);
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		persistentDraw = true;
		paused = true;

		if(FlxG.sound.music != null) {
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}
		if(!cpuControlled)
		{
			for (note in myStrums())
				if(note.animation.curAnim != null && note.animation.curAnim.name != 'static')
				{
					note.playAnim('static');
					note.resetAnim = 0;
				}
		}
		pauseVideos(true);
		openSubState(backend.Lan.connected ? new substates.LanPauseSubState() : new PauseSubState());

		#if DISCORD_ALLOWED
		if(autoUpdateRPC) DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		#end
	}

	function openChartEditor()
	{
		canResync = false;
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		chartingMode = true;
		paused = true;

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		if(vocals != null)
			vocals.pause();
		if(opponentVocals != null)
			opponentVocals.pause();

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Chart Editor", null, null, true);
		DiscordClient.resetClientID();
		#end

		MusicBeatState.switchState(new ChartingState());
	}

	function openCharacterEditor()
	{
		canResync = false;
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		paused = true;

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		if(vocals != null)
			vocals.pause();
		if(opponentVocals != null)
			opponentVocals.pause();

		#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
		MusicBeatState.switchState(new CharacterEditorState(SONG.player2));
	}

	public var isDead:Bool = false; //Don't mess with this on Lua!!!
	public var gameOverTimer:FlxTimer;
	function doDeathCheck(?skipHealthCheck:Bool = false) {
		if (((skipHealthCheck && instakillOnMiss) || health <= 0) && !practiceMode && !backend.Lan.connected && !isDead && gameOverTimer == null)
		{
			var ret:Dynamic = callOnScripts('onGameOver', null, true);
			if(ret != LuaUtils.Function_Stop) MegaAchievements.psychDeath(this);
			if(ret != LuaUtils.Function_Stop && ClientPrefs.getGameplaySetting('instantrestart')) // gameplay modifier: straight back to the start
			{
				deathCounter++;
				isDead = true;
				PauseSubState.restartSong(true);
				return true;
			}
			if(ret != LuaUtils.Function_Stop)
			{
				FlxG.animationTimeScale = 1;
				boyfriend.stunned = true;
				deathCounter++;

				paused = true;
				canResync = false;
				canPause = false;
				#if VIDEOS_ALLOWED
				if(videoCutscene != null)
				{
					videoCutscene.destroy();
					videoCutscene = null;
				}
				#end

				persistentUpdate = false;
				persistentDraw = false;
				FlxTimer.globalManager.clear();
				FlxTween.globalManager.clear();
				FlxG.camera.setFilters([]);

				if(GameOverSubstate.deathDelay > 0)
				{
					gameOverTimer = new FlxTimer().start(GameOverSubstate.deathDelay, function(_)
					{
						vocals.stop();
						opponentVocals.stop();
						FlxG.sound.music.stop();
						openSubState(new GameOverSubstate(boyfriend));
						gameOverTimer = null;
					});
				}
				else
				{
					vocals.stop();
					opponentVocals.stop();
					FlxG.sound.music.stop();
					openSubState(new GameOverSubstate(boyfriend));
				}

				// MusicBeatState.switchState(new GameOverState(boyfriend.getScreenPosition().x, boyfriend.getScreenPosition().y));

				#if DISCORD_ALLOWED
				// Game Over doesn't get his its variable because it's only used here
				if(autoUpdateRPC) DiscordClient.changePresence("Game Over - " + detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
				#end
				isDead = true;
				return true;
			}
		}
		return false;
	}

	public function checkEventNote() {
		while(eventNotes.length > 0) {
			var leStrumTime:Float = eventNotes[0].strumTime;
			if(Conductor.songPosition < leStrumTime) {
				return;
			}

			var value1:String = '';
			if(eventNotes[0].value1 != null)
				value1 = eventNotes[0].value1;

			var value2:String = '';
			if(eventNotes[0].value2 != null)
				value2 = eventNotes[0].value2;

			triggerEvent(eventNotes[0].event, value1, value2, leStrumTime);
			eventNotes.shift();
		}
	}

	public function triggerEvent(eventName:String, value1:String, value2:String, strumTime:Float) {
		var flValue1:Null<Float> = Std.parseFloat(value1);
		var flValue2:Null<Float> = Std.parseFloat(value2);
		if(Math.isNaN(flValue1)) flValue1 = null;
		if(Math.isNaN(flValue2)) flValue2 = null;

		if(nightmareVision) psychlua.ModCompat.nightmareEvent(this, eventName, value1, value2);

		if(psychlua.HypnoCompat.current == null || eventName == 'Add Camera Zoom') switch(eventName) { // that mod's scripts have their own
			case 'Hey!':
				var value:Int = 2;
				switch(value1.toLowerCase().trim()) {
					case 'bf' | 'boyfriend' | '0':
						value = 0;
					case 'gf' | 'girlfriend' | '1':
						value = 1;
				}

				if(flValue2 == null || flValue2 <= 0) flValue2 = 0.6;

				if(value != 0) {
					if(dad.curCharacter.startsWith('gf')) { //Tutorial GF is actually Dad! The GF is an imposter!! ding ding ding ding ding ding ding, dindinding, end my suffering
						dad.playAnim('cheer', true);
						dad.specialAnim = true;
						dad.heyTimer = flValue2;
					} else if (gf != null) {
						gf.playAnim('cheer', true);
						gf.specialAnim = true;
						gf.heyTimer = flValue2;
					}
				}
				if(value != 1) {
					boyfriend.playAnim('hey', true);
					boyfriend.specialAnim = true;
					boyfriend.heyTimer = flValue2;
				}

			case 'Set GF Speed':
				if(flValue1 == null || flValue1 < 1) flValue1 = 1;
				gfSpeed = Math.round(flValue1);

			case 'Add Camera Zoom':
				if(ClientPrefs.data.camZooms && FlxG.camera.zoom < 1.35) {
					if(flValue1 == null) flValue1 = 0.015;
					if(flValue2 == null) flValue2 = 0.03;

					FlxG.camera.zoom += flValue1;
					camHUD.zoom += flValue2;
				}

			case 'Play Animation':
				//trace('Anim to play: ' + value1);
				var char:Character = dad;
				switch(value2.toLowerCase().trim()) {
					case 'bf' | 'boyfriend':
						char = boyfriend;
					case 'gf' | 'girlfriend':
						char = gf;
					default:
						if(flValue2 == null) flValue2 = 0;
						switch(Math.round(flValue2)) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.playAnim(value1, true);
					char.specialAnim = true;
				}

			case 'Camera Follow Pos':
				if(camFollow != null)
				{
					isCameraOnForcedPos = false;
					if(flValue1 != null || flValue2 != null)
					{
						isCameraOnForcedPos = true;
						if(flValue1 == null) flValue1 = 0;
						if(flValue2 == null) flValue2 = 0;
						camFollow.x = flValue1;
						camFollow.y = flValue2;
					}
				}

			case 'Alt Idle Animation':
				var char:Character = dad;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						char = gf;
					case 'boyfriend' | 'bf':
						char = boyfriend;
					default:
						var val:Int = Std.parseInt(value1);
						if(Math.isNaN(val)) val = 0;

						switch(val) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.idleSuffix = value2;
					char.recalculateDanceIdle();
				}

			case 'Screen Shake':
				var valuesArray:Array<String> = [value1, value2];
				var targetsArray:Array<FlxCamera> = [camGame, camHUD];
				for (i in 0...targetsArray.length) {
					var split:Array<String> = valuesArray[i].split(',');
					var duration:Float = 0;
					var intensity:Float = 0;
					if(split[0] != null) duration = Std.parseFloat(split[0].trim());
					if(split[1] != null) intensity = Std.parseFloat(split[1].trim());
					if(Math.isNaN(duration)) duration = 0;
					if(Math.isNaN(intensity)) intensity = 0;

					if(duration > 0 && intensity != 0) {
						targetsArray[i].shake(intensity, duration);
					}
				}


			case 'Change Character':
				var charType:Int = 0;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						charType = 2;
					case 'dad' | 'opponent':
						charType = 1;
					default:
						charType = Std.parseInt(value1);
						if(Math.isNaN(charType)) charType = 0;
				}

				switch(charType) {
					case 0:
						if(boyfriend.curCharacter != value2) {
							if(!boyfriendMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var lastChar:Character = boyfriend;
							var lastAlpha:Float = boyfriend.alpha;
							boyfriend.alpha = 0.00001;
							boyfriend = boyfriendMap.get(value2);
							boyfriend.alpha = lastAlpha;
							#if HSCRIPT_ALLOWED if(codename != null) codename.swapIn('bf', lastChar, lastAlpha, boyfriend); #end
							iconP1.changeIcon(boyfriend.healthIcon);
						}
						setOnScripts('boyfriendName', boyfriend.curCharacter);

					case 1:
						if(dad.curCharacter != value2) {
							if(!dadMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var wasGf:Bool = dad.curCharacter.startsWith('gf-') || dad.curCharacter == 'gf';
							var lastChar:Character = dad;
							var lastAlpha:Float = dad.alpha;
							dad.alpha = 0.00001;
							dad = dadMap.get(value2);
							if(!dad.curCharacter.startsWith('gf-') && dad.curCharacter != 'gf') {
								if(wasGf && gf != null) {
									gf.visible = true;
								}
							} else if(gf != null) {
								gf.visible = false;
							}
							dad.alpha = lastAlpha;
							#if HSCRIPT_ALLOWED if(codename != null) codename.swapIn('dad', lastChar, lastAlpha, dad); #end
							iconP2.changeIcon(dad.healthIcon);
						}
						setOnScripts('dadName', dad.curCharacter);

					case 2:
						if(gf != null)
						{
							if(gf.curCharacter != value2)
							{
								if(!gfMap.exists(value2)) {
									addCharacterToList(value2, charType);
								}

								var lastChar:Character = gf;
								var lastAlpha:Float = gf.alpha;
								gf.alpha = 0.00001;
								gf = gfMap.get(value2);
								gf.alpha = lastAlpha;
								#if HSCRIPT_ALLOWED if(codename != null) codename.swapIn('gf', lastChar, lastAlpha, gf); #end
							}
							setOnScripts('gfName', gf.curCharacter);
						}
				}
				reloadHealthBarColors();

			case 'Change Scroll Speed':
				if (songSpeedType != "constant")
				{
					if(flValue1 == null) flValue1 = 1;
					if(flValue2 == null) flValue2 = 0;

					var newValue:Float = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed') * flValue1;
					if(flValue2 <= 0)
						songSpeed = newValue;
					else
						songSpeedTween = FlxTween.tween(this, {songSpeed: newValue}, flValue2 / playbackRate, {ease: FlxEase.linear, onComplete:
							function (twn:FlxTween)
							{
								songSpeedTween = null;
							}
						});
				}

			case 'Set Property':
				try
				{
					var trueValue:Dynamic = value2.trim();
					if (trueValue == 'true' || trueValue == 'false') trueValue = trueValue == 'true';
					else if (flValue2 != null) trueValue = flValue2;
					else trueValue = value2;

					var split:Array<String> = value1.split('.');
					if(split.length > 1) {
						LuaUtils.setVarInArray(LuaUtils.getPropertyLoop(split), split[split.length-1], trueValue);
					} else {
						LuaUtils.setVarInArray(this, value1, trueValue);
					}
				}
				catch(e:haxe.Exception)
				{
					var len:Int = e.message.indexOf('\n') + 1;
					if(len <= 0) len = e.message.length;
					#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
					addTextToDebug('ERROR ("Set Property" Event) - ' + e.message.substr(0, len), FlxColor.RED);
					#else
					FlxG.log.warn('ERROR ("Set Property" Event) - ' + e.message.substr(0, len));
					#end
				}

			case 'Play Sound':
				if(flValue2 == null) flValue2 = 1;
				FlxG.sound.play(Paths.sound(value1), flValue2);
		}

		gameplayCam.event(eventName, value1, value2);
		stagesFunc(function(stage:BaseStage) stage.eventCalled(eventName, value1, value2, flValue1, flValue2, strumTime));
		callOnScripts('onEvent', [eventName, value1, value2, strumTime]);
	}

	public function moveCameraSection(?sec:Null<Int>):Void {
		#if HSCRIPT_ALLOWED if(codename != null) codename.lastFollow.set(camFollow.x, camFollow.y); #end
		if(sec == null) sec = curSection;
		if(sec < 0) sec = 0;

		if(SONG.notes[sec] == null) return;

		if (gf != null && SONG.notes[sec].gfSection)
		{
			moveCameraToGirlfriend();
			callOnScripts('onMoveCamera', ['gf']);
			return;
		}

		var isDad:Bool = (SONG.notes[sec].mustHitSection != true);
		whosTurn = isDad ? 'dad' : 'bf';
		moveCamera(isDad);
		if (isDad)
			callOnScripts('onMoveCamera', ['dad']);
		else
			callOnScripts('onMoveCamera', ['boyfriend']);
	}
	
	public function moveCameraToGirlfriend()
	{
		camFollow.setPosition(gf.getMidpoint().x, gf.getMidpoint().y);
		camFollow.x += gf.cameraPosition[0] + girlfriendCameraOffset[0];
		camFollow.y += gf.cameraPosition[1] + girlfriendCameraOffset[1];
		tweenCamIn();
	}

	var cameraTwn:FlxTween;
	public function moveCamera(isDad:Bool)
	{
		if(isDad)
		{
			if(dad == null) return;
			camFollow.setPosition(dad.getMidpoint().x + 150, dad.getMidpoint().y - 100);
			camFollow.x += dad.cameraPosition[0] + opponentCameraOffset[0];
			camFollow.y += dad.cameraPosition[1] + opponentCameraOffset[1];
			tweenCamIn();
		}
		else
		{
			if(boyfriend == null) return;
			camFollow.setPosition(boyfriend.getMidpoint().x - 100, boyfriend.getMidpoint().y - 100);
			camFollow.x -= boyfriend.cameraPosition[0] - boyfriendCameraOffset[0];
			camFollow.y += boyfriend.cameraPosition[1] + boyfriendCameraOffset[1];

			if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1)
			{
				cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1}, (Conductor.stepCrochet * 4 / 1000), {ease: FlxEase.elasticInOut, onComplete:
					function (twn:FlxTween)
					{
						cameraTwn = null;
					}
				});
			}
		}
	}

	public function tweenCamIn() {
		if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1.3) {
			cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1.3}, (Conductor.stepCrochet * 4 / 1000), {ease: FlxEase.elasticInOut, onComplete:
				function (twn:FlxTween) {
					cameraTwn = null;
				}
			});
		}
	}

	public function finishSong(?ignoreNoteOffset:Bool = false):Void
	{
		if(instance != this) return; // the music can end after the song was left
		updateTime = false;
		FlxG.sound.music.volume = 0;

		vocals.volume = 0;
		vocals.pause();
		opponentVocals.volume = 0;
		opponentVocals.pause();

		if(ClientPrefs.data.noteOffset <= 0 || ignoreNoteOffset) {
			endCallback();
		} else {
			finishTimer = new FlxTimer().start(ClientPrefs.data.noteOffset / 1000, function(tmr:FlxTimer) {
				endCallback();
			});
		}
	}


	/** For a script that closes the game, which not every player wants. **/
	public static function closeGame()
	{
		if(instance == null || FlxG.state != instance) return; // a late callback of a song that was already left
		if(ClientPrefs.data.modsCanClose && !backend.Lan.connected) Sys.exit(0);
		if(instance.transitioning) return; // scripts may ask more than once

		if(instance.songLength > 0 && instance.songLength - Conductor.songPosition < 15000 && !instance.endingSong && !instance.isDead) // it's how the song ends
		{
			instance.endSong();
			if(instance.transitioning || chartingMode) return;
		}
		if(backend.Lan.connected) return; // LAN: a mod doesn't end a match
		instance.transitioning = true;
		instance.persistentUpdate = false;
		deathCounter = 0;
		seenCutscene = false;
		instance.canResync = false;
		#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
		Mods.loadTopMod();
		MusicBeatState.switchState(storyMode ? new StoryMenuState() : new FreeplayState());
		FlxG.sound.playMusic(Paths.music('freakyMenu'));
		changedDifficulty = false;
		chartingMode = false;
	}

	public var transitioning = false;
	public function endSong()
	{
		if(FlxG.state != this) return false; // a late callback (an end video, a script timer) of a song that was already left
		//Should kill you if you tried to cheat
		if(!startingSong)
		{
			notes.forEachAlive(function(daNote:Note)
			{
				if(daNote.strumTime < songLength - Conductor.safeZoneOffset)
					health -= 0.05 * healthLoss;
			});
			for (daNote in unspawnNotes)
			{
				if(daNote != null && daNote.strumTime < songLength - Conductor.safeZoneOffset)
					health -= 0.05 * healthLoss;
			}

			if(doDeathCheck()) {
				return false;
			}
		}

		timeBar.visible = false;
		timeTxt.visible = false;
		canPause = false;
		endingSong = true;
		camZooming = false;
		inCutscene = false;
		updateTime = false;

		deathCounter = 0;
		seenCutscene = false;

		#if ACHIEVEMENTS_ALLOWED
		var weekNoMiss:String = WeekData.getWeekFileName() + '_nomiss';
		checkForAchievement([weekNoMiss, 'ur_bad', 'ur_good', 'hype', 'two_keys', 'toastie' #if BASE_GAME_FILES, 'debugger' #end]);
		#end

		backend.Lan.finish(); // LAN: how it went, for both results screens
		var ret:Dynamic = callOnScripts('onEndSong', null, true);
		if(ret != LuaUtils.Function_Stop && !transitioning)
		{
			var results:ResultsState.Results = ResultsState.fromSong(this);
			#if !switch
			MegaAchievements.psychEnd(this);
			var percent:Float = ratingPercent;
			if(Math.isNaN(percent)) percent = 0;
			if(!timeSkipped) Highscore.saveScore(Song.loadedSongName, songScore, storyDifficulty, percent);
			#end
			playbackRate = 1;

			if (chartingMode)
			{
				openChartEditor();
				return false;
			}

			if (storyMode)
			{
				campaignScore += songScore;
				campaignMisses += songMisses;
				campaignResults = ResultsState.plus(campaignResults, results);

				storyPlaylist.remove(storyPlaylist[0]);

				if (storyPlaylist.length <= 0)
				{
					Mods.loadTopMod();
					#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

					canResync = false;
					MusicBeatState.switchState(ResultsState.open(ResultsState.ofWeek(campaignResults), () -> new StoryMenuState()));

					// if ()
					if(!ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay')) {
						StoryMenuState.weekCompleted.set(WeekData.weeksList[storyWeek], true);
						Highscore.saveWeekScore(WeekData.weeksList[storyWeek], campaignScore, storyDifficulty);

						FlxG.save.data.weekCompleted = StoryMenuState.weekCompleted;
						FlxG.save.flush();
					}
					changedDifficulty = false;
				}
				else
				{
					var difficulty:String = Difficulty.getFilePath();

					trace('LOADING NEXT SONG');
					trace(Paths.formatToSongPath(PlayState.storyPlaylist[0]) + difficulty);

					FlxTransitionableState.skipNextTransIn = true;
					FlxTransitionableState.skipNextTransOut = true;
					prevCamFollow = camFollow;

					Song.loadFromJson(PlayState.storyPlaylist[0] + difficulty, PlayState.storyPlaylist[0]);
					FlxG.sound.music.stop();

					canResync = false;
					LoadingState.prepareToSong();
					LoadingState.loadAndSwitchState(new PlayState(), false, false);
				}
			}
			else
			{
				trace('WENT BACK TO FREEPLAY??');
				Mods.loadTopMod();
				#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

				canResync = false;
				MusicBeatState.switchState(ResultsState.open(results, () -> new FreeplayState()));
				changedDifficulty = false;
			}
			transitioning = true;
		}
		return true;
	}

	public function KillNotes() {
		while(notes.length > 0) {
			var daNote:Note = notes.members[0];
			daNote.active = false;
			daNote.visible = false;
			invalidateNote(daNote);
		}
		unspawnNotes = [];
		eventNotes = [];
	}

	public var totalPlayed:Int = 0;
	public var totalNotesHit:Float = 0.0;

	public var showCombo:Bool = false;
	public var showComboNum:Bool = true;
	public var showRating:Bool = true;

	// Stores Ratings and Combo Sprites in a group
	public var comboGroup:FlxSpriteGroup;
	// Stores HUD Objects in a Group
	public var uiGroup:FlxSpriteGroup;
	// Stores Note Objects in a Group
	public var noteGroup:FlxTypedGroup<FlxBasic>;

	private function cachePopUpScore()
	{
		var uiFolder:String = "";
		if (stageUI != "normal")
			uiFolder = uiPrefix + "UI/";

		for (rating in ratingsData)
			Paths.image(uiFolder + rating.image + uiPostfix);
		for (i in 0...10)
			Paths.image(uiFolder + 'num' + i + uiPostfix);
	}

	private function popUpScore(note:Note = null):Void
	{
		var noteDiff:Float = Math.abs(note.strumTime - Conductor.songPosition + ClientPrefs.data.ratingOffset);
		vocals.volume = 1;

		if (!ClientPrefs.data.comboStacking && comboGroup.members.length > 0)
		{
			for (spr in comboGroup)
			{
				if(spr == null) continue;

				comboGroup.remove(spr);
				spr.destroy();
			}
		}

		var placement:Float = FlxG.width * 0.35;
		var rating:FlxSprite = new FlxSprite();
		var score:Int = 350;

		//tryna do MS based judgment due to popular demand
		var daRating:Rating = Conductor.judgeNote(ratingsData, noteDiff / playbackRate);

		totalNotesHit += daRating.ratingMod;
		note.ratingMod = daRating.ratingMod;
		if(!note.ratingDisabled) daRating.hits++;
		note.rating = daRating.name;
		score = daRating.score;

		if(daRating.noteSplash && !note.noteSplashData.disabled)
			spawnNoteSplashOnNote(note);

		if(!cpuControlled) {
			songScore += score;
			if(!note.ratingDisabled)
			{
				songHits++;
				totalPlayed++;
				RecalculateRating(false);
			}
		}

		var uiFolder:String = "";
		var antialias:Bool = ClientPrefs.data.antialiasing;
		if (stageUI != "normal")
		{
			uiFolder = uiPrefix + "UI/";
			antialias = !isPixelStage;
		}

		rating.loadGraphic(Paths.image(uiFolder + daRating.image + uiPostfix));
		rating.screenCenter();
		rating.x = placement - 40;
		rating.y -= 60;
		rating.acceleration.y = 550 * playbackRate * playbackRate;
		rating.velocity.y -= FlxG.random.int(140, 175) * playbackRate;
		rating.velocity.x -= FlxG.random.int(0, 10) * playbackRate;
		rating.visible = (!ClientPrefs.data.hideHud && showRating);
		rating.x += ClientPrefs.data.comboOffset[0];
		rating.y -= ClientPrefs.data.comboOffset[1];
		rating.antialiasing = antialias;

		var comboSpr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(uiFolder + 'combo' + uiPostfix));
		comboSpr.screenCenter();
		comboSpr.x = placement;
		comboSpr.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
		comboSpr.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
		comboSpr.visible = (!ClientPrefs.data.hideHud && showCombo);
		comboSpr.x += ClientPrefs.data.comboOffset[0];
		comboSpr.y -= ClientPrefs.data.comboOffset[1];
		comboSpr.antialiasing = antialias;
		comboSpr.y += 60;
		comboSpr.velocity.x += FlxG.random.int(1, 10) * playbackRate;
		comboGroup.add(rating);

		if (!PlayState.isPixelStage)
		{
			rating.setGraphicSize(Std.int(rating.width * 0.7));
			comboSpr.setGraphicSize(Std.int(comboSpr.width * 0.7));
		}
		else
		{
			rating.setGraphicSize(Std.int(rating.width * daPixelZoom * 0.85));
			comboSpr.setGraphicSize(Std.int(comboSpr.width * daPixelZoom * 0.85));
		}

		comboSpr.updateHitbox();
		rating.updateHitbox();

		var daLoop:Int = 0;
		var xThing:Float = 0;
		if (showCombo)
			comboGroup.add(comboSpr);

		var separatedScore:String = Std.string(combo).lpad('0', 3);
		for (i in 0...separatedScore.length)
		{
			var numScore:FlxSprite = new FlxSprite().loadGraphic(Paths.image(uiFolder + 'num' + Std.parseInt(separatedScore.charAt(i)) + uiPostfix));
			numScore.screenCenter();
			numScore.x = placement + (43 * daLoop) - 90 + ClientPrefs.data.comboOffset[2];
			numScore.y += 80 - ClientPrefs.data.comboOffset[3];

			if (!PlayState.isPixelStage) numScore.setGraphicSize(Std.int(numScore.width * 0.5));
			else numScore.setGraphicSize(Std.int(numScore.width * daPixelZoom));
			numScore.updateHitbox();

			numScore.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
			numScore.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
			numScore.velocity.x = FlxG.random.float(-5, 5) * playbackRate;
			numScore.visible = !ClientPrefs.data.hideHud;
			numScore.antialiasing = antialias;

			//if (combo >= 10 || combo == 0)
			if(showComboNum && (!nightmareVision || showRating)) // that engine hides them together
				comboGroup.add(numScore);

			FlxTween.tween(numScore, {alpha: 0}, 0.2 / playbackRate, {
				onComplete: function(tween:FlxTween)
				{
					numScore.destroy();
				},
				startDelay: Conductor.crochet * 0.002 / playbackRate
			});

			daLoop++;
			if(numScore.x > xThing) xThing = numScore.x;
		}
		comboSpr.x = xThing + 50;
		FlxTween.tween(rating, {alpha: 0}, 0.2 / playbackRate, {
			startDelay: Conductor.crochet * 0.001 / playbackRate
		});

		FlxTween.tween(comboSpr, {alpha: 0}, 0.2 / playbackRate, {
			onComplete: function(tween:FlxTween)
			{
				comboSpr.destroy();
				rating.destroy();
			},
			startDelay: Conductor.crochet * 0.002 / playbackRate
		});
	}

	public var strumsBlocked:Array<Bool> = [];
	private function onKeyPress(event:KeyboardEvent):Void
	{

		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(keysArray, eventKey);

		if (!controls.controllerMode)
		{
			#if debug
			//Prevents crash specifically on debug without needing to try catch shit
			@:privateAccess if (!FlxG.keys._keyListMap.exists(eventKey)) return;
			#end

			if(FlxG.keys.checkStatus(eventKey, JUST_PRESSED)) keyPressed(key);
		}
	}

	private function keyPressed(key:Int)
	{
		if(cpuControlled || !canPress || paused || inCutscene || key < 0 || key >= playerStrums.length || !generatedMusic || endingSong || boyfriend.stunned) return;

		var ret:Dynamic = callOnScripts('onKeyPressPre', [key]);
		if(ret == LuaUtils.Function_Stop && !backend.Lan.connected) return; // LAN: a mod doesn't take the keys away

		// more accurate hit time for the ratings?
		var lastTime:Float = Conductor.songPosition;
		if(Conductor.songPosition >= 0) Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;

		// obtain notes that the player can hit
		var plrInputNotes:Array<Note> = notes.members.filter(function(n:Note):Bool {
			var canHit:Bool = n != null && !strumsBlocked[n.noteData] && n.canBeHit && n.mine && !n.tooLate && !n.wasGoodHit && !n.blockHit;
			return canHit && !n.isSustainNote && n.noteData == key;
		});
		plrInputNotes.sort(sortHitNotes);

		if (plrInputNotes.length != 0) { // slightly faster than doing `> 0` lol
			var funnyNote:Note = plrInputNotes[0]; // front note

			if (plrInputNotes.length > 1) {
				var doubleNote:Note = plrInputNotes[1];

				if (doubleNote.noteData == funnyNote.noteData) {
					// if the note has a 0ms distance (is on top of the current note), kill it
					if (Math.abs(doubleNote.strumTime - funnyNote.strumTime) < 1.0)
						invalidateNote(doubleNote);
					else if (doubleNote.strumTime < funnyNote.strumTime)
					{
						// replace the note if its ahead of time (or at least ensure "doubleNote" is ahead)
						funnyNote = doubleNote;
					}
				}
			}
			goodNoteHit(funnyNote);
		}
		else
		{
			if (ClientPrefs.data.ghostTapping)
				callOnScripts('onGhostTap', [key]);
			else
				noteMissPress(key);
		}

		// Needed for the  "Just the Two of Us" achievement.
		//									- Shadow Mario
		if(!keysPressed.contains(key)) keysPressed.push(key);

		//more accurate hit time for the ratings? part 2 (Now that the calculations are done, go back to the time it was before for not causing a note stutter)
		Conductor.songPosition = lastTime;

		var spr:StrumNote = myStrums().members[key];
		if(strumsBlocked[key] != true && spr != null && spr.animation.curAnim.name != 'confirm')
		{
			spr.playAnim('pressed');
			spr.resetAnim = 0;
		}
		callOnScripts('onKeyPress', [key]);
	}

	public static function sortHitNotes(a:Note, b:Note):Int
	{
		if (a.lowPriority && !b.lowPriority)
			return 1;
		else if (!a.lowPriority && b.lowPriority)
			return -1;

		return FlxSort.byValues(FlxSort.ASCENDING, a.strumTime, b.strumTime);
	}

	private function onKeyRelease(event:KeyboardEvent):Void
	{
		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(keysArray, eventKey);
		if(!controls.controllerMode && key > -1) keyReleased(key);
	}

	private function keyReleased(key:Int)
	{
		if(cpuControlled || !startedCountdown || paused || key < 0 || key >= playerStrums.length) return;

		var ret:Dynamic = callOnScripts('onKeyReleasePre', [key]);
		if(ret == LuaUtils.Function_Stop) return;

		var spr:StrumNote = myStrums().members[key];
		if(spr != null)
		{
			spr.playAnim('static');
			spr.resetAnim = 0;
		}
		callOnScripts('onKeyRelease', [key]);
	}

	public static function getKeyFromEvent(arr:Array<String>, key:FlxKey):Int
	{
		if(key != NONE)
		{
			for (i in 0...arr.length)
			{
				var note:Array<FlxKey> = Controls.instance.keyboardBinds[arr[i]];
				for (noteKey in note)
					if(key == noteKey)
						return i;
			}
		}
		return -1;
	}

	// Hold notes
	private function keysCheck():Void
	{
		// HOLDING
		var holdArray:Array<Bool> = [];
		var pressArray:Array<Bool> = [];
		var releaseArray:Array<Bool> = [];
		for (key in keysArray)
		{
			holdArray.push(controls.pressed(key));
			pressArray.push(controls.justPressed(key));
			releaseArray.push(controls.justReleased(key));
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if(controls.controllerMode && pressArray.contains(true))
			for (i in 0...pressArray.length)
				if(pressArray[i] && strumsBlocked[i] != true)
					keyPressed(i);

		if (startedCountdown && !inCutscene && !boyfriend.stunned && generatedMusic)
		{
			if (notes.length > 0) {
				for (n in notes) { // I can't do a filter here, that's kinda awesome
					var canHit:Bool = (n != null && !strumsBlocked[n.noteData] && n.canBeHit
						&& n.mine && !n.tooLate && !n.wasGoodHit && !n.blockHit);

					if (guitarHeroSustains)
						canHit = canHit && n.parent != null && n.parent.wasGoodHit;

					if (canHit && n.isSustainNote) {
						var released:Bool = !holdArray[n.noteData];

						if (!released)
							goodNoteHit(n);
					}
				}
			}

			if (!holdArray.contains(true) || endingSong)
				playerDance();

			#if ACHIEVEMENTS_ALLOWED
			else checkForAchievement(['oversinging']);
			#end
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if((controls.controllerMode || strumsBlocked.contains(true)) && releaseArray.contains(true))
			for (i in 0...releaseArray.length)
				if(releaseArray[i] || strumsBlocked[i] == true)
					keyReleased(i);
	}

	function noteMiss(daNote:Note):Void { //You didn't hit the key and let it go offscreen, also used by Hurt Notes
		//Dupe note remove
		notes.forEachAlive(function(note:Note) {
			if (daNote != note && note.mine && daNote.noteData == note.noteData && daNote.isSustainNote == note.isSustainNote && Math.abs(daNote.strumTime - note.strumTime) < 1)
				invalidateNote(note);
		});

		if(!endingSong && !daNote.isSustainNote && (daNote.wasGoodHit || !daNote.tooLate)) backend.Lan.sendNote(false, daNote.strumTime, daNote.noteData); // a fast song's notes go before they're too late; any other was told as it passed
		noteMissCommon(daNote.noteData, daNote);
		MegaAchievements.psychMiss(this, daNote);
		noteScripts('Miss', daNote);
	}

	function noteMissPress(direction:Int = 1):Void //You pressed a key when there was no notes to press for this key
	{
		if(ClientPrefs.data.ghostTapping) return; //fuck it

		noteMissCommon(direction);
		FlxG.sound.play(Paths.soundRandom('missnote', 1, 3), FlxG.random.float(0.1, 0.2));
		if(opponentPlay) return; // the rest play Boyfriend's miss
		stagesFunc(function(stage:BaseStage) stage.noteMissPress(direction));
		callOnScripts('noteMissPress', [direction]);
	}

	function noteMissCommon(direction:Int, note:Note = null)
	{
		if(!cpuControlled) backend.Haptics.miss();
		// score and data
		var subtract:Float = pressMissDamage;
		if(note != null) subtract = note.missHealth;

		// GUITAR HERO SUSTAIN CHECK LOL!!!!
		if (note != null && guitarHeroSustains && note.parent == null) {
			if(note.tail.length > 0) {
				note.alpha = 0.35;
				for(childNote in note.tail) {
					childNote.alpha = note.alpha;
					childNote.missed = true;
					childNote.canBeHit = false;
					childNote.ignoreNote = true;
					childNote.tooLate = true;
				}
				note.missed = true;
				note.canBeHit = false;

				//subtract += 0.385; // you take more damage if playing with this gameplay changer enabled.
				// i mean its fair :p -Crow
				subtract *= note.tail.length + 1;
				// i think it would be fair if damage multiplied based on how long the sustain is -[REDACTED]
			}

			if (note.missed)
				return;
		}
		if (note != null && guitarHeroSustains && note.parent != null && note.isSustainNote) {
			if (note.missed)
				return;

			var parentNote:Note = note.parent;
			if (parentNote.wasGoodHit && parentNote.tail.length > 0) {
				for (child in parentNote.tail) if (child != note) {
					child.missed = true;
					child.canBeHit = false;
					child.ignoreNote = true;
					child.tooLate = true;
				}
			}
		}

		if(instakillOnMiss)
		{
			vocals.volume = 0;
			opponentVocals.volume = 0;
			doDeathCheck(true);
		}

		var lastCombo:Int = combo;
		combo = 0;

		health -= subtract * healthLoss;
		songScore -= 10;
		if(!endingSong) songMisses++;
		if(note != null && !endingSong && note.isSustainNote) backend.Lan.sendNote(false, note.strumTime, note.noteData);
		totalPlayed++;
		RecalculateRating(true);

		// play character anims
		var char:Character = playerChar();
		if((note != null && note.gfNote) || (SONG.notes[curSection] != null && SONG.notes[curSection].gfSection)) char = gf;

		if(char != null && (note == null || !note.noMissAnimation) && char.hasMissAnimations)
		{
			var postfix:String = '';
			if(note != null) postfix = note.animSuffix;

			var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length-1, direction)))] + 'miss' + postfix;
			animToPlay = char.singAnim(animToPlay);
			char.playAnim(animToPlay, true);

			if(char != gf && lastCombo > 5 && gf != null && gf.hasAnimation('sad'))
			{
				gf.playAnim('sad');
				gf.specialAnim = true;
			}
		}
		myVocals().volume = 0;
	}

	// their character does what the note is for
	function opponentSing(note:Note):Void
	{
		if(note.noteType == 'Hey!' && opponentChar().hasAnimation('hey'))
		{
			opponentChar().playAnim('hey', true);
			opponentChar().specialAnim = true;
			opponentChar().heyTimer = 0.6;
		}
		else if(!note.noAnimation)
		{
			var char:Character = opponentChar();
			var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length-1, note.noteData)))] + note.animSuffix;
			if(note.gfNote) char = gf;

			if(char != null)
			{
				var canPlay:Bool = true;
				animToPlay = char.singAnim(animToPlay);
				if(note.isSustainNote)
				{
					var holdAnim:String = animToPlay + '-hold';
					if(char.animation.exists(holdAnim)) animToPlay = holdAnim;
					if(char.getAnimationName() == holdAnim || char.getAnimationName() == holdAnim + '-loop') canPlay = false;
				}

				if(canPlay) char.playAnim(animToPlay, true);
				char.holdTimer = 0;
			}
		}
	}

	function playerSing(note:Note):Void
	{
		if(!note.noAnimation)
		{
			var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length-1, note.noteData)))] + note.animSuffix;

			var char:Character = playerChar();
			var animCheck:String = 'hey';
			if(note.gfNote)
			{
				char = gf;
				animCheck = 'cheer';
			}

			if(char != null)
			{
				var canPlay:Bool = true;
				animToPlay = char.singAnim(animToPlay);
				if(note.isSustainNote)
				{
					var holdAnim:String = animToPlay + '-hold';
					if(char.animation.exists(holdAnim)) animToPlay = holdAnim;
					if(char.getAnimationName() == holdAnim || char.getAnimationName() == holdAnim + '-loop') canPlay = false;
				}

				if(canPlay) char.playAnim(animToPlay, true);
				char.holdTimer = 0;

				if(note.noteType == 'Hey!')
				{
					if(char.hasAnimation(animCheck))
					{
						char.playAnim(animCheck, true);
						char.specialAnim = true;
						char.heyTimer = 0.6;
					}
				}
			}
		}
	}

	function opponentNoteHit(note:Note):Void
	{
		if(noteScripts('HitPre', note) == LuaUtils.Function_Stop) return;

		if (songName != 'tutorial')
			camZooming = true;

		if(!note.lanSang) opponentSing(note);

		if(opponentVocals.length <= 0) vocals.volume = 1;
		strumPlayAnim(!note.mustPress, Std.int(Math.abs(note.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
		note.hitByOpponent = true;
		
		var sings:Character = note.gfNote ? gf : opponentChar();
		var singing:String = sings == null ? null : sings.getAnimationName();
		noteScripts('Hit', note);
		if(note.lanSang && sings != null && sings.getAnimationName() != singing) lanOwnAnims = true;

		if(backend.Lan.connected && !note.isSustainNote && lanHits.push(note) > 32) lanHits.shift();
		if (!note.isSustainNote) invalidateNote(note);
	}

	public function goodNoteHit(note:Note):Void
	{
		if(note.wasGoodHit) return;
		if(cpuControlled && note.ignoreNote) return;
		if(!note.isSustainNote && !cpuControlled) backend.Haptics.noteHit();

		if(noteScripts('HitPre', note) == LuaUtils.Function_Stop) return;

		note.wasGoodHit = true;
		if(!note.isSustainNote) backend.Lan.sendNote(true, note.strumTime, note.noteData);

		if (note.hitsoundVolume > 0 && !note.hitsoundDisabled)
			FlxG.sound.play(Paths.sound(note.hitsound), note.hitsoundVolume);

		if(!note.hitCausesMiss) //Common notes
		{
			if(!note.lanSang) playerSing(note);

			if(!cpuControlled)
			{
				var spr = myStrums().members[note.noteData];
				if(spr != null) spr.playAnim('confirm', true);
			}
			else strumPlayAnim(!note.mustPress, Std.int(Math.abs(note.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
			myVocals().volume = 1;

			if (!note.isSustainNote)
			{
				combo++;
				if(combo > 9999) combo = 9999;
				if(combo > maxCombo) maxCombo = combo;
				popUpScore(note);
				MegaAchievements.psychHit(this, note);
			}
			var gainHealth:Bool = true; // prevent health gain, *if* sustains are treated as a singular note
			if (guitarHeroSustains && note.isSustainNote) gainHealth = false;
			if (gainHealth) health += note.hitHealth * healthGain;

		}
		else //Notes that count as a miss if you hit them (Hurt notes for example)
		{
			if(!note.noMissAnimation)
			{
				switch(note.noteType)
				{
					case 'Hurt Note':
						if(boyfriend.hasAnimation('hurt'))
						{
							boyfriend.playAnim('hurt', true);
							boyfriend.specialAnim = true;
						}
				}
			}

			noteMiss(note);
			if(!note.noteSplashData.disabled && !note.isSustainNote) spawnNoteSplashOnNote(note);
		}

		noteScripts('Hit', note);
		if(!note.isSustainNote) invalidateNote(note);
	}

	public function invalidateNote(note:Note):Void {
		note.kill();
		notes.remove(note, true);
		note.destroy();
	}

	public function spawnNoteSplashOnNote(note:Note) {
		if(note != null) {
			var strum:StrumNote = (note.mustPress ? playerStrums : opponentStrums).members[note.noteData];
			if(strum != null)
				spawnNoteSplash(strum.x, strum.y, note.noteData, note, strum);
		}
	}

	public function spawnNoteSplash(x:Float = 0, y:Float = 0, ?data:Int = 0, ?note:Note, ?strum:StrumNote) {
		var splash:NoteSplash = grpNoteSplashes.recycle(NoteSplash);
		splash.babyArrow = strum;
		splash.spawnSplashNote(x, y, data, note);
		grpNoteSplashes.add(splash);
	}

	override function destroy() {
		Note.opponentPlay = false; // the editors' notes
		if(skip != null) skip.stop();
		if (psychlua.CustomSubstate.instance != null)
		{
			closeSubState();
			resetSubState();
		}

		#if LUA_ALLOWED
		for (lua in luaArray)
		{
			lua.call('onDestroy', []);
			lua.stop();
		}
		luaArray = null;
		FunkinLua.customFunctions.clear();
		#end

		#if HSCRIPT_ALLOWED
		for (script in hscriptArray)
			if(script != null)
			{
				if(script.exists('onDestroy')) script.call('onDestroy');
				script.destroy();
			}

		hscriptArray = null;
		if(codename != null) codename.destroy();
		codename = null;
		#end
		stagesFunc(function(stage:BaseStage) stage.destroy());
		restoreWindow();
		ClientPrefs.restoreAfterSong();

		#if VIDEOS_ALLOWED
		if(videoCutscene != null)
		{
			videoCutscene.destroy();
			videoCutscene = null;
		}
		#end

		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

		FlxG.camera.setFilters([]);

		#if FLX_PITCH FlxG.sound.music.pitch = 1; #end
		FlxG.animationTimeScale = 1;

		Note.globalRgbShaders = [];
		backend.NoteTypesConfig.clearNoteTypesData();

		NoteSplash.configs.clear();
		instance = null;
		super.destroy();
	}

	var lastStepHit:Int = -1;
	override function stepHit()
	{
		super.stepHit();

		if(curStep == lastStepHit) {
			return;
		}

		lastStepHit = curStep;
		setOnScripts('curStep', curStep);
		gameplayCam.step(curStep);
		callOnScripts('onStepHit');
	}

	var lastBeatHit:Int = -1;

	override function beatHit()
	{
		if(lastBeatHit >= curBeat) {
			//trace('BEAT HIT: ' + curBeat + ', LAST HIT: ' + lastBeatHit);
			return;
		}

		if (generatedMusic)
			notes.sort(FlxSort.byY, ClientPrefs.data.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING);

		if (beatsPerZoom != 4 && beatsPerZoom > 0 && curBeat % beatsPerZoom == 0) bumpCamera();

		iconP1.scale.set(1.2, 1.2);
		iconP2.scale.set(1.2, 1.2);

		iconP1.updateHitbox();
		iconP2.updateHitbox();

		characterBopper(curBeat);

		super.beatHit();
		lastBeatHit = curBeat;

		setOnScripts('curBeat', curBeat);
		callOnScripts('onBeatHit');
	}

	public function characterBopper(beat:Int):Void
	{
		if (gf != null && beat % Math.round(gfSpeed * gf.danceEveryNumBeats) == 0 && !gf.getAnimationName().startsWith('sing') && !gf.stunned && mayDance(gf))
			gf.dance();
		if (boyfriend != null && beat % boyfriend.danceEveryNumBeats == 0 && !boyfriend.getAnimationName().startsWith('sing') && !boyfriend.stunned && mayDance(boyfriend))
			boyfriend.dance();
		if (dad != null && beat % dad.danceEveryNumBeats == 0 && !dad.getAnimationName().startsWith('sing') && !dad.stunned && mayDance(dad))
			dad.dance();
	}

	// Codename lets an animation a script played finish before the beat's dance (Isaac walking in steamunlocked)
	public function mayDance(char:Character):Bool
	{
		#if HSCRIPT_ALLOWED
		var anim:String = char.getAnimationName();
		return codename == null || char.isAnimationFinished() || anim.startsWith('idle') || anim.startsWith('dance');
		#else
		return true;
		#end
	}

	public function playerDance():Void
	{
		var anim:String = boyfriend.getAnimationName();
		if(boyfriend.holdTimer > Conductor.stepCrochet * (0.0011 #if FLX_PITCH / FlxG.sound.music.pitch #end) * boyfriend.singDuration && anim.startsWith('sing') && !anim.endsWith('miss'))
			boyfriend.dance();
	}

	function bumpCamera()
	{
		if (camZooming && FlxG.camera.zoom < 1.35 && ClientPrefs.data.camZooms)
		{
			FlxG.camera.zoom += 0.015 * camZoomingMult;
			camHUD.zoom += 0.03 * camZoomingMult;
		}
	}

	override function sectionHit()
	{
		if (SONG.notes[curSection] != null)
		{
			if (generatedMusic && !endingSong && !isCameraOnForcedPos)
				moveCameraSection();

			gameplayCam.section();
			if (beatsPerZoom == 4 && gameplayCam.settings.AutoZoomBump != false) bumpCamera();

			if (SONG.notes[curSection].changeBPM)
			{
				Conductor.bpm = SONG.notes[curSection].bpm;
				setOnScripts('curBpm', Conductor.bpm);
				setOnScripts('crochet', Conductor.crochet);
				setOnScripts('stepCrochet', Conductor.stepCrochet);
			}
			setOnScripts('mustHitSection', SONG.notes[curSection].mustHitSection);
			setOnScripts('altAnim', SONG.notes[curSection].altAnim);
			setOnScripts('gfSection', SONG.notes[curSection].gfSection);
		}
		super.sectionHit();

		setOnScripts('curSection', curSection);
		if(gameplayCam.sonicEngine) { callOnLuas('onSectionHit'); callOnHScript('onSectionHit', [SONG.notes[curSection]]); } // Vs Sonic's engine hands its stage scripts the section
		else callOnScripts('onSectionHit');
	}

	#if LUA_ALLOWED
	public function startLuasNamed(luaFile:String)
	{
		#if MODS_ALLOWED
		var luaToLoad:String = Paths.modFolders(luaFile);
		if(!FileSystem.exists(luaToLoad))
			luaToLoad = Paths.getSharedPath(luaFile);

		if(FileSystem.exists(luaToLoad))
		#elseif sys
		var luaToLoad:String = Paths.getSharedPath(luaFile);
		if(OpenFlAssets.exists(luaToLoad))
		#end
		{
			for (script in luaArray)
				if(script.scriptName == luaToLoad) return false;

			new FunkinLua(luaToLoad);
			return true;
		}
		return false;
	}
	#end

	#if HSCRIPT_ALLOWED
	public function startHScriptsNamed(scriptFile:String)
	{
		if(scriptFile.endsWith('.hx'))
			for (ext in ['.hxs', '.hscript'])
				startHScriptsNamed(scriptFile.substr(0, scriptFile.length - 3) + ext);

		#if MODS_ALLOWED
		var scriptToLoad:String = Paths.modFolders(scriptFile);
		if(!FileSystem.exists(scriptToLoad))
			scriptToLoad = Paths.getSharedPath(scriptFile);
		#else
		var scriptToLoad:String = Paths.getSharedPath(scriptFile);
		#end

		if(FileSystem.exists(scriptToLoad))
		{
			if (Iris.instances.exists(scriptToLoad)) return false;

			initHScript(scriptToLoad);
			return true;
		}
		return false;
	}

	public function initHScript(file:String)
	{
		var newScript:HScript = null;
		try
		{
			newScript = new HScript(null, file);
			if (newScript.exists('onCreate')) newScript.call('onCreate');
			trace('initialized hscript interp successfully: $file');
			hscriptArray.push(newScript);
		}
		catch(e:IrisError)
		{
			var pos:HScriptInfos = cast {fileName: file, showLine: false};
			Iris.error(Printer.errorToString(e, false), pos);
			var newScript:HScript = cast (Iris.instances.get(file), HScript);
			if(newScript != null)
				newScript.destroy();
		}
	}
	#end

	public function callOnScripts(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [LuaUtils.Function_Continue];

		var result:Dynamic = callOnLuas(funcToCall, args, ignoreStops, exclusions, excludeValues);
		if(result == null || excludeValues.contains(result)) result = callOnHScript(funcToCall, args, ignoreStops, exclusions, excludeValues);
		return result;
	}

	public function callOnLuas(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		#if LUA_ALLOWED
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [LuaUtils.Function_Continue];

		var arr:Array<FunkinLua> = [];
		for (script in luaArray)
		{
			if(script.closed)
			{
				arr.push(script);
				continue;
			}

			if(exclusions.contains(script.scriptName))
				continue;

			var myValue:Dynamic = script.call(funcToCall, args);
			if((myValue == LuaUtils.Function_StopLua || myValue == LuaUtils.Function_StopAll) && !excludeValues.contains(myValue) && !ignoreStops)
			{
				returnVal = myValue;
				break;
			}

			if(myValue != null && !excludeValues.contains(myValue))
				returnVal = myValue;

			if(script.closed) arr.push(script);
		}

		if(arr.length > 0)
			for (script in arr)
				luaArray.remove(script);
		#end
		return returnVal;
	}

	public function callOnHScript(funcToCall:String, args:Array<Dynamic> = null, ?ignoreStops:Bool = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;

		#if HSCRIPT_ALLOWED
		if(codename != null) codename.callback(funcToCall, args);
		if(exclusions == null) exclusions = new Array();
		if(excludeValues == null) excludeValues = new Array();
		excludeValues.push(LuaUtils.Function_Continue);

		var len:Int = hscriptArray.length;
		if (len < 1)
			return returnVal;

		for(script in hscriptArray)
		{
			@:privateAccess
			if(script == null || !script.exists(funcToCall) || exclusions.contains(script.origin))
				continue;

			var callValue = script.call(funcToCall, args);
			if(callValue != null)
			{
				var myValue:Dynamic = callValue.returnValue;

				if((myValue == LuaUtils.Function_StopHScript || myValue == LuaUtils.Function_StopAll) && !excludeValues.contains(myValue) && !ignoreStops)
				{
					returnVal = myValue;
					break;
				}

				if(myValue != null && !excludeValues.contains(myValue))
					returnVal = myValue;
			}
		}
		#end

		return returnVal;
	}

	public function setOnScripts(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		if(exclusions == null) exclusions = [];
		setOnLuas(variable, arg, exclusions);
		setOnHScript(variable, arg, exclusions);
	}

	public function setOnLuas(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if LUA_ALLOWED
		if(exclusions == null) exclusions = [];
		for (script in luaArray) {
			if(exclusions.contains(script.scriptName))
				continue;

			script.set(variable, arg);
		}
		#end
	}

	public function setOnHScript(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if HSCRIPT_ALLOWED
		if(exclusions == null) exclusions = [];
		for (script in hscriptArray) {
			if(exclusions.contains(script.origin))
				continue;

			script.set(variable, arg);
		}
		#end
	}

	function strumPlayAnim(isDad:Bool, id:Int, time:Float) {
		var spr:StrumNote = null;
		if(isDad) {
			spr = opponentStrums.members[id];
		} else {
			spr = playerStrums.members[id];
		}

		if(spr != null) {
			spr.playAnim('confirm', true);
			spr.resetAnim = time;
		}
	}

	public var ratingName:String = '?';
	public var ratingPercent:Float;
	public var ratingFC:String;
	public function RecalculateRating(badHit:Bool = false, scoreBop:Bool = true) {
		setOnScripts('score', songScore);
		setOnScripts('misses', songMisses);
		setOnScripts('hits', songHits);
		setOnScripts('combo', combo);

		var ret:Dynamic = callOnScripts('onRecalculateRating', null, true);
		if(ret != LuaUtils.Function_Stop)
		{
			ratingName = '?';
			if(totalPlayed != 0) //Prevent divide by 0
			{
				// Rating Percent
				ratingPercent = Math.min(1, Math.max(0, totalNotesHit / totalPlayed));
				//trace((totalNotesHit / totalPlayed) + ', Total: ' + totalPlayed + ', notes hit: ' + totalNotesHit);

				// Rating Name
				ratingName = ratingStuff[ratingStuff.length-1][0]; //Uses last string
				if(ratingPercent < 1)
					for (i in 0...ratingStuff.length-1)
						if(ratingPercent < ratingStuff[i][1])
						{
							ratingName = ratingStuff[i][0];
							break;
						}
			}
			fullComboFunction();
		}
		setOnScripts('rating', ratingPercent);
		setOnScripts('ratingName', ratingName);
		setOnScripts('ratingFC', ratingFC);
		setOnScripts('totalPlayed', totalPlayed);
		setOnScripts('totalNotesHit', totalNotesHit);
		updateScore(badHit, scoreBop); // score will only update after rating is calculated, if it's a badHit, it shouldn't bounce
	}

	#if ACHIEVEMENTS_ALLOWED
	private function checkForAchievement(achievesToCheck:Array<String> = null)
	{
		if(chartingMode) return;

		var usedPractice:Bool = (ClientPrefs.getGameplaySetting('practice') || ClientPrefs.getGameplaySetting('botplay'));
		if(cpuControlled) return;

		for (name in achievesToCheck) {
			if(!Achievements.exists(name)) continue;

			var unlock:Bool = false;
			if (name != WeekData.getWeekFileName() + '_nomiss') // common achievements
			{
				switch(name)
				{
					case 'ur_bad':
						unlock = (ratingPercent < 0.2 && !practiceMode);

					case 'ur_good':
						unlock = (ratingPercent >= 1 && !usedPractice);

					case 'oversinging':
						unlock = (boyfriend.holdTimer >= 10 && !usedPractice);

					case 'hype':
						unlock = (!boyfriendIdled && !usedPractice);

					case 'two_keys':
						unlock = (!usedPractice && keysPressed.length <= 2);

					case 'toastie':
						unlock = (!ClientPrefs.data.cacheOnGPU && !ClientPrefs.data.shaders && ClientPrefs.data.lowQuality && !ClientPrefs.data.antialiasing);

					#if BASE_GAME_FILES
					case 'debugger':
						unlock = (songName == 'test' && !usedPractice);
					#end
				}
			}
			else // any FC achievements, name should be "weekFileName_nomiss", e.g: "week3_nomiss";
			{
				if(storyMode && campaignMisses + songMisses < 1 && Difficulty.getString().toUpperCase() == 'HARD'
					&& storyPlaylist.length <= 1 && !changedDifficulty && !usedPractice)
					unlock = true;
			}

			if(unlock) Achievements.unlock(name);
		}
	}
	#end

	#if (!flash && sys)
	public var runtimeShaders:Map<String, Array<String>> = new Map<String, Array<String>>();
	#end
	public function createRuntimeShader(shaderName:String):ErrorHandledRuntimeShader
	{
		#if (!flash && sys)
		if(!ClientPrefs.data.shaders) return new ErrorHandledRuntimeShader(shaderName);

		if(!runtimeShaders.exists(shaderName) && !initLuaShader(shaderName))
		{
			FlxG.log.warn('Shader $shaderName is missing!');
			return new ErrorHandledRuntimeShader(shaderName);
		}

		var arr:Array<String> = runtimeShaders.get(shaderName);
		var shader:ErrorHandledRuntimeShader = new ErrorHandledRuntimeShader(shaderName, arr[0], arr[1]);
		if(arr[0] != null && arr[0].contains('uniform float uSpriteAlpha;')) shader.setFloat('uSpriteAlpha', 1); // of Vs Sonic's engine
		return shader;
		#else
		FlxG.log.warn("Platform unsupported for Runtime Shaders!");
		return null;
		#end
	}

	public function initLuaShader(name:String, ?glslVersion:Int = 120)
	{
		if(!ClientPrefs.data.shaders) return false;

		#if (!flash && sys)
		if(runtimeShaders.exists(name))
		{
			FlxG.log.warn('Shader $name was already initialized!');
			return true;
		}

		var folders:Array<String> = Mods.directoriesWithFile(Paths.getSharedPath(), 'shaders/');
		folders.reverse(); // the mod's own shader before a global one by that name
		for (folder in folders)
		{
			var frag:String = folder + name + '.frag';
			var vert:String = folder + name + '.vert';
			var found:Bool = false;
			if(FileSystem.exists(frag))
			{
				frag = File.getContent(frag);
				found = true;
			}
			else frag = null;

			if(FileSystem.exists(vert))
			{
				vert = File.getContent(vert);
				found = true;
			}
			else vert = null;

			if(found)
			{
				runtimeShaders.set(name, [frag, vert]);
				//trace('Found shader $name!');
				return true;
			}
		}
			#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
			addTextToDebug('Missing shader $name .frag AND .vert files!', FlxColor.RED);
			#else
			FlxG.log.warn('Missing shader $name .frag AND .vert files!');
			#end
		#else
		FlxG.log.warn('This platform doesn\'t support Runtime Shaders!');
		#end
		return false;
	}
}

/** 960 wide through every resize, as the engine 4:3 songs were made for: a plain scale mode puts FlxG.width back to 1280 each time, and scripts that place notes from the screen's edge put them past it **/
class FourThreeScaleMode extends flixel.system.scaleModes.RatioScaleMode
{
	override function updateGameSize(Width:Int, Height:Int)
	{
		@:privateAccess FlxG.width = 960;
		super.updateGameSize(Width, Height);
	}
}

class NarrowScaleMode extends flixel.system.scaleModes.BaseScaleMode
{
	override function updateGameSize(Width:Int, Height:Int)
	{
		@:privateAccess FlxG.width = Std.int(Math.min(FlxG.initialWidth, Math.round(Width * FlxG.initialHeight / Height)));
		super.updateGameSize(Width, Height);
	}
}
