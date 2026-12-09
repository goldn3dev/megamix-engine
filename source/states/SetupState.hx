package states;

#if sys
import backend.InputFormatter;
import backend.SettingsImport;
import flixel.FlxSubState;
import options.ControlsSubState;
import options.GameplaySettingsSubState;
import options.OptionsState;

/** On first boot, and "Import Settings" in the options: another game's settings or your own, then whether they look right. **/
class SetupState extends MusicBeatState
{
	static final SHOWN:Array<Array<String>> = [
		['downScroll', 'Downscroll'], ['middleScroll', 'Middlescroll'], ['opponentStrums', 'Opponent notes'], ['ghostTapping', 'Ghost tapping'],
		['guitarHeroSustains', 'Sustains as one note'], ['noReset', 'Reset key turned off'], ['noteOffset', 'Note delay'], ['ratingOffset', 'Rating offset'],
		['hitsoundVolume', 'Hitsound volume'], ['pauseMusic', 'Pause music'], ['noteSkin', 'Note skin'], ['timeBarType', 'Time bar'], ['hideHud', 'Hide HUD'],
		['camZooms', 'Camera zooms'], ['flashing', 'Flashing lights'], ['framerate', 'Framerate'], ['showFPS', 'FPS counter'], ['antialiasing', 'Anti-aliasing'],
		['lowQuality', 'Low quality'], ['shaders', 'Shaders'], ['cacheOnGPU', 'GPU caching'], ['autoPause', 'Auto pause'], ['startFullscreen', 'Start in fullscreen'], ['modsCanClose', 'Mods can close the game'], ['discordRPC', 'Discord status']];
	static final KEYS:Array<Array<String>> = [
		['note_left', 'Note left'], ['note_down', 'Note down'], ['note_up', 'Note up'], ['note_right', 'Note right'], ['ui_left', 'Menu left'],
		['ui_down', 'Menu down'], ['ui_up', 'Menu up'], ['ui_right', 'Menu right'], ['accept', 'Accept'], ['back', 'Back'], ['pause', 'Pause'], ['reset', 'Reset']];

	var firstBoot:Bool;
	var games:Array<OtherGame>;
	var before:GameSettings;
	var imported:OtherGame = null;
	var reviewing:Bool = false;
	var asked:Bool = false;
	var screens:Array<Void->FlxSubState> = []; // to open one after another

	var page:FlxTypedGroup<FlxText>;
	var items:Array<{text:FlxText, pick:Void->Void}>;
	var curSelected:Int = 0;

	public function new(firstBoot:Bool)
	{
		super();
		this.firstBoot = firstBoot;
	}

	override function create()
	{
		super.create();
		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.color = 0xFF302040;
		bg.screenCenter();
		add(bg);
		page = new FlxTypedGroup<FlxText>();
		add(page);

		before = SettingsImport.current();
		games = SettingsImport.find();
		chooseGame();
	}

	function chooseGame():Void
	{
		SettingsImport.apply(before);
		imported = null;
		reviewing = asked = false;
		newPage(firstBoot ? 'Welcome to MegaMix Engine!' : 'Import settings',
			games.length > 0 ? 'Use the controls and settings you have in another game?' : firstBoot ? 'First, your controls and gameplay options.' : 'No settings of Psych Engine or the base game were found.');
		var y:Float = 210;
		for (game in games)
		{
			addItem(y, 'Import from ${game.name}', function()
			{
				SettingsImport.apply(before);
				SettingsImport.apply(game.settings);
				imported = game;
				review();
			});
			y += 50;
		}
		if(firstBoot) addItem(y + 20, games.length > 0 ? 'No, set them up now' : 'Set them up', () -> change([controlKeys, gameplay]));
		else addItem(y + 20, 'Back', leave);
		changeSelection();
	}

	function controlKeys():FlxSubState return new ControlsSubState();
	function gameplay():FlxSubState return new GameplaySettingsSubState();

	function change(list:Array<Void->FlxSubState>)
	{
		imported = null;
		screens = list;
		nextScreen();
	}

	function nextScreen():Void
	{
		if(screens.length == 0) return review();
		var screen:FlxSubState = screens.shift()();
		var hint:FlxText = new FlxText(0, 8, FlxG.width - 16, 'Press ESCAPE when you are done');
		hint.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		hint.scrollFactor.set();
		screen.add(hint);
		openSubState(screen);
	}

	override function closeSubState()
	{
		var wasTransition:Bool = subState is CustomFadeTransition;
		super.closeSubState();
		if(!wasTransition) nextScreen();
	}

	function ask(title:String, notes:Array<String>, yes:String, no:String, answer:Bool->Void)
	{
		newPage(title, notes[0]);
		for (i in 1...notes.length) addText(0, 88 + i * 30, FlxG.width, notes[i], 22, CENTER);
		addItem(260, yes, () -> answer(true));
		addItem(310, no, () -> answer(false));
		changeSelection();
	}

	function askFullscreen()
		ask('Start in fullscreen?', ['Should the game always start in fullscreen?', 'Some songs change the size of the window. Fullscreen comes back after them.'],
			'Yes, fullscreen', 'No, in a window', function(yes:Bool)
			{
				ClientPrefs.data.startFullscreen = FlxG.fullscreen = yes;
				askClosing();
			});

