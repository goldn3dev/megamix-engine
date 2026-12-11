import backend.LanProto;
import backend.LanRecord;

/** Tests of multiplayer's statistics and achievements (source/backend/LanRecord.hx, data/megaAchievements.json), without the game: run.sh **/
class LanRecordTest
{
	static var failed:Int = 0;
	static var passed:Int = 0;
	static var stats:LanStatsSaved;
	static var list:Array<Dynamic>; // the achievements
	static var unlocked:Array<String>;
	static var tested:Array<String> = []; // ones that a match both earned and didn't

	static function check(ok:Bool, what:String)
	{
		if(ok) passed++;
		else { failed++; Sys.println('FAIL: $what'); }
	}

	static function reset()
	{
		stats = LanRecord.fresh();
		unlocked = [];
	}

	// as MegaAchievements counts
	static function counts()
		for (a in list)
			if(a.count != null && !unlocked.contains(a.id))
			{
				var have:Float = a.count == 'lan:close' ? Lambda.count(['mp_photo', 'mp_razor', 'mp_onenote'], id -> unlocked.contains(id)) : LanRecord.count(stats, a.count.substr(4));
				if(have >= a.need) unlocked.push(a.id);
			}

	static function side(score:Int, misses:Int, accuracy:Float):LanSide // as a game tells it
		return {score: score, misses: misses, accuracy: Math.floor(accuracy * 100 + 0.0000001) / 100, exact: accuracy};

	static function play(winBy:String, me:LanSide, rival:LanSide, name:String = 'Ana', song:String = 'base:fresh', ?more:{?length:Float, ?behind:Float, ?combo:Int, ?fair:Bool}):Array<String>
	{
		if(more == null) more = {};
		var earned:Array<String> = LanRecord.add(stats, {winBy: winBy, me: me, rival: rival, name: name, song: song, length: more.length == null ? 120000 : more.length,
			behind: more.behind == null ? 0 : more.behind, combo: more.combo == null ? 10 : more.combo, fair: more.fair != false});
		for (id in earned) if(!unlocked.contains(id)) unlocked.push(id);
		counts();
		return earned;
	}

	// plain results that earn nothing much by themselves
	static function win(winBy:String, name:String = 'Ana', song:String = 'base:fresh') play(winBy, side(20000, 5, 91), side(15000, 9, 85), name, song);
	static function lose(winBy:String, name:String = 'Ana') play(winBy, side(15000, 9, 85), side(20000, 5, 91), name);
	static function draw(winBy:String, name:String = 'Ana') play(winBy, side(15000, 9, 85), side(15000, 9, 85), name);

	/** Whether these results, of one match, earn it and those don't **/
	static function only(id:String, yes:Array<Void->Array<String>>, no:Array<Void->Array<String>>)
	{
		for (i => f in yes) { reset(); check(f().contains(id), '$id, match ${i + 1} should earn it'); }
		for (i => f in no) { reset(); check(!f().contains(id), '$id, match ${i + 1} should not earn it'); }
		tested.push(id);
	}

	static function has(id:String, yes:Bool, what:String)
	{
		check(unlocked.contains(id) == yes, '$id should ${yes ? '' : 'not '}be unlocked: $what');
		if(yes && !tested.contains(id)) tested.push(id);
	}

	/** Unlocked by the `need`th time, not before **/
	static function after(id:String, need:Int, what:Int->Void, start:Bool = true)
	{
		if(start) reset();
		for (i in 0...need)
		{
			has(id, false, 'after $i of $need');
			what(i);
		}
		has(id, true, 'after $need');
	}

