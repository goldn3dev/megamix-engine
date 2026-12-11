package backend;

#if ACHIEVEMENTS_ALLOWED
typedef MegaStats = {
	clears:Map<String, Int>, // what was done in a song: CLEAR, FC and HARD_FC
	attempts:Map<String, Int>,
	fails:Map<String, Int>,
	restarts:Map<String, Int>,
	mods:Array<String>, // ones that a song was played of
	notes:Int, // hit in total
	streak:Array<String>, // songs completed in a row
	fcStreak:Array<String>,
	?lan:LanRecord.LanStatsSaved // multiplayer
}

/**
	The game's own achievements (data/megaAchievements.json) and the play they count. Both engines report to it.

	A song is "mod:song", both in small letters without spaces; see "mods" in the file for mods that come in several ports. Another version of a song has ":version" after that.
**/
@:access(states.PlayState)
class MegaAchievements
{
	static inline var CLEAR:Int = 1;
	static inline var FC:Int = 2;
	static inline var HARD_FC:Int = 4; // not on Easy

	static var data:Dynamic;
	static var ids:Array<String> = [];
	static var _stats:MegaStats;

	// the song being played, null once it has ended
	static var song:String = null;
	static var mod:String = null;
	static var lastSong:String = null; // the one that playing it again would be a restart of
	static var easy:Bool;
	static var hits:Int = 0;
	static var sicks:Int;
	static var missed:Bool;
	static var lastNote:Float;
	static var lastNoteMissed:Bool;
	static var deaths:Int = 0; // in this song, in a row

	static var sessionMods:Array<String> = []; // ones with a full combo since the game was opened
	static var freeplayTime:Float = 0;

	// the multiplayer match's song, until the next one
	static var matchSong:String = null;
	static var matchFair:Bool = true;
	static var inMatchEnd:Bool = false;
	static var earned:Array<String> = []; // unlocked by a match, not shown yet

	/** Whether the song being played counts. **/
	public static var eligible(default, null):Bool = false;

	/** The song being played doesn't count anymore: it was skipped through, or plays itself. **/
	public static function disqualify()
		eligible = matchFair = false;

	public static function init()
	{
		data = haxe.Json.parse(File.getContent('assets/shared/data/megaAchievements.json'));
		var list:Array<Dynamic> = data.achievements;
		for (achievement in list)
		{
			if(achievement.description == null) achievement.description = achievement.goal;
			if(achievement.songs != null)
			{
				var songs:Array<String> = [];
				for (name in (achievement.songs:Array<String>))
					songs = songs.concat(name.startsWith('@') ? Reflect.field(data.sets, name.substr(1)) : [name]);
				achievement.songs = songs;
			}
			ids.push(achievement.id);
			Achievements.createAchievement(achievement.id, achievement);
		}
		for (id in Reflect.fields(data.psych))
		{
			var achievement:Achievement = Achievements.get(id);
			if(achievement == null) continue;
			achievement.points = Reflect.field(data.psych, id).points;
			achievement.category = Reflect.field(data.psych, id).category;
		}
	}

	static function stats():MegaStats
	{
		if(_stats != null) return _stats;
		if(Achievements.saveSlot != null) _stats = Achievements.saveSlot.data.megaStats;
		if(_stats == null) _stats = {clears: [], attempts: [], fails: [], restarts: [], mods: [], notes: 0, streak: [], fcStreak: []};
		_stats.lan = LanRecord.load(_stats.lan);
		return _stats;
	}

	@:allow(backend.Achievements)
	static function save()
		if(_stats != null) Achievements.saveSlot.data.megaStats = _stats;

	static function flush()
	{
		if(testing != null) return;
		save();
		Achievements.saveSlot.flush();
	}

	/** How far an achievement is, or null if it's all at once. **/
	public static function progress(id:String):{have:Float, need:Float}
	{
		var achievement:Achievement = Achievements.get(id);
		if(achievement.count != null && achievement.need > 1) return {have: Math.min(Math.floor(count(achievement.count)), achievement.need), need: achievement.need};
		if(achievement.songs != null && achievement.songs.length > 1) return {have: songsDone(achievement), need: achievement.songs.length};
		return null;
	}

	static function songsDone(achievement:Achievement):Int
	{
		var flag:Int = achievement.fc ? HARD_FC : CLEAR;
		return Lambda.count(achievement.songs, names -> Lambda.exists(names.split('|'), name -> (result(name) | result('$name:2022')) & flag != 0));
	}

