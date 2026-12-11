package backend;

using StringTools;

/** One player's end of a match; `exact`: the accuracy as it is (0 to 100), where `accuracy`, which decides the match, has two decimals **/
typedef LanSide = {score:Int, misses:Int, accuracy:Float, ?exact:Float}

/** A match both players finished **/
typedef LanMatch = {
	winBy:String, // one of LanProto.WIN_BY
	me:LanSide,
	rival:LanSide,
	name:String, // the other player's
	song:String, // as MegaAchievements names them
	length:Float, // the song's, in milliseconds
	behind:Float, // how far behind this player's score was in the second half, at most: 0.2 is 20% of the other's
	combo:Int, // the longest
	fair:Bool // nothing in it that achievements don't count with
}

typedef LanTally = {matches:Int, wins:Int, losses:Int, draws:Int}

/** Everything against one name. There are no accounts: whoever goes by that name is that player **/
typedef LanFoe = {
	name:String, // as they last wrote it
	all:LanTally,
	modes:Map<String, LanTally>,
	streak:Int, // wins in a row against them
	run:Array<String>, // what those were by, the last four
	lost:Bool // the last match against them
}

typedef LanPast = {name:String, winBy:String, won:Null<Bool>, mine:Int, theirs:Int} // mine, theirs: the stats each won

/** What the save keeps of multiplayer, inside MegaStats **/
typedef LanStatsSaved = {
	all:LanTally,
	modes:Map<String, LanTally>,
	winStreak:Int,
	bestWinStreak:Int,
	lossStreak:Int,
	worstLossStreak:Int,
	fcs:Int,
	fcStreak:Int, // matches in a row won with a full combo
	bestCombo:Int,
	songs:Array<String>, // won
	sweeps:Int, // Competitive: 3-0
	sweepStreak:Int,
	bestSweepStreak:Int,
	narrow:Int, // Competitive: 2-1
	compStreak:Int,
	categories:Map<String, Int>, // Competitive: won, by stat
	recent:Array<LanPast>, // the last is the latest
	foes:Map<String, LanFoe>,
	hosted:Int,
	joined:Int,
	session:Int, // matches in the lobby this player is in
	bestSession:Int
}

/**
	The matches a player has finished, and the achievements they earn (megaAchievements.json's Multiplayer ones): the ones that are a count
	ask `count`, the others come out of `add`. Who won is LanProto's to say. It needs nothing of the game, so tools/lantest tests it alone.
**/
class LanRecord
{
	static inline var KEEP:Int = 20; // recent matches
	static inline var LONG:Float = 600000; // milliseconds
	static inline var EPSILON:Float = 1e-9; // 95.1 - 95 is a little more than 0.1

	/** Achievements that one match earns, not a count **/
	public static final EARNED:Array<String> = [
		'mp_flawless', 'mp_revenge', 'mp_photo', 'mp_razor', 'mp_onenote', 'mp_score_gap', 'mp_accuracy_gap', 'mp_untouchable', 'mp_domination',
		'mp_perfect', 'mp_precise', 'mp_double', 'mp_harmony', 'mp_odds', 'mp_endurance', 'mp_marathon', 'mp_comeback', 'mp_absolute', 'mp_versatile', 'mp_excuses',
		'mp_skillissue', 'mp_different', 'mp_damage', 'mp_redemption', 'mp_wrongrules', 'mp_quantity', 'mp_quality', 'mp_control', 'mp_draw', 'mp_perfectdraw',
		'mp_money', 'mp_imperfect', 'mp_room', 'mp_thread', 'mp_humbled', 'mp_tables'
	];

	static function tally():LanTally
		return {matches: 0, wins: 0, losses: 0, draws: 0};

	public static function fresh():LanStatsSaved
		return {all: tally(), modes: [], winStreak: 0, bestWinStreak: 0, lossStreak: 0, worstLossStreak: 0, fcs: 0, fcStreak: 0, bestCombo: 0, songs: [],
			sweeps: 0, sweepStreak: 0, bestSweepStreak: 0, narrow: 0, compStreak: 0, categories: [], recent: [], foes: [], hosted: 0, joined: 0, session: 0, bestSession: 0};

	/** A save's, with what it doesn't have yet (one of before there was any of this, or of an older version) **/
	public static function load(saved:LanStatsSaved):LanStatsSaved
	{
		var start:LanStatsSaved = fresh();
		if(saved == null) return start;
		for (field in Reflect.fields(start)) if(Reflect.field(saved, field) == null) Reflect.setField(saved, field, Reflect.field(start, field));
		return saved;
	}

	public static function plainName(name:String):String
		return name == null ? '' : name.trim().toLowerCase();

	static function of(map:Map<String, LanTally>, key:String):LanTally
	{
		if(!map.exists(key)) map.set(key, tally());
		return map.get(key);
	}