	static function main()
	{
		var all:Array<Dynamic> = haxe.Json.parse(sys.io.File.getContent(Sys.args()[0])).achievements;
		list = [for (a in all) if(a.category == 'Multiplayer') a];
		var ids:Array<String> = [for (a in list) a.id];

		// the list
		check(list.length == 84, '84 achievements, not ${list.length}');
		for (id in LanRecord.EARNED) check(ids.contains(id), '$id is not in the list');
		for (a in list) check((a.count != null) != LanRecord.EARNED.contains(a.id), '${a.id} is a count, or earned');
		for (a in list) check([5, 10, 20, 35, 50].contains(a.points) && a.name.length > 0 && a.description.length > 0 && a.goal.length > 0, '${a.id} has all it shows');
		check(Lambda.count(list, a -> a.hidden == true) == 17, '17 are secret');
		reset();
		counts();
		check(unlocked.length == 0, 'nothing to start with: $unlocked');

		single();
		counted();
		sequences();
		rivals();
		saves();

		for (id in ids) check(tested.contains(id), '$id is not tested');
		Sys.println('LanRecord: $passed passed, $failed failed');
		Sys.exit(failed > 0 ? 1 : 0);
	}

	// achievements of one match
	static function single()
	{
		// score margins
		only('mp_photo', [() -> play('score', side(21000, 5, 90), side(20000, 5, 90)), () -> play('score', side(20001, 5, 90), side(20000, 5, 90))],
			[() -> play('score', side(21001, 5, 90), side(20000, 5, 90)), // 1,001
			() -> play('score', side(20000, 5, 90), side(20000, 5, 90)), // a tie
			() -> play('score', side(20000, 5, 90), side(20500, 5, 90)), // lost
			() -> play('accuracy', side(20500, 5, 91), side(20000, 5, 90))]); // another rule
		only('mp_score_gap', [() -> play('score', side(15000, 5, 90), side(10000, 5, 90)), () -> play('score', side(100, 5, 90), side(-50, 5, 90))],
			[() -> play('score', side(14999, 5, 90), side(10000, 5, 90)), () -> play('score', side(-10, 5, 90), side(-100, 5, 90)), () -> play('misses', side(15000, 1, 90), side(10000, 5, 90))]);

		// accuracy margins, with nothing rounded first
		only('mp_razor', [() -> play('accuracy', side(1, 5, 95.1), side(1, 5, 95)), () -> play('accuracy', side(1, 5, 90.1), side(1, 5, 90)), () -> play('accuracy', side(1, 5, 95.3), side(1, 5, 95.2))],
			[() -> play('accuracy', side(1, 5, 95.104), side(1, 5, 95)), // 0.10 when rounded
			() -> play('accuracy', side(1, 5, 95.11), side(1, 5, 95)),
			() -> play('accuracy', side(1, 5, 95), side(1, 5, 95)),
			() -> play('accuracy', side(1, 5, 95), side(1, 5, 95.1)),
			() -> play('score', side(2, 5, 95.1), side(1, 5, 95))]);
		reset();
		check(play('accuracy', {score: 1, misses: 1, accuracy: 95.1}, side(1, 1, 95.009)).contains('mp_razor'), 'an older game, with two decimals');
		only('mp_accuracy_gap', [() -> play('accuracy', side(1, 5, 95.1), side(1, 5, 80.1))], [() -> play('accuracy', side(1, 5, 95.099), side(1, 5, 80.1)), () -> play('score', side(2, 5, 95), side(1, 5, 70))]);

		// misses
		only('mp_onenote', [() -> play('misses', side(1, 4, 90), side(1, 5, 90)), () -> play('misses', side(1, 0, 90), side(1, 1, 90))],
			[() -> play('misses', side(1, 3, 90), side(1, 5, 90)), () -> play('misses', side(1, 5, 90), side(1, 5, 90)), () -> play('misses', side(1, 6, 90), side(1, 5, 90)), () -> play('score', side(2, 4, 90), side(1, 5, 90))]);
		only('mp_untouchable', [() -> play('misses', side(1, 0, 90), side(1, 50, 90))], [() -> play('misses', side(1, 0, 90), side(1, 49, 90)), () -> play('misses', side(1, 1, 90), side(1, 50, 90)), () -> play('score', side(2, 0, 90), side(1, 50, 90))]);

		only('mp_flawless', [() -> play('score', side(2, 0, 90), side(1, 0, 95))], [() -> play('score', side(2, 1, 90), side(1, 9, 95)), () -> play('score', side(1, 0, 90), side(2, 9, 95)), () -> play('score', side(2, 0, 90), side(2, 0, 90)),
			() -> play('score', side(2, 0, 0), side(1, 0, 0))]); // no notes
		only('mp_domination', [() -> play('score', side(2, 1, 91), side(1, 2, 90)), () -> play('misses', side(2, 1, 91), side(1, 2, 90)), () -> play('competitive', side(2, 1, 91), side(1, 2, 90))],
			[() -> play('score', side(2, 1, 90), side(1, 2, 90)), () -> play('score', side(1, 2, 90), side(2, 1, 91))]);
		only('mp_perfect', [() -> play('score', side(1, 0, 100), side(2, 0, 100))], [() -> play('score', side(2, 0, 99.999), side(1, 0, 100))]);
		only('mp_precise', [() -> play('score', side(2, 0, 99), side(1, 0, 100))], [() -> play('score', side(2, 0, 98.999), side(1, 0, 90)), () -> play('score', side(1, 0, 99.5), side(2, 0, 90))]);
		only('mp_double', [() -> play('score', side(1, 0, 90), side(2, 0, 90))], [() -> play('score', side(2, 0, 90), side(1, 1, 90)), () -> play('score', side(2, 1, 90), side(1, 0, 90))]);
		only('mp_harmony', [() -> play('score', side(1, 0, 100), side(2, 0, 100))], [() -> play('score', side(1, 0, 100), side(2, 0, 99.99))]);
		only('mp_odds', [() -> play('score', side(2, 1, 89), side(1, 1, 90))], [() -> play('score', side(2, 1, 90), side(1, 1, 90)), () -> play('score', side(1, 1, 89), side(2, 1, 90))]);
		only('mp_endurance', [() -> play('score', side(1, 1, 90), side(2, 1, 90), {length: 600000.})], [() -> play('score', side(2, 1, 90), side(1, 1, 90), {length: 599999.})]);
		only('mp_marathon', [() -> play('score', side(2, 1, 90), side(1, 1, 90), {length: 600000.})], [() -> play('score', side(2, 1, 90), side(1, 1, 90), {length: 599999.}), () -> play('score', side(1, 1, 90), side(2, 1, 90), {length: 600000.})]);
		only('mp_comeback', [() -> play('score', side(2, 1, 90), side(1, 1, 90), {behind: 0.2})],
			[() -> play('score', side(2, 1, 90), side(1, 1, 90), {behind: 0.199}), () -> play('score', side(1, 1, 90), side(2, 1, 90), {behind: 0.5}), () -> play('competitive', side(2, 1, 91), side(1, 2, 90), {behind: 0.5})]);

		// Competitive
		only('mp_absolute', [() -> play('competitive', side(2, 0, 100), side(1, 1, 90))], [() -> play('competitive', side(2, 0, 100), side(1, 0, 90)), () -> play('competitive', side(2, 0, 99.9), side(1, 1, 90)), () -> play('score', side(2, 0, 100), side(1, 1, 90))]);
		only('mp_money', [() -> play('competitive', side(1, 1, 91), side(2, 2, 90))], [() -> play('competitive', side(2, 1, 91), side(2, 2, 90)), () -> play('competitive', side(2, 1, 91), side(1, 2, 90))]);
		only('mp_imperfect', [() -> play('competitive', side(2, 1, 89), side(1, 2, 90))], [() -> play('competitive', side(2, 1, 90), side(1, 2, 90))]);
		only('mp_room', [() -> play('competitive', side(2, 3, 91), side(1, 2, 90))], [() -> play('competitive', side(2, 2, 91), side(1, 2, 90)), () -> play('competitive', side(1, 3, 91), side(2, 2, 90))]);
		only('mp_thread', [() -> play('competitive', side(21000, 9, 90.1), side(20000, 2, 90)), () -> play('competitive', side(20500, 1, 80), side(20000, 2, 90)), () -> play('competitive', side(1, 1, 90.05), side(99999, 2, 90))],
			[() -> play('competitive', side(21001, 9, 90.1), side(20000, 2, 90)), () -> play('competitive', side(21000, 9, 90.11), side(20000, 2, 90)), () -> play('competitive', side(20500, 1, 80), side(20000, 3, 90)),
			() -> play('competitive', side(20500, 1, 90.1), side(20000, 2, 90)), // 3-0
			() -> play('competitive', side(20500, 1, 90), side(20000, 2, 90))]); // 2-0 and a tie
		only('mp_humbled', [() -> play('competitive', side(1, 2, 90), side(2, 1, 91))], [() -> play('competitive', side(1, 2, 90), side(2, 2, 91)), () -> play('score', side(1, 2, 90), side(2, 1, 91))]);

		// secret
		only('mp_skillissue', [() -> play('score', side(1, 0, 90), side(2, 1, 90))], [() -> play('score', side(1, 1, 90), side(2, 1, 90)), () -> play('score', side(1, 0, 90), side(1, 0, 90))]);
		only('mp_different', [() -> play('score', side(2, 1, 79.999), side(1, 1, 90))], [() -> play('score', side(2, 1, 80), side(1, 1, 90)), () -> play('score', side(1, 1, 70), side(2, 1, 90))]);
		only('mp_damage', [() -> play('score', side(2, 0, 90), side(1, 100, 50))], [() -> play('score', side(2, 0, 90), side(1, 99, 50)), () -> play('score', side(2, 1, 90), side(1, 100, 50))]);
		only('mp_wrongrules', [() -> play('score', side(1, 1, 91), side(2, 2, 90)), () -> play('accuracy', side(2, 1, 89), side(1, 2, 90)), () -> play('misses', side(2, 2, 91), side(1, 1, 90))],
			[() -> play('score', side(1, 2, 91), side(2, 2, 90)), () -> play('competitive', side(1, 1, 90), side(2, 2, 91))]);
		only('mp_quantity', [() -> play('score', side(2, 2, 89), side(1, 1, 90))], [() -> play('score', side(2, 1, 89), side(1, 1, 90)), () -> play('competitive', side(2, 2, 89), side(1, 1, 90))]);
		only('mp_quality', [() -> play('accuracy', side(1, 2, 91), side(2, 1, 90))], [() -> play('accuracy', side(2, 2, 91), side(1, 1, 90)), () -> play('accuracy', side(1, 1, 91), side(2, 1, 90))]);
		only('mp_control', [() -> play('misses', side(1, 1, 89), side(2, 2, 90))], [() -> play('misses', side(1, 1, 90), side(2, 2, 90)), () -> play('misses', side(2, 1, 89), side(1, 2, 90))]);
		only('mp_draw', [() -> play('score', side(1, 1, 91), side(1, 2, 90)), () -> play('competitive', side(1, 1, 90), side(1, 1, 90)), () -> play('competitive', side(2, 2, 90), side(1, 1, 90)), () -> play('accuracy', side(1, 1, 90.001), side(2, 1, 90.002))], // the match goes by two decimals
			[() -> play('score', side(2, 1, 90), side(1, 1, 90))]);
		only('mp_perfectdraw', [() -> play('score', side(1, 0, 100), side(1, 0, 100)), () -> play('competitive', side(1, 0, 100), side(1, 0, 100))], [() -> play('score', side(1, 0, 100), side(2, 0, 100)), () -> play('score', side(1, 0, 99), side(1, 0, 99))]);
		reset();
		play('score', side(1, 1, 90), side(1, 1, 90));
		for (id in ['mp_win', 'mp_photo', 'mp_score1']) has(id, false, 'a tie is not a win');
	}

