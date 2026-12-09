package funkin.menus;

import flixel.sound.FlxSound;
import funkin.backend.FunkinText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.backend.FunkinText;
import funkin.backend.scripting.Script;
import funkin.backend.scripting.events.NameEvent;
import funkin.backend.scripting.events.menu.MenuChangeEvent;
import funkin.backend.scripting.events.menu.pause.*;
import funkin.backend.system.Conductor;
import funkin.backend.utils.FunkinParentDisabler;
import funkin.backend.utils.FunkinParentDisabler.ParentDisableable;
import funkin.editors.charter.Charter;
import funkin.menus.StoryMenuState;
import funkin.options.OptionsMenu;

class PauseSubState extends MusicBeatSubstate
{
	public static var script:String = Flags.DEFAULT_PAUSE_SCRIPT;

	var grpMenuShit:FlxTypedGroup<Alphabet>;

	var levelInfo:FunkinText;
	var levelDifficulty:FunkinText;
	var deathCounter:FunkinText;
	var multiplayerText:FunkinText;

	var parentDisablerExcludeList:Array<ParentDisableable>;
	var menuItems:Array<String>;

	var curSelected:Int = 0;

	var pauseMusic:FlxSound;

	public var pauseScript:Script;
	public var selectCall:NameEvent->Void;  // Mainly for extern stuff that aren't scripts  - Nex

	public var game:PlayState = PlayState.instance; // shortcut

	private var __cancelDefault:Bool = false;

	public function new(?items:Array<String>, ?selectCall:NameEvent->Void, ?excludeList:Array<ParentDisableable>) {
		super();

		parentDisablerExcludeList = excludeList != null ? excludeList : [];
		menuItems = items != null ? items : Flags.DEFAULT_PAUSE_ITEMS.copy();
		this.selectCall = selectCall;
	}

	var parentDisabler:FunkinParentDisabler;
	override function create()
	{
		super.create();

		if (menuItems.contains("Exit to charter") && !PlayState.chartingMode)
			menuItems.remove("Exit to charter");

		add(parentDisabler = new FunkinParentDisabler(parentDisablerExcludeList));

		pauseScript = Script.create(Paths.script(script));
		pauseScript.setParent(this);
		pauseScript.load();

		var event = EventManager.get(PauseCreationEvent).recycle(Flags.DEFAULT_PAUSE_MENU_MUSIC, menuItems);
		pauseScript.call('create', [event]);

		menuItems = event.options;

		if (Assets.exists(Paths.music(event.music))) {
			pauseMusic = FlxG.sound.load(Assets.getMusic(Paths.music(event.music)), 0, true);
			pauseMusic.persist = false;
			pauseMusic.group = FlxG.sound.defaultMusicGroup;
			pauseMusic.play(false, FlxG.random.int(0, Std.int(pauseMusic.length / 2)));
		}

		// megamix: scripts with a menu of their own may not expect one more option, so they get a key instead
		__canSkip = selectCall == null && game != null && !game.startingSong && !game.endingSong && !PlayState.chartingMode;
		if (__cancelDefault = event.cancelled) {
			if (__canSkip) __addSkipHint();
			return;
		}
		if (__canSkip && menuItems.length > 1) menuItems.insert(2, "Skip Time");

		var bg:FlxSprite = new FlxSprite().makeSolid(FlxG.width + 100, FlxG.height + 100, FlxColor.BLACK);
		bg.updateHitbox();
		bg.alpha = 0;
		bg.screenCenter();
		bg.scrollFactor.set();
		add(bg);

		var multiplayerInfo:String = PlayState.opponentMode ? 'pause.opponentMode' :
									 PlayState.coopMode ? 'pause.coopMode' :
									 null;

		levelInfo = new FunkinText(20, 15, 0, PlayState.SONG.meta.displayName, 32, false);
		levelDifficulty = new FunkinText(20, 15, 0, TU.translateDiff(PlayState.difficulty).toUpperCase(), 32, false);
		deathCounter = new FunkinText(20, 15, 0, TU.translate("pause.deathCounter", [PlayState.deathCounter]), 32, false);
		multiplayerText = null;
		if(multiplayerInfo != null)
			multiplayerText = new FunkinText(20, 15, 0, TU.translate(multiplayerInfo), 32, false);

		for(k=>label in [levelInfo, levelDifficulty, deathCounter, multiplayerText]) {
			if(label == null) continue;
			label.scrollFactor.set();
			label.alpha = 0;
			label.x = FlxG.width - (label.width + 20);
			label.y = 15 + (32 * k);
			FlxTween.tween(label, {alpha: 1, y: label.y + 5}, 0.4, {ease: FlxEase.quartInOut, startDelay: 0.3 * (k+1)});
			add(label);
		}

		FlxTween.tween(bg, {alpha: 0.6}, 0.4, {ease: FlxEase.quartInOut});

		grpMenuShit = new FlxTypedGroup<Alphabet>();
		add(grpMenuShit);

		for (i in 0...menuItems.length)
		{
			var pauseId = "pause." + TU.raw2Id(menuItems[i]);
			var songText:Alphabet = new Alphabet(0, (70 * i) + 30, menuItems[i] == "Skip Time" ? menuItems[i] : TU.translate(pauseId), "bold");
			songText.isMenuItem = true;
			songText.targetY = i;
			grpMenuShit.add(songText);
		}

		changeSelection();

		camera = new FlxCamera();
		camera.bgColor = 0;
		FlxG.cameras.add(camera, false);
	}

