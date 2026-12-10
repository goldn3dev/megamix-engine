package backend;

import backend.ModRuntime;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import sys.net.Address;
import sys.net.Host;
import sys.net.Socket;
import sys.net.UdpSocket;
import sys.thread.Deque;
import sys.thread.Thread;

typedef LanLobby = {name:String, ip:String, version:String, seen:Float}
typedef LanStats = {score:Int, misses:Int, accuracy:Float}
typedef LanSettings = {noDeath:Bool, speed:Float, winBy:String} // winBy: score, accuracy or misses

/**
	LAN play, 1v1, as Psych Online plays. A player opens a lobby, which the games of the others on the network find by themselves
	(as Minecraft's Open to LAN), and one of them joins. Then who opened it doesn't matter: either picks a song in Freeplay for both,
	either can swap sides, both start together once both have loaded, and each sees the other's score.
**/
class Lan
{
	public static inline var PORT:Int = 7766; // TCP: the match
	public static inline var FIND_PORT:Int = 7767; // UDP: lobby announcements
	static inline var TAG:String = 'MEGAMIXLAN1';

	public static var hosting(default, null):Bool = false;
	public static var connected(default, null):Bool = false;
	public static var rivalName(default, null):String = '';
	public static var status:String = '';
	public static var lobbies(default, null):Array<LanLobby> = [];
	public static var me(default, null):LanStats = null;
	public static var rival(default, null):LanStats = null;
	public static var pendingSong:Array<String> = null; // folder, song, difficulty: for Freeplay to start
	public static var pendingWheel:{names:Array<String>, pick:Int, from:String} = null; // the other player spun the wheel: for Freeplay to show
	// what the other player has, for the wheel (Freeplay's favorite keys: mod/song)
	public static var librarySent:Bool = false;
	public static var icon(default, null):String = null; // mine, as mod|icon ('' for the game's own)
	public static var rivalIcon(default, null):String = '|face';
	public static var settings:LanSettings = {noDeath: false, speed: 1, winBy: 'score'}; // the host's to change
	public static var joined:Bool = false; // someone just joined my lobby: it asks for the rules
	public static var spinOnOpen:Bool = false; // Freeplay spins the wheel as it opens
	static var myKeys:Array<String> = null;
	public static var rivalFavorites(default, null):Array<String> = [];
	public static var rivalSongs(default, null):Array<String> = null;

	static var inbox:Deque<Array<Dynamic>> = new Deque();
	static var server:Socket;
	static var socket:Socket;
	static var finder:UdpSocket;
	static var announcer:UdpSocket;
	static var gen:Int = 0; // messages from the threads of an earlier lobby or match are dropped
	static var hooked:Bool = false;
	static var clock:Float = 0;
	static var lastAnnounce:Float = -9;
	static var lastStats:Float = 0;
	static var lastSent:String = '';
	static var inSong:Bool = false;
	static var board:FlxText;
	static var boardState:flixel.FlxState;

	// starting together: the host says go once both have loaded the song
	static var started:Bool = false;
	static var sentReady:Bool = false;
	static var rivalReady:Bool = false;
	static var startFn:Void->Void = null;

	// tests run on one PC, where nothing needs the firewall's permission
	static var loopback(get, never):Bool;
	static function get_loopback():Bool return Sys.getEnv('MEGAMIX_LAN_LOOPBACK') != null;

	public static var opponent(default, null):Bool = false; // my side in the match

	/** Swaps both players' sides **/
	public static function swapSides()
	{
		opponent = !opponent;
		send(['side', opponent ? 'bf' : 'opponent']); // theirs
		status = sideText();
	}

	static function sideText():String
		return 'Playing with $rivalName: you are ' + (opponent ? 'the opponent' : 'BF');

	public static function myName():String
	{
		var name:String = Sys.getEnv('MEGAMIX_LAN_NAME'); // tests: tell two games on one PC apart
		if(name != null) return name;
		if(FlxG.save.data.lanName != null) return FlxG.save.data.lanName;
		return try Host.localhost() catch(e:Dynamic) 'MegaMix';
	}

	public static function setName(name:String)
	{
		FlxG.save.data.lanName = name;
		FlxG.save.flush();
	}

	public static function myIcon():String
	{
		if(icon == null) icon = FlxG.save.data.lanIcon != null ? FlxG.save.data.lanIcon : '|icon-bf';
		return icon;
	}

	public static function setIcon(spec:String)
	{
		icon = spec;
		FlxG.save.data.lanIcon = spec;
		FlxG.save.flush();
		send(['icon', spec]);
	}