	static function result(song:String):Int
		return stats().clears.exists(song) ? stats().clears.get(song) : 0;

	static function count(what:String):Float
	{
		var stats:MegaStats = stats();
		if(what == 'lan:close') return Lambda.count(['mp_photo', 'mp_razor', 'mp_onenote'], Achievements.isUnlocked);
		if(what.startsWith('lan:')) return LanRecord.count(stats.lan, what.substr(4));
		if(what.startsWith('fails:'))
		{
			var total:Int = 0;
			for (song => fails in stats.fails) if(song.startsWith(what.substr(6))) total += fails;
			return total;
		}
		switch(what)
		{
			case 'clears': return Lambda.count(stats.clears);
			case 'fcs': return Lambda.count(stats.clears, flags -> flags & FC != 0);
			case 'mods': return stats.mods.length;
			case 'modclears':
				var mods:Array<String> = [];
				for (song in stats.clears.keys())
				{
					var mod:String = song.split(':')[0];
					if(mod != 'base' && !mods.contains(mod)) mods.push(mod);
				}
				return mods.length;
			case 'notes': return stats.notes;
			case 'streak': return stats.streak.length;
			case 'fcstreak': return stats.fcStreak.length;
			case 'restarts':
				var most:Int = 0;
				for (times in stats.restarts) if(times > most) most = times;
				return most;
			case 'session': return sessionMods.length;
			case 'hours': return openfl.Lib.getTimer() / 3600000;
			default: return 0;
		}
	}

	static function checkCounts()
		for (id in ids)
		{
			var achievement:Achievement = Achievements.get(id);
			if(achievement.count != null && !Achievements.isUnlocked(id) && count(achievement.count) >= achievement.need) give(id);
		}

	static function give(id:String)
	{
		if(testing != null) testing.push(id);
		else if(Achievements.exists(id) && Achievements.unlock(id, !inMatchEnd) != null && inMatchEnd) earned.push(id); // a mod's own of the same name takes it along
	}

	static inline function add(map:Map<String, Int>, key:String)
		map.set(key, map.exists(key) ? map.get(key) + 1 : 1);

	static function plain(name:String):String
	{
		var short:String = ~/[^a-z0-9]/g.replace(name.toLowerCase(), '');
		return short.length > 0 ? short : name;
	}

	static function modName(folder:String):String
	{
		if(folder == null || folder.length < 1) return 'base';
		var name:String = plain(folder);
		for (mod in Reflect.fields(data.mods)) if(new EReg(Reflect.field(data.mods, mod), '').match(name)) return mod;
		return name;
	}

	static function songName(mod:String, song:String):String
	{
		var name:String = '$mod:' + plain(song);
		return Reflect.hasField(data.aliases, name) ? Reflect.field(data.aliases, name) : name;
	}

	/** `counts`: whether it's played as it should be. **/
	public static function songStart(folder:String, name:String, version:String, easy:Bool, counts:Bool)
	{
		if(song != null) // left before its end
		{
			countNotes();
			if(eligible) breakStreaks();
		}
		mod = modName(folder);
		song = songName(mod, name);
		if(version != null && version.length > 0) song += ':' + plain(version);
		MegaAchievements.easy = easy;
		eligible = counts;
		matchSong = song;
		matchFair = true;
		hits = sicks = 0;
		missed = lastNoteMissed = false;
		lastNote = -1;
		freeplayTime = 0;
		if(song != lastSong) deaths = 0;
		if(eligible)
		{
			var stats:MegaStats = stats();
			add(stats.attempts, song);
			if(song == lastSong) add(stats.restarts, song);
			if(mod != 'base' && !stats.mods.contains(mod)) stats.mods.push(mod);
			checkCounts();
		}
		lastSong = song;
	}

	/** Called for every note: nothing slow in here. **/
	public static function noteHit(sick:Bool, combo:Int, time:Float)
	{
		if(!eligible || song == null) return;
		hits++;
		if(sick) sicks++;
		if(time > lastNote)
		{
			lastNote = time;
			lastNoteMissed = false;
		}
		if(combo == 2000 && !Achievements.isUnlocked('mm_combo2000')) give('mm_combo2000');
	}