	override function createPost() {
		super.createPost();
		pauseScript.call("postCreate");
		game.updateDiscordPresence();
	}

	// megamix: Skip Time
	private var __canSkip:Bool = false;
	private var __skipCam:FlxCamera;
	private var __skipPicker:SkipTimePicker;

	function __addSkipHint() {
		FlxG.cameras.add(__skipCam = new FlxCamera(), false);
		__skipCam.bgColor = 0;
		var hint = new FunkinText(0, 0, 0, "TAB: Skip Time", 24);
		hint.setPosition(FlxG.width - hint.width - 15, FlxG.height - hint.height - 10);
		hint.scrollFactor.set();
		hint.cameras = [__skipCam];
		add(hint);
	}

	function __pickTime() {
		add(__skipPicker = new SkipTimePicker(function(time:Float) {
			if (time < Conductor.songPosition) {
				backend.SongSkip.show(states.PlayState.skipTarget = time);
				parentDisabler.reset();
				MusicBeatState.skipTransOut = MusicBeatState.skipTransIn = true;
				FlxG.resetState();
			}
			else {
				game.__skipTime(time);
				close();
			}
		}));
	}

	override function update(elapsed:Float)
	{
		if (__skipPicker != null) {
			__skipPicker.update(elapsed);
			if (!__skipPicker.done) return;
			remove(__skipPicker, true);
			__skipPicker.destroy();
			__skipPicker = null;
			return;
		}
		if (__skipCam != null && FlxG.keys.justPressed.TAB) return __pickTime();

		super.update(elapsed);

		if (pauseMusic != null && pauseMusic.volume < 0.5)
			pauseMusic.volume += 0.01 * elapsed;

		pauseScript.call("update", [elapsed]);

		if (__cancelDefault) return;

		var upP = controls.UP_P;
		var downP = controls.DOWN_P;
		var scroll = FlxG.mouse.wheel;

		if (upP || downP || scroll != 0)  // like this we wont break mods that expect a 0 change event when calling sometimes  - Nex
			changeSelection((upP ? -1 : 0) + (downP ? 1 : 0) - scroll);

		if (controls.ACCEPT)
			selectOption();
	}

	public function selectOption() {
		var event = EventManager.get(NameEvent).recycle(menuItems[curSelected]);
		if (selectCall != null) selectCall(event);
		pauseScript.call("onSelectOption", [event]);
		if (event.cancelled) return;

		switch (event.name)
		{
			case "Resume":
				close();
			case "Skip Time":
				__pickTime();
			case "Restart Song":
				parentDisabler.reset();
				game.registerSmoothTransition();
				FlxG.resetState();
			case "Change Controls" | "Change Options":
				FlxG.switchState(new OptionsMenu((_) -> FlxG.switchState(new PlayState())));
			case "Exit to charter":
				FlxG.switchState(new Charter(PlayState.SONG.meta.name, PlayState.difficulty, PlayState.variation, false));
			case "Exit to menu":
				if (PlayState.chartingMode && Charter.undos.unsaved)
					game.saveWarn(false);
				else {
					if (Charter.instance != null) Charter.instance.__clearStatics();

					// prevents certain notes to disappear early when exiting  - Nex
					game.strumLines.forEachAlive(function(grp) grp.notes.__forcedSongPos = Conductor.songPosition);

					CoolUtil.playMenuSong();
					FlxG.switchState(PlayState.isStoryMode ? new StoryMenuState() : new FreeplayState());
				}

		}
	}
	override function destroy()
	{
		if(camera != FlxG.camera && _cameras != null) {
			if(FlxG.cameras.list.contains(camera))
				FlxG.cameras.remove(camera, true);
		}
		if (__skipCam != null && FlxG.cameras.list.contains(__skipCam)) FlxG.cameras.remove(__skipCam, true);
		pauseScript.call("destroy");
		pauseScript.destroy();

		if(pauseMusic != null) {
			@:privateAccess
			FlxG.sound.destroySound(pauseMusic);
		}
		super.destroy();
	}