	public static function setSettings(changed:LanSettings)
	{
		settings = changed;
		send(['settings', haxe.Json.stringify(settings)]);
	}

	/** Every song this game has, as Freeplay's favorite keys (mod/song), the same way Freeplay lists them **/
	public static function songKeys():Array<String>
	{
		if(myKeys != null) return myKeys;
		var keys:Array<String> = [];
		WeekData.reloadWeekFiles(false);
		for (name in WeekData.weeksList)
		{
			var week:WeekData = WeekData.weeksLoaded.get(name);
			if(week.songs == null) continue;
			#if CODENAME_ALLOWED if(week.folder != null && week.folder.length > 0 && ModRuntime.of(Mods.root(week.folder)) == CODENAME) continue; #end
			for (song in week.songs) keys.push((week.folder == null ? '' : week.folder) + '/' + Paths.formatToSongPath(song[0]));
		}
		#if CODENAME_ALLOWED
		for (mod in Mods.parseList().enabled)
			if(ModRuntime.of(mod) == CODENAME)
				for (song in ModRuntime.codenameSongs(mod)) keys.push(mod + '/' + Paths.formatToSongPath(song.id));
		#end
		Mods.loadTopMod();
		return myKeys = keys;
	}

	static function hook()
	{
		if(hooked) return;
		hooked = true;
		FlxG.signals.preUpdate.add(update);
	}

	/** Opens a lobby for others on the network to find and join **/
	public static function host()
	{
		leave();
		hook();
		try
		{
			server = new Socket();
			server.bind(new Host(loopback ? '127.0.0.1' : '0.0.0.0'), PORT);
			server.listen(1);
			announcer = new UdpSocket();
			announcer.setBroadcast(true);
		}
		catch(e:Dynamic)
		{
			closeAll();
			status = 'Could not open a lobby: $e';
			return;
		}
		hosting = true;
		lastAnnounce = -9;
		status = 'Lobby open as "${myName()}", waiting for someone to join';
		var s:Socket = server, g:Int = gen;
		Thread.create(() -> {
			while(true)
			{
				var c:Socket = try s.accept() catch(e:Dynamic) null;
				if(c == null) return; // the lobby closed
				inbox.add([g, 'accepted', c]);
			}
		});
	}

	/** Starts looking for lobbies on the network **/
	public static function find()
	{
		hook();
		if(finder != null) return;
		try
		{
			finder = new UdpSocket();
			finder.bind(new Host(loopback ? '127.0.0.1' : '0.0.0.0'), FIND_PORT);
		}
		catch(e:Dynamic)
		{
			finder = null;
			status = 'Could not look for lobbies: $e';
			return;
		}
		var f:UdpSocket = finder;
		Thread.create(() -> {
			var buf = haxe.io.Bytes.alloc(512);
			var from = new Address();
			while(true)
			{
				var n:Int = try f.readFrom(buf, 0, buf.length, from) catch(e:Dynamic) -1;
				if(n < 0) return; // stopped looking
				inbox.add([-1, 'lobby', buf.getString(0, n), from.getHost().toString()]);
			}
		});
	}

	public static function stopFinding()
	{
		if(finder != null) try finder.close() catch(e:Dynamic) {}
		finder = null;
		lobbies = [];
	}

	public static function join(lobby:LanLobby)
	{
		leave();
		hook();
		status = 'Joining ${lobby.name}...';
		var g:Int = gen;
		Thread.create(() -> {
			var s = new Socket();
			try s.connect(new Host(lobby.ip), PORT)
			catch(e:Dynamic)
			{
				inbox.add([g, 'failed', lobby.name]);
				return;
			}
			inbox.add([g, 'connected', s]);
		});
	}

	/** Leaves the match, or closes the lobby **/
	public static function leave()
	{
		if(connected) send(['bye']);
		gen++;
		closeAll();
		hosting = connected = false;
		rivalName = '';
		rival = null;
		status = '';
		pendingSong = null;
		pendingWheel = null;
		release();
	}

	static function closeAll()
	{
		for (s in [socket, server, announcer]) if(s != null) try s.close() catch(e:Dynamic) {}
		socket = server = null;
		announcer = null;
	}

	public static function send(parts:Array<Dynamic>)
	{
		if(socket == null) return;
		try
		{
			socket.output.writeString([for (p in parts) Std.string(p).split('\t').join(' ').split('\n').join(' ')].join('\t') + '\n');
			socket.output.flush();
		}
		catch(e:Dynamic) lost();
	}

