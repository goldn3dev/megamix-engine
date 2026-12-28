package debug;

#if SMOKE_TEST
import backend.Highscore;
import backend.ModInstaller;
import backend.Song;
import backend.WeekData;
import states.FreeplayState;
import states.SongMetadata;

/**
 * Developer tool, only in builds made with -DSMOKE_TEST:
 *   MegaMixEngine.exe --install <folder>...   installs mods without opening the game
 *   MegaMixEngine.exe --smoke [first] [mod]   plays a few seconds of every song and writes smoke.log and smoke/*.png
**/
@:access(states.PlayState)
@:access(substates.PauseSubState)
class SmokeTest
{
	static final SHOTS:Array<Float> = Sys.getEnv("SMOKE_SHOTS") == null ? [12, 40, 72, 112, 152] : Sys.getEnv("SMOKE_SHOTS").split(",").map(Std.parseFloat); // seconds into the song
	static final EVERY:Float = Sys.getEnv('SMOKE_EVERY') == null ? 0 : Std.parseFloat(Sys.getEnv('SMOKE_EVERY')); // a shot every N seconds of the whole song
	static final LAST:Null<Int> = Sys.getEnv('SMOKE_LAST') == null ? null : Std.parseInt(Sys.getEnv('SMOKE_LAST')); // the last song to play
	static final SPEED:Float = Sys.getEnv('SMOKE_SPEED') == null ? 4 : Std.parseFloat(Sys.getEnv('SMOKE_SPEED'));

	static final UNTIL:Float = Sys.getEnv('SMOKE_UNTIL') == null ? -1 : Std.parseFloat(Sys.getEnv('SMOKE_UNTIL')); // to watch: muted and at SPEED until this second, then as it is; pressing a note key takes over from the bot
	static var taken:Bool = false;
	static var out:String = Sys.getEnv('SMOKE_OUT');
	static var queue:Array<SongMetadata> = null;
	static var index:Int = 0;
	static var only:String = null;
	static var running:Bool = false;
	static var elapsed:Float = 0;
	static var inSong:Float = 0;
	static var notes:Array<String> = [];
	static var lastFrame:Float = 0;
	static var chaptersAt:Float = 0;
	static var listenedAt:Float = 0;
	static var shot:Int = 0;
	static var scrollLast:Float = 0;
	static var scrollNote:String = '';
	static var scrollSongs:Int = -1;
	static var preShot:Int = 0; // SMOKE_PRE: a screenshot every second before the countdown
	static var endingTime:Float = 0;
	static var skipStep:Int = 0;
	static var timeSkip:Float = 0;
	static var ending:String = null; // SMOKE_END: pause after the last screenshot, then die
	static var windowState:String;
	static var failed:Bool = false; // the run exits with 1: something wasn't put back, or a test mod says FAIL
	static var songBefore:String = null; // the settings and the window before a song, which are to be the same after it

	static function songSurroundings():String
	{
		var w = FlxG.stage.window;
		return (w.fullscreen ? 'fullscreen ' : 'window ${w.x},${w.y} ') + ' ${w.width}x${w.height} "${w.title}" ${w.borderless} ${w.opacity} settings ' + haxe.Serializer.run(ClientPrefs.data);
	}
	static var resting:Bool = false;
	static var restingIn:flixel.FlxState = null;
	static var stuckNoted:Bool = false;
	static var windowX:Int;
	static var windowY:Int;