	function changeSelection(change:Int = 0):Void
	{
		var event = EventManager.get(MenuChangeEvent).recycle(curSelected, FlxMath.wrap(curSelected + change, 0, menuItems.length-1), change, change != 0);
		pauseScript.call("onChangeItem", [event]);
		if (event.cancelled) return;

		curSelected = event.value;

		for (i=>item in grpMenuShit.members)
		{
			item.targetY = i - curSelected;

			item.alpha = (item.targetY == 0) ? 1 : 0.6;
		}
	}
}

/** megamix: the time to skip to, over any pause menu **/
class SkipTimePicker extends flixel.group.FlxGroup
{
	public var done:Bool = false;

	var time:Float = Math.max(0, Conductor.songPosition);
	var songLength:Float = FlxG.sound.music.length;
	var text:FunkinText;
	var chapters:Array<backend.SongChapters.SongChapter> = backend.SongChapters.codename();
	var chapterText:FunkinText;
	var cam:FlxCamera = new FlxCamera();
	var held:Float = 0;
	var pick:Float->Void;

	public function new(pick:Float->Void) {
		super();
		this.pick = pick;
		FlxG.cameras.add(cam, false);
		cam.bgColor = 0xD9000000;
		cameras = [cam];

		addText(40, 28, backend.SongSkip.WARNING + (chapters.length > 0 ? "\n" + backend.SongChapters.CREDIT : "")).color = 0xFFFFD84A;
		addText(200, 48, "Skip Time");
		text = addText(310, 64, "");
		chapterText = addText(390, 32, "");
		addText(470, 24, "LEFT / RIGHT: choose     " + (chapters.length > 0 ? "UP / DOWN: chapter     " : "") + "ACCEPT: skip     BACK: cancel");
	}

	function addText(y:Float, size:Int, label:String):FunkinText {
		var text = new FunkinText(0, y, FlxG.width, label, size);
		text.alignment = CENTER;
		text.scrollFactor.set();
		add(text);
		return text;
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		var controls = funkin.options.PlayerSettings.solo.controls;
		if (controls.LEFT_P || controls.RIGHT_P) {
			CoolUtil.playMenuSFX(SCROLL, 0.4);
			time += controls.LEFT_P ? -1000 : 1000;
			held = 0;
		}
		if (controls.LEFT || controls.RIGHT) {
			if ((held += elapsed) > 0.5) time += 45000 * elapsed * (controls.LEFT ? -1 : 1);
		}
		if ((controls.UP_P || controls.DOWN_P) && chapters.length > 0) {
			var at = -1;
			for (i => chapter in chapters) if (chapter.time <= time + 1) at = i;
			at += controls.DOWN_P ? 1 : (at >= 0 && time > chapters[at].time + 1 ? 0 : -1);
			CoolUtil.playMenuSFX(SCROLL, 0.4);
			time = chapters[FlxMath.wrap(at, 0, chapters.length - 1)].time;
		}
		var chapter = null;
		for (other in chapters) if (other.time <= time + 1) chapter = other;
		chapterText.text = chapter == null ? "" : chapter.name;
		if (time < 0) time += songLength;
		else if (time >= songLength) time -= songLength;
		text.text = flixel.util.FlxStringUtil.formatTime(time / 1000) + " / " + flixel.util.FlxStringUtil.formatTime(songLength / 1000);

		if (controls.BACK) done = true;
		else if (controls.ACCEPT) {
			done = true;
			pick(time);
		}
	}

	override function destroy() {
		super.destroy();
		if (FlxG.cameras.list.contains(cam)) FlxG.cameras.remove(cam, true);
	}
}