	static function start(s:Socket)
	{
		socket = s;
		connected = true;
		rival = null;
		try s.setFastSend(true) catch(e:Dynamic) {}
		var g:Int = gen;
		Thread.create(() -> {
			try while(true) inbox.add([g, 'msg', s.input.readLine().split('\t'), s])
			catch(e:Dynamic) inbox.add([g, 'lost', s]);
		});
		send(['hello', myName(), states.MainMenuState.megaMixVersion, myIcon()]);
	}

	static function lost()
	{
		var who:String = rivalName.length > 0 ? rivalName : 'The other player';
		if(socket != null) try socket.close() catch(e:Dynamic) {}
		socket = null;
		connected = false;
		started = true;
		release();
		if(hosting) status = '$who left. The lobby is still open'; // its thread accepts the next one
		else status = 'Lost the connection to $who';
		rivalName = '';
	}

	/** The host's song for both: call before loading it **/
	public static function pickSong(folder:String, song:String, difficulty:String)
	{
		newSong();
		send(['song', folder, song, difficulty]);
	}

	public static function newSong()
	{
		started = sentReady = rivalReady = false;
		startFn = null;
		rival = null;
	}

	/** Called where the song's countdown would start: holds it until the other player has loaded too **/
	public static function holdStart(start:Void->Void):Bool
	{
		if(!connected || started) return false;
		if(!sentReady)
		{
			sentReady = true;
			send(['ready']);
		}
		if(rivalReady) // they loaded first: start now, as they do when my ready reaches them
		{
			started = true;
			return false;
		}
		startFn = start;
		return true;
	}

	static function release()
	{
		var f = startFn;
		startFn = null;
		if(f != null) f();
	}

	static function handle(m:Array<Dynamic>)
	{
		if(m[0] != gen && m[0] != -1)
		{
			if(m[2] is Socket) try cast(m[2], Socket).close() catch(e:Dynamic) {}
			return;
		}
		switch(m[1])
		{
			case 'lobby':
				var parts:Array<String> = cast(m[2], String).split('\t');
				if(parts[0] != TAG || parts.length < 3) return;
				var lobby:LanLobby = Lambda.find(lobbies, l -> l.ip == m[3] && l.name == parts[1]);
				if(lobby == null) lobbies.push(lobby = {name: parts[1], ip: m[3], version: parts[2], seen: 0});
				lobby.seen = clock;
			case 'accepted':
				if(connected) try cast(m[2], Socket).close() catch(e:Dynamic) {} // 1v1
				else start(m[2]);
			case 'connected':
				stopFinding();
				start(m[2]);
			case 'failed':
				status = 'Could not join ${m[2]}';
			case 'lost':
				if(m[2] == socket) lost();
			case 'msg':
				if(m[3] == socket) message(m[2]);
		}
	}

	static function message(m:Array<String>)
	{
		switch(m[0])
		{
			case 'hello':
				rivalName = m[1];
				rivalIcon = m[3] != null ? m[3] : '|face';
				if(hosting)
				{
					joined = true;
					send(['settings', haxe.Json.stringify(settings)]);
				}
				var version:String = m[2] != states.MainMenuState.megaMixVersion ? ' (they have v${m[2]}, you have v${states.MainMenuState.megaMixVersion})' : '';
				opponent = !hosting; // to start with
				librarySent = false;
				rivalFavorites = [];
				rivalSongs = null;
				status = sideText() + version;
			case 'song':
				newSong();
				pendingSong = [m[1], m[2], m[3]];
			case 'missing':
				status = '$rivalName does not have ${m[1]}';
				started = true; // don't wait for them
				release();
			case 'ready':
				rivalReady = true;
				if(startFn != null)
				{
					started = true;
					release();
				}
			case 'library':
				var library:Dynamic = haxe.Json.parse(m[1]);
				rivalFavorites = library.favorites;
				rivalSongs = library.songs;
			case 'wheel':
				pendingWheel = {pick: Std.parseInt(m[1]), names: haxe.Json.parse(m[2]), from: m[3]};
			case 'icon':
				rivalIcon = m[1];
			case 'settings':
				settings = haxe.Json.parse(m[1]);
			case 'side':
				opponent = m[1] == 'opponent';
				status = sideText();
			case 'quit':
				if(!started) { started = true; release(); }
			case 's':
				rival = {score: Std.parseInt(m[1]), misses: Std.parseInt(m[2]), accuracy: Std.parseFloat(m[3])};
			case 'bye':
				lost();
		}
	}