	public static function miss(time:Float)
	{
		missed = true;
		if(time < lastNote) return;
		lastNote = time;
		lastNoteMissed = true;
	}

	static function breakStreaks()
	{
		stats().streak = [];
		stats().fcStreak = [];
	}

	static function countNotes()
	{
		stats().notes += hits;
		hits = 0;
	}

	public static function pause(time:Float)
		if(song != null && eligible && time >= 0 && time < 1000) give('mm_pause');

	/** `progress`: how much of the song was played, 0 to 1. **/
	public static function death(progress:Float)
	{
		if(song == null) return;
		var name:String = song;
		song = null;
		countNotes();
		if(!eligible) return;
		var stats:MegaStats = stats();
		add(stats.fails, name);
		deaths++;
		breakStreaks();
		if(name.split(':')[1] == 'tutorial') give('mm_tutorial');
		if(name == 'dashing:atthespeedoflight' && progress >= 0.99) give('mm_dash_99');
		checkCounts();
		flush();
	}

	/** `accuracy` and `health` from 0 to 1, `length` in milliseconds. **/
	public static function songEnd(misses:Int, accuracy:Float, health:Float, length:Float)
	{
		if(song == null) return;
		var name:String = song;
		var hits:Int = hits;
		var died:Int = deaths;
		song = lastSong = null;
		deaths = 0;
		countNotes();
		if(!eligible) return;

		var stats:MegaStats = stats();
		var fc:Bool = hits > 0 && misses < 1 && !missed;
		stats.clears.set(name, result(name) | CLEAR | (fc ? FC | (easy ? 0 : HARD_FC) : 0));
		if(!stats.streak.contains(name)) stats.streak.push(name);
		if(!fc) stats.fcStreak = [];
		else if(!stats.fcStreak.contains(name)) stats.fcStreak.push(name);
		if(fc && mod != 'base' && !sessionMods.contains(mod)) sessionMods.push(mod);
		checkCounts();

		var now:Date = Date.now();
		var fails:Int = stats.fails.exists(name) ? stats.fails.get(name) : 0;
		var base:String = name.split(':').slice(0, 2).join(':');
		for (id in ids)
		{
			var achievement:Achievement = Achievements.get(id);
			if(achievement.songs == null || Achievements.isUnlocked(id) || !Lambda.exists(achievement.songs, names -> names.split('|').contains(base)) || songsDone(achievement) < achievement.songs.length) continue;
			var also:Bool = switch(id)
			{
				case 'mm_sonic_god': died < 1;
				case 'mm_doors_404': fails > 0;
				case 'mm_gore_monday': now.getDay() == 1;
				case 'mm_rentday': now.getDate() == 1;
				default: true;
			}
			if(also) give(id);
		}

		if(fc && stats.attempts.get(name) == 1) give('mm_firsttry');
		if(fc && fails >= 10) give('mm_redemption');
		if(fc && hits >= 3000) give('mm_finalboss');
		if(health < 0.05) give('mm_lowhealth');
		if(misses > 100) give('mm_misses100');
		if(length >= 600000) give('mm_marathon');
		if(accuracy >= 1) give('ur_good');
		if(hits > 0 && sicks < 1) give('mm_nosicks');
		if(now.getHours() == 3 && (data.horror:Array<String>).contains(mod)) give('mm_night');
		if(Math.floor(accuracy * 10000 + 0.000001) == 9999) give('mm_9999');
		if(misses == 1) give('mm_onemiss');
		if(lastNoteMissed) give('mm_really');
		if(lastNoteMissed && misses == 1) give('mm_onejob');
		flush();
	}

	// ___ multiplayer: see LanRecord ___

	/** This player opened a lobby, or got into another's **/
	public static function lobbyEntered(hosting:Bool)
	{
		if(BotPlayer.on) return;
		if(hosting) stats().lan.hosted++;
		else stats().lan.joined++;
		checkCounts();
		flush();
	}

	public static function lobbyLeft()
		stats().lan.session = 0;

	/** A match that both players finished: Lan calls it once for each **/
	public static function matchEnd(match:LanRecord.LanMatch)
	{
		if(BotPlayer.on) return;
		match.song = matchSong;
		match.fair = match.fair && matchFair;
		inMatchEnd = true;
		for (id in LanRecord.add(stats().lan, match)) give(id);
		checkCounts();
		inMatchEnd = false;
		flush();
	}

