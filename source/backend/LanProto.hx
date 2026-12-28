package backend;

/**
	The parts of LAN play that need nothing of the game, so tools/lantest can test them alone (haxe --interp):
	which messages are well formed, the clock between the two PCs, how to correct a drift, and who won.
	tools/lanbot/lanbot.py speaks the same protocol.
**/
class LanProto
{
	public static inline var TAG:String = 'MEGAMIXLAN4'; // lobby announcements and the end of 'hello'; a protocol change changes it, so older games don't find newer lobbies, and a game that joins by address is turned away
	public static inline var MAX_PEOPLE:Int = 4; // in a lobby: who plays and up to two watching

	/**
		Each message's fields after its name: s text, i whole number, n number. More fields are let through, fewer are not.
		The match's messages start with the song's number (seq), so what's left of an earlier song is dropped.
	**/
	static final SHAPES:Map<String, String> = [
		// the lobby
		'hello' => 'sss', 'bye' => '', 'ping' => 'n', 'pong' => 'nnn', 'library' => 's', 'icon' => 's', 'settings' => 's',
		'chat' => 's', // a line of theirs (LanChat)
		'side' => 's', 'ask' => 'ss', 'doing' => 's', 'pick' => '', 'wheel' => 'iss',
		'iconask' => 's', // send me this icon's (mod|icon) picture, whoever has it on: my game doesn't have it (text: a whole number first would make it a song's)
		'iconpng' => 'ss', // my icon (mod|icon) and its PNG in base64, for the games that don't have it (see iconPng)
		'picture' => 's', // my picture, a small PNG in base64 (see iconPng): a song that shows its players sends it (Made in China)
		// a song
		'song' => 'isssn', 'missing' => 'is', 'cant' => 'is', 'quit' => 'i', 'ready' => 'i', 'go' => 'in', 'pos' => 'inn',
		's' => 'iiin', 'final' => 'iiin', 'pausing' => 'ii', 'pause' => 'in', 'resume' => 'i', 'go3' => 'inn', 'desync' => 'i',
		'note' => 'iini', 'skip' => 'i', // a note of theirs hit (1) or missed (0), at its time and lane; they want to skip the cutscene
		'getmod' => 'si', // what they do about my song's mod they don't have: asking, downloading (and %), no, failed, done
		'ring' => 'iin', // Triple Trouble: how many rings they have now, and the time of the one they just hit (-1 if none)
		'value' => 'isn', // a song's script: a named number of theirs that this game shows too (Frostbite's cold)
		'select' => 'iii', // a 3-way song's character select: the part the one picking now is on (LanProto.TRIO_PARTS), and 1 if they picked it
		'sendme' => 'isss', // LanFiles: send me your song's files (folder, song, a token my game's second connection gives)
		'filesgo' => 'si', // LanFiles: the picker's answer to this token: 1 ready (a guest end connects to the host), 0 it can't send (not on this network)
		// more than two in a lobby: the guests talk through the host
		'roster' => 'si', // the host: who's in the lobby and on which side (JSON), and which of them this guest is
		'from' => 'is' // the host passes on a guest's message: that guest's id, then the message itself
	];

	/** Whether a message is one this game knows, with every field it needs **/
	public static function valid(m:Array<String>):Bool
	{
		if(m == null || m.length < 1 || !SHAPES.exists(m[0])) return false;
		var shape:String = SHAPES.get(m[0]);
		if(m.length < shape.length + 1) return false;
		for (i in 0...shape.length)
		{
			var field:String = m[i + 1];
			switch(shape.charAt(i))
			{
				case 'i': if(Std.parseInt(field) == null || Std.string(Std.parseInt(field)) != StringTools.trim(field)) return false;
				case 'n': if(!finite(Std.parseFloat(field))) return false;
			}
		}
		return true;
	}

	/** Whether a message belongs to one song: its second field is that song's number **/
	public static function ofSong(m:Array<String>):Bool
	{
		var shape:String = SHAPES.get(m[0]);
		return shape != null && shape.charAt(0) == 'i' && m[0] != 'wheel' && m[0] != 'from'; // from: a guest's id
	}