	// achievements that are a count
	static function counted()
	{
		for (id => n in ['mp_first' => 1, 'mp_10' => 10, 'mp_50' => 50, 'mp_100' => 100, 'mp_500' => 500]) after(id, n, i -> i % 3 == 0 ? win('score', 'p$i') : i % 3 == 1 ? lose('misses', 'p$i') : draw('score', 'p$i'));
		for (id => n in ['mp_win' => 1, 'mp_win50' => 50, 'mp_win250' => 250]) after(id, n, i -> { lose('score'); draw('accuracy'); win('score'); });
		for (rule => ids in ['score' => ['mp_score1', 'mp_score25'], 'accuracy' => ['mp_accuracy1', 'mp_accuracy25'], 'misses' => ['mp_misses1', 'mp_misses25']])
			for (n => id in [1 => ids[0], 25 => ids[1]]) after(id, n, i -> { for (other in LanProto.WIN_BY) if(other != rule) win(other); lose(rule); win(rule); });
		for (id => n in ['mp_compwin1' => 1, 'mp_compwin10' => 10, 'mp_compwin25' => 25, 'mp_compwin100' => 100, 'mp_compwin250' => 250]) after(id, n, i -> { win('score'); lose('competitive'); win('competitive'); });
		after('mp_comp1', 1, i -> { win('score'); lose('competitive'); });
		after('mp_songs', 25, i -> { win('score', 'Ana', 'base:song$i'); win('score', 'Ana', 'base:song$i'); play('score', side(1, 1, 90), side(2, 1, 90), 'Ana', 'base:lost$i'); });
		after('mp_fc25', 25, i -> { win('score'); play('score', side(1, 0, 90), side(2, 1, 90)); });
		after('mp_combo', 3, i -> play('score', side(1, 1, 90), side(2, 1, 90), {combo: [10, 999, 1000][i]}));
		after('mp_session', 10, i -> lose('score', 'p$i'));
		stats.session = 0; // another lobby
		check(LanRecord.count(stats, 'session') == 0 && stats.bestSession == 10, 'the lobby\'s matches');
		after('mp_host', 1, i -> { stats.hosted++; counts(); });
		after('mp_join', 1, i -> { stats.joined++; counts(); });
		after('mp_close', 3, i -> switch(i)
		{
			case 0: play('score', side(20001, 5, 90), side(20000, 5, 90));
			case 1: play('accuracy', side(1, 5, 90.05), side(1, 5, 90));
			default: play('misses', side(1, 4, 90), side(1, 5, 90));
		});

		// Competitive's scores
		after('mp_majority', 1, i -> { play('competitive', side(2, 1, 91), side(1, 2, 90)); play('competitive', side(2, 2, 91), side(1, 2, 90)); play('competitive', side(2, 2, 91), side(1, 1, 90)); });
		check(stats.narrow == 1 && stats.sweeps == 1 && stats.all.wins == 3, '3-0, 2-0 and 2-1');
		check(stats.categories.get('score') == 3 && stats.categories.get('accuracy') == 3 && stats.categories.get('misses') == 1, 'a tied stat is nobody\'s');
		after('mp_sweep', 1, i -> { play('competitive', side(2, 2, 91), side(1, 2, 90)); play('competitive', side(2, 1, 91), side(1, 2, 90)); });
		after('mp_sweep25', 25, i -> { lose('competitive'); win('competitive'); });
		reset();
		play('score', side(2, 1, 91), side(1, 2, 90));
		check(stats.sweeps == 0 && !stats.categories.exists('score'), 'only Competitive has sweeps');

		// every mode
		for (id => n in ['mp_modes1' => 1, 'mp_modes10' => 10, 'mp_modes50' => 50, 'mp_modes100' => 100])
		{
			reset();
			for (i in 0...n + 5) for (rule in LanProto.STATS) win(rule);
			for (i in 0...n - 1) win('competitive');
			lose('competitive');
			has(id, false, 'all but one');
			win('competitive');
			has(id, true, 'all');
		}

		// what doesn't count
		reset();
		var earned:Array<String> = play('competitive', side(2, 0, 100), side(1, 1, 90), 'Ana', 'base:fresh', {fair: false, combo: 2000, length: 600000.});
		check(earned.join(' ') == 'mp_endurance', 'a disqualified match earns only its completion: $earned');
		check(stats.all.matches == 1 && stats.all.wins == 0 && stats.songs.length == 0 && stats.bestCombo == 0 && stats.recent.length == 0, 'and counts only that');
		has('mp_first', true, 'completed');
		has('mp_win', false, 'disqualified');
	}