	/** Shows what the last match unlocked, as many at once as fit on the screen **/
	public static function showEarned()
	{
		if(earned.length < 1 || Achievements.showingPopups) return;
		FlxG.sound.play(Paths.sound('confirmMenu'), 0.5);
		for (id in earned.splice(0, 4)) Achievements.startPopup(id);
	}

	public static function freeplayOpened()
	{
		freeplayTime = deaths = 0;
		lastSong = null;
	}

	@:access(flixel.FlxGame._lostFocus)
	public static function freeplay(elapsed:Float)
	{
		if(FlxG.game._lostFocus) return;
		freeplayTime += elapsed;
		if(freeplayTime >= 1800 && freeplayTime - elapsed < 1800) give('mm_freeplay');
	}

	// Psych
	static function psychCounts(game:PlayState):Bool
		return !PlayState.chartingMode && !game.timeSkipped && !game.practiceMode && (!game.cpuControlled || game.cpuAssist) && ClientPrefs.getGameplaySetting('songspeed') >= 1
			&& ClientPrefs.getGameplaySetting('healthgain') <= 1 && ClientPrefs.getGameplaySetting('healthloss') >= 1;

	public static function psychStart(game:PlayState)
		songStart(Mods.group(Mods.currentModDirectory), Song.loadedSongName == null ? PlayState.SONG.song : Song.loadedSongName, PlayState.SONG.variant,
			Difficulty.list.length > 1 && Difficulty.getString(null, false).toLowerCase() == 'easy', psychCounts(game) && PlayState.startOnTime <= 0);

	public static function psychHit(game:PlayState, note:objects.Note)
	{
		if(game.cpuControlled && !game.cpuAssist) disqualify();
		if(game.practiceMode) eligible = false; // a match always is
		if(!game.cpuControlled) noteHit(note.rating == 'sick' || note.ratingMod >= 1, game.combo, note.strumTime);
	}

	public static function psychMiss(game:PlayState, note:objects.Note)
	{
		if(game.practiceMode) eligible = false;
		if(note.hitCausesMiss) missed = true;
		else miss(note.strumTime);
	}

	public static function psychDeath(game:PlayState)
	{
		if(!psychCounts(game)) eligible = false;
		death(game.songLength > 0 ? Conductor.songPosition / game.songLength : 0);
	}

	public static function psychEnd(game:PlayState)
	{
		if(!psychCounts(game)) eligible = false;
		songEnd(game.songMisses, game.ratingPercent, game.health / 2, game.songLength);
	}

	#if CODENAME_ALLOWED
	public static function codenameStart(game:funkin.game.PlayState)
	{
		var difficulties:Array<String> = funkin.game.PlayState.SONG.meta.difficulties;
		songStart(CodenameRuntime.mod, funkin.game.PlayState.SONG.meta.name, funkin.game.PlayState.variation,
			difficulties != null && difficulties.length > 1 && funkin.game.PlayState.difficulty.toLowerCase() == 'easy', !funkin.game.PlayState.chartingMode && game.validScore);
	}

	public static function codenameDeath(game:funkin.game.PlayState)
	{
		if(!game.validScore) disqualify();
		death(game.inst != null && game.inst.length > 0 ? funkin.backend.system.Conductor.songPosition / game.inst.length : 0);
	}

	public static function codenameEnd(game:funkin.game.PlayState)
	{
		if(!game.validScore) disqualify();
		var health:Float = game.health / game.maxHealth;
		songEnd(game.misses, game.accuracy, funkin.game.PlayState.opponentMode ? 1 - health : health, game.inst == null ? 0 : game.inst.length);
	}
	#end