	/** Whether a valid message is for now: a song's message must be about this song; a new song (or the wheel) must come from whoever picks **/
	public static function current(m:Array<String>, seq:Int, hosting:Bool, guestPicks:Bool):Bool
	{
		if(m[0] == 'song') return Std.parseInt(m[1]) > seq && (!hosting || guestPicks);
		if(m[0] == 'pick') return !hosting; // the host hands it over
		if(m[0] == 'wheel') return hosting == guestPicks; // the guest's only when it has the pick, the host's only when it hasn't handed it over
		return !ofSong(m) || Std.parseInt(m[1]) == seq;
	}

	/** Whether this game picks the next song: the host does, unless it handed the pick to the guest; not while the other is still in one **/
	public static function mayPick(hosting:Bool, guestPicks:Bool, rivalDoing:String):Bool
		return (hosting ? !guestPicks : guestPicks) && !BUSY.contains(rivalDoing);

	/** What the other player can be doing while a song isn't over for them **/
	public static final BUSY:Array<String> = ['loading', 'waiting', 'playing', 'paused', 'dead', 'done', 'downloading'];

	public static function finite(f:Float):Bool
		return !Math.isNaN(f) && Math.isFinite(f);

	static final RANKS:Array<String> = ['PERFECT', 'EXCELLENT', 'GREAT', 'GOOD', 'SHIT']; // the results screen's

	/** The rank at the end of a 'final': null if it has none (games up to v0.0.70-b5), or none this game knows **/
	public static function rank(m:Array<String>):String
		return RANKS.contains(m[5]) ? m[5] : null;

	/** The accuracy at the end of a 'final' as it is, where the one the match is decided by has two decimals: null if it has none (games up to v0.0.70-b7-hf1) **/
	public static function exact(m:Array<String>):Null<Float>
	{
		var f:Float = m.length > 6 ? Std.parseFloat(m[6]) : Math.NaN;
		return finite(f) && Math.abs(f - Std.parseFloat(m[4])) < 0.011 ? f : null;
	}

	// ___ a player's icon picture, sent to the games that don't have its mod: only a small PNG, decoded only in memory ___

	public static inline var ICON_MAX:Int = 256 * 1024; // bytes, both ways
	static inline var ICON_SIDE:Int = 2048; // pixels: a small PNG can still unpack to a huge picture

	/** An 'iconpng' picture: its PNG bytes, or null if it isn't a PNG of at most ICON_MAX bytes and ICON_SIDE pixels a side **/
	public static function iconPng(text:String):haxe.io.Bytes
	{
		if(text == null || text.length > Math.ceil(ICON_MAX / 3) * 4 || !~/^[A-Za-z0-9+\/]+={0,2}$/.match(text)) return null;
		var bytes:haxe.io.Bytes = try haxe.crypto.Base64.decode(text) catch(e:Dynamic) null;
		if(bytes == null || bytes.length > ICON_MAX || bytes.length < 33) return null;
		for (i => b in [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52]) // the PNG signature, then its IHDR chunk
			if(bytes.get(i) != b) return null;
		inline function int(at:Int):Int return (bytes.get(at) << 24) | (bytes.get(at + 1) << 16) | (bytes.get(at + 2) << 8) | bytes.get(at + 3);
		var width:Int = int(16), height:Int = int(20);
		return width < 1 || height < 1 || width > ICON_SIDE || height > ICON_SIDE ? null : bytes;
	}

	/** One line of a message: tab-separated fields, with no tabs or line breaks in them **/
	public static function line(parts:Array<Dynamic>):String
		return [for (p in parts) Std.string(p).split('\t').join(' ').split('\r').join(' ').split('\n').join(' ')].join('\t');

	// ___ correcting a drift: how far (ms) the joiner's song is behind the host's (negative: ahead) ___

	public static inline var PAUSE_DRIFT:Float = 3000; // more than this pauses both (a freeze or a dropped connection); less is only nudged: a jump in the song is worse than a while off the beat
	public static inline var STILL_DRIFT:Float = 8; // less than this is what measuring it wobbles by