	static function end(t:LanTally, won:Null<Bool>)
		if(won == null) t.draws++; else if(won) t.wins++ else t.losses++;

	static function exact(side:LanSide):Float
		return side.exact == null ? side.accuracy : side.exact;

	static function clean(side:LanSide):Bool
		return side.misses == 0 && side.accuracy > 0; // 0%: no notes

	static function perfect(side:LanSide):Bool
		return exact(side) >= 100 - EPSILON;

	// the first player's lead in accuracy
	static function accuracyGap(a:LanSide, b:LanSide):Float
		return a.exact == null || b.exact == null ? a.accuracy - b.accuracy : a.exact - b.exact; // an older game doesn't tell its exact one

	/** Whether the first player won the stat by as little as the close-victory achievements ask **/
	static function narrowly(a:LanSide, b:LanSide, stat:String):Bool
		return LanProto.won(a, b, stat) == true && switch(stat)
		{
			case 'score': a.score - b.score <= 1000;
			case 'accuracy': accuracyGap(a, b) <= 0.1 + EPSILON;
			default: b.misses - a.misses == 1;
		}

	/** Counts a match that both finished, and gives the achievements it earned by itself **/
	public static function add(stats:LanStatsSaved, m:LanMatch):Array<String>
	{
		var earned:Array<String> = [];
		inline function earn(id:String, yes:Bool) if(yes) earned.push(id);

		var me:LanSide = m.me, rival:LanSide = m.rival;
		var key:String = plainName(m.name);
		var foe:LanFoe = stats.foes.get(key);
		if(foe == null) foe = {name: '', all: tally(), modes: [], streak: 0, run: [], lost: false};
		if(key.length > 0)
		{
			foe.name = m.name.trim();
			stats.foes.set(key, foe);
		}
		var tallies:Array<LanTally> = [stats.all, of(stats.modes, m.winBy), foe.all, of(foe.modes, m.winBy)];
		for (t in tallies) t.matches++;
		if(++stats.session > stats.bestSession) stats.bestSession = stats.session;
		earn('mp_endurance', m.length >= LONG);
		if(!m.fair) return earned; // it was played to its end, and that's all

		var won:Null<Bool> = LanProto.won(me, rival, m.winBy);
		var win:Bool = won == true, loss:Bool = won == false;
		var mine:Int = LanProto.points(me, rival), theirs:Int = LanProto.points(rival, me);
		function lost(stat:String):Bool return LanProto.won(me, rival, stat) == false;
		var last:LanPast = stats.recent[stats.recent.length - 1];
		var competitive:Bool = m.winBy == 'competitive';
		for (t in tallies) end(t, won);

		// any match
		earn('mp_flawless', win && clean(me));
		earn('mp_revenge', win && foe.lost);
		earn('mp_redemption', win && stats.lossStreak >= 10);
		earn('mp_perfect', perfect(me));
		earn('mp_precise', win && exact(me) >= 99 - EPSILON);
		earn('mp_different', win && exact(me) < 80);
		earn('mp_double', clean(me) && clean(rival));
		earn('mp_harmony', perfect(me) && perfect(rival));
		earn('mp_odds', win && lost('accuracy'));
		earn('mp_marathon', win && m.length >= LONG);
		earn('mp_domination', win && mine == 3);
		earn('mp_damage', win && clean(me) && rival.misses >= 100);
		earn('mp_skillissue', loss && clean(me));
		earn('mp_draw', won == null);
		earn('mp_perfectdraw', me.score == rival.score && perfect(me) && perfect(rival) && clean(me) && clean(rival));
		earn('mp_wrongrules', loss && !competitive && mine == 2);

		switch(m.winBy)
		{
			case 'score':
				earn('mp_photo', narrowly(me, rival, 'score'));
				earn('mp_score_gap', win && me.score > 0 && me.score >= rival.score * 1.5);
				earn('mp_comeback', win && m.behind >= 0.2);
				earn('mp_quantity', win && lost('accuracy') && lost('misses'));
			case 'accuracy':
				earn('mp_razor', narrowly(me, rival, 'accuracy'));
				earn('mp_accuracy_gap', win && accuracyGap(me, rival) >= 15 - EPSILON);
				earn('mp_quality', win && lost('score') && lost('misses'));
			case 'misses':
				earn('mp_onenote', narrowly(me, rival, 'misses'));
				earn('mp_untouchable', win && clean(me) && rival.misses >= 50);
				earn('mp_control', win && lost('score') && lost('accuracy'));
			case 'competitive':
				var sweep:Bool = win && mine == 3;
				earn('mp_absolute', sweep && perfect(me) && clean(me));
				earn('mp_money', win && lost('score'));
				earn('mp_imperfect', win && lost('accuracy'));
				earn('mp_room', win && lost('misses'));
				earn('mp_thread', win && mine == 2 && theirs == 1 && Lambda.foreach(LanProto.STATS, stat -> lost(stat) || narrowly(me, rival, stat)));
				earn('mp_humbled', loss && theirs == 3);
				earn('mp_tables', sweep && last != null && key.length > 0 && last.name == key && last.winBy == 'competitive' && last.theirs == 3);

				stats.compStreak = win ? stats.compStreak + 1 : 0;
				stats.sweepStreak = sweep ? stats.sweepStreak + 1 : 0;
				if(stats.sweepStreak > stats.bestSweepStreak) stats.bestSweepStreak = stats.sweepStreak;
				if(sweep) stats.sweeps++;
				if(win && mine == 2 && theirs == 1) stats.narrow++;
				for (stat in LanProto.STATS)
					if(LanProto.won(me, rival, stat) == true) stats.categories.set(stat, (stats.categories.exists(stat) ? stats.categories.get(stat) : 0) + 1);
		}

		// streaks: a draw ends both
		stats.winStreak = win ? stats.winStreak + 1 : 0;
		stats.lossStreak = loss ? stats.lossStreak + 1 : 0;
		if(stats.winStreak > stats.bestWinStreak) stats.bestWinStreak = stats.winStreak;
		if(stats.lossStreak > stats.worstLossStreak) stats.worstLossStreak = stats.lossStreak;
		stats.fcStreak = win && clean(me) ? stats.fcStreak + 1 : 0;
		if(clean(me)) stats.fcs++;
		if(m.combo > stats.bestCombo) stats.bestCombo = m.combo;
		if(win && m.song != null && !stats.songs.contains(m.song)) stats.songs.push(m.song);

		foe.lost = loss;
		foe.streak = win ? foe.streak + 1 : 0;
		foe.run = win ? lastOf(foe.run.concat([m.winBy]), 4) : [];
		stats.recent = lastOf(stats.recent.concat([{name: key, winBy: m.winBy, won: won, mine: mine, theirs: theirs}]), KEEP);

		earn('mp_excuses', key.length > 0 && different(foe.run) == 4);
		earn('mp_versatile', different([for (past in lastOf(stats.recent, 4)) if(past.won == true) past.winBy]) == 4);
		return earned;
	}

