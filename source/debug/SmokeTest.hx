package debug;

#if SMOKE_TEST
import backend.Highscore;
import backend.ModInstaller;
import backend.Song;
import backend.WeekData;
import states.FreeplayState;

/**
 * Developer tool, only in builds made with -DSMOKE_TEST:
 *   FNFMegaPack.exe --install <folder>...   installs mods without opening the game
 *   FNFMegaPack.exe --smoke [first] [mod]   plays a few seconds of every song and writes smoke.log and smoke/*.png
**/
@:access(states.PlayState)
@:access(substates.PauseSubState)
class SmokeTest
{
	static final SHOTS:Array<Float> = Sys.getEnv("SMOKE_SHOTS") == null ? [12, 40, 72, 112, 152] : Sys.getEnv("SMOKE_SHOTS").split(",").map(Std.parseFloat); // seconds into the song
	static final EVERY:Float = Sys.getEnv('SMOKE_EVERY') == null ? 0 : Std.parseFloat(Sys.getEnv('SMOKE_EVERY')); // a shot every N seconds of the whole song
	static final LAST:Null<Int> = Sys.getEnv('SMOKE_LAST') == null ? null : Std.parseInt(Sys.getEnv('SMOKE_LAST')); // the last song to play
	static final SPEED:Float = Sys.getEnv('SMOKE_SPEED') == null ? 4 : Std.parseFloat(Sys.getEnv('SMOKE_SPEED'));