	/** The pitch, times the song's speed, that catches up a small drift without a jump: at most 2% faster or slower, which isn't heard **/
	public static function nudge(drift:Float):Float
		return Math.abs(drift) < STILL_DRIFT ? 1 : 1 + Math.max(-0.02, Math.min(0.02, drift / 2000));

	/** A typed address as [host, port]: "name.ply.gg:12345", "1.2.3.4" (the game's port), "tcp://..." too; null if it isn't one **/
	public static function address(text:String):Array<String>
	{
		var t:String = text == null ? '' : StringTools.trim(text);
		if(t.indexOf('://') > -1) t = t.substr(t.indexOf('://') + 3);
		if(StringTools.endsWith(t, "/")) t = t.substr(0, t.length - 1);
		var colon:Int = t.lastIndexOf(':');
		var host:String = colon > -1 ? t.substr(0, colon) : t;
		var port:Null<Int> = colon > -1 ? Std.parseInt(t.substr(colon + 1)) : 7766;
		if(host.length < 1 || ~/[^A-Za-z0-9.\-]/.match(host) || port == null || port < 1 || port > 65535 || (colon > -1 && Std.string(port) != t.substr(colon + 1))) return null;
		return [host, Std.string(port)];
	}

	// ___ sending a song's files to the other game (LanFiles): only over the LAN, and nothing that runs outside the game ___

	public static inline var MAX_SEND:Float = 4e9; // bytes in one sending: a whole big mod
	public static inline var MAX_FILES:Int = 50000;
	static final PROGRAMS:Array<String> = ['exe', 'dll', 'ndll', 'so', 'dylib', 'bat', 'cmd', 'com', 'scr', 'pif', 'ps1', 'psm1', 'psd1', 'vbs', 'vbe',
		'js', 'jse', 'wsf', 'wsh', 'hta', 'msi', 'msp', 'cpl', 'lnk', 'url', 'reg', 'jar', 'sh', 'sys', 'drv', 'ocx', 'inf', 'scf', 'msc', 'appref-ms', 'application', 'gadget'];
	static final TEXT:Array<String> = ['json', 'lua', 'hx', 'hxs', 'hsc', 'hscript', 'txt', 'xml', 'frag', 'vert', 'glsl', 'ini', 'cfg', 'csv', 'yaml', 'yml'];
	static final SCRIPTS:Array<String> = ['lua', 'hx', 'hxs', 'hsc', 'hscript'];

	static function ext(path:String):String
	{
		var name:String = path.substr(path.lastIndexOf('/') + 1);
		return name.indexOf('.') < 0 ? '' : name.substr(name.lastIndexOf('.') + 1).toLowerCase();
	}

	/** A file compared by its content's hash; any other (images, audio, video), by its size **/
	public static function isText(path:String):Bool return TEXT.contains(ext(path));
	/** Code that runs in the game: the receiver is told how many come **/
	public static function isScript(path:String):Bool return SCRIPTS.contains(ext(path));