	static var testing:Array<String> = null; // what the test would unlock
	#if SMOKE_TEST
	public static function selfTest()
	{
		var was:Array<Dynamic> = [_stats, Achievements.achievementsUnlocked, sessionMods];
		Achievements.achievementsUnlocked = [];
		sessionMods = [];
		function reset()
		{
			_stats = {clears: [], attempts: [], fails: [], restarts: [], mods: [], notes: 0, streak: [], fcStreak: [], lan: LanRecord.fresh()};
			song = lastSong = null;
			testing = [];
		}
		function play(folder:String, name:String, misses:Int = 0, ?version:String, easy:Bool = false, counts:Bool = true)
		{
			songStart(folder, name, version, easy, counts);
			for (i in 0...10) if(i < misses) miss(i) else noteHit(true, i, i);
			songEnd(misses, misses > 0 ? 0.9 : 1, 0.5, 1000);
		}
		function check(id:String, unlocked:Bool) if(testing.contains(id) != unlocked) throw 'MegaAchievements: $id should ${unlocked ? '' : 'not '}be unlocked, only $testing';

		reset(); // a full combo on the first try, and one that doesn't count
		play('', 'Bopeebo', 0, null, false, false);
		check('mm_first', false);
		play('', 'Dad Battle');
		for (id in ['mm_first', 'mm_fc', 'mm_firsttry', 'ur_good']) check(id, true);
		check('mm_nosicks', false);

		reset(); // ports, versions, songs of several mods, Easy
		play('Vs Sonic', 'too-slow', 0, '2022');
		check('mm_sonic_tooslow', true);
		play('Wii Funkin\' - VS Matt', 'Boxing Match', 0, null, true);
		check('mm_matt_boxing', false);
		play('Voiid Chronicles', 'boxing-match');
		check('mm_matt_boxing', true);
		play('bikini-horrors', 'THOSE WHO KNOW');
		check('mm_bikini_know', false);
		play('bikini-horrors', 'those-two-know');
		check('mm_bikini_know', true);
		for (name in ['geometrical-dominator', 'striker', 'infiltration', 'at-the-speed-of-light']) play('friday_night_dashing_102', name);
		check('mm_dash_all', true);
		if(progress('mm_x_speed').have != 2) throw 'MegaAchievements: progress';

		reset(); // every song of a mod
		for (name in (Reflect.field(data.sets, 'mario'):Array<String>)) { check('mm_mario_all', false); play('Marios Madness', name.split(':')[1], 2); }
		check('mm_mario_all', true);
		check('mm_mario_allstars', false);

		reset(); // dying, restarting and streaks
		for (i in 0...10) { songStart('Tricky Clowned Out', 'expurgation', null, false, true); death(0.5); }
		check('mm_tricky_deaths', true);
		check('mm_restarts', false);
		for (i in 0...16) songStart('Tricky Clowned Out', 'expurgation', null, false, true);
		check('mm_restarts', true);
		play('Tricky Clowned Out', 'expurgation');
		check('mm_redemption', true);
		check('mm_firsttry', false);
		for (i in 0...9) play('', 'song$i', 1);
		check('mm_streak', true);
		check('mm_fcstreak', false);

		reset(); // the last note
		songStart('', 'fresh', null, false, true);
		for (i in 0...5) noteHit(false, i, i);
		miss(6);
		songEnd(1, 0.8, 0.01, 700000);
		for (id in ['mm_really', 'mm_onejob', 'mm_onemiss', 'mm_nosicks', 'mm_lowhealth', 'mm_marathon']) check(id, true);

		reset(); // a match, with and without what doesn't count
		function match(score:Int) matchEnd({winBy: 'score', me: {score: score, misses: 1, accuracy: 90}, rival: {score: 1000, misses: 0, accuracy: 95}, name: 'Ana', song: null, length: 1000, behind: 0, combo: 5, fair: true});
		songStart('', 'fresh', null, false, false); // as Psych has it in a match, which is always in practice mode
		match(2000);
		for (id in ['mp_first', 'mp_win', 'mp_photo', 'mp_odds']) check(id, true);
		check('mp_flawless', false);
		songStart('', 'fresh', null, false, false);
		disqualify();
		match(2000);
		if(_stats.lan.all.matches != 2 || _stats.lan.all.wins != 1 || _stats.lan.songs.join(' ') != 'base:fresh') throw 'MegaAchievements: matches';
		lobbyEntered(true);
		check('mp_host', true);
		for (id in LanRecord.EARNED) if(!ids.contains(id)) throw 'MegaAchievements: no $id';
		for (id in ids) progress(id); // everything that counts counts something

		for (id in ids) // every song is one that can be
			if(Achievements.get(id).songs != null)
				for (names in Achievements.get(id).songs)
					for (name in names.split('|')) if(name.split(':').length != 2) throw 'MegaAchievements: $id has "$name"';

		song = lastSong = null;
		hits = 0;
		testing = null;
		_stats = was[0];
		Achievements.achievementsUnlocked = was[1];
		sessionMods = was[2];
	}
	#end
}
#end