	static function lastOf<T>(list:Array<T>, most:Int):Array<T>
		return list.slice(list.length > most ? list.length - most : 0);

	static function different(list:Array<String>):Int
		return Lambda.count(LanProto.WIN_BY, winBy -> list.contains(winBy));

	/** What an achievement with a "count" of "lan:..." has so far **/
	public static function count(stats:LanStatsSaved, what:String):Float
	{
		function mode(name:String):LanTally return stats.modes.exists(name) ? stats.modes.get(name) : tally();
		function most(of:LanFoe->Int):Int
		{
			var top:Int = 0;
			for (foe in stats.foes) if(of(foe) > top) top = of(foe);
			return top;
		}
		function both(t:LanTally, need:Int):Int return t == null ? 0 : min(t.wins, need) + min(t.losses, need);

		return switch(what.split(':'))
		{
			case ['matches']: stats.all.matches;
			case ['wins']: stats.all.wins;
			case ['matches', by]: mode(by).matches;
			case ['wins', by]: mode(by).wins;
			case ['each', n]: Lambda.fold(LanProto.WIN_BY, (by, sum) -> sum + min(mode(by).wins, Std.parseInt(n)), 0); // up to that many wins in each mode
			case ['streak']: stats.winStreak;
			case ['losses']: stats.lossStreak;
			case ['fcs']: stats.fcs;
			case ['fcstreak']: stats.fcStreak;
			case ['combo']: stats.bestCombo;
			case ['songs']: stats.songs.length;
			case ['sweeps']: stats.sweeps;
			case ['sweepstreak']: stats.sweepStreak;
			case ['narrow']: stats.narrow;
			case ['compstreak']: stats.compStreak;
			case ['session']: stats.session;
			case ['hosted']: stats.hosted;
			case ['joined']: stats.joined;
			// the most against one name
			case ['foe', 'matches']: most(foe -> foe.all.matches);
			case ['foe', 'streak']: most(foe -> foe.streak);
			case ['foe', 'modes']: most(foe -> Lambda.count(foe.modes, t -> t.wins > 0));
			case ['foe', 'competitive']: most(foe -> foe.modes.exists('competitive') ? foe.modes.get('competitive').matches : 0);
			case ['foe', 'each', n]: most(foe -> both(foe.all, Std.parseInt(n))); // up to that many won and that many lost
			case ['foe', 'competitive', n]: most(foe -> both(foe.modes.get('competitive'), Std.parseInt(n)));
			default: throw 'LanRecord: nothing counts "$what"';
		}
	}

	static inline function min(a:Int, b:Int):Int
		return a < b ? a : b;
}