	public static function installFromArgs()
	{
		var args:Array<String> = Sys.args();
		if(args[0] == '--update-test') // installs a local update.zip the way a downloaded one is
		{
			backend.MegaUpdater.latest = 'test';
			write('update.log', '' + #if mac backend.MegaUpdater.replaceApp(args[1]) #else backend.MegaUpdater.install(sys.io.File.getBytes(args[1]), 'test') #end);
			Sys.exit(0);
		}
		if(args[0] == '--convert') // a Codename mod to a Psych one, as the installer did before the Codename runtime
		{
			backend.ModConverter.codename(args[1], args[2], line -> write('install.log', line));
			Sys.exit(0);
		}
		if(args[0] == '--uninstall') // a mod, as the mod downloader does
		{
			write('uninstall.log', '${args[1]}	${backend.MegaUpdater.uninstallMod(args[1])}');
			Sys.exit(0);
		}
		if(args[0] == '--detect') // which engine the mods in a folder are for
		{
			for (mod in FileSystem.readDirectory(args[1]))
				if(FileSystem.isDirectory('${args[1]}/$mod')) write(args[2], '$mod	${backend.ModRuntime.detect('${args[1]}/$mod')}');
			Sys.exit(0);
		}
		if(args[0] != '--install') return;
		for (path in args.slice(1)) ModInstaller.install(path, line -> write('install.log', line));
		Sys.exit(0);
	}

	public static function start()
	{
		var args:Array<String> = Sys.getEnv('SMOKE_ARGS') != null ? Sys.getEnv('SMOKE_ARGS').split(' ') : Sys.args(); // SMOKE_ARGS: where a launch can't pass arguments (iOS simulator)
		if(args[0] != '--smoke') return;
		psychlua.ModCompat.ModManager.selfTest();
		backend.ModConverter.selfTest();
		MegaAchievements.selfTest();
		@:privateAccess for (name => safe in ['A mod (v1.2)' => true, 'Vs Sonic.exe' => true, '' => false, '.' => false, '..' => false, '.. ' => false, 'a/b' => false, 'a\\..' => false, 'C:' => false])
			if(backend.MegaUpdater.safeFolder(name) != safe) throw 'safeFolder: "$name" should be $safe';
		@:privateAccess for (name => folder in ['A: mod?' => 'A mod', '..' => 'Mod', 'a. .' => 'a', ' b ' => 'b', '../../c' => '....c', 'songs' => 'Mod songs'])
			if(ModInstaller.safeName(name) != folder) throw 'safeName: "$name" gives "${ModInstaller.safeName(name)}", not "$folder"';
		if(Sys.getEnv('SMOKE_SAVES') != null) { backend.SaveFile.selfTest(Sys.getEnv('SMOKE_SAVES')); backend.LanFiles.selfTest(); write('$out/smoke.log', 'SAVES OK'); }
		if(args[1] != null) index = Std.parseInt(args[1]);
		only = args[2];
		if(Sys.getEnv('SMOKE_HIDE') != null) FlxG.stage.window.x = -4000;
		if(Sys.getEnv('SMOKE_UNFOCUSED') != null) haxe.Timer.delay(() -> @:privateAccess FlxG.game.onFocusLost(null), 2000);
		if(Sys.getEnv('SMOKE_SIZE') != null) // e.g. 1920x1080: a bigger window, as players have
		{
			var size:Array<Int> = Sys.getEnv('SMOKE_SIZE').split('x').map(Std.parseInt);
			FlxG.stage.window.resize(size[0], size[1]);
		}
		
		if(Sys.getEnv('SMOKE_DOWNLOAD') != null) // a mod folder name: downloads and installs it as the mod list would, then quits
		{
			var folder:String = Sys.getEnv('SMOKE_DOWNLOAD');
			write('$out/smoke.log', 'DOWNLOAD $folder');
			if(backend.MegaUpdater.modInstalled(folder)) // replaced as Mods does with an outdated one
			{
				write('$out/smoke.log', 'OUTDATED ${backend.MegaUpdater.modOutdated(folder)}');
				var error:String = backend.MegaUpdater.replaceMod(folder);
				if(error != null) { write('$out/smoke.log', 'REPLACE FAILED: $error'); Sys.exit(0); }
			}
			return backend.MegaUpdater.downloadMod({folder: folder, parts: []}, _ -> {}, function(error:String)
			{
				write('$out/smoke.log', error == null ? 'DOWNLOAD OK' : 'DOWNLOAD FAILED: $error');
				Sys.exit(0);
			});
		}
		FlxG.signals.postUpdate.add(update);
		if(Sys.getEnv('SMOKE_PERF') != null) perf();
		if(Sys.getEnv('SMOKE_TAPS') != null) // key taps inside one frame (d press, u release, . a frame) and what the game sees each frame (2 just pressed, 1 pressed, -1 just released, 0 up)
			for (taps => wanted in ['du...' => '2 -1 0', 'd.u..' => '2 -1 0', 'd..u..' => '2 1 -1 0', 'dud...' => '2 1 1', 'du.d.u..' => '2 2 -1 0', 'd..ud..' => '2 1 2 1', 'dudu...' => '2 -1 0'])
			{
				var key = new flixel.input.FlxInput<Int>(0), seen:Array<Int> = [];
				for (c in taps.split('')) switch (c)
				{
					case 'd': key.press();
					case 'u': key.release();
					default: key.update(); seen.push(cast key.current);
				}
				write('$out/smoke.log', 'TAPS $taps ${seen.join(' ') == wanted ? 'ok' : 'WRONG: ' + seen.join(' ')}');
			}
		if(Sys.getEnv('SMOKE_COMPILE') != null) // only compiles the shaders of every mod in a folder
		{
			var mods:String = Sys.getEnv('SMOKE_COMPILE');
			for (mod in FileSystem.readDirectory(mods))
			{
				var folder:String = '$mods/$mod/shaders';
				if(!FileSystem.exists(folder)) continue;
				for (file in FileSystem.readDirectory(folder))
				{
					if(!file.endsWith('.frag')) continue;
					var vert:String = '$folder/' + file.replace('.frag', '.vert');
					var error:String = null;
					var shader = new shaders.ErrorHandledShader.ErrorHandledRuntimeShader(file, sys.io.File.getContent('$folder/$file'), FileSystem.exists(vert) ? sys.io.File.getContent(vert) : null);
					shader.onError = e -> error = Std.string(e);
					@:privateAccess shader.__context = FlxG.stage.context3D;
					@:privateAccess shader.__init();
					write('$out/smoke.log', error == null ? 'SHADER OK	$mod/$file' : 'SHADER BROKEN	$mod/$file	' + error.replace('
', ' '));
				}
			}
			Sys.exit(0);
		}
	}

	static function update()
	{
		FlxG.autoPause = ClientPrefs.data.autoPause = false;
		FlxG.sound.muted = true;
		elapsed += FlxG.elapsed;
		if(Sys.getEnv('SMOKE_STALL') != null && elapsed > 6 && !stalled) { stalled = true; stall(Std.parseFloat(Sys.getEnv('SMOKE_STALL'))); } // FreezeLog should name this
		#if CODENAME_ALLOWED
		if(Sys.getEnv('SMOKE_SETUP') != null) // with --first-boot: these keys one after another, a screenshot before each
		{
			while(codenameKeys.length > 0) @:privateAccess FlxG.keys.getKey(codenameKeys.pop()).release();
			var keys:Array<String> = Sys.getEnv('SMOKE_SETUP').split(',');
			if(elapsed < 2) return;
			elapsed = 0;
			save('setup_' + StringTools.lpad('$shot', '0', 2));
			write('$out/smoke.log', 'SETUP	${Type.getClassName(Type.getClass(FlxG.state))}	${FlxG.state.subState == null ? null : Type.getClassName(Type.getClass(FlxG.state.subState))}');
			if(shot < keys.length) { if(keys[shot] != 'WAIT') pressKey(flixel.input.keyboard.FlxKey.fromString(keys[shot])); shot++; return; }
			write('$out/smoke.log', 'SETTINGS	' + haxe.Json.stringify(backend.SettingsImport.current()));
			Sys.exit(0);
		}
		if(Sys.getEnv('SMOKE_UI') == 'achievements') // screenshots of the achievements: all, further down with some unlocked (not saved), and the secret ones
		{
			var menu = Std.downcast(FlxG.state, states.AchievementsMenuState);
			if(elapsed > 1 && !running) { running = true; Achievements.reloadList(); MusicBeatState.switchState(new states.AchievementsMenuState()); }
			else if(elapsed > 5 && shot == 0) @:privateAccess { save('achievements_all'); shot = 1; for (i => entry in menu.all) entry.unlocked = i % 3 > 0; menu.refresh(); menu.select(60); menu.scrollTarget = menu.maxScroll() / 2; }
			else if(elapsed > 8 && shot == 1) @:privateAccess { save('achievements_unlocked'); shot = 2; menu.pickTab(menu.categories.indexOf(Sys.getEnv('SMOKE_TAB') ?? 'Secret')); menu.select(4); }
			else if(elapsed > 10 && shot == 2) { save('achievements_secret'); Sys.exit(0); }
			return;
		}
		if(Sys.getEnv('SMOKE_UI') == 'scroll') // Freeplay: every song one a frame, then every mod; frames over 0.25 s go to smoke.log with what was picked
		{
			var menu = Std.downcast(FlxG.state, states.FreeplayState);
			if(elapsed > 1 && !running)
			{
				running = true;
				for (time in ['first', 'second']) // what every opening of Freeplay asks
				{
					var from:Float = haxe.Timer.stamp();
					var found:Array<String> = [for (folder in Mods.getModDirectories()) if(backend.MegaUpdater.fixesMissing(folder) || backend.MegaUpdater.modOutdated(folder)) folder];
					write('$out/smoke.log', 'FIXES CHECK	$time ${Math.round((haxe.Timer.stamp() - from) * 1000)} ms	${found.length} mods need something');
				}
				FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
				MusicBeatState.switchState(new states.FreeplayState());
			}
			if(menu == null || elapsed < 4) return;
			var now:Float = haxe.Timer.stamp();
			if(scrollLast > 0 && now - scrollLast > 0.25) write('$out/smoke.log', 'SLOW	${Math.round((now - scrollLast) * 1000)} ms	$scrollNote');
			scrollLast = now;
			scrollNote = backend.FreezeLog.note;
			@:privateAccess if(scrollSongs < 0) scrollSongs = menu.songs.length;
			@:privateAccess if(shot < scrollSongs) menu.changeSelection(1, false);
			else @:privateAccess if(shot < scrollSongs + menu.mods.length) menu.pickMod(shot - scrollSongs);
			else { write('$out/smoke.log', 'SCROLLED	$scrollSongs songs'); Sys.exit(0); }
			shot++;
			return;
		}
		if(Sys.getEnv('SMOKE_UI') == 'listen') // Freeplay: SPACE on the first Codename song, then what plays
		{
			var menu = Std.downcast(FlxG.state, states.FreeplayState);
			if(elapsed > 1 && !running) { running = true; FlxG.sound.playMusic(Paths.music('freakyMenu'), 0); MusicBeatState.switchState(new states.FreeplayState()); }
			if(menu == null || elapsed < 4) return;
			@:privateAccess if(shot == 0) { shot = 1; for (i => song in menu.songs) if(song.codename != null) { menu.changeSelection(i - FreeplayState.curSelected, false); break; } }
			else @:privateAccess if(shot == 1) { shot = 2; FlxG.keys.getKey(flixel.input.keyboard.FlxKey.SPACE).press(); }
			else @:privateAccess if(elapsed > 8) { write('$out/smoke.log', 'LISTEN	${menu.songs[FreeplayState.curSelected].songName}	codename ${menu.isCodename()}	player ${menu.player.playingMusic}	music ${FlxG.sound.music.playing} ${Std.int(FlxG.sound.music.time)}/${Std.int(FlxG.sound.music.length)}	vocals ${FreeplayState.vocals != null}'); Sys.exit(0); }
			return;
		}
		if(Sys.getEnv('SMOKE_UI') == 'calibrate') // delay calibration: key taps 120 ms after each click must measure about 120; the player's own offset is put back
		{
			var menu = Std.downcast(FlxG.state, options.NoteOffsetState);
			if(elapsed > 1 && !running)
			{
				running = true;
				for (test in [{taps: [610., 1190, 1810, 2400], offset: 5}, {taps: [500., 1100, 1700], offset: -100}, {taps: [720., 1320, 1920, 2700, 3120], offset: 120}]) // the last has one wild tap
				{
					var got = options.NoteOffsetState.calibrate(test.taps, 600);
					write('$out/smoke.log', (got.offset == test.offset ? 'CALIBRATE OK' : 'CALIBRATE WRONG') + ' $got');
				}
				calibrateFrom = ClientPrefs.data.noteOffset;
				MusicBeatState.switchState(new options.NoteOffsetState());
			}
			if(menu == null || elapsed < 4) return;
			@:privateAccess if(FlxG.keys.pressed.ENTER && !FlxG.keys.justPressed.ENTER) FlxG.keys.getKey(flixel.input.keyboard.FlxKey.ENTER).release();
			@:privateAccess if(shot == 0) { shot = 1; pressKey(ENTER); }
			else @:privateAccess if(shot == 1 && elapsed > 5) { shot = 2; save('calibrate_delay'); pressKey(ENTER); }
			else @:privateAccess if(shot == 2 && menu.calibrating && menu.measured == null)
			{
				var beat:Int = Math.floor((FlxG.sound.music.time - 120) / Conductor.crochet);
				if(beat == calibrateBeat) return;
				calibrateBeat = beat;
				if(menu.taps.length == 10) save('calibrate_tapping');
				FlxG.keys.getKey(flixel.input.keyboard.FlxKey.SPACE).release();
				FlxG.stage.dispatchEvent(new openfl.events.KeyboardEvent('keyDown', true, false, 32, 32));
			}
			else @:privateAccess if(shot == 2 && menu.measured != null) { shot = 3; elapsed = 10; write('$out/smoke.log', 'MEASURED ${menu.measured} (want about 120)'); }
			else @:privateAccess if(shot == 3 && elapsed > 11) { shot = 4; save('calibrate_done'); pressKey(ENTER); }
			else @:privateAccess if(shot == 4 && elapsed > 12)
			{
				save('calibrate_applied');
				write('$out/smoke.log', 'APPLIED ${ClientPrefs.data.noteOffset} calibrating ${menu.calibrating} combo ${menu.onComboMenu}');
				ClientPrefs.data.noteOffset = calibrateFrom;
				Sys.exit(0);
			}
			return;
		}
		if(Sys.getEnv('SMOKE_UI') == 'mainmenu') // the main menu, then LEFT and UP to the multiplayer circle, then ENTER
		{
			if(elapsed > 1 && !running) { running = true; FlxG.sound.playMusic(Paths.music('freakyMenu'), 0); MusicBeatState.switchState(new states.MainMenuState()); }
			else if(elapsed > 5 && shot == 0) { shot = 1; save('mainmenu'); pressKey(LEFT); }
			else if(elapsed > 6 && shot == 1) { shot = 2; save('mainmenu_achievements'); pressKey(UP); }
			else if(elapsed > 7 && shot == 2) { shot = 3; save('mainmenu_multiplayer'); pressKey(ENTER); }
			else if(elapsed > 11 && shot == 3) { save('mainmenu_entered'); Sys.exit(0); }
			return;
		}
		if(Sys.getEnv('SMOKE_UI') == 'outdated') // the main menu's outdated-mods notice, then ENTER: the downloader replacing them
		{
			if(elapsed > 1 && !running) { running = true; FlxG.sound.playMusic(Paths.music('freakyMenu'), 0); MusicBeatState.switchState(new states.MainMenuState()); }
			else if(elapsed > 5 && shot == 0) { shot = 1; save('outdated_notice'); pressKey(ESCAPE); }
			else if(elapsed > 8 && shot == 1) { shot = 2; MusicBeatState.switchState(new states.FreeplayState()); }
			else if(elapsed > 12 && shot == 2) { shot = 3; save('outdated_freeplay'); MusicBeatState.switchState(new states.ModDownloaderState(false, ['Marios Madness'])); }
			else if(elapsed > 20 && shot == 3) { save('outdated_replacing'); Sys.exit(0); }
			return;
		}
		if(Sys.getEnv('SMOKE_UI') == 'onlinehelp') // the Multiplayer menu's online guide by keys, and back. Never opens its links: they'd come up in the real browser
		{
			if(elapsed > 1 && !running) { running = true; FlxG.sound.playMusic(Paths.music('freakyMenu'), 0); MusicBeatState.switchState(new states.MultiplayerState()); }
			else if(elapsed > 6 && shot == 0) { shot = -1; @:privateAccess (cast FlxG.state:states.MultiplayerState).setMode('menu'); } // a new save asks for a name first
			else if(elapsed > 7 && shot == -1) { shot = 1; pressKey(DOWN); }
			else if(elapsed > 7.5 && shot == 1) { shot = 10; @:privateAccess FlxG.keys.getKey(flixel.input.keyboard.FlxKey.DOWN).release(); } // pressKey holds it
			else if(elapsed > 8 && shot == 10) { shot = 2; pressKey(DOWN); }
			else if(elapsed > 9 && shot == 2) { shot = 3; save('onlinehelp_menu'); pressKey(ENTER); }
			else if(elapsed > 10 && shot == 3) { shot = 4; save('onlinehelp'); pressKey(RIGHT); }
			else if(elapsed > 11 && shot == 4) { shot = 5; save('onlinehelp_right'); pressKey(ESCAPE); }
			else if(elapsed > 12 && shot == 5) { save('onlinehelp_back'); Sys.exit(0); }
			return;
		}
		if(Sys.getEnv('SMOKE_UI') == 'address') // Join by address: pasting replaces what is there, by Ctrl+V, Cmd+V and the button. Only reads the clipboard, and never shows or logs it
		{
			if(elapsed > 1 && !running) { running = true; FlxG.sound.playMusic(Paths.music('freakyMenu'), 0); MusicBeatState.switchState(new states.MultiplayerState()); }
			else if(elapsed > 4 && shot == 0) @:privateAccess
			{
				shot = 1;
				var menu = (cast FlxG.state:states.MultiplayerState), box = menu.nameBox;
				menu.setMode('address');
				box.text = 'old.ply.gg:12345';
				box.selectAll();
			}
			else if(elapsed > 5 && shot == 1) @:privateAccess
			{
				shot = 2;
				save('address');
				var menu = (cast FlxG.state:states.MultiplayerState), box = menu.nameBox, clip:String = lime.system.Clipboard.text;
				if(clip != null) clip = clip.substr(0, 80);
				function key(cmd:Bool) box.onKeyDown(new openfl.events.KeyboardEvent('keyDown', true, true, 0, 86, null, true, false, false, !cmd, cmd));
				for (cmd in [false, true])
				{
					box.text = 'old.ply.gg:12345';
					box.selectAll();
					key(cmd);
					write('$out/smoke.log', 'ADDRESS ${cmd ? 'Cmd' : 'Ctrl'}+V: ${clip == null || clip.length < 1 ? 'nothing to paste' : box.text == clip ? 'ok' : 'WRONG'}');
				}
				box.text = 'x';
				box.selectAll();
				var window = FlxG.stage.window, x:Float = FlxG.game.x + (menu.pasteButton.x + 20) * FlxG.scaleMode.scale.x, y:Float = FlxG.game.y + (menu.pasteButton.y + 10) * FlxG.scaleMode.scale.y;
				window.onMouseMove.dispatch(x, y);
				haxe.Timer.delay(() -> window.onMouseDown.dispatch(x, y, lime.ui.MouseButton.LEFT), 100);
				haxe.Timer.delay(() -> window.onMouseUp.dispatch(x, y, lime.ui.MouseButton.LEFT), 200);
			}
			else if(elapsed > 5.5 && shot == 2) @:privateAccess
			{
				var clip:String = lime.system.Clipboard.text;
				write('$out/smoke.log', 'ADDRESS button: ${clip == null || clip.length < 1 ? 'nothing to paste' : (cast FlxG.state:states.MultiplayerState).nameBox.text == clip.substr(0, 80) ? 'ok' : 'WRONG'}');
				Sys.exit(0);
			}
			return;
		}
		#if mac
		if(Sys.getEnv('SMOKE_UI') == 'aspect') // the Mac Aspect Ratio option as it starts, on Full, and back; not saved
		{
			while(codenameKeys.length > 0) @:privateAccess FlxG.keys.getKey(codenameKeys.pop()).release();
			if(elapsed > 1 && !running) { running = true; ClientPrefs.data.macAspectRatio = ClientPrefs.defaultData.macAspectRatio; if(FlxG.sound.music == null) FlxG.sound.playMusic(Paths.music('freakyMenu'), 0); MusicBeatState.switchState(new options.OptionsState()); }
			else if(elapsed > 4 && shot == 0) { shot = 1; FlxG.state.openSubState(new options.GameplaySettingsSubState()); }
			else if(elapsed > 5 && shot >= 1 && shot <= 3 && elapsed > 4 + shot * 2) @:privateAccess
			{
				var menu = (cast FlxG.state.subState:options.GameplaySettingsSubState);
				if(shot == 1) menu.changeSelection([for (o in menu.optionsArray) o.variable].indexOf('macAspectRatio') - menu.curSelected);
				else pressKey(RIGHT);
				shot++;
			}
			else if(shot >= 2 && shot <= 4 && elapsed > 3.5 + shot * 2 && index < shot) { index = shot; save('aspect_$shot'); write('$out/smoke.log', 'ASPECT ${ClientPrefs.data.macAspectRatio} bar ${backend.Native.barHeight()}'); if(shot == 4) Sys.exit(0); }
			return;
		}
		#end
		if(Sys.getEnv('SMOKE_UI') == 'credits') // walks the whole list, with a screenshot of every third row
		{
			if(elapsed > 1 && !running) { running = true; MusicBeatState.switchState(new states.CreditsState()); }
			else if(elapsed > 3 + shot * 0.7) @:privateAccess
			{
				var credits = (cast FlxG.state:states.CreditsState);
				if(shot > 0 && credits.curSelected == 1 || shot > 150) { write('$out/smoke.log', 'CREDITS	$shot'); Sys.exit(0); }
				if(shot % 3 == 0) save('credits_$shot');
				credits.changeSelection(1);
				shot++;
			}
			return;
		}
		if(Sys.getEnv('SMOKE_UI') != null) // mods/<mod>, freeplay/<search> or story/<week number>: that menu, ENTER, then F10
		{
			while(codenameKeys.length > 0) @:privateAccess FlxG.keys.getKey(codenameKeys.pop()).release();
			var ui:Array<String> = Sys.getEnv('SMOKE_UI').split('/');
			if(elapsed > 1 && !running) { running = true; MusicBeatState.switchState(ui[0] == 'mods' ? new states.ModsMenuState(ui[1]) : ui[0] == 'story' ? new states.StoryMenuState() : new states.FreeplayState()); }
			else if(elapsed > 4 && shot == 0)
			{
				shot = ui[0] == 'freeplay' ? -1 : 1;
				if(shot < 0) pressKey(TAB);
				if(ui[0] == 'story') @:privateAccess // every week, then the one with that number
				{
					var story = (cast FlxG.state:states.StoryMenuState);
					for (i in 0...story.loadedWeeks.length + Std.parseInt(ui[1])) { story.changeWeek(1); story.changeDifficulty(); }
					write('$out/smoke.log', 'WEEKS	${[for (week in story.loadedWeeks) week.folder + ":" + week.fileName].join(", ")}');
				}
			}
			else if(elapsed > 4.5 && shot == -1) // typed, as a player would
			{
				shot = 1;
				for (i in 0...ui[1].length) FlxG.stage.dispatchEvent(new openfl.events.KeyboardEvent('keyDown', true, false, ui[1].charCodeAt(i), ui[1].toUpperCase().charCodeAt(i)));
				save('ui_typed');
				backend.ui.PsychUIInputText.focusOn = null;
			}
			else if(elapsed > 6 && shot == 1) { shot = 2; save('ui_menu'); pressKey(ENTER); }
			else if(elapsed > 18 && shot == 2) { shot = 3; save('ui_playing'); write('$out/smoke.log', 'PLAYING	${runtime()}'); pressKey(F10); }
			else if(elapsed > 22) { save('ui_back'); write('$out/smoke.log', 'BACK	${runtime()}'); Sys.exit(0); }
			return;
		}
		#end
		#if CODENAME_ALLOWED
		if(Sys.getEnv('SMOKE_RESULTS') != null) // perfect,shit,pico/good...: the results screen of those ranks, left with ENTER after its screenshots
		{
			while(codenameKeys.length > 0) @:privateAccess FlxG.keys.getKey(codenameKeys.pop()).release();
			var ranks:Array<String> = Sys.getEnv('SMOKE_RESULTS').split(',');
			var times:Array<Float> = [1.5, 4, 8, 11];
			if(!running)
			{
				if(elapsed < 1) return;
				if(index >= ranks.length) Sys.exit(0);
				running = true;
				elapsed = shot = 0;
				var rank:String = ranks[index].split('/').pop();
				var accuracy:Float = ['perfect' => 0.97, 'excellent' => 0.93, 'great' => 0.85, 'good' => 0.7, 'shit' => 0.34].get(rank);
				FlxTransitionableState.skipNextTransIn = true;
				MusicBeatState.switchState(new states.ResultsState({title: 'Dad Battle', difficulty: index % 2 == 0 ? 'Hard' : 'Voiid', character: ranks[index], score: 1234567, newHighscore: true,
					hits: ['sick' => 421, 'good' => 37, 'bad' => rank == 'perfect' ? 0 : 9, 'shit' => 0], misses: rank == 'perfect' ? 0 : 12, maxCombo: 208, points: accuracy * 500, judged: 500}, () -> new FreeplayState()));
			}
			else if(shot < times.length)
			{
				if(elapsed < times[shot]) return;
				save('results_${ranks[index].replace('/', '-')}_${times[shot]}');
				if(++shot == times.length) pressKey(ENTER);
			}
			else if(elapsed > times[times.length - 1] + 4)
			{
				write('$out/smoke.log', 'RESULTS	${FlxG.state is FreeplayState ? 'OK' : 'STUCK'}	${ranks[index]}	${runtime()}	${notes.join(" ~ ")}');
				index++;
				running = false;
				elapsed = 0;
			}
			return;
		}
		#end
		if(Sys.getEnv('SMOKE_FREEZE') == 'load') // how long each song's chart and audio take before its loading screen
		{
			if(elapsed > 1 && !running) { running = true; MusicBeatState.switchState(new FreeplayState()); return; }
			var menu:FreeplayState = Std.downcast(FlxG.state, FreeplayState);
			if(menu == null || elapsed < 4) return;
			@:privateAccess for (song in menu.allSongs)
			{
				if(song.codename != null) continue;
				var times:Array<Float> = [Sys.time()];
				FreeplayState.loadDifficulties(song);
				var path:String = Paths.formatToSongPath(song.songName);
				try
				{
					backend.Song.loadFromJson(backend.Highscore.formatSong(path, 0), path); times.push(Sys.time());
					states.LoadingState.prepareToSong(); times.push(Sys.time());
				}
				catch(e) { write('$out/smoke.log', 'FAILED	${song.folder}/${song.songName}	$e'); continue; }
				if(times[times.length - 1] - times[0] > 0.3) write('$out/smoke.log', 'LOAD	${song.folder}/${song.songName}	${[for (i in 1...times.length) Math.round((times[i] - times[i - 1]) * 1000)]}');
			}
			write('$out/smoke.log', 'DONE');
			Sys.exit(0);
		}
		if(Sys.getEnv('SMOKE_FREEZE') != null) // Freeplay's slow frames: every song of every mod is selected, and with "listen" each mod's first one listened to
		{
			var now:Float = Sys.time();
			var menu:FreeplayState = Std.downcast(FlxG.state, FreeplayState);
			if(Sys.getEnv('SMOKE_FREEZE') == 'favorites') FlxG.save.data.favorites = ['/bopeebo']; // Freeplay looks every card up
			if(elapsed > 1 && !running) { running = true; lastFrame = now; MusicBeatState.switchState(new FreeplayState()); return; }
			if(menu == null) return;
			@:privateAccess
			{
				var song = menu.songs[FreeplayState.curSelected];
				if(now - lastFrame > 0.1) write('$out/smoke.log', 'SLOW	${Math.round((now - lastFrame) * 1000)} ms	${song == null ? "" : song.folder + "/" + song.songName}	${menu.player.playingMusic ? "listening" : ""}');
				lastFrame = now;
				if(elapsed < 2.5) return;
				elapsed = 2.45;
				if(menu.player.playingMusic)
				{
					if(listenedAt == 0) listenedAt = now;
					if(now - listenedAt < 1.5) return;
					write('$out/smoke.log', 'LISTENED	${song.songName}	${FlxG.sound.music.time} of ${FlxG.sound.music.length}	voices ${FreeplayState.vocals == null ? -1 : FreeplayState.vocals.time} ${FreeplayState.opponentVocals == null ? -1 : FreeplayState.opponentVocals.time}');
					listenedAt = 0;
					pressKey(ESCAPE);
					return;
				}
				while(codenameKeys.length > 0) FlxG.keys.getKey(codenameKeys.pop()).release();
				if(FreeplayState.curSelected + 1 < menu.songs.length) menu.changeSelection(1);
				else if(shot + 1 < menu.mods.length)
				{
					menu.pickMod(++shot);
					write('$out/smoke.log', 'MOD	${menu.mods[shot].name}	${menu.songs.length}');
					if(Sys.getEnv('SMOKE_FREEZE') == 'listen' && shot > 1) pressKey(SPACE);
				}
				else { write('$out/smoke.log', 'DONE'); Sys.exit(0); }
			}
			return;
		}
		if(Sys.getEnv('SMOKE_LAN') != null) // LAN play with two games on this PC (MEGAMIX_LAN_LOOPBACK): see updateLan
		{
			updateLan();
			return;
		}
		if(Sys.getEnv('SMOKE_FREEPLAY') != null) // screenshots of freeplay: every song, one mod, a search, its second song starred, the favorites
		{
			if(elapsed > 1 && !running) { running = true; if(FlxG.sound.music == null) FlxG.sound.playMusic(Paths.music('freakyMenu'), 0); MusicBeatState.switchState(new states.FreeplayState()); }
			else if(elapsed > 4 && shot == 0) { save('freeplay_all'); shot = 1; @:privateAccess (cast FlxG.state:states.FreeplayState).pickMod(3); }
			else if(elapsed > 7 && shot == 1) { save('freeplay_mod'); shot = 2; @:privateAccess { var f = (cast FlxG.state:states.FreeplayState); f.search.text = 'sonic'; f.refreshList(true); } }
			else if(elapsed > 10 && shot == 2) { save('freeplay_search'); shot = 3; FlxG.save.data.favorites = null; @:privateAccess (cast FlxG.state:states.FreeplayState).toggleFavorite(1); }
			else if(elapsed > 10.05 && shot == 3) { save('freeplay_star'); shot = 4; @:privateAccess (cast FlxG.state:states.FreeplayState).pickMod(1); }
			else if(elapsed > 12 && shot == 4) { save('freeplay_favorites'); Sys.exit(0); }
			return;
		}
		if(Sys.getEnv('SMOKE_DOWNLOADER') != null) // a screenshot of the mod downloader once its covers are in
		{
			if(elapsed > 1 && !running) { running = true; MusicBeatState.switchState(new states.ModDownloaderState(Sys.getEnv('SMOKE_DOWNLOADER') == 'first')); }
			if(elapsed > 5 && Sys.getEnv('SMOKE_DOWNLOADER') == 'end') @:privateAccess { var d = (cast FlxG.state:states.ModDownloaderState); d.scrollTarget = d.maxScroll(); if(shot == 0) { shot = 1; for (card in d.cards.slice(-2)) d.request(card); } if(elapsed > 15 && d.busy) { if(shot == 1) { shot = 2; save('downloading'); } return; } }
			if(Sys.getEnv('SMOKE_DOWNLOADER') == 'uninstall') @:privateAccess // asks to uninstall the first installed mod, twice at once and then again
			{
				var d = (cast FlxG.state:states.ModDownloaderState);
				if(elapsed > 10 && shot == 0) { shot = 1; for (i => card in d.cards) if(card.installed()) { d.select(i); d.reveal(); d.uninstall(card); d.uninstall(card); break; } }
				else if(elapsed > 12 && shot == 1) { shot = 2; save('uninstall'); write('$out/smoke.log', 'ASKED	${d.confirming == null ? null : d.confirming.mod.folder}'); if(d.confirming != null) d.uninstall(d.confirming); }
			}
			if(Sys.getEnv('SMOKE_DOWNLOADER') == 'original') @:privateAccess // picks the Codename version of TENNATUNES
			{
				var d = (cast FlxG.state:states.ModDownloaderState);
				if(elapsed > 10 && shot == 0) { shot = 1; for (card in d.cards) if(card.mod.folder == 'TENNATUNES') d.request(card); }
				else if(elapsed > 12 && shot == 1) { shot = 2; save('choice'); var ask = (cast d.subState:substates.ChoiceSubState); ask.close(); ask.onPick(1); }
				if(shot < 2 || d.busy) return;
				write('$out/smoke.log', 'DOWNLOADED	${d.status.text}');
			}
			if(Sys.getEnv('SMOKE_DOWNLOADER').startsWith('get/')) @:privateAccess // downloads mods: get/<folder>,<folder>
			{
				var d = (cast FlxG.state:states.ModDownloaderState);
				if(elapsed > 8 && shot == 0) { shot = 1; for (card in d.cards) if(Sys.getEnv('SMOKE_DOWNLOADER').substr(4).split(',').contains(card.mod.folder)) d.enqueue(card); }
				if(shot > 0 && d.failure != null && !notes.contains(d.failure)) { notes.push(d.failure); write('$out/smoke.log', d.failure); }
				if(shot < 1 || d.busy) return;
				write('$out/smoke.log', 'DOWNLOADED	${d.status.text}');
			}
			if(elapsed > 15) { save('downloader'); Sys.exit(0); }
			return;
		}
		#if CODENAME_ALLOWED
		if(codename != null && codename.length > 0) return updateCodename();
		if(before != null) // after the last one
		{
			if(elapsed < 2 || backend.CodenameRuntime.mod != null) return;
			checkRestored();
			before = null;
		}
		if(Sys.getEnv('SMOKE_ROUTES') != null) // which engine Freeplay would play every song with
		{
			if(elapsed > 1 && !running) { running = true; MusicBeatState.switchState(new FreeplayState()); }
			else if(elapsed > 8)
			{
				@:privateAccess for (song in (cast FlxG.state:FreeplayState).allSongs)
				{
					var plays:String = song.codename == null ? 'psych' : 'codename';
					var meant:String = song.folder == null || song.folder.length < 1 ? 'psych' : backend.ModRuntime.of(Mods.root(song.folder));
					write('$out/smoke.log', 'ROUTE	$plays	${song.folder}	${song.songName}' + (plays == meant ? '' : '	WRONG RUNTIME: the mod is for $meant'));
				}
				Sys.exit(0);
			}
			return;
		}
		#end
		if(queue == null)
		{
			if(elapsed < 1) return;
			PlayState.isStoryMode = false;
			ClientPrefs.data.flashing = true;
			FlxG.sound.playMusic(Paths.music('freakyMenu'), 0); // scripts expect the menu to have played something
			WeekData.reloadWeekFiles(false);
			queue = [];
			for (i => key in WeekData.weeksList)
			{
				var week:WeekData = WeekData.weeksLoaded.get(key);
				if(week.songs == null || (only != null && Mods.root(week.folder) != only)) continue;
				WeekData.setDirectoryFromWeek(week);
				for (song in week.songs) if((Sys.getEnv('SMOKE_SONG') == null || Paths.formatToSongPath(song[0]) == Sys.getEnv('SMOKE_SONG')) && !Lambda.exists(queue, s -> s.folder == Mods.currentModDirectory && Paths.formatToSongPath(s.songName) == Paths.formatToSongPath(song[0]))) queue.push(new SongMetadata(song[0], i, song[1], 0));
			}
			next();
			return;
		}
		if(resting)
		{
			// a song that ended on its own leaves a menu switch with a transition behind: wait until the menu has been settled for 2 s
			if(FlxG.state != restingIn || FlxG.state.subState != null) { restingIn = FlxG.state; elapsed = 0; }
			if(elapsed > 2) next();
			return;
		}
		if(!running) return;

		var game:PlayState = PlayState.instance;
		if(inSong == 0 && elapsed > 30 && !stuckNoted) // what a song that never starts is waiting on
		{
			stuckNoted = true;
			save('stuck');
			note('STUCK AT ${Type.getClassName(Type.getClass(FlxG.state))} sub=${FlxG.state.subState == null ? null : Type.getClassName(Type.getClass(FlxG.state.subState))} game=${FlxG.state == game}'
				+ (game == null ? '' : ' countdown=${game.startedCountdown} starting=${game.startingSong} paused=${game.paused} bf=${game.boyfriend != null} pos=${Conductor.songPosition}')
				+ ' timeScale=${FlxG.timeScale}');
		}
		if(ending != null && FlxG.state == game)
		{
			if(elapsed < (Sys.getEnv("SMOKE_WAIT") == null ? 4 : Std.parseFloat(Sys.getEnv("SMOKE_WAIT")))) return;
			save(ending);
			elapsed = 0;
			if(ending == 'paused' && Sys.getEnv('SMOKE_PAUSE_MODS') != null && game.subState != null) // the pause menu's Gameplay Modifiers tab
			{
				var modifiers = new options.GameplayChangersSubstate();
				modifiers.cameras = game.subState.cameras;
				if(game.subState is substates.PauseSubState) (cast game.subState:substates.PauseSubState).grpMenuShit.visible = false; // as choosing it does
				game.subState.openSubState(modifiers);
				ending = 'modifiers';
			}
			else if(ending == 'dead') finish('OK');
			else
			{
				ending = 'dead';
				game.closeSubState();
				game.cpuControlled = game.practiceMode = false;
				game.health = 0;
			}
			return;
		}
		if(FlxG.state == game && game != null && game.boyfriend != null)
		{
			var arrived:Bool = UNTIL >= 0 && inSong > 0 && Conductor.songPosition >= UNTIL * 1000;
			if(arrived && (game.controls.NOTE_LEFT_P || game.controls.NOTE_DOWN_P || game.controls.NOTE_UP_P || game.controls.NOTE_RIGHT_P)) taken = true;
			if(UNTIL >= 0) FlxG.sound.muted = !arrived;
			game.cpuControlled = !taken;
			game.practiceMode = true;
			if(game.psychDialogue != null && elapsed > 9)
			{
				save('dialogue');
				var dialogue = game.psychDialogue;
				game.remove(dialogue);
				dialogue.finishThing();
			}
			if(Sys.getEnv('SMOKE_SKIP') != null && !game.startedCountdown) // Enter at 4 s, then Space held from 7 s
			{
				var keys = FlxG.stage.window;
				if(skipStep == 0 && elapsed > 4) { skipStep++; keys.onKeyDown.dispatch(RETURN, 0); }
				else if(skipStep == 1 && elapsed > 5) { skipStep++; save('reminder'); keys.onKeyUp.dispatch(RETURN, 0); }
				else if(skipStep == 2 && elapsed > 7) { skipStep++; keys.onKeyDown.dispatch(SPACE, 0); }
			}
			if(skipStep == 3 && game.startedCountdown) { skipStep++; note('SKIPPED at $elapsed'); FlxG.stage.window.onKeyUp.dispatch(SPACE, 0); }
			if(Sys.getEnv('SMOKE_PRE') != null && !game.startedCountdown && elapsed >= preShot)
			{
				save('pre${preShot}');
				preShot++;
			}
			if(Sys.getEnv('SMOKE_TIMESKIP') != null && inSong > 3) // Skip Time to this second
			{
				if(timeSkip == 0)
				{
					timeSkip = Sys.time();
					game.skipTime(Std.parseFloat(Sys.getEnv('SMOKE_TIMESKIP')) * 1000);
				}
				if(game.skip != null)
				{
					if(timeSkip > 0 && Sys.time() - timeSkip > 2) { save('skipping'); timeSkip = -timeSkip; }
					return;
				}
				if(game.subState is substates.PauseSubState)
				{
					if(chaptersAt == 0) @:privateAccess
					{
						chaptersAt = Sys.time();
						var pause:substates.PauseSubState = cast game.subState;
						note('CHAPTERS ${pause.chapterChoices.join(", ")}');
						pause.menuItems = pause.chapterChoices;
						pause.deleteSkipTimeText();
						pause.regenMenu();
					}
					if(Sys.time() - chaptersAt < 1.5) return;
					save('chapters');
					note('TIMESKIP ${Math.round(Conductor.songPosition)} ms after ${Sys.time() - Math.abs(timeSkip)} s, music ${FlxG.sound.music.time}');
					save('skipped');
					var back:String = Sys.getEnv('SMOKE_TIMEBACK'); // and then back to this one
					if(back != null && timeSkip < 1e12)
					{
						timeSkip = 1e13;
						backend.SongSkip.show(PlayState.skipTarget = Std.parseFloat(back) * 1000);
						substates.PauseSubState.restartSong(true);
						return;
					}
					game.subState.close();
				}
			}
			if(game.startedCountdown && !game.startingSong)
			{
				if(inSong > 0) jump = Math.max(jump, Conductor.songPosition - lastPosition);
				lastPosition = Conductor.songPosition;
				if(inSong == 0) note(runtime());
				inSong += FlxG.elapsed;
				var speed:Float = arrived ? 1 : SPEED;
				FlxG.timeScale = speed; // unlike playbackRate, also speeds up what scripts do
				FlxG.sound.music.pitch = game.vocals.pitch = game.opponentVocals.pitch = speed;
			}
			if(game.endingSong && Sys.getEnv('SMOKE_ENDING') != null) // what plays after the song: screenshots 3, 8 and 15 seconds in
			{
				FlxG.timeScale = 1;
				var was:Float = endingTime;
				endingTime += FlxG.elapsed;
				for (at in [3, 8, 15]) if(was < at && endingTime >= at) save('ending$at');
				if(endingTime > 16) finish('OK');
				return;
			}
			var window = FlxG.stage.window;
			var state:String = 'WINDOW ${window.width}x${window.height} "${window.title}"' + (window.x != windowX || window.y != windowY ? ' moved' : '') + (window.opacity < 1 ? ' see-through' : '') + backend.Native.describeWindow();
			if(state != windowState) note(windowState = state);
			if(EVERY > 0)
			{
				if(inSong > 0 && Conductor.songPosition / 1000 >= (shot + 1) * EVERY)
				{
					if(shot == 0) for (char in [game.boyfriend, game.dad, game.gf]) if(char != null && char.missingCharacter) note('MISSING CHARACTER ' + char.curCharacter);
					shot++;
					save(~/[^a-z0-9-]/g.replace(Paths.formatToSongPath(queue[index].songName), '') + ' ' + clock(Conductor.songPosition) + ' of ' + clock(FlxG.sound.music.length));
				}
			}
			else if(inSong > 0 && Conductor.songPosition / 1000 >= SHOTS[shot]) // song time, so shots land on the moment asked for
			{
				for (char in [game.boyfriend, game.dad, game.gf])
					if(char != null && char.missingCharacter) note('MISSING CHARACTER ' + char.curCharacter);
				save('$shot');
				if(++shot < SHOTS.length) return;
				if(Sys.getEnv('SMOKE_END') == null) return finish('OK');
				FlxG.timeScale = 1;
				elapsed = 0;
				ending = 'paused';
				if(game.callOnScripts('onPause', null, true) != psychlua.LuaUtils.Function_Stop) game.openPauseMenu();
				return;
			}
		}
		else if(inSong > 0 && FlxG.state != game) return finish('OK'); // the song ended
		var length:Float = EVERY > 0 ? (inSong > 0 && FlxG.sound.music != null ? FlxG.sound.music.length / 1000 : 600) : SHOTS[SHOTS.length - 1];
		if(elapsed > 50 * SPEED + length + 10) finish(inSong > 0 ? 'OK' : 'STUCK');
	}

	// SMOKE_PERF: perf.log gets a line per second of song: frames, how many took over 10 ms, the worst frame, and time spent updating, drawing and presenting
	static function perf()
	{
		var second:Int = -1, frames:Int = 0, late:Int = 0, worst:Float = 0, last:Float = 0, from:Float = 0, updating:Float = 0, drawing:Float = 0, rendering:Float = 0, fromRender:Float = 0;
		function now():Float return haxe.Timer.stamp() * 1000;
		var gcAt:Array<String> = (Sys.getEnv('SMOKE_GC') ?? '').split(','), since:Int = 0; // SMOKE_GC=1,30: full collections that many frames after each state switch, with what they free and take
		FlxG.signals.postStateSwitch.add(() -> since = 0);
		FlxG.signals.preUpdate.add(function()
		{
			if(gcAt.contains('${++since}'))
			{
				var before:Float = cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE), start:Float = now();
				cpp.vm.Gc.run(true);
				write('$out/perf.log', 'GC ${Type.getClassName(Type.getClass(FlxG.state))} frame $since	${Math.round(before / 1048576)} to ${Math.round(cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE) / 1048576)} MB	${Math.round(now() - start)} ms');
			}
			from = now();
			if(last > 0) worst = Math.max(worst, from - last);
			if(last > 0 && from - last > 10) late++;
			last = from;
			frames++;
			var at:Int = inSong > 0 ? Math.floor(Conductor.songPosition / 1000) : (Sys.getEnv('SMOKE_CODENAME') != null ? Math.floor(from / 1000) : -1); // a Codename song has its own conductor: the clock's seconds
			if(at == second) return;
			if(second >= 0) write('$out/perf.log', '$second	$frames fps	late $late	worst ${Math.round(worst)}	update ${Math.round(updating)}	draw ${Math.round(drawing)}	music ${Math.round(FlxG.sound.music == null ? 0 : FlxG.sound.music.time - Conductor.songPosition)}	render ${Math.round(rendering)}	${Math.round(cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE) / 1048576)} MB');
			second = at;
			if(at == 60) // what is in memory
			{
				var ram:Float = 0, card:Float = 0;
				@:privateAccess for (key => graphic in FlxG.bitmap._cache) if(graphic.bitmap != null)
				{
					var size:Float = graphic.bitmap.width * graphic.bitmap.height * 4 / 1048576;
					if(graphic.bitmap.image != null && graphic.bitmap.image.buffer != null) ram += size; else card += size;
					if(size > 16) write('$out/images.log', '${Math.round(size)} MB	${graphic.bitmap.image != null ? 'ram' : 'gpu'}	$key');
				}
				write('$out/images.log', 'ram $ram card $card gc reserved ${cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_RESERVED) / 1048576} large ${cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_LARGE) / 1048576}');
			}
			frames = late = 0;
			worst = updating = drawing = rendering = 0;
		});
		FlxG.signals.postUpdate.add(() -> updating += now() - from);
		FlxG.signals.preDraw.add(() -> from = now());
		FlxG.signals.postDraw.add(() -> drawing += now() - from);
		FlxG.stage.window.onRender.add(_ -> fromRender = now(), false, 10000);
		FlxG.stage.window.onRender.add(_ -> rendering += now() - fromRender, false, -10000);
	}

	#if CODENAME_ALLOWED
	// SMOKE_CODENAME=mod,mod/song/difficulty,... : plays those with the Codename runtime, going back to Psych after each, and Psych's own songs after all
	static var codename:Array<String> = Sys.getEnv('SMOKE_CODENAME') == null ? null : Sys.getEnv('SMOKE_CODENAME').split(',');
	static var codenameStep:Int = 0;
	static var optionsStep:Int = Sys.getEnv('SMOKE_OPTIONS') == null ? -1 : 0;
	static var optionsSince:Float = 0;
	static var charterStep:Int = 0;
	static var everyAt:Float = 0;

	static function updateCodename()
	{
		var item:Array<String> = codename[0].split('/');
		if(!running)
		{
			// at rest in one of Psych's states
			if(elapsed < 2 || backend.CodenameRuntime.mod != null) return;
			if(before == null) before = snapshot();
			else checkRestored();
			running = true;
			elapsed = shot = 0;
			everyAt = EVERY;
			enterAt = ENTER_EVERY;
			write('$out/smoke.log', 'CODENAME START	${codename[0]}	${backend.ModRuntime.detect(Paths.mods(item[0]))}');
			backend.CodenameRuntime.start(item[0], item[1] == null ? null : {name: item[1], difficulty: item[2]});
			return;
		}

		while(codenameKeys.length > 0) @:privateAccess FlxG.keys.getKey(codenameKeys.pop()).release();
		var result:String = null;
		var game = funkin.game.PlayState.instance;
		if(ENTER_EVERY > 0 && elapsed >= enterAt) // SMOKE_ENTER: Enter every N seconds through dialogue, not in the song (its pause)
		{
			enterAt += ENTER_EVERY;
			if(funkin.game.PlayState.instance == null || funkin.game.PlayState.instance.inCutscene || FlxG.state.subState != null) pressKey(ENTER);
		}
		if(EVERY > 0 && elapsed >= everyAt) // SMOKE_EVERY: also a shot every N seconds, whatever is on screen (a story week, its cutscenes)
		{
			everyAt += EVERY;
			save('codename_${codenameStep}_every_${Std.int(elapsed)}');
			var inGame:Bool = FlxG.state == game && game != null;
			write('$out/smoke.log', 'CODENAME EVERY	${Std.int(elapsed)}	${Type.getClassName(Type.getClass(FlxG.state))}	${FlxG.state.subState == null ? "" : Type.getClassName(Type.getClass(FlxG.state.subState))}'
				+ (inGame ? '	${funkin.game.PlayState.SONG.meta.name} at ${Std.int(funkin.backend.system.Conductor.songPosition)} story ${funkin.game.PlayState.isStoryMode} cutscene ${game.inCutscene}' : ''));
		}
		if(optionsStep >= 0) // SMOKE_OPTIONS: from the song to MegaMix's options, the mod's own, and the song again
		{
			var at:String = Type.getClassName(Type.getClass(FlxG.state));
			if(at != ['funkin.game.PlayState', 'options.OptionsState', 'funkin.options.OptionsMenu', 'funkin.game.PlayState'][optionsStep] || (at == 'funkin.game.PlayState' && game.startingSong))
			{
				if(elapsed > 60) result = 'STUCK at options $optionsStep in $at';
				else optionsSince = elapsed;
			}
			else if(elapsed - optionsSince > 3)
			{
				save('options$optionsStep');
				write('$out/smoke.log', 'OPTIONS	$optionsStep	${runtime()}	${backend.Native.describeWindow()}');
				optionsSince = elapsed;
				switch(optionsStep++)
				{
					case 0: FlxG.switchState(new funkin.options.OptionsMenu(_ -> FlxG.switchState(new funkin.game.PlayState())));
					case 1: backend.CodenameRuntime.resume(true);
					case 2: pressKey(ESCAPE);
					default: result = 'OK';
				}
			}
			if(result == null) return;
		}
		else if(backend.CodenameRuntime.mod == null)
		{
			if(elapsed > 3) result = 'BACK'; // by itself, as when a song ends
		}
		else if(ending != null)
		{
			if(elapsed < 4) return;
			save('codename_${codenameStep}_${item.join("_")}_$ending');
			elapsed = 0;
			if(ending == 'dead') result = 'OK';
			else
			{
				ending = 'dead';
				game.closeSubState();
				game.gameOver();
			}
		}
		else if(Sys.getEnv('SMOKE_CHARTER') != null && (charterStep > 0 || (FlxG.state == game && game != null && !game.startingSong))) // the chart editor with 7, saving, a playtest, the editor again, unsaved changes with F10
		{
			var charter:funkin.editors.charter.Charter = FlxG.state is funkin.editors.charter.Charter ? cast FlxG.state : null;
			var there:Bool = charterStep == 0 || charterStep == 2 ? FlxG.state == game && !game.startingSong : charter != null;
			if(!there)
			{
				optionsSince = elapsed;
				if(elapsed > 120) result = 'STUCK at charter $charterStep in ${Type.getClassName(Type.getClass(FlxG.state))}';
			}
			else if(elapsed - optionsSince > 5)
			{
				save('charter$charterStep');
				write('$out/smoke.log', 'CHARTER	$charterStep	${runtime()}	${funkin.game.PlayState.chartingMode}	${funkin.game.PlayState.SONG.meta.name}	notes ${[for (line in funkin.game.PlayState.SONG.strumLines) line.notes.length]}');
				optionsSince = elapsed;
				switch(charterStep++)
				{
					case 0 | 2: pressKey(SEVEN);
					case 1:
						funkin.editors.charter.Charter.saveEverything();
						charter.playtestChart(0, false);
					case 3:
						funkin.editors.SaveWarning.showWarning = true;
						pressKey(backend.CodenameRuntime.EXIT_KEY);
					default: result = FlxG.state.subState == null ? 'NO WARNING' : 'OK';
				}
			}
		}
		else if(FlxG.state == game && game != null && Sys.getEnv('SMOKE_TIMESKIP') != null && timeSkip < 1e13 && !game.startingSong) // Skip Time to each of these seconds
		{
			var to:Array<String> = Sys.getEnv('SMOKE_TIMESKIP').split(',');
			var pause:funkin.menus.PauseSubState = game.subState is funkin.menus.PauseSubState ? cast game.subState : null;
			if(game.__skip != null) { optionsSince = elapsed; return; }
			if(elapsed - optionsSince < (pause == null ? 3 : 2)) return; // it's played for a bit in between
			optionsSince = elapsed;
			if(pause == null) return game.pauseGame();
			@:privateAccess if(pause.__skipPicker == null)
			{
				save('pause$timeSkip');
				write('$out/smoke.log', 'TIMESKIP	$timeSkip	${funkin.backend.system.Conductor.songPosition}	step ${funkin.backend.system.Conductor.curStep}	playing ${[for (sound in [game.inst, game.vocals].concat([for (line in game.strumLines.members) line.vocals])) sound.playing]} videos ${backend.SongSkip.playingVideos().length}');
				if(timeSkip > 0 && chaptersAt != timeSkip) { chaptersAt = timeSkip; return pause.close(); }
				if(timeSkip == to.length) { timeSkip = 1e13; return pause.close(); }
				pause.__pickTime();
				write('$out/smoke.log', 'CHAPTERS	${[for (chapter in pause.__skipPicker.chapters) backend.SongChapters.label(chapter)].join(", ")}');
				pressKey(DOWN);
			}
			else
			{
				save('picker$timeSkip');
				pause.__skipPicker.time = Std.parseFloat(to[Std.int(timeSkip++)]) * 1000;
				pressKey(ENTER);
			}
		}
		else if(FlxG.state == game && game != null && (game.startTimer != null || !game.startingSong))
		{
			CodenameProbe.play(game);
			if(Sys.getEnv('SMOKE_KEYS') == null && Sys.getEnv('SMOKE_PROBE') == null) game.health = game.maxHealth / 2; // nobody is there to dodge
			if(Sys.getEnv('SMOKE_PROBE') != null)
			{
				CodenameProbe.frame(game);
				if(shot < SHOTS.length && funkin.backend.system.Conductor.songPosition / 1000 >= SHOTS[shot])
				{
					CodenameProbe.save(game, '$out/' + StringTools.lpad('$shot', '0', 2));
					write('$out/smoke.log', 'CODENAME SHOT	$shot	' + CodenameProbe.status(game));
					shot++;
				}
			}
			else
			if(shot < SHOTS.length && funkin.backend.system.Conductor.songPosition / 1000 >= SHOTS[shot])
			{
				save('codename_${codenameStep}_${item.join("_")}_$shot');
				write('$out/smoke.log', 'CODENAME SCORE	${game.songScore} misses ${game.misses} accuracy ${game.accuracy} health ${game.health}	${runtime()}');
				if(++shot >= SHOTS.length)
				{
					if(Sys.getEnv('SMOKE_END') == null) result = 'OK';
					else if(Sys.getEnv('SMOKE_END') != 'song') // which is to play to the end of it
					{
						elapsed = 0;
						ending = 'paused';
						game.pauseGame();
					}
				}
			}
		}
		else if(item[1] == null && elapsed > SHOTS[shot])
		{
			save('codename_${codenameStep}_${item.join("_")}_$shot');
			write('$out/smoke.log', 'CODENAME STATE	${runtime()}');
			var walk:String = Sys.getEnv('SMOKE_WALK'); // the key to press after each shot, such as DOWN,ENTER; ENTER to go on through the menus; WAIT for none
			var key:String = walk == null || walk.split(',')[shot] == null ? 'ENTER' : walk.split(',')[shot];
			if(key != 'WAIT') pressKey(flixel.input.keyboard.FlxKey.fromString(key));
			if(++shot >= SHOTS.length) result = 'OK';
		}
		if(result == null && elapsed > SHOTS[SHOTS.length - 1] + 60) result = 'STUCK in ${Type.getClassName(Type.getClass(FlxG.state))}';
		if(result == null) return;

		if(result != 'OK' && result != 'BACK') failed = true;
		write('$out/smoke.log', 'CODENAME $result	${codename[0]}	${runtime()}	fps ${Main.fpsVar.currentFPS}' + (game == null || backend.CodenameRuntime.mod == null ? '' : '	${game.curStage} ${[for (line in game.strumLines) [for (char in line.characters) char.curCharacter]]} score ${game.songScore} misses ${game.misses} scripts ${game.scripts.scripts.length}'));
		codename.shift();
		codenameStep++;
		running = false;
		ending = null;
		elapsed = 0;
		if(backend.CodenameRuntime.mod == null) return;
		if(item[0] == 'testswitch') @:privateAccess backend.CodenameRuntime.undo.push(() -> throw 'a step that fails, for the others to be undone after it');
		pressKey(backend.CodenameRuntime.EXIT_KEY);
	}

	#end // the LAN tests and the key helpers below work without Codename too
	/**
		LAN play with two games on this PC (MEGAMIX_LAN_LOOPBACK), or one and tools/lanbot. SMOKE_LAN: "host" opens a lobby, sets the rules
		and spins the wheel; "join" finds it and joins. Each song is played to 9 s of song time (SMOKE_LAN_FULL: to its end), with made-up results;
		the host pauses the first one and both resume. SMOKE_LAN_ROUNDS=2: then the host hands the pick to the guest, who spins the wheel.
		SMOKE_LAN_STALL: seconds this game freezes as its first song opens (a slow load). SMOKE_LAN_DROP: song time (ms) at which this game leaves.
		Lines start with "LAN host" or "LAN join"; Lan.hx adds its own (SYNC: how far the guest's song is from the host's).
		More than two: SMOKE_LAN_PEOPLE (the host waits for that many), SMOKE_LAN_MODE (1v1, 2v2, 1v2), SMOKE_LAN_KOTH=1, SMOKE_LAN_ACC (this game's
		made-up accuracy, 0 to 1); the guests after the first join with SMOKE_LAN_ADDRESS=127.0.0.1:port (one game per PC finds lobbies).
	**/
	static var lanRound:Int = 1;
	static var lanFlags:Map<String, Bool> = [];
	static var joinLobbyAt:Float = -1; // the joiner's lobby screenshot waits a second, for others' icon pictures
	static var lanPaused:Float = 0;
	static var lanResults:Float = 0;
	static var lanLastPos:Float = 0;
	static function updateLan()
	{
		var host:Bool = Sys.getEnv('SMOKE_LAN') == 'host';
		var role:String = host ? 'host' : 'join';
		var rounds:Int = Sys.getEnv('SMOKE_LAN_ROUNDS') == null ? 1 : Std.parseInt(Sys.getEnv('SMOKE_LAN_ROUNDS'));
		var speed:Float = Sys.getEnv('SMOKE_LAN_SPEED') == null ? 1.25 : Std.parseFloat(Sys.getEnv('SMOKE_LAN_SPEED'));
		function log(line:String) write('$out/smoke.log', 'LAN $role $line');
		function once(flag:String):Bool { if(lanFlags.exists(flag)) return false; lanFlags.set(flag, true); return true; }
		var playing:Bool = FlxG.state is states.PlayState #if CODENAME_ALLOWED || FlxG.state is funkin.game.PlayState #end;

		if(elapsed > 1 && !running)
		{
			running = true;
			FlxG.save.data.favorites = Sys.getEnv('SMOKE_LAN_SONG') != null ? [Sys.getEnv('SMOKE_LAN_SONG')] : host ? ['/bopeebo'] : null; // the joiner has none: the wheel is the host's favorites
			FlxG.save.data.lanName = null; // Multiplayer asks for one
			FlxG.sound.playMusic(Paths.music('freakyMenu'), 0); // Freeplay expects the menu's music
			MusicBeatState.switchState(new states.MultiplayerState());
		}
		else if(shot == 0 && elapsed > 3 && FlxG.state is states.MultiplayerState)
		{
			shot = 1;
			backend.Lan.setName(Sys.getEnv('MEGAMIX_LAN_NAME'));
			if(Sys.getEnv('SMOKE_LAN_ICON') != null) backend.Lan.setIcon(Sys.getEnv('SMOKE_LAN_ICON')); // mod|icon
			if(host) { backend.Lan.host(); MusicBeatState.switchState(new states.LobbyState()); }
			else @:privateAccess (cast FlxG.state:states.MultiplayerState).setMode('join');
			log('started: ${backend.Lan.status}');
		}
		else if(shot == 1 && !host && Sys.getEnv('SMOKE_LAN_ADDRESS') != null) // Join by address, as over the internet
		{
			shot = 2;
			log('joins by address ${Sys.getEnv('SMOKE_LAN_ADDRESS')}: ${backend.Lan.joinAddress(Sys.getEnv('SMOKE_LAN_ADDRESS'))}');
		}
		else if(shot == 1 && !host && backend.Lan.lobbies.length > 0)
		{
			shot = 2;
			log('found ${backend.Lan.lobbies[0].name} at ${backend.Lan.lobbies[0].ip}');
			backend.Lan.join(backend.Lan.lobbies[0]);
		}
		else if(shot == 1 && host && backend.Lan.connected && backend.Lan.rivalSongs != null && backend.Lan.people.length >= (Sys.getEnv('SMOKE_LAN_PEOPLE') == null ? 2 : Std.parseInt(Sys.getEnv('SMOKE_LAN_PEOPLE'))))
		{
			shot = 2;
			chaptersAt = elapsed;
			backend.Lan.setSettings({speed: speed, winBy: 'accuracy', mode: Sys.getEnv('SMOKE_LAN_MODE') == null ? '1v1' : Sys.getEnv('SMOKE_LAN_MODE'), koth: Sys.getEnv('SMOKE_LAN_KOTH') == '1'});
			log('lobby of ${backend.Lan.people.length}: ' + [for (p in backend.Lan.people) '${p.name}:${p.slot}'].join(' ') + ' rules ${haxe.Json.stringify(backend.Lan.settings)}');
		}
		else if(shot == 2 && host && elapsed - chaptersAt > 2 && FlxG.state is states.LobbyState)
		{
			shot = 3;
			save('lan_host_lobby');
			log('lobby: ${backend.Lan.status}; spins the wheel');
			backend.Lan.spinOnOpen = true;
			MusicBeatState.switchState(new states.FreeplayState());
		}
		else if(shot == 2 && !host && FlxG.state is states.LobbyState && backend.Lan.settings.speed == speed && elapsed - (joinLobbyAt < 0 ? joinLobbyAt = elapsed : joinLobbyAt) > 1) { shot = 3; save('lan_join_lobby'); log('lobby: ${backend.Lan.status} rules ${haxe.Json.stringify(backend.Lan.settings)}'); }

		var stateName:String = Type.getClassName(Type.getClass(FlxG.state));
		if(stateName != lanState) log('STATE ${lanState = stateName}');

		// only the one with the pick picks: the other's pick at the same moment is refused
		if(FlxG.state.subState is substates.WheelSubState && once('wheel$lanRound'))
		{
			save('lan_${role}_wheel$lanRound');
			if(!backend.Lan.canPick()) log('pick while the other spins refused: ${!backend.Lan.pickSong("", "Bopeebo", "Hard", false)}');
		}
		// round 2: the host hands the pick over; the guest spins
		if(host && lanRound == 2 && FlxG.state is states.LobbyState && backend.Lan.connected && backend.Lan.canPick() && once('pass'))
		{
			backend.Lan.passPick();
			log('handed the pick over; picking now refused: ${!backend.Lan.pickSong("", "Bopeebo", "Hard", false)}');
		}
		if(!host && backend.Lan.guestPicks && FlxG.state is states.LobbyState && backend.Lan.canPick() && once('spin$lanRound'))
		{
			log('was handed the pick: spins the wheel');
			backend.Lan.spinOnOpen = true;
			MusicBeatState.switchState(new states.FreeplayState());
		}

		if(Math.floor(elapsed / 3) != Math.floor((elapsed - FlxG.elapsed) / 3))
			log('t=${Math.round(elapsed)} ${Type.getClassName(Type.getClass(FlxG.state))} sub=${FlxG.state.subState == null ? null : Type.getClassName(Type.getClass(FlxG.state.subState))} round $lanRound ${backend.Lan.status}');

		if(playing)
		{
			if(inSong == 0 && Sys.getEnv('SMOKE_LAN_STALL') != null && once('stall')) { log('stalls'); Sys.sleep(Std.parseFloat(Sys.getEnv('SMOKE_LAN_STALL'))); }
			inSong += FlxG.elapsed;
			lanFlags.remove('left$lanRound');
			if(FlxG.state is states.PlayState && (cast FlxG.state:states.PlayState).psychDialogue != null && inSong > 3) // a mod's dialogue: as a player clicks through it
			{
				var game:states.PlayState = cast FlxG.state, dialogue = (cast FlxG.state:states.PlayState).psychDialogue;
				log('skips dialogue');
				game.remove(dialogue);
				dialogue.finishThing();
			}
			if(FlxG.state is states.PlayState && !backend.Lan.trio && !(cast FlxG.state:states.PlayState).startedCountdown && inSong > 4 && Math.floor(inSong / 1.5) != Math.floor((inSong - FlxG.elapsed) / 1.5)) // a mod's own dialogue or menu before the song: Enter, as a player would
			{
				log('presses Enter before the countdown');
				FlxG.stage.window.onKeyDown.dispatch(RETURN, 0);
				haxe.Timer.delay(() -> FlxG.stage.window.onKeyUp.dispatch(RETURN, 0), 100);
			}
			if(backend.Lan.trio && FlxG.state is states.PlayState && !(cast FlxG.state:states.PlayState).startedCountdown) // Pasta Night's character select: a picture of each turn; SMOKE_LAN_RIGHT=1: each picker moves right once first
			{
				var turn:String = '${backend.Lan.selectPicked}|${backend.Lan.selectName}';
				if(turn != lanTurn) { lanTurn = turn; lanTurnAt = inSong; log('SELECT turn ${backend.Lan.selectName} picked ${backend.Lan.selectPicked} hover ${backend.Lan.selectHovered} mine ${backend.Lan.selectMine}'); }
				if(inSong - lanTurnAt > 0.6 && once('selectShot$turn')) save('lan_${role}_select${backend.Lan.selectPicked == "" ? 0 : backend.Lan.selectPicked.split(",").length}');
				var key:Null<lime.ui.KeyCode> = null; // the one picking: Right once a second into the turn, Enter from two seconds on
				if(Sys.getEnv('SMOKE_LAN_DROP') == 'select' && inSong > 4) { log('leaves while parts are being picked'); Sys.exit(0); }
				if(backend.Lan.selectMine && inSong > 5 && inSong - lanTurnAt > 1 && Sys.getEnv('SMOKE_LAN_RIGHT') == '1' && once('right$turn')) key = RIGHT;
				else if(backend.Lan.selectMine && inSong > 6 && inSong - lanTurnAt > 2 && Math.floor(inSong / 1.5) != Math.floor((inSong - FlxG.elapsed) / 1.5)) key = RETURN;
				if(key != null)
				{
					log('presses ${key == RIGHT ? "Right" : "Enter"} on ${backend.Lan.selectHovered}');
					FlxG.stage.window.onKeyDown.dispatch(key, 0);
					haxe.Timer.delay(() -> FlxG.stage.window.onKeyUp.dispatch(key, 0), 100);
				}
			}
			var pos:Float = backend.LanSong.pos();
			var started:Bool = @:privateAccess backend.Lan.started;
			if(started && Sys.time() - lanLastPos > 0.5) { lanLastPos = Sys.time(); log('POS ${Sys.time()} $pos'); }
			if(FlxG.state.subState is substates.LanPauseSubState)
			{
				lanPaused += FlxG.elapsed;
				if(lanPaused > 0.5 && once('pausedShot$lanRound')) { save('lan_${role}_pause'); log('paused at ${Math.round(pos)}'); }
				if(lanPaused > 1.5) backend.Lan.readyToResume();
			}
			else
			{
				if(lanPaused > 0) log('resumed at ${Math.round(pos)}');
				lanPaused = 0;
			}
			if(host && lanRound == 1 && FlxG.state is states.PlayState && pos > 2500 && once('pause')) @:privateAccess (cast FlxG.state:states.PlayState).openPauseMenu(); // the host pauses: both should
			#if CODENAME_ALLOWED
			if(host && lanRound == 1 && FlxG.state is funkin.game.PlayState && pos > 2500 && once('pause')) (cast FlxG.state:funkin.game.PlayState).pauseGame();
			#end
			if(!host && Sys.getEnv('SMOKE_LAN_DESYNC') != null && pos > 5000 && once('desync')) { log('jumps ahead'); backend.LanSong.seek(pos + 3500); } // out of step: both should pause by themselves
			var drop:Null<Float> = Sys.getEnv('SMOKE_LAN_DROP') == null ? null : Std.parseFloat(Sys.getEnv('SMOKE_LAN_DROP'));
			if(drop != null && pos > drop && once('drop')) { log('drops out of the match'); backend.Lan.leave(); chaptersAt = elapsed; }
			if(drop != null && lanFlags.exists('drop') && elapsed - chaptersAt > 5) { log('done'); Sys.exit(0); }
			if(pos > 4000 && once('shot$lanRound')) save('lan_${role}_song$lanRound');
			var end:Float = Sys.getEnv('SMOKE_LAN_END') == null ? 9000 : Std.parseFloat(Sys.getEnv('SMOKE_LAN_END')); // a later end: as far as a song's mechanic (Pasta Night's first slam is at 19.2 s)
			var shotAt:Null<Float> = Sys.getEnv('SMOKE_LAN_SHOT') == null ? null : Std.parseFloat(Sys.getEnv('SMOKE_LAN_SHOT'));
			if(Sys.getEnv('SMOKE_LAN_CLICK') != null) for (click in Sys.getEnv('SMOKE_LAN_CLICK').split(',')) // ms:x:y in the window's own pixels
			{
				var at:Array<Float> = click.split(':').map(Std.parseFloat);
				if(!started || pos < at[0] || !once('click$click')) continue;
				log('clicks $click at ${Math.round(pos)}');
				var window = FlxG.stage.window;
				window.onMouseMove.dispatch(at[1], at[2]);
				haxe.Timer.delay(() -> window.onMouseDown.dispatch(at[1], at[2], lime.ui.MouseButton.LEFT), 100);
				haxe.Timer.delay(() -> window.onMouseUp.dispatch(at[1], at[2], lime.ui.MouseButton.LEFT), 200);
			}
			if(Sys.getEnv('SMOKE_LAN_SHOTS') != null) for (at in Sys.getEnv('SMOKE_LAN_SHOTS').split(',')) // ms, any runtime
				if(started && pos > Std.parseFloat(at) && pos < Std.parseFloat(at) + 3000 && once('shotAt$at')) save('lan_${role}_$at');
			if(Sys.getEnv('SMOKE_LAN_CHAT') != null && started && pos > 3000) // types it into the chat, the key's own letter first, and sends it a second later
			{
				var keys = FlxG.stage.window;
				if(once('chat')) { keys.onKeyDown.dispatch(Y, 0); keys.onTextInput.dispatch('y'); keys.onKeyUp.dispatch(Y, 0); }
				else if(once('chatText')) { keys.onTextInput.dispatch(Sys.getEnv('SMOKE_LAN_CHAT') + 'x'); keys.onKeyDown.dispatch(BACKSPACE, 0); keys.onKeyUp.dispatch(BACKSPACE, 0); }
				else if(pos > 4000 && once('chatSend')) { save('lan_${role}_chat'); log('CHAT typing ${backend.LanChat.typing}'); keys.onKeyDown.dispatch(RETURN, 0); keys.onKeyUp.dispatch(RETURN, 0); log('CHAT sent, typing ${backend.LanChat.typing}'); }
				else if(pos > 6000 && once('chatSeen')) save('lan_${role}_chatSeen');
			}
			if(started && once('trio$lanRound')) log('TRIO ${backend.Lan.trio} part ${backend.Lan.part} watching ${backend.Lan.spectating}');
			if(shotAt != null && pos > shotAt && FlxG.state is states.PlayState && once('extraShot$lanRound'))
			{
				var game:states.PlayState = cast FlxG.state;
				save('lan_${role}_at${Std.int(shotAt)}');
				log('strums at ${Math.round(pos)} (D: flipped down): ' + [for (strum in game.strumLineNotes.members) strum == null ? '-' : (strum.downScroll ? 'D' : 'U') + Math.round(strum.x)].join(' ') + ' shares ${backend.Lan.shares}');
			}
			if(Sys.getEnv('SMOKE_LAN_FULL') == null && pos > end - 2000) // made-up results each frame (hits recount them), different each round: the host wins by accuracy
			{
				var score:Int = (host ? 52000 : 21000) + lanRound, misses:Int = host ? 1 : 12;
				var acc:Float = Sys.getEnv('SMOKE_LAN_ACC') != null ? Std.parseFloat(Sys.getEnv('SMOKE_LAN_ACC')) : host ? 0.93 : 0.7;
				if(FlxG.state is states.PlayState) @:privateAccess { var game:states.PlayState = cast FlxG.state; game.songScore = score; game.ratingPercent = acc; game.songMisses = misses; }
				#if CODENAME_ALLOWED
				if(FlxG.state is funkin.game.PlayState) { var game:funkin.game.PlayState = cast FlxG.state; game.songScore = score; game.misses = misses; }
				#end
			}
			if(Sys.getEnv('SMOKE_LAN_FULL') == null && pos > end && once('end$lanRound'))
			{
				log('end: me ${haxe.Json.stringify(backend.Lan.me)} rival ${haxe.Json.stringify(backend.Lan.rival)}');
				if(FlxG.state is states.PlayState) (cast FlxG.state:states.PlayState).endSong();
				#if CODENAME_ALLOWED
				if(FlxG.state is funkin.game.PlayState) (cast FlxG.state:funkin.game.PlayState).endSong();
				#end
			}
		}
		if(FlxG.state is states.ResultsState && !lanFlags.exists('left$lanRound')) // not in the frame it's left in
		{
			inSong = 0;
			lanResults += FlxG.elapsed;
			var waiting:Bool = @:privateAccess (cast FlxG.state:states.ResultsState).waiting != null;
			if(waiting && once('waited$lanRound')) log('results wait for the other player');
			if(!waiting && once('result$lanRound')) log('RESULT round $lanRound me ${haxe.Json.stringify(backend.Lan.me)} rival ${haxe.Json.stringify(backend.Lan.rival)} won ${backend.Lan.iWon()} watching ${backend.Lan.spectating} sides '
				+ [for (side in (backend.Lan.resultSides() ?? [])) '${side.name}=${side.stats.accuracy}%${side.won == true ? " WON" : ""}'].join(' vs ') + ' after ${Math.round(lanResults * 10) / 10} s');
			if(!waiting && lanResults > 3 && once('roster$lanRound')) log('ROSTER after round $lanRound: ' + [for (p in backend.Lan.people) '${p.name}:${p.slot}'].join(' '));
			for (at in [1.5, 4, 6.5, 7.5, 9, 15]) if(!waiting && lanResults > at && once('resultShot$lanRound$at')) save('lan_${role}_results${lanRound}_$at');
			if(lanResults > 16 && once('leave$lanRound'))
			{
				if(lanRound >= rounds || !backend.Lan.connected) { log('done'); Sys.exit(0); }
				lanRound++;
				lanResults = 0;
				lanFlags.set('left$lanRound', true);
				@:privateAccess (cast FlxG.state:states.ResultsState).leave();
			}
		}
		else if(lanResults > 0 && !playing) lanResults = 0;
		if(elapsed > (Sys.getEnv('SMOKE_LAN_FULL') == null ? 170 + (Sys.getEnv('SMOKE_LAN_END') == null ? 0 : Std.parseFloat(Sys.getEnv('SMOKE_LAN_END')) / 1000) : 400)) { log('gave up'); Sys.exit(1); } // a later end: that much longer
	}

	static var lanState:String = null;
	static var lanTurn:String = '';
	static var lanTurnAt:Float = 0;

	/** Lan.hx's own lines, in tests **/
	public static function picture(name:String)
		save(name);

	public static function lanLog(line:String)
		write('$out/smoke.log', 'LAN ${backend.Lan.hosting ? "host" : "join"} $line');

	public static function codenameError(error:String)
		write('$out/smoke.log', 'CODENAME ERROR	$error');

	/** Codename's warnings and errors, such as a script's **/
	public static function codenameLog(line:String)
	{
		if(line.contains('FAIL ')) failed = true; // of codename/testmod
		if(out != null) write('$out/smoke.log', 'CODENAME LOG	' + line.replace('\n', ' | '));
	}

	static var codenameKeys:Array<flixel.input.keyboard.FlxKey> = [];
	static final ENTER_EVERY:Float = Sys.getEnv('SMOKE_ENTER') == null ? 0 : Std.parseFloat(Sys.getEnv('SMOKE_ENTER'));
	static var enterAt:Float = 0;

	static var calibrateFrom:Int = 0;
	static var calibrateBeat:Int = -1;
	static function pressKey(key:flixel.input.keyboard.FlxKey)
	{
		@:privateAccess FlxG.keys.getKey(key).press();
		codenameKeys.push(key);
	}

	// the engine that is running right now, by what is really there
	static function runtime():String
	{
		var state:String = Type.getClassName(Type.getClass(FlxG.state));
		#if CODENAME_ALLOWED
		var mod:String = backend.CodenameRuntime.mod;
		if(FlxG.codename != (mod != null) || state.startsWith(mod == null ? 'funkin.' : 'states.')) return 'WRONG RUNTIME: $state, codename=${FlxG.codename}, mod=$mod';
		if(mod != null) return 'RUNTIME codename ($state, API ${funkin.backend.system.Flags.MOD_API_VERSION})';
		#end
		return 'RUNTIME psych ($state)';
	}

	// for a song that didn't get as far as having it noted
	static function noteRuntime()
	{
		if(!Lambda.exists(notes, text -> text.indexOf('RUNTIME') >= 0)) notes.push(runtime());
		var folder:String = Mods.root(queue[index].folder);
		if(folder != null && folder.length > 0 && backend.ModRuntime.of(folder) != PSYCH) note('WRONG RUNTIME: $folder is for ${backend.ModRuntime.of(folder)}');
	}

	#if CODENAME_ALLOWED
	// everything Codename may change about the game, to see that it's all back after
	static var before:Map<String, String> = null;

	static function snapshot():Map<String, String>
	{
		var all:Map<String, String> = [];
		function add(name:String, object:Dynamic, fields:String)
			for (field in fields.split(' ')) all.set('$name.$field', Std.string(Reflect.getProperty(object, field)));
		function same(name:String, object:Dynamic) // whether it is the one that it was at first
		{
			if(!firsts.exists(name)) firsts.set(name, object);
			all.set(name, '' + (firsts.get(name) == object || Reflect.compareMethods(firsts.get(name), object)));
		}

		var window = FlxG.stage.window;
		add('FlxG', FlxG, 'codename width height initialWidth initialHeight updateFramerate drawFramerate fixedTimestep timeScale animationTimeScale maxElapsed');
		add('FlxG.sound', FlxG.sound, 'volume soundTrayEnabled keysAllowed volumeUpKeys volumeDownKeys muteKeys');
		add('FlxG.mouse', FlxG.mouse, 'useSystemCursor enabled');
		add('FlxG.keys', FlxG.keys, 'preventDefaultKeys enabled');
		add('FlxG.game', FlxG.game, 'focusLostFramerate numChildren');
		add('FlxG.stage', FlxG.stage, 'quality color numChildren');
		add('window', window, 'title x y width height resizable borderless fullscreen maximized opacity framePacerMode');
		add('FlxObject', flixel.FlxObject, 'defaultPixelPerfectPosition');
		add('FlxSprite', flixel.FlxSprite, 'defaultAntialiasing');
		add('FlxCamera', flixel.FlxCamera, 'defaultZoom');
		add('FlxSound', flixel.sound.FlxSound, 'defaultTimeScaledPitch');
		add('FlxSoundData', flixel.sound.FlxSoundData, 'allowStreaming');
		add('FlxTrail', flixel.addons.effects.FlxTrail, 'defaultDelayBackwardCompatibility');
		add('FlxAssets', flixel.system.FlxAssets, 'FONT_DEFAULT');
		add('FlxG.save', FlxG.save, 'name path');
		add('fpsVar', Main.fpsVar, 'visible');
		for (signal in ['preStateSwitch', 'postStateSwitch', 'preStateCreate', 'gameResized', 'preUpdate', 'postUpdate', 'preDraw', 'postDraw', 'focusGained', 'focusLost'])
			all.set('signals.$signal', '' + (Reflect.field(Reflect.getProperty(FlxG.signals, signal), 'handlers'):Array<Dynamic>).length);
		for (event in ['onClose', 'onFocusIn', 'onFocusOut', 'onResize', 'onKeyDown', 'onKeyUp', 'onMouseMove', 'onTextInput', 'onDropFile'])
			all.set('window.$event', '' + (Reflect.field(Reflect.getProperty(window, event), '__listeners'):Array<Dynamic>).length);
		all.set('onExit', '' + (Reflect.field(lime.app.Application.current.onExit, '__listeners'):Array<Dynamic>).length);
		all.set('signals.onVolumeChange', '' + (Reflect.field(FlxG.sound.onVolumeChange, 'handlers'):Array<Dynamic>).length);
		all.set('plugins', '' + FlxG.plugins.list.length);
		all.set('inputs', '' + FlxG.inputs.list.length);
		all.set('filters', '' + (FlxG.game.filters == null ? 0 : FlxG.game.filters.length));
		all.set('folder', Sys.getCwd());
		all.set('settings', haxe.Serializer.run(ClientPrefs.data));
		all.set('keys', haxe.Serializer.run(ClientPrefs.keyBinds));
		same('scaleMode', FlxG.scaleMode);
		same('assets', lime.utils.Assets.getLibrary('default'));
		same('assets cache', openfl.Assets.cache);
		same('sound curve', FlxG.sound.applySoundCurve);
		same('trace', haxe.Log.trace);
		same('transition in', flixel.addons.transition.FlxTransitionableState.defaultTransIn);
		return all;
	}

	static var firsts:Map<String, Dynamic> = [];

	static function checkRestored()
	{
		var now:Map<String, String> = snapshot();
		if(codenameStep == 1) before.set('onExit', '' + (Std.parseInt(before.get('onExit')) + 2)); // Codename's own two (Options, FunkinSave) are added once and stay
		var changed:Array<String> = [for (name => value in before) if(now.get(name) != value) '$name: $value -> ${now.get(name)}'];
		if(changed.length > 0) failed = true;
		for (_ in 0...2) cpp.vm.Gc.run(true);
		var memory:String = '	${Math.round(cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE) / 1048576)} MB'; // to see whether going back and forth adds up
		write('$out/smoke.log', changed.length < 1 ? 'RESTORED	${runtime()}	${Lambda.count(before)} settings are as before$memory' : 'NOT RESTORED	${runtime()}	${changed.join(', ')}$memory');
	}
	#end

	static function clock(ms:Float):String
	{
		var s:Int = Math.floor(ms / 1000);
		return '${Std.int(s / 60)}m' + StringTools.lpad('${s % 60}', '0', 2) + 's';
	}

	static function save(name:String)
	{
		var image = FlxG.stage.window.readPixels();
		if(image != null) File.saveBytes('$out/' + StringTools.lpad('$index', '0', 4) + '_$name.jpg', image.encode(JPEG, 80));
	}

	static var retried:Bool = false;
	static var stalled:Bool = false;

	static function stall(seconds:Float)
	{
		var until:Float = Sys.time() + seconds, junk:Array<String> = [];
		while(Sys.time() < until) { junk.push('x' + junk.length); if(junk.length > 10000) junk = []; }
	}

	// how far the song went in one frame at most, in milliseconds
	static var jump:Float = 0;
	static var lastPosition:Float = 0;

	static function finish(result:String)
	{
		if(PlayState.instance != null && PlayState.instance.ratingsData != null)
		{
			cpp.vm.Gc.run(true);
			notes.push('ratings ${[for (rating in PlayState.instance.ratingsData) rating.hits]} jump ${Math.round(jump)} ms ${Main.fpsVar.currentFPS} fps ${Math.round(cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE) / 1048576)} MB');
			jump = 0;
		}
		noteRuntime();
		// a song that "ends" before its first shot was usually switched away by the previous song's leftover menu switch: play it once more
		var retry:Bool = result == 'OK' && EVERY > 0 && shot == 0 && !retried;
		write('$out/smoke.log', '$index\t${retry ? 'RETRY' : result}\t${queue[index].folder}\t${queue[index].songName}\t${notes.join(" ~ ")}');
		retried = retry;
		if(!retry) index++;
		FlxG.timeScale = 1;
		// Songs are started from a menu, never from another song
		running = false;
		resting = true;
		elapsed = 0;
		FlxTransitionableState.skipNextTransIn = FlxTransitionableState.skipNextTransOut = true;
		MusicBeatState.switchState(new states.FreeplayState());
	}

	static function next()
	{
		running = resting = false;
		shot = preShot = 0;
		var around:String = songSurroundings();
		if(songBefore != null && around != songBefore)
		{
			failed = true;
			write('$out/smoke.log', 'NOT PUT BACK	$songBefore -> $around');
		}
		songBefore = around;
		stuckNoted = false;
		ending = null;
		windowX = FlxG.stage.window.x;
		windowY = FlxG.stage.window.y;
		windowState = 'WINDOW 1280x720 "MegaMix Engine"';
		if(index >= queue.length || (LAST != null && index > LAST))
		{
			write('$out/smoke.log', 'END "${FlxG.stage.window.title}" ${FlxG.stage.window.width}x${FlxG.stage.window.height}' + backend.Native.describeWindow() + (failed ? '	FAILED: something was not put back, or a test mod says FAIL' : ''));
			Sys.exit(failed ? 1 : 0);
		}

		var song:SongMetadata = queue[index];
		elapsed = inSong = 0;
		notes = [];
		if(Sys.getEnv('SMOKE_SHADERS') != null) ClientPrefs.data.shaders = Sys.getEnv('SMOKE_SHADERS') == '1'; // not saved
		if(Sys.getEnv('SMOKE_MODIFIERS') != null) for (key in Sys.getEnv('SMOKE_MODIFIERS').split(',')) ClientPrefs.data.gameplaySettings.set(key, true); // e.g. opponentplay; not saved
		write('$out/smoke.log', '$index\tSTART\t${song.folder}\t${song.songName}');
		try
		{
			FreeplayState.loadDifficulties(song);
			if(Sys.getEnv('SMOKE_DIFF') != null) Difficulty.copyFrom([Sys.getEnv('SMOKE_DIFF')]);
			PlayState.storyWeek = song.week;
			PlayState.storyDifficulty = Difficulty.list.length - 1;
			var path:String = Paths.formatToSongPath(song.songName);
			Song.loadFromJson(Highscore.formatSong(path, PlayState.storyDifficulty), path);
			Paths.freeGraphicsFromMemory();
			LoadingState.prepareToSong();
			FlxTransitionableState.skipNextTransIn = FlxTransitionableState.skipNextTransOut = true;
			LoadingState.loadAndSwitchState(new PlayState());
			running = true;
		}
		catch(e:haxe.Exception)
		{
			note(e.message);
			finish('CHART ERROR');
		}
	}

	public static function note(text:String)
	{
		text = text.replace('\n', ' ').replace('\r', ' ').replace('\t', ' ');
		if(text.startsWith('FAIL ')) // of tools/testmods
		{
			failed = true;
			write('$out/smoke.log', text);
		}
		if(notes.length < 25 && !notes.contains(text)) notes.push(text);
	}

	public static function crashed(error:String)
	{
		if(queue == null)
		{
			write('$out/smoke.log', 'CRASH	' + error.replace('
', ' ~ '));
			if(Sys.args()[0] == '--smoke') Sys.exit(1);
			return;
		}
		noteRuntime();
		note(error);
		write('$out/smoke.log', '$index\tCRASH\t${queue[index].folder}\t${queue[index].songName}\t${notes.join(" ~ ")}');
		Sys.exit(1);
	}

	static function write(file:String, line:String)
	{
		var out = File.append(file, false);
		out.writeString(line + '\n');
		out.close();
	}
}
#end
