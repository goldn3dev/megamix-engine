package backend;

import backend.Lan;

/** The song that is playing, for multiplayer: the same questions whichever engine plays it. Its clock is the same for all players, whatever their own note offset. **/
class LanSong
{
	/** How fast its audio plays now, times its speed **/
	public static var pitch(default, null):Float = 1;

	public static function stats():LanStats
	{
		function exact(f:Float):Float return Math.isNaN(f) || f < 0 ? 0 : f * 100;
		function percent(f:Float):Float return Math.isNaN(f) || f < 0 ? 0 : Math.floor(f * 10000) / 100;
		if(FlxG.state is states.PlayState)
		{
			var game:states.PlayState = cast FlxG.state;
			return {score: game.songScore, misses: game.songMisses, accuracy: percent(game.ratingPercent), exact: exact(game.ratingPercent)};
		}
		#if CODENAME_ALLOWED
		if(FlxG.state is funkin.game.PlayState)
		{
			var game:funkin.game.PlayState = cast FlxG.state;
			return {score: game.songScore, misses: game.misses, accuracy: percent(game.accuracy), exact: exact(game.accuracy)};
		}
		#end
		return null;
	}

	public static function length():Float
	{
		#if CODENAME_ALLOWED
		if(FlxG.state is funkin.game.PlayState)
		{
			var inst = cast(FlxG.state, funkin.game.PlayState).inst;
			return inst == null ? 0 : inst.length;
		}
		#end
		return @:privateAccess cast(FlxG.state, states.PlayState).songLength;
	}

	public static function maxCombo():Int
	{
		#if CODENAME_ALLOWED if(FlxG.state is funkin.game.PlayState) return @:privateAccess cast(FlxG.state, funkin.game.PlayState).__maxCombo; #end
		return cast(FlxG.state, states.PlayState).maxCombo;
	}

	/** Decided by the player's own game, so both results screens show the same **/
	public static function rank():String
	{
		#if CODENAME_ALLOWED
		if(FlxG.state is funkin.game.PlayState)
		{
			var game:funkin.game.PlayState = cast FlxG.state;
			return states.ResultsState.rankFor({hits: game.hits, misses: game.misses, points: game.totalAccuracyAmount, judged: game.accuracyPressedNotes});
		}
		#end
		return states.ResultsState.rankFor(states.ResultsState.fromSong(cast FlxG.state));
	}

	public static function rate():Float
		return FlxG.state is states.PlayState ? cast(FlxG.state, states.PlayState).playbackRate : 1;

	@:access(states.PlayState)
	public static function running():Bool
	{
		if(FlxG.state is states.PlayState)
		{
			var game:states.PlayState = cast FlxG.state;
			return game.startedCountdown && !game.paused && !game.endingSong && (game.startingSong || FlxG.sound.music != null && FlxG.sound.music.playing);
		}
		#if CODENAME_ALLOWED
		if(FlxG.state is funkin.game.PlayState)
		{
			var game:funkin.game.PlayState = cast FlxG.state;
			return game.startedCountdown && !game.paused && !game.endingSong && (game.startingSong || FlxG.sound.music != null && FlxG.sound.music.playing);
		}
		#end
		return false;
	}

	public static function countingDown():Bool
	{
		#if CODENAME_ALLOWED if(FlxG.state is funkin.game.PlayState) return cast(FlxG.state, funkin.game.PlayState).startingSong; #end
		return FlxG.state is states.PlayState && cast(FlxG.state, states.PlayState).startingSong;
	}

	/** Where the song is, in its audio's time: Codename's songPosition takes the player's own note offset off, which isn't the song's **/
	public static function pos():Float
	{
		#if CODENAME_ALLOWED
		if(FlxG.state is funkin.game.PlayState)
		{
			var pos:Float = funkin.backend.system.Conductor.songPosition; // its getter sets songOffset
			return pos + funkin.backend.system.Conductor.songOffset;
		}
		#end
		return Conductor.songPosition;
	}

	/** Moves the song's clock alone: in the countdown, or paused, before its audio plays from there **/
	@:access(states.PlayState)
	public static function setPos(time:Float)
	{
		#if CODENAME_ALLOWED
		if(FlxG.state is funkin.game.PlayState) { funkin.backend.system.Conductor.songPosition = time; return; } // sets it without the offset
		#end
		if(!(FlxG.state is states.PlayState)) return;
		var game:states.PlayState = cast FlxG.state;
		if(!game.startingSong && FlxG.sound.music != null) FlxG.sound.music.time = time - Conductor.offset;
		Conductor.songPosition = time;
	}

	/** Jumps the playing song there: only for a drift too big to catch up on **/
	public static function seek(time:Float)
	{
		if(FlxG.state is states.PlayState) cast(FlxG.state, states.PlayState).setSongTime(time);
		#if CODENAME_ALLOWED
		else if(FlxG.state is funkin.game.PlayState)
		{
			funkin.backend.system.Conductor.songPosition = time;
			cast(FlxG.state, funkin.game.PlayState).resyncVocals();
		}
		#end
	}

	/** Plays the song's audio a little faster or slower (times its speed) **/
	public static function setPitch(to:Float)
	{
		if(to == pitch) return;
		pitch = to;
		var sounds:Array<flixel.sound.FlxSound> = [FlxG.sound.music];
		if(FlxG.state is states.PlayState)
		{
			var game:states.PlayState = cast FlxG.state;
			sounds = sounds.concat([game.vocals, game.opponentVocals]);
		}
		#if CODENAME_ALLOWED
		else if(FlxG.state is funkin.game.PlayState)
		{
			var game:funkin.game.PlayState = cast FlxG.state;
			sounds.push(game.vocals);
			for (line in game.strumLines.members) if(line != null) sounds.push(line.vocals);
		}
		#end
		#if FLX_PITCH for (sound in sounds) if(sound != null) sound.pitch = rate() * to; #end
	}
}
