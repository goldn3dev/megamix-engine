package backend;

import flixel.FlxG;
import flixel.input.keyboard.FlxKey;

/**
	MEGAMIX_BOT: this copy of the game is a bot for LAN play, in a small window, so its side of a match can be watched (tools/lanbot starts one).
	1 opens a lobby, "join" joins one on this PC. It hands over the pick, plays its side's notes with real hits and scores,
	missing MEGAMIX_BOT_MISS percent of them (3), and never writes the save, which the player's own game has open.
**/
@:access(states.PlayState)
@:access(states.ResultsState)
class BotPlayer
{
	public static final on:Bool = Sys.getEnv('MEGAMIX_BOT') != null;
	static final joins:Bool = Sys.getEnv('MEGAMIX_BOT') == 'join';

	static inline var TAP:Float = 0.08; // seconds it holds a key for

	static var missRate:Float = 3;
	static var seed:Int = 0; // misses other notes each time
	static var clock:Float = 0;
	static var next:Float = 2; // when it does the next thing in the menus: the title loads the settings first
	static var resultsShown:Bool = false;
	static var held:Array<FlxKey> = []; // the keys it presses
	static var keys:Array<FlxKey> = []; // and this frame's
	static var lanes:Array<Float> = [-1, -1, -1, -1]; // Psych: until when each is pressed, -1 when it isn't

	/** Once the save is loaded, before the game starts **/
	public static function start()
	{
		if(!on) return;
		seed = Std.random(1000000);
		var miss:Float = Sys.getEnv('MEGAMIX_BOT_MISS') == null ? Math.NaN : Std.parseFloat(Sys.getEnv('MEGAMIX_BOT_MISS'));
		if(!Math.isNaN(miss)) missRate = miss;

		// only in memory: SaveFile doesn't write a bot's
		var save:Dynamic = FlxG.save.data;
		save.setupDone = save.mute = true;
		save.startFullscreen = save.fullscreen = save.discordRPC = false;
		save.framerate = 60; // two games on one PC

		#if desktop
		var window = lime.app.Application.current.window;
		window.title = 'MegaMix bot: ' + Lan.myName();
		window.resize(640, 360);
		if(window.display != null) window.move(Std.int(window.display.bounds.right) - 660, Std.int(window.display.bounds.bottom) - 440);
		spot = seen = place();
		FlxG.signals.preUpdate.add(() -> if(place() != seen) spot = place()); // moved between frames: by the player
		FlxG.signals.postUpdate.add(keepPlace);
		FlxG.signals.postDraw.add(keepPlace);
		#end
		openfl.Lib.current.addEventListener(openfl.events.Event.ENTER_FRAME, _ -> FlxG.autoPause = false); // it plays on while the player's own game is the window in use
		FlxG.signals.preUpdate.add(update);
	}

	#if desktop
	static var spot:String; // where the player put the window
	static var seen:String; // where it was at the end of the last frame

	static function place():String
	{
		var w = lime.app.Application.current.window;
		return '${w.x} ${w.y} ${w.width} ${w.height}';
	}

	/** Songs' scripts move, resize and fullscreen the window: the bot's stays where the player put it **/
	static function keepPlace()
	{
		var w = lime.app.Application.current.window;
		if(w.fullscreen) w.fullscreen = false;
		if(place() != spot)
		{
			var at:Array<Int> = [for (n in spot.split(' ')) Std.parseInt(n)];
			if(w.width != at[2] || w.height != at[3]) w.resize(at[2], at[3]);
			if(w.x != at[0] || w.y != at[1]) w.move(at[0], at[1]);
		}
		seen = place();
	}
	#end

	static function update()
	{
		clock += FlxG.elapsed;
		keys = [];
		#if CODENAME_ALLOWED
		if(FlxG.state is funkin.game.PlayState) codename(cast FlxG.state);
		#end
		if(FlxG.state is states.PlayState) psych(cast FlxG.state);
		if(clock >= next) act();

		@:privateAccess
		{
			for (key in held) if(!keys.contains(key)) FlxG.keys.getKey(key).release();
			for (key in keys) if(!held.contains(key)) FlxG.keys.getKey(key).press();
		}
		held = keys;
	}

	static function act()
	{
		next = clock + 1.5;
		if(FlxG.state.subState is substates.LanPauseSubState) Lan.readyToResume();
		else if(FlxG.state is states.PlayState) beforeSong(cast FlxG.state);
		#if CODENAME_ALLOWED
		else if(CodenameRuntime.mod != null) beforeCodenameSong();
		#end
		else menus();
	}