	static function sequences()
	{
		after('mp_streak3', 3, i -> win(LanProto.WIN_BY[i % 4]));
		after('mp_streak10', 10, i -> win('score'));
		after('mp_streak20', 20, i -> win('score'));
		check(stats.winStreak == 20 && stats.bestWinStreak == 20, 'a streak of 20');
		draw('score');
		check(stats.winStreak == 0 && stats.lossStreak == 0 && stats.bestWinStreak == 20, 'a draw ends it, and the longest stays');
		reset();
		for (i in 0...2) win('score');
		lose('score');
		win('score');
		has('mp_streak3', false, 'a loss between');

		function fc(misses:Int = 0) play('score', side(2, misses, 90), side(1, 3, 90));
		after('mp_fcstreak', 5, i -> fc());
		reset();
		for (i in 0...4) fc();
		fc(1);
		fc();
		has('mp_fcstreak', false, 'a miss between');

		after('mp_ruthless', 5, i -> { win('score'); win('competitive'); lose('misses'); }); // others in between don't matter
		reset();
		for (i in 0...4) win('competitive');
		play('competitive', side(2, 2, 91), side(1, 1, 90));
		win('competitive');
		has('mp_ruthless', false, 'a 2-1 between');
		after('mp_compstreak', 10, i -> { lose('score'); play('competitive', side(2, 2, 91), side(1, 1, 90)); });
		reset();
		for (i in 0...9) win('competitive');
		draw('competitive');
		win('competitive');
		has('mp_compstreak', false, 'a draw between');

		after('mp_persistent', 10, i -> lose('score'));
		check(stats.lossStreak == 10 && stats.worstLossStreak == 10, 'a losing streak');
		has('mp_redemption', false, 'not yet');
		win('score');
		has('mp_redemption', true, 'the win after ten losses');
		check(stats.lossStreak == 0 && stats.worstLossStreak == 10, 'a win ends it');
		reset();
		for (i in 0...9) lose('score');
		win('score');
		has('mp_redemption', false, 'after nine');
		for (i in 0...10) lose('score');
		draw('score');
		win('score');
		has('mp_redemption', false, 'after a draw');

		after('mp_versatile', 4, i -> win(LanProto.WIN_BY[i], 'p$i'));
		reset();
		for (rule in ['score', 'accuracy', 'misses', 'score']) win(rule);
		has('mp_versatile', false, 'only three');
		for (rule in ['accuracy', 'misses', 'competitive']) win(rule);
		has('mp_versatile', true, 'the last four');
		reset();
		for (rule in ['score', 'accuracy']) win(rule);
		lose('misses');
		for (rule in ['misses', 'competitive']) win(rule);
		has('mp_versatile', false, 'a loss between');
	}