	/** Whether a path from the other game is one to write inside a mod's folder: relative, with no way out of it, and not a program or library **/
	public static function safePath(path:String):Bool
	{
		if(path == null || path.length < 1 || path.length > 240 || ~/[\x00-\x1F\\:*?"<>|]/.match(path)) return false;
		for (part in path.split('/')) // Windows drops a name's last dots and spaces ("x.exe." is x.exe) and has device names
			if(part.length < 1 || part == '.' || part == '..' || StringTools.endsWith(part, '.') || StringTools.endsWith(part, ' ') || ~/^(con|prn|aux|nul|com[0-9]|lpt[0-9])(\.|$)/i.match(part)) return false;
		return !PROGRAMS.contains(ext(path));
	}

	/** Whether an IPv4 address is on this network, not the internet: 10/8, 172.16/12, 192.168/16, 169.254/16; 127/8 only for tests on one PC, since a tunnel (playit.gg) comes in from there **/
	public static function lanAddress(ip:String, loopback:Bool):Bool
	{
		var b:Array<Null<Int>> = [for (part in (ip == null ? '' : ip).split('.')) Std.parseInt(part)];
		if(b.length != 4 || b.contains(null)) return false;
		return b[0] == 10 || (b[0] == 172 && b[1] >= 16 && b[1] <= 31) || (b[0] == 192 && b[1] == 168) || (b[0] == 169 && b[1] == 254) || (loopback && b[0] == 127);
	}

	// ___ who plays: a lobby's players by their order, those waiting at its end ___

	/** How to play: 1v1, 2v2, or one against two (the two's best decides their side) **/
	public static final MODES:Array<String> = ['1v1', '2v2', '1v2'];

	/** How many a mode needs in the lobby **/
	public static function needs(mode:String):Int
		return mode == '2v2' ? 4 : mode == '1v2' ? 3 : 2;

	/**
		Who plays which side (0 BF, 1 the opponent, -1 waits), from where everyone was, in the lobby's order: each keeps their side while it has
		room, a side short of players takes who has waited longest (the first waiting in the order), and the rest wait.
		1v2: the side with more players already is the two's (else the opponent's).
	**/
	public static function arrange(slots:Array<Int>, mode:String):Array<Int>
	{
		var caps:Array<Int> = mode == '2v2' ? [2, 2] : [1, 1];
		if(mode == '1v2') caps = slots.filter(s -> s == 0).length > slots.filter(s -> s == 1).length ? [2, 1] : [1, 2];
		var used:Array<Int> = [0, 0];
		var out:Array<Int> = [for (s in slots) if(s >= 0 && s < 2 && used[s] < caps[s]) { used[s]++; s; } else -1];
		for (i in 0...out.length)
			if(out[i] < 0) for (side in 0...2) if(used[side] < caps[side]) { used[side]++; out[i] = side; break; }
		return out;
	}

	/** King of the Hill after a song: who has waited longest plays BF, the king (who won) the opponent, and the loser waits last. order: everyone, those waiting in the order they wait **/
	public static function kingOfTheHill(order:Array<Int>, king:Int, loser:Int):Array<Int>
	{
		var waiting:Array<Int> = [for (id in order) if(id != king && id != loser) id];
		return waiting.length == 0 ? [loser, king] : [waiting[0], king].concat(waiting.slice(1)).concat([loser]);
	}

	/** A song of three parts, each on their own strumline (Hypno's Lullaby V2's Pasta Night), that two or three play (with two, the computer plays the third): its parts **/
	public static final TRIO_PARTS:Array<String> = ['LordX', 'MX', 'Hypno'];
	public static final TRIO_NAMES:Array<String> = ['Lord X', 'MX', 'Hypno'];
	/** Who picks their part first on its character select, by lobby side: the third player, BF, then the opponent **/
	public static final TRIO_TURNS:Array<Int> = [2, 0, 1];

	public static function trio(folder:String, song:String, codename:Bool):Bool
		return !codename && folder == 'Hypnos Lullaby V2' && song != null && StringTools.replace(song.toLowerCase(), ' ', '-') == 'pasta-night';

	/** Its sides, from the lobby's (in its order): the first opponent and the first BF keep theirs, whoever's next of the rest plays the third, the others watch **/
	public static function trioSlots(slots:Array<Int>):Array<Int>
	{
		var out:Array<Int> = [for (s in slots) -1];
		for (side in [1, 0]) for (i => s in slots) if(s == side) { out[i] = side; break; }
		for (side in [1, 0, 2]) if(!out.contains(side)) for (i in 0...slots.length) if(out[i] < 0) { out[i] = side; break; }
		return out;
	}

	/** A side's result: its best player's by the rule; null if nobody's **/
	public static function best<T:{score:Int, misses:Int, accuracy:Float}>(team:Array<T>, winBy:String):Null<T>
	{
		var top:Null<T> = null;
		for (s in team) if(s != null && (top == null || won(s, top, winBy) == true)) top = s;
		return top;
	}

	// ___ who won ___

	public static final STATS:Array<String> = ['score', 'accuracy', 'misses'];
	/** What a lobby can decide the winner by: one stat, or competitive, the most of the three **/
	public static final WIN_BY:Array<String> = STATS.concat(['competitive']);

	public static function value(score:Int, misses:Int, accuracy:Float, winBy:String):Float
		return winBy == 'accuracy' ? accuracy : winBy == 'misses' ? -misses : score;

	/** Whether the first player won by the rule: null for a tie **/
	public static function won(a:{score:Int, misses:Int, accuracy:Float}, b:{score:Int, misses:Int, accuracy:Float}, winBy:String):Null<Bool>
	{
		if(winBy == 'competitive')
		{
			var ours:Int = points(a, b), others:Int = points(b, a);
			return ours == others ? null : ours > others;
		}
		var mine:Float = value(a.score, a.misses, a.accuracy, winBy), theirs:Float = value(b.score, b.misses, b.accuracy, winBy);
		return mine == theirs ? null : mine > theirs;
	}

	/** How many of the three stats the first player won **/
	public static function points(a:{score:Int, misses:Int, accuracy:Float}, b:{score:Int, misses:Int, accuracy:Float}):Int
		return [for (stat in STATS) if(won(a, b, stat) == true) stat].length;

	/** How far ahead the first player is by the rule, from -1 (far behind) to 1, for the health bar. Halfway is 10% of the score, 5% of accuracy or 10 misses **/
	public static function lead(a:{score:Int, misses:Int, accuracy:Float}, b:{score:Int, misses:Int, accuracy:Float}, winBy:String):Float
	{
		if(winBy == 'competitive')
		{
			var all:Float = 0; // mostly how many stats they're ahead in; then how far
			for (stat in STATS)
			{
				var one:Float = lead(a, b, stat);
				all += (one > 0 ? 1 : one < 0 ? -1 : 0) + one / 3;
			}
			return all / 4;
		}
		if(winBy == 'accuracy') for (s in [a, b]) if(s.accuracy == 0 && s.misses == 0) return 0; // hasn't had a note yet
		var by:Float = value(a.score, a.misses, a.accuracy, winBy) - value(b.score, b.misses, b.accuracy, winBy);
		var half:Float = winBy == 'accuracy' ? 5 : winBy == 'misses' ? 10 : 0.1 * Math.max(10000, Math.max(Math.abs(a.score), Math.abs(b.score)));
		return by / (Math.abs(by) + half);
	}
}

/**
	The other PC's clock, from pings: four times per ping (NTP's way). t0 I sent it, t1 they got it, t2 they answered, t3 I got the answer;
	t1 and t3 are taken on the threads that read the sockets, so neither game's frames (or a song loading) are in them.
	The ping with the shortest round trip says the most: the offset is that one's.
**/
class LanClock
{
	static inline var KEEP:Int = 12;
	static inline var MAX_RTT:Float = 0.5; // seconds: longer says little about the clock

	var samples:Array<{offset:Float, rtt:Float}> = [];
	/** Their clock minus mine, in seconds **/
	public var offset(default, null):Float = 0;
	/** The shortest recent round trip, in seconds **/
	public var rtt(default, null):Float = 0;
	/** The last round trip, in seconds: what's shown as the ping **/
	public var last(default, null):Float = 0;
	public var known(get, never):Bool;

	public function new() {}

	function get_known():Bool
		return samples.length > 0;

	/** A ping's four times: false if it was thrown away **/
	public function add(t0:Float, t1:Float, t2:Float, t3:Float):Bool
	{
		var trip:Float = (t3 - t0) - (t2 - t1);
		if(LanProto.finite(trip) && trip >= 0) last = trip;
		if(!LanProto.finite(trip) || trip < 0 || trip > MAX_RTT || t3 - t0 > 5) return false;
		samples.push({offset: ((t1 - t0) + (t2 - t3)) / 2, rtt: trip});
		if(samples.length > KEEP) samples.shift();
		var best = samples[0];
		for (s in samples) if(s.rtt < best.rtt) best = s;
		offset = best.offset;
		rtt = best.rtt;
		return true;
	}

	/** One of their times, as mine **/
	public function toLocal(theirs:Float):Float
		return theirs - offset;
}