	static var out:String = Sys.getEnv('SMOKE_OUT');
	static var queue:Array<SongMetadata> = null;
	static var index:Int = 0;
	static var only:String = null;
	static var running:Bool = false;
	static var elapsed:Float = 0;
	static var inSong:Float = 0;
	static var notes:Array<String> = [];
	static var shot:Int = 0;
	static var preShot:Int = 0; // SMOKE_PRE: a screenshot every second before the countdown
	static var ending:String = null; // SMOKE_END: pause after the last screenshot, then die
	static var windowState:String;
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
			write('update.log', '' + backend.MegaUpdater.install(sys.io.File.getBytes(args[1]), 'test'));
			Sys.exit(0);
		}
		if(args[0] != '--install') return;
		for (path in args.slice(1)) ModInstaller.install(path, line -> write('install.log', line));
		Sys.exit(0);
	}

	public static function start()
	{
		var args:Array<String> = Sys.args();
		if(args[0] != '--smoke') return;
		psychlua.ModCompat.ModManager.selfTest();
		if(args[1] != null) index = Std.parseInt(args[1]);
		only = args[2];
		if(Sys.getEnv('SMOKE_HIDE') != null) FlxG.stage.window.x = -4000;
		if(Sys.getEnv('SMOKE_MODIFIERS') != null) for (key in Sys.getEnv('SMOKE_MODIFIERS').split(',')) ClientPrefs.data.gameplaySettings.set(key, true); // e.g. opponentplay; not saved
		if(Sys.getEnv('SMOKE_SIZE') != null) // e.g. 1920x1080: a bigger window, as players have
		{
			var size:Array<Int> = Sys.getEnv('SMOKE_SIZE').split('x').map(Std.parseInt);
			FlxG.stage.window.resize(size[0], size[1]);
		}
		
		FlxG.signals.postUpdate.add(update);
	}

	static function update()
	{
		FlxG.autoPause = false;
		FlxG.sound.muted = true;
		elapsed += FlxG.elapsed;
		if(Sys.getEnv('SMOKE_FREEPLAY') != null) // screenshots of freeplay: every song, one mod, a search
		{
			if(elapsed > 1 && !running) { running = true; MusicBeatState.switchState(new states.FreeplayState()); }
			else if(elapsed > 4 && shot == 0) { save('freeplay_all'); shot = 1; @:privateAccess (cast FlxG.state:states.FreeplayState).pickMod(3); }
			else if(elapsed > 7 && shot == 1) { save('freeplay_mod'); shot = 2; @:privateAccess { var f = (cast FlxG.state:states.FreeplayState); f.search.text = 'sonic'; f.refreshList(true); } }
			else if(elapsed > 10 && shot == 2) { save('freeplay_search'); Sys.exit(0); }
			return;
		}
		if(Sys.getEnv('SMOKE_DOWNLOADER') != null) // a screenshot of the mod downloader once its covers are in
		{
			if(elapsed > 1 && !running) { running = true; MusicBeatState.switchState(new states.ModDownloaderState()); }
			if(elapsed > 15) { save('downloader'); Sys.exit(0); }
			return;
		}
		#if CODENAME_ALLOWED
		if(codename != null && codename.length > 0) return updateCodename();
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
			game.cpuControlled = true;
			game.practiceMode = true;
			if(game.psychDialogue != null && elapsed > 9)
			{
				save('dialogue');
				var dialogue = game.psychDialogue;
				game.remove(dialogue);
				dialogue.finishThing();
			}
			if(Sys.getEnv('SMOKE_PRE') != null && !game.startedCountdown && elapsed >= preShot)
			{
				save('pre${preShot}');
				preShot++;
			}
			if(game.startedCountdown && !game.startingSong)
			{
				inSong += FlxG.elapsed;
				FlxG.timeScale = SPEED; // unlike playbackRate, also speeds up what scripts do
				FlxG.sound.music.pitch = game.vocals.pitch = game.opponentVocals.pitch = SPEED;
			}
			var window = FlxG.stage.window;
			var state:String = 'WINDOW ${window.width}x${window.height} "${window.title}"' + (window.x != windowX || window.y != windowY ? ' moved' : '') + (window.opacity < 1 ? ' see-through' : '');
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

	#if CODENAME_ALLOWED
	// SMOKE_CODENAME=mod,mod/song/difficulty,... : plays those with the Codename runtime, going back to Psych after each, and Psych's own songs after all
	static var codename:Array<String> = Sys.getEnv('SMOKE_CODENAME') == null ? null : Sys.getEnv('SMOKE_CODENAME').split(',');
	static var codenameStep:Int = 0;

	static function updateCodename()
	{
		var item:Array<String> = codename[0].split('/');
		if(!running)
		{
			// at rest in one of Psych's states
			if(elapsed < 2 || backend.CodenameRuntime.mod != null) return;
			running = true;
			elapsed = shot = 0;
			write('$out/smoke.log', 'CODENAME START	${codename[0]}	${backend.ModRuntime.detect(Paths.mods(item[0]))}');
			backend.CodenameRuntime.start(item[0], item[1] == null ? null : {name: item[1], difficulty: item[2]});
			return;
		}

		@:privateAccess if(FlxG.keys.pressed.ENTER && !FlxG.keys.justPressed.ENTER) FlxG.keys.getKey(flixel.input.keyboard.FlxKey.ENTER).release();
		var result:String = null;
		var game = funkin.game.PlayState.instance;
		if(FlxG.state == game && game != null && game.startTimer != null)
		{
			for (line in game.strumLines) line.cpu = true;
			if(funkin.backend.system.Conductor.songPosition / 1000 >= SHOTS[shot])
			{
				save('codename_${codenameStep}_${item.join("_")}_$shot');
				if(++shot >= SHOTS.length) result = 'OK';
			}
		}
		else if(item[1] == null && elapsed > SHOTS[shot])
		{
			save('codename_${codenameStep}_${item.join("_")}_$shot');
			write('$out/smoke.log', 'CODENAME STATE	${Type.getClassName(Type.getClass(FlxG.state))}');
			@:privateAccess FlxG.keys.getKey(flixel.input.keyboard.FlxKey.ENTER).press(); // on through the menus
			if(++shot >= SHOTS.length) result = 'OK';
		}
		if(result == null && elapsed > SHOTS[SHOTS.length - 1] + 60) result = 'STUCK in ${Type.getClassName(Type.getClass(FlxG.state))}';
		if(result == null) return;

		write('$out/smoke.log', 'CODENAME $result	${codename[0]}	fps ${Main.fpsVar.currentFPS}' + (game == null ? '' : '	${game.curStage} ${[for (line in game.strumLines) [for (char in line.characters) char.curCharacter]]} score ${game.songScore} misses ${game.misses} scripts ${game.scripts.scripts.length}'));
		codename.shift();
		codenameStep++;
		running = false;
		elapsed = 0;
		backend.CodenameRuntime.stop();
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

	static function finish(result:String)
	{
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
		stuckNoted = false;
		ending = null;
		windowX = FlxG.stage.window.x;
		windowY = FlxG.stage.window.y;
		windowState = 'WINDOW 1280x720 "FNF Mega Pack"';
		if(index >= queue.length || (LAST != null && index > LAST))
		{
			write('$out/smoke.log', 'END');
			Sys.exit(0);
		}

		var song:SongMetadata = queue[index];
		elapsed = inSong = 0;
		notes = [];
		write('$out/smoke.log', '$index\tSTART\t${song.folder}\t${song.songName}');
		try
		{
			FreeplayState.loadDifficulties(song);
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