	function askClosing()
		ask('Can mods close the game?', ['Some songs close the whole game on purpose, like Megalo Strike Back when it ends.', 'If you say no, they go back to the menu instead.'],
			'Yes, let them', 'No, go to the menu', function(yes:Bool)
			{
				ClientPrefs.data.modsCanClose = yes;
				review();
			});

	function review():Void
	{
		if(firstBoot && !asked)
		{
			asked = true;
			return askFullscreen();
		}
		reviewing = true;
		newPage('Does this look right?', imported == null ? 'These are your settings now.' : 'Found in ${imported.name}. What is gray was not in there, and stays as it is.');

		var keys:Array<Array<String>> = [for (key in KEYS) [key[0], key[1], [for (bind in ClientPrefs.keyBinds.get(key[0])) InputFormatter.getKeyName(bind).replace('#', 'Num ')].join('  ')]];
		addColumn(40, 380, keys, name -> imported.settings.keyboard.exists(name));

		var prefs:Array<Array<String>> = [for (pref in SHOWN) [pref[0], pref[1], show(Reflect.field(ClientPrefs.data, pref[0]))]];
		prefs.push(['volume', 'Volume', FlxG.sound.muted ? 'Muted' : show(Math.round(FlxG.sound.volume * 100)) + '%']);
		var half:Int = Math.ceil(prefs.length / 2);
		function inThere(name:String) return name == 'volume' ? imported.settings.volume != null : imported.settings.prefs.exists(name) || (asked && (name == 'startFullscreen' || name == 'modsCanClose'));
		addColumn(460, 380, prefs.slice(0, half), inThere);
		addColumn(880, 360, prefs.slice(half), inThere);

		// those which make every song easier, harder or faster are good to know about
		var changers:Array<String> = [for (name => value in ClientPrefs.data.gameplaySettings) if(value != ClientPrefs.defaultData.gameplaySettings.get(name)) '$name ${show(value)}'];
		var more:Int = imported == null ? 0 : Lambda.count([for (name in imported.settings.prefs.keys()) if(name != 'gameplaySettings' && !Lambda.exists(SHOWN, pref -> pref[0] == name)) name]);
		var rest:Array<String> = [];
		if(changers.length > 0) rest.push('Gameplay changers: ' + changers.join(', '));
		if(more > 0) rest.push('and $more more, such as note colors');
		addText(0, 462, FlxG.width, rest.join('   '), 20, CENTER).color = 0xFFFFD84A;

		addItem(505, imported == null ? 'Yes' : 'Yes, use these', accept);
		addItem(550, 'Change controls', () -> change([controlKeys]));
		addItem(595, 'Change gameplay options', () -> change([gameplay]));
		addItem(640, 'No, go back', chooseGame);
		changeSelection();
	}

	static function show(value:Dynamic):String
		return value is Bool ? (value ? 'On' : 'Off') : Std.string(value);

	function addColumn(x:Float, width:Float, rows:Array<Array<String>>, inThere:String->Bool)
		for (i => row in rows)
		{
			var color:FlxColor = imported == null || inThere(row[0]) ? FlxColor.WHITE : FlxColor.GRAY;
			addText(x, 135 + i * 25, width, row[1], 20, LEFT).color = color;
			addText(x, 135 + i * 25, width, row[2], 20, RIGHT).color = color;
		}

	function accept()
	{
		FlxG.save.data.volume = FlxG.sound.volume;
		FlxG.save.data.mute = FlxG.sound.muted;
		ClientPrefs.saveSettings();
		ClientPrefs.loadPrefs();
		Language.reloadPhrases();
		before = SettingsImport.current();
		leave();
	}

	function leave()
	{
		items = [];
		MusicBeatState.switchState(firstBoot ? new FlashingState() : new OptionsState());
	}

	function newPage(title:String, subtitle:String)
	{
		page.forEach(text -> text.destroy());
		page.clear();
		items = [];
		curSelected = 0;
		addText(0, 30, FlxG.width, title, 44, CENTER);
		addText(0, 88, FlxG.width, subtitle, 22, CENTER);
	}

	function addText(x:Float, y:Float, width:Float, text:String, size:Int, align:FlxTextAlign):FlxText
	{
		var line:FlxText = new FlxText(x, y, width, text);
		line.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, align, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		page.add(line);
		return line;
	}

	function addItem(y:Float, text:String, pick:Void->Void)
		items.push({text: addText(0, y, FlxG.width, text, 32, CENTER), pick: pick});

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(items.length == 0) return;
		if(controls.UI_UP_P) changeSelection(-1);
		if(controls.UI_DOWN_P) changeSelection(1);

		if(controls.ACCEPT)
		{
			FlxG.sound.play(Paths.sound('confirmMenu'), 0.7);
			items[curSelected].pick();
		}
		else if(controls.BACK && (reviewing || !firstBoot))
		{
			FlxG.sound.play(Paths.sound('cancelMenu'));
			if(reviewing) chooseGame();
			else leave();
		}
	}

	function changeSelection(change:Int = 0)
	{
		curSelected = FlxMath.wrap(curSelected + change, 0, items.length - 1);
		for (i => item in items) item.text.color = i == curSelected ? FlxColor.YELLOW : FlxColor.GRAY;
		if(change != 0) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
	}
}
#end