	static function menus()
	{
		if(!Lan.connected && (joins || !Lan.hosting))
		{
			if(FlxG.sound.music == null) FlxG.sound.playMusic(Paths.music('freakyMenu'), 0); // Freeplay expects the menu's music
			next = clock + 4;
			if(joins) Lan.join({name: 'the game on this PC', ip: '127.0.0.1', version: '', seen: 0});
			else Lan.host();
			return;
		}
		if(Lan.loadingSong && !(FlxG.state is states.ResultsState)) return; // out of the results even when the player picks already

		if(FlxG.state is states.ResultsState)
		{
			var results:states.ResultsState = cast FlxG.state;
			if(results.waiting != null || results.leaving) return;
			if(resultsShown) results.leave(); // seen for a moment
			else next = clock + 4;
			resultsShown = !resultsShown;
		}
		else if(FlxG.state is states.FreeplayState)
		{
			if(FlxG.state.subState == null && Lan.pendingSong == null && Lan.pendingWheel == null) MusicBeatState.switchState(new states.LobbyState());
		}
		else if(!(FlxG.state is states.LobbyState)) MusicBeatState.switchState(new states.LobbyState());
		else if(Lan.hosting && Lan.swapAsked) Lan.swapSides();
		else if(Lan.canPick())
		{
			if(Lan.hosting) return Lan.passPick(); // the player picks
			Lan.spinOnOpen = true;
			MusicBeatState.switchState(new states.FreeplayState());
		}
	}

	// a mod's intro, dialogue or menu before the song: through it, as a player
	static function beforeSong(game:states.PlayState)
	{
		if(game.startedCountdown) return;
		if(game.psychDialogue != null)
		{
			var dialogue = game.psychDialogue;
			game.remove(dialogue);
			dialogue.finishThing();
		}
		else press(ENTER);
	}

	#if CODENAME_ALLOWED
	static function beforeCodenameSong()
	{
		if(FlxG.state is funkin.game.PlayState && !cast(FlxG.state, funkin.game.PlayState).startedCountdown) press(ENTER);
	}
	#end

	static function press(key:FlxKey)
		if(@:privateAccess FlxG.keys.getKey(key) != null && !keys.contains(key)) keys.push(key); // null: not bound

	// the same notes for as long as they're on screen, whichever engine asks
	static function misses(time:Float, lane:Int):Bool
		return (haxe.crypto.Crc32.make(haxe.io.Bytes.ofString('$seed $time $lane')) & 0xFFFF) % 10000 < missRate * 100;

	static function psych(game:states.PlayState)
	{
		if(game.paused || !game.startedCountdown || game.endingSong) return;
		var pos:Float = Conductor.songPosition;
		var tap:Array<Bool> = [false, false, false, false], hold:Array<Bool> = [false, false, false, false];
		for (note in game.notes)
		{
			var lane:Int = note == null ? -1 : note.noteData;
			var gem:Bool = note != null && note.noteType == 'emerald'; // Chaos: ignorable, yet he only goes super with all seven
			if(note != null && note.noteType == 'Ring Note' && note.mine && note.active && note.strumTime <= pos && !misses(note.strumTime, lane)) press(SPACE); // Triple Trouble's
			if(lane < 0 || lane > 3 || !note.alive || !note.mine || (note.ignoreNote && !gem) || note.hitCausesMiss || note.blockHit || game.strumsBlocked[lane]) continue;
			if(note.isSustainNote)
			{
				if(note.parent != null && note.parent.wasGoodHit && note.strumTime < pos + 100 && note.strumTime + Conductor.stepCrochet > pos) hold[lane] = true;
			}
			else if(note.strumTime <= pos && note.canBeHit && !note.wasGoodHit && !note.tooLate)
			{
				if(!gem && misses(note.strumTime, lane)) note.blockHit = true; // so that the lane's next press doesn't hit it
				else tap[lane] = true;
			}
		}
		for (lane in 0...4)
		{
			if(tap[lane]) game.keyPressed(lane);
			if(tap[lane] || hold[lane]) lanes[lane] = clock + TAP;
			if(clock < lanes[lane]) press(Controls.instance.keyboardBinds[game.keysArray[lane]][0]); // what holds read
			else if(lanes[lane] >= 0)
			{
				lanes[lane] = -1;
				game.keyReleased(lane);
			}
		}
	}

	#if CODENAME_ALLOWED
	// its strums answer for the keys, however many there are
	static function codename(game:funkin.game.PlayState)
	{
		for (line in game.strumLines.members)
			if(line != null && !line.cpu)
				for (strum in line.members)
					if(strum != null && strum.getJustPressed == null) bind(strum);
	}

	static function bind(strum:funkin.game.Strum)
	{
		var until:Float = -1, was:Bool = false, just:Bool = false, released:Bool = false;
		strum.getPressed = function(line) // asked first
		{
			var pos:Float = funkin.backend.system.Conductor.songPosition, held:Bool = false;
			just = false;
			line.notes.forEachAlive(function(note)
			{
				if(note.strumID != strum.ID || note.avoid || note.strumTime > pos) return;
				if(note.isSustainNote) held = held || (note.sustainParent != null && note.sustainParent.wasGoodHit && pos < note.strumTime + note.sustainLength);
				else if(note.canBeHit && !note.wasGoodHit && !note.tooLate && !misses(note.strumTime, note.strumID)) just = true;
			});
			if(just || held) until = clock + TAP;
			var now:Bool = clock < until;
			released = was && !now;
			return was = now;
		};
		strum.getJustPressed = _ -> just;
		strum.getJustReleased = _ -> released;
	}
	#end
}