	static function update()
	{
		clock += FlxG.elapsed;
		var m:Array<Dynamic>;
		while((m = inbox.pop(false)) != null) handle(m);

		if(hosting && !connected && announcer != null && clock - lastAnnounce > 1.5)
		{
			lastAnnounce = clock;
			var bytes = haxe.io.Bytes.ofString([TAG, myName(), states.MainMenuState.megaMixVersion].join('\t'));
			var to = new Address();
			to.host = new Host(loopback ? '127.0.0.1' : '255.255.255.255').ip;
			to.port = FIND_PORT;
			try announcer.sendTo(bytes, 0, bytes.length, to) catch(e:Dynamic) {}
		}
		lobbies = [for (l in lobbies) if(clock - l.seen < 5) l];
		if(connected && rivalName.length > 0 && !librarySent) // what I have, for the songs both can play and the wheel
		{
			librarySent = true;
			var favorites:Array<String> = FlxG.save.data.favorites;
			send(['library', haxe.Json.stringify({favorites: favorites == null ? [] : favorites, songs: songKeys()})]);
		}

		var now:LanStats = stats();
		if(now != null)
		{
			me = now;
			inSong = true;
			if(connected && clock - lastStats > 0.25)
			{
				lastStats = clock;
				var line:String = '${now.score}\t${now.misses}\t${now.accuracy}';
				if(line != lastSent) send(['s', now.score, now.misses, now.accuracy]);
				lastSent = line;
			}
			if(board != null && FlxG.state == boardState) board.text = boardText();
		}
		else if(inSong)
		{
			inSong = false;
			board = null;
			if(connected && !started) send(['quit']); // left before it started: don't keep them waiting
		}
	}

	static function stats():LanStats
	{
		function percent(f:Float):Float return Math.isNaN(f) || f < 0 ? 0 : Math.floor(f * 10000) / 100;
		if(FlxG.state is states.PlayState)
		{
			var game:states.PlayState = cast FlxG.state;
			return {score: game.songScore, misses: game.songMisses, accuracy: percent(game.ratingPercent)};
		}
		#if CODENAME_ALLOWED
		if(FlxG.state is funkin.game.PlayState)
		{
			var game:funkin.game.PlayState = cast FlxG.state;
			return {score: game.songScore, misses: game.misses, accuracy: percent(game.accuracy)};
		}
		#end
		return null;
	}

	/** The in-song scoreboard, if there's a match **/
	public static function scoreboard():FlxText
	{
		if(!connected) return null;
		board = new FlxText(10, FlxG.height / 2 - 40, 420, '', 18);
		board.setFormat(backend.Paths.font('vcr.ttf'), 18, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		board.scrollFactor.set();
		boardState = FlxG.state;
		return board;
	}

	static function boardText():String
	{
		function line(name:String, s:LanStats):String return s == null ? '$name  -' : '$name  ${s.score}  ${s.misses} miss  ${s.accuracy}%';
		var text:String = line('YOU', me) + '\n' + line(rivalName.length > 0 ? rivalName.toUpperCase() : 'RIVAL', rival);
		if(!started && connected) text += '\nWaiting for ${rivalName}...';
		else if(!connected) text += '\n(disconnected)';
		return text;
	}

	/** One line for Freeplay **/
	public static function summary():String
	{
		if(!hosting && !connected) return status;
		var text:String = status;
		var result:String = lastResult();
		if(result != null) text += '   ' + result;
		return text;
	}

	/** Who won the last song, by the lobby's rule **/
	public static function lastResult():String
	{
		if(me == null || rival == null) return null;
		var won:Null<Bool> = iWon();
		return 'LAST SONG (by ${settings.winBy}): you ${showStat(me)}, $rivalName ${showStat(rival)}' + (won == true ? ' - YOU WON!' : won == false ? ' - they won' : ' - a tie');
	}

	/** Whether I won the last song by the lobby's rule: null for a tie, or without one **/
	public static function iWon():Null<Bool>
	{
		if(me == null || rival == null) return null;
		function value(s:LanStats):Float return settings.winBy == 'accuracy' ? s.accuracy : settings.winBy == 'misses' ? -s.misses : s.score;
		return value(me) == value(rival) ? null : value(me) > value(rival);
	}

	/** The number the lobby's rule goes by **/
	public static function showStat(s:LanStats):String
		return settings.winBy == 'accuracy' ? '${s.accuracy}%' : settings.winBy == 'misses' ? '${s.misses} misses' : '${s.score}';
}
