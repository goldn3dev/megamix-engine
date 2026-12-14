import backend.LanProto;

/** Tests of LAN play's protocol and match logic (source/backend/LanProto.hx), without the game: run.sh **/
class LanProtoTest
{
	static var failed:Int = 0;
	static var passed:Int = 0;

	static function check(ok:Bool, what:String)
	{
		if(ok) passed++;
		else { failed++; Sys.println('FAIL: $what'); }
	}

	static function msg(line:String):Array<String> return line.split('\t');

	static function main()
	{
		// well formed, or dropped
		check(LanProto.valid(msg('hello\tAna\t0.0.70\t|icon-bf')), 'hello');
		check(!LanProto.valid(msg('hello\tAna')), 'hello without its version and icon');
		check(!LanProto.valid(msg('nonsense\t1')), 'an unknown message');
		check(!LanProto.valid([]), 'nothing');
		check(LanProto.valid(msg('bye')), 'bye');
		check(LanProto.valid(msg('s\t3\t-10\t2\t97.5')), 'stats, a negative score');
		check(!LanProto.valid(msg('s\t3\t12x\t2\t97.5')), 'stats, a score that is not a number');
		check(!LanProto.valid(msg('s\t3\t1.5\t2\t97.5')), 'stats, a score that is not whole');
		check(!LanProto.valid(msg('pos\t3\tNaN\t100')), 'pos at no time');
		check(!LanProto.valid(msg('pos\t3\t12.5')), 'pos, cut short');
		check(LanProto.valid(msg('pos\t3\t12.5\t-1800.25\textra')), 'pos with a field more');
		check(LanProto.valid(msg('song\t4\tmy mod\tBopeebo\tHard\t1.25')), 'song');
		check(!LanProto.valid(msg('song\tx\tmod\tBopeebo\tHard\t1')), 'song without its number');
		check(LanProto.valid(msg('pong\t1.5\t1000.25\t1000.26')), 'pong');
		check(LanProto.line(['a\tb', 'c\nd', 2.5]) == 'a b\tc d\t2.5', 'fields lose their tabs and line breaks');

		check(LanProto.rank(msg('final\t3\t100\t0\t97.5\tPERFECT')) == 'PERFECT', 'the rank in a final');
		check(LanProto.valid(msg('final\t3\t100\t0\t97.5')) && LanProto.rank(msg('final\t3\t100\t0\t97.5')) == null, 'an older game\'s final, with no rank');
		check(LanProto.rank(msg('final\t3\t100\t0\t97.5\tNOPE')) == null, 'a rank there isn\'t');

		check(LanProto.exact(msg('final\t3\t100\t0\t97.5\tPERFECT\t97.5049')) == 97.5049, 'the accuracy of a final, with all its decimals');
		for (last in ['', '\tPERFECT', '\tPERFECT\tx', '\tPERFECT\t98.2']) check(LanProto.exact(msg('final\t3\t100\t0\t97.5' + last)) == null, 'no exact accuracy, or not of this one: $last');

		check(LanProto.valid(msg('note\t3\t0\t1234.5\t2\t-1')), 'a missed note');
		check(!LanProto.valid(msg('note\t3\t0\t1234.5')), 'a note with no lane');
		check(!LanProto.current(msg('skip\t3'), 4, true, false), 'a skip of the last song\'s cutscene');

		// a song's messages: only the song that's on, only from who picks
		check(LanProto.current(msg('ready\t4'), 4, true, false), 'ready for this song');
		check(!LanProto.current(msg('ready\t3'), 4, true, false), 'ready for the last song');
		check(!LanProto.current(msg('quit\t3'), 4, false, false), 'a late quit of the last song');
		check(LanProto.current(msg('doing\tplaying'), 4, false, false), 'doing has no song number');
		check(LanProto.current(msg('song\t5\t\tBopeebo\tHard\t1'), 4, false, false), 'the guest takes the host\'s next song');
		check(!LanProto.current(msg('song\t4\t\tBopeebo\tHard\t1'), 4, false, false), 'the same song again');
		check(!LanProto.current(msg('song\t5\t\tBopeebo\tHard\t1'), 4, true, false), 'the host ignores a guest\'s song without the pick');
		check(LanProto.current(msg('song\t5\t\tBopeebo\tHard\t1'), 4, true, true), 'the host takes the song of a guest it handed the pick');
		check(!LanProto.current(msg('wheel\t0\t["A"]\tfavorites'), 4, true, false), 'the host ignores a guest\'s wheel');
		check(LanProto.current(msg('wheel\t0\t["A"]\tfavorites'), 4, false, false), 'the guest shows the host\'s wheel');
		check(!LanProto.current(msg('wheel\t0\t["A"]\tfavorites'), 4, false, true), 'the guest with the pick ignores the host\'s wheel');
		check(!LanProto.current(msg('pick'), 4, true, false), 'nobody hands the host the pick');

		// the health bar
		var ahead = {score: 110000, misses: 5, accuracy: 95.0}, behind = {score: 99000, misses: 15, accuracy: 90.0}, idle = {score: 0, misses: 0, accuracy: 0.0};
		for (rule in ['score', 'accuracy', 'misses'])
		{
			check(Math.abs(LanProto.lead(ahead, behind, rule) - 0.5) < 0.001, 'half ahead by $rule');
			check(LanProto.lead(behind, ahead, rule) == -LanProto.lead(ahead, behind, rule), 'the other player sees the opposite by $rule');
			check(LanProto.lead(idle, idle, rule) == 0, 'level by $rule');
		}
		check(LanProto.lead(ahead, idle, 'accuracy') == 0, 'nobody is behind on accuracy before their first note');

		// who picks
		check(LanProto.mayPick(true, false, 'menus'), 'the host picks');
		check(!LanProto.mayPick(false, false, 'menus'), 'the guest does not');
		check(!LanProto.mayPick(true, true, 'menus'), 'the host after handing the pick over');
		check(LanProto.mayPick(false, true, 'menus'), 'the guest with the pick');
		check(!LanProto.mayPick(true, false, 'playing'), 'not while the other is still in a song');
		check(!LanProto.mayPick(true, false, 'done'), 'not while the other is on the results');

		// the clock between two PCs: theirs is 1000.25 s ahead, the network 1 ms each way, give or take
		var clock = new LanClock();
		check(!clock.known, 'no pings, no clock');
		var offset:Float = 1000.25;
		var t:Float = 50;
		var trips:Array<Array<Float>> = [[0.004, 0.0006], [0.0011, 0.0009], [0.0005, 0.003], [0.001, 0.001], [0.002, 0.0007]]; // there, back
		for (trip in trips)
		{
			var t1:Float = t + trip[0] + offset, t2:Float = t1 + 0.016; // they answered a frame later
			clock.add(t, t1, t2, t2 - offset + trip[1]);
			t += 0.5;
		}
		check(clock.known, 'a clock');
		check(Math.abs(clock.offset - offset) < 0.0002, 'the offset to within 0.2 ms, from the shortest trip: ${clock.offset - offset}');
		check(Math.abs(clock.rtt - 0.002) < 0.00001, 'the shortest round trip: ${clock.rtt}');
		check(!clock.add(t, t + 2 + offset, t + 2 + offset, t + 4), 'a ping that took seconds (a song loading) is thrown away');
		check(!clock.add(t, t + offset, t + offset + 0.1, t + 0.05), 'a ping that came back before it was answered is thrown away');
		check(Math.abs(clock.toLocal(t + offset) - t) < 0.0002, 'their time as mine');

		// following the host
		check(LanProto.nudge(3) == 1, 'a drift under what measuring it wobbles by is left alone');
		check(LanProto.nudge(20) > 1 && LanProto.nudge(-20) < 1, 'behind plays faster, ahead slower');
		check(LanProto.nudge(150) <= 1.02 && LanProto.nudge(-150) >= 0.98, 'at most 2% either way');

		// an address typed in (Join by address)
		check(LanProto.address('abc-def.gl.at.ply.gg:41234').join(':') == 'abc-def.gl.at.ply.gg:41234', 'a playit.gg address');
		check(LanProto.address(' 192.168.1.5 ').join(':') == '192.168.1.5:7766', 'an IP alone: the default port');
		check(LanProto.address('tcp://x.ply.gg:5/').join(':') == 'x.ply.gg:5', 'tcp:// and a slash dropped');
		for (bad in ['', ':7766', 'host:', 'host:0', 'host:70000', 'host:12ab', 'ho st:1', 'a/b:1'])
			check(LanProto.address(bad) == null, 'not an address: "$bad"');

		// a song's files from the other game (LanFiles): only inside the mod, no programs, only over the LAN
		for (good in ['data/my-cover/my-cover-hard.json', 'songs/my-cover/Inst.ogg', 'scripts/a b.lua', 'images/characters/BF.png', 'Vs Sonic/packs/STORY MODE'])
			check(LanProto.safePath(good), 'a path to take: $good');
		for (bad in ['', '/etc/x', 'C:/x.txt', 'a/../../x.json', '../x', './x', 'a//b', 'a\\b.json', 'x.exe', 'lib/x.DLL', 'lime.ndll', 'run.bat', 'x.ps1', 'x.exe.', 'x.exe ',
			'data/con.json', 'NUL', 'a/b:stream', 'a\nb', 'evil.js', 'x.lnk'])
			check(!LanProto.safePath(bad), 'a path to refuse: "$bad"');
		for (ip in ['10.0.0.2', '172.16.5.1', '172.31.255.255', '192.168.1.20', '169.254.3.4'])
			check(LanProto.lanAddress(ip, false), 'on the LAN: $ip');
		for (ip in ['8.8.8.8', '172.32.0.1', '172.15.0.1', '100.64.1.1', '192.169.0.1', '127.0.0.1', '', null, '1.2.3', 'a.b.c.d'])
			check(!LanProto.lanAddress(ip, false), 'not on the LAN: $ip');
		check(LanProto.lanAddress('127.0.0.1', true), 'loopback, in tests on one PC');
		check(LanProto.isText('data/x/x-hard.JSON') && !LanProto.isText('songs/x/Inst.ogg') && LanProto.isScript('scripts/a.hx'), 'text files are compared by content');
		check(LanProto.valid(msg('sendme\t3\tMy Mod\tMy Cover\tabcd')) && LanProto.valid(msg('filesgo\tabcd\t1')) && !LanProto.valid(msg('filesgo\tabcd')), 'sendme, filesgo');
		check(LanProto.valid(msg('song\t3\tMy Mod\tMy Cover\tHard\t1\t0\t[["data/a.json",5,"0A0B0C0D"]]')), 'a song with its files');

		// who won
		var a = {score: 50000, misses: 3, accuracy: 91.5}, b = {score: 52000, misses: 9, accuracy: 88.0};
		check(LanProto.won(a, b, 'score') == false, 'by score');
		check(LanProto.won(a, b, 'accuracy') == true, 'by accuracy');
		check(LanProto.won(a, b, 'misses') == true, 'by misses: fewer wins');
		check(LanProto.won(a, a, 'score') == null, 'a tie');
		check(LanProto.won(a, b, 'competitive') == true && LanProto.won(b, a, 'competitive') == false, 'competitive: two of the three');
		check(LanProto.points(a, b) == 2 && LanProto.points(b, a) == 1, 'competitive: 2-1');
		check(LanProto.won(a, {score: 60000, misses: 3, accuracy: 80.0}, 'competitive') == null, 'competitive: one each and one level');
		check(LanProto.lead(a, b, 'competitive') > 0 && LanProto.lead(a, a, 'competitive') == 0, 'competitive: the health bar');

		// more than two: teams, who plays, King of the Hill
		check(LanProto.best([a, b], 'accuracy') == a && LanProto.best([a, b], 'score') == b && LanProto.best([], 'score') == null, 'a team is its best player');
		check(LanProto.valid(msg('roster\t[]\t2')) && LanProto.current(msg('roster\t[]\t2'), 0, false, false) && LanProto.current(msg('from\t2\tready\t3'), 0, false, false) && LanProto.valid(msg('from\t2\tready\t3')) && !LanProto.valid(msg('from\tx\tready')), 'roster, from');
		check(LanProto.arrange([-1, -1, -1], '1v1').join(',') == '0,1,-1', '1v1: the first two play');
		check(LanProto.arrange([1, -1, 0, -1], '1v1').join(',') == '1,-1,0,-1', 'sides stay');
		check(LanProto.arrange([0, 1, -1, -1], '2v2').join(',') == '0,1,0,1', '2v2: the waiting fill both sides');
		check(LanProto.arrange([0, 1, -1, -1], '1v2').join(',') == '0,1,1,-1', '1v2: the opponent side is the two');
		check(LanProto.arrange([0, 0, 1, -1], '1v2').join(',') == '0,0,1,-1', '1v2: or BF\'s, when it has two already');
		check(LanProto.arrange([0, 0, 1, 1], '1v1').join(',') == '0,-1,1,-1', 'back to 1v1: the extras wait');
		check(LanProto.kingOfTheHill([1, 2, 3, 4], 2, 1).join(',') == '3,2,4,1', 'King of the Hill: who waited longest plays BF, the king the opponent, the loser waits last');
		check(LanProto.needs('2v2') == 4 && LanProto.needs('1v2') == 3 && LanProto.needs('1v1') == 2, 'how many a mode needs');
		check(LanProto.trioSlots([0, 1, -1, -1]).join(',') == '0,1,2,-1', 'Pasta Night: BF, the opponent, the first waiting plays the third');
		check(LanProto.trioSlots([0, 0, 1, 1]).join(',') == '0,2,1,-1', 'Pasta Night from 2v2: the second BF plays the third');
		check(LanProto.trioSlots([-1, 1, 0]).join(',') == '2,1,0', 'Pasta Night: everyone plays');
		check(LanProto.trioSlots([0, 1, 1]).join(',') == '0,1,2', 'Pasta Night from 1v2');
		check(LanProto.trio('Hypnos Lullaby V2', 'Pasta Night', false) && LanProto.trio('Hypnos Lullaby V2', 'pasta-night', false) && !LanProto.trio('Hypnos Lullaby', 'pasta-night', false) && !LanProto.trio('Hypnos Lullaby V2', 'pasta-night', true), 'which song is three players');

		// a player's icon picture: only a small PNG
		function png(width:Int, height:Int, size:Int):String
		{
			var b = haxe.io.Bytes.alloc(size);
			var head:Array<Int> = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, width >> 24, (width >> 16) & 255, (width >> 8) & 255, width & 255, height >> 24, (height >> 16) & 255, (height >> 8) & 255, height & 255];
			for (i => v in head) b.set(i, v);
			return haxe.crypto.Base64.encode(b);
		}
		check(LanProto.iconPng(png(300, 150, 600)) != null && LanProto.iconPng(png(300, 150, 600)).length == 600, 'an icon picture');
		check(LanProto.iconPng(png(300, 150, LanProto.ICON_MAX + 1)) == null, 'too big');
		check(LanProto.iconPng(png(30000, 150, 600)) == null && LanProto.iconPng(png(0, 150, 600)) == null, 'too wide to unpack, or none');
		check(LanProto.iconPng(haxe.crypto.Base64.encode(haxe.io.Bytes.ofString('GIF89a' + StringTools.lpad('', ' ', 60)))) == null, 'not a PNG');
		check(LanProto.iconPng('not base64!') == null && LanProto.iconPng(null) == null && LanProto.iconPng('') == null, 'not base64');
		check(LanProto.valid(msg('iconask\tmod|icon-a')) && !LanProto.ofSong(msg('iconask\t2')) && LanProto.valid(msg('iconpng\tmod|icon-a\tAAAA')) && !LanProto.valid(msg('iconpng\tmod|icon-a')), 'iconask, iconpng: not a song\'s');

		Sys.println('$passed passed, $failed failed');
		Sys.exit(failed == 0 ? 0 : 1);
	}
}