	static function rivals()
	{
		check(LanRecord.plainName('  Ana B\t') == 'ana b' && LanRecord.plainName(null) == '', 'names');
		after('mp_rival10', 10, i -> { lose('score', i % 2 == 0 ? ' ANA ' : 'ana'); win('score', 'p$i'); });
		check(stats.foes.get('ana').all.matches == 10 && stats.foes.get('ana').name == 'ana', 'one player, by any spelling of the name');
		lose('score', ' Ana');
		check(stats.foes.get('ana').name == 'Ana', 'and the name as it is now');
		reset();
		for (i in 0...12) lose('score', '  ');
		check(!stats.foes.exists('') && stats.all.matches == 12, 'no name is nobody');
		has('mp_rival10', false, 'nobody');
		after('mp_rival50', 50, i -> win('score'));
		after('mp_rival_comp', 25, i -> { win('score'); lose('competitive'); });
		after('mp_dominating', 5, i -> { win('score'); lose('score', 'Bo'); });
		reset();
		for (i in 0...4) win('score');
		lose('score');
		win('score');
		has('mp_dominating', false, 'a loss between');

		reset();
		for (i in 0...9) win('score');
		for (i in 0...4) lose('score');
		lose('score', 'Bo');
		has('mp_rivalry', false, '9 won, 4 lost, and one to another');
		lose('score', 'ANA');
		has('mp_rivalry', true, '9 won, 5 lost');
		reset();
		for (i in 0...10) win('competitive');
		for (i in 0...9) lose('competitive');
		for (i in 0...9) lose('score');
		has('mp_ultimate', false, '10 won, 9 lost');
		lose('competitive');
		has('mp_ultimate', true, '10 won, 10 lost');

		after('mp_rules', 4, i -> { win(LanProto.WIN_BY[i]); lose('score'); win(LanProto.WIN_BY[3], 'Bo'); });
		after('mp_excuses', 4, i -> { win(LanProto.WIN_BY[i]); lose('score', 'Bo'); });
		reset();
		for (rule in ['score', 'accuracy', 'misses']) win(rule);
		lose('competitive');
		win('competitive');
		has('mp_excuses', false, 'a loss between');

		reset();
		lose('score');
		win('score', 'Bo');
		has('mp_revenge', false, 'another player');
		win('misses', ' ana');
		has('mp_revenge', true, 'the one who won');
		reset();
		lose('score');
		draw('score');
		win('score');
		has('mp_revenge', false, 'the last match was a draw');

		reset();
		lose('competitive');
		win('competitive', 'Bo');
		win('competitive');
		has('mp_tables', false, 'not the next match');
		lose('competitive');
		play('competitive', side(2, 2, 91), side(1, 1, 90));
		has('mp_tables', false, 'a 2-1');
		lose('competitive');
		win('competitive', 'ANA');
		has('mp_tables', true, 'the next match');
	}

	static function saves()
	{
		function again() stats = LanRecord.load(haxe.Unserializer.run(haxe.Serializer.run(stats))); // as a save keeps it

		check(LanRecord.load(null).all.matches == 0, 'a save of before multiplayer');
		var old:Dynamic = {all: {matches: 7, wins: 3, losses: 4, draws: 0}};
		stats = LanRecord.load(old);
		check(stats.all.matches == 7 && stats.songs.length == 0 && stats.recent.length == 0, 'a save with less in it');
		win('score');
		check(stats.all.matches == 8 && stats.all.wins == 4, 'goes on');

		after('mp_rivalry', 10, i -> { i < 5 ? win('score') : lose('score'); again(); });
		after('mp_versatile', 4, i -> { win(LanProto.WIN_BY[i]); again(); });
		after('mp_streak10', 10, i -> { win('score'); again(); });
		after('mp_modes1', 4, i -> { win(LanProto.WIN_BY[i]); again(); });
		reset();
		for (i in 0...10) lose('score');
		again();
		win('score');
		has('mp_redemption', true, 'after the game was closed');
		for (i in 0...30) win('score');
		check(stats.recent.length == 20, 'the recent matches are only so many');

		reset(); // an unlock is once, its match counts each time
		for (i in 0...3) play('score', side(2, 0, 90), side(1, 1, 90));
		check(Lambda.count(unlocked, id -> id == 'mp_flawless') == 1 && stats.all.matches == 3 && stats.songs.length == 1, 'the same song three times: three matches, one song');
	}
}
