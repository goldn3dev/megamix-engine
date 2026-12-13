package backend;

import backend.LanProto;
import backend.ModRuntime;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import haxe.Timer;
import sys.net.Address;
import sys.net.Host;
import sys.net.Socket;
import sys.net.UdpSocket;
import sys.thread.Deque;
import sys.thread.Thread;

typedef LanLobby = {name:String, ip:String, version:String, seen:Float, ?port:Int} // port: one typed in (a tunnel such as playit.gg), else PORT
typedef LanStats = {score:Int, misses:Int, accuracy:Float, ?exact:Null<Float>, ?rank:String} // exact: the accuracy with all its decimals; the rank: only at the song's end
typedef LanSettings = {speed:Float, winBy:String} // winBy: one of LanProto.WIN_BY. Nobody dies in a match

/**
	LAN play, 1v1, as Psych Online plays. A player opens a lobby, which the games of the others on the network find by themselves
	(as Minecraft's Open to LAN), and one of them joins. The host picks the songs (or hands the next pick to the guest), either can swap
	sides, both load the song and start its countdown at the same moment, the guest's song follows the host's, and each sees the other's score.
	The messages are in LanProto; tools/lanbot/lanbot.py is a stand-in player that speaks them.
**/
class Lan
{
	#if SMOKE_TEST // tests can run beside a real lobby or bot: MEGAMIX_LAN_PORT moves both ports
	public static var PORT:Int = Sys.getEnv('MEGAMIX_LAN_PORT') == null ? 7766 : Std.parseInt(Sys.getEnv('MEGAMIX_LAN_PORT'));
	public static var FIND_PORT:Int = PORT + 1;
	#else
	public static inline var PORT:Int = 7766; // TCP: the match
	public static inline var FIND_PORT:Int = 7767; // UDP: lobby announcements
	#end
	static inline var LOAD_TIMEOUT:Float = 90; // seconds for the other game to load a song (a big Codename mod takes a while)
	static inline var GO_TIMEOUT:Float = 10; // seconds for the host's go, once both have loaded
	static inline var FINAL_TIMEOUT:Float = 20; // seconds the results wait for the other player's
	static inline var START_LEAD:Float = 0.4; // seconds from the host's go to both countdowns: the go's trip and a frame or two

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
	public static var settings:LanSettings = {speed: 1, winBy: 'competitive'}; // the host's to change
	public static var joined:Bool = false; // someone just joined my lobby: it asks for the rules
	public static var spinOnOpen:Bool = false; // Freeplay spins the wheel as it opens
	static var myKeys:Array<String> = null;
	public static var rivalFavorites(default, null):Array<String> = [];
	public static var rivalSongs(default, null):Array<String> = null;
	/** The mod downloader's list (GitHub), to offer the mod of a song the other player picked. Only its folders come from them, never a link **/
	public static var catalog(default, null):Dynamic = null;
	/** My last pick, and the pick to make again once the other player has downloaded its mod: folder, song, difficulty **/
	static var lastPick:Array<String> = null;
	public static var repick:Array<String> = null;
	/** This game is asked to download, or is downloading, the mod of the other player's song: they can't pick meanwhile **/
	static var gettingModNow:Bool = false;
	/** The other game can take a song's files over the LAN (LanFiles): Freeplay lists the songs it doesn't have too **/
	public static var rivalTakesFiles(default, null):Bool = false;
	static var joinPort:Int = PORT; // the host's, for LanFiles' second connection

	/** The host handed the next pick to the guest: one song, then the host picks again **/
	public static var guestPicks(default, null):Bool = false;
	/** The song's number: every message about a song carries it, so what's left of an earlier one is dropped **/
	public static var seq(default, null):Int = 0;
	/** The speed both play the song at: the lobby's, or 1 for a Codename song, which can't change speed **/
	public static var matchSpeed(default, null):Float = 1;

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
	static var sync:LanClock = new LanClock();
	static var lastPing:Float = -9;

	// starting together: both say ready once loaded, the host says when (its clock), both start the countdown then
	static var started:Bool = false;
	static var sentReady:Bool = false;
	static var rivalReady:Bool = false;
	static var startFn:Void->Void = null;
	public static var loadingSong(default, null):Bool = false; // from picking a song until its PlayState opens
	static var aborted:Bool = false; // the other game won't play this song
	static var heldFrames:Int = 0; // 'ready' waits out the song's first frames, which can stall while it finishes loading
	static var waitSince:Float = -1;
	static var bothReadySince:Float = -1;
	static var goAt:Float = -1; // my clock: when both countdowns start
	static var playSeq:Int = -1; // the song this game is in
	static var leaveNow:String = null; // leave the song, saying this: from update, never from inside a state's create

	// the end: each says how it went, and the results wait for both
	static var myFinal:LanStats = null;
	static var rivalFinal:LanStats = null;
	static var finishedAt:Float = -1;

	// for the achievements
	static var recorded:Bool = false; // this match counted
	static var behind:Float = 0; // how far my score was behind in the second half, at most: 0.2 is 20% of theirs
	static var songLength:Float = 0;
	static var longestCombo:Int = 0;

	/** Leaves the song as the pause menu's exit does: each PlayState sets its own **/
	public static var leaveSong:Void->Void = null;

	// what the other player is doing (loading, waiting, playing, paused, dead, done, menus), for the scoreboard and Freeplay
	public static var rivalDoing(default, null):String = '';
	static var doing:String = '';

	// the guest's song follows the host's: small drifts by playing a little faster or slower, a hitch's by a jump
	static var hostPos:{at:Float, pos:Float} = null; // the host's song position at a time of my clock
	/** The other player is tools/lanbot: it runs no scripts (intros, cutscenes), so this game keeps the song's time even as the guest **/
	public static var rivalIsBot(default, null):Bool = false;
	static function leads():Bool
		return hosting || rivalIsBot;
	static var lastPos:Float = -9;
	static var lastSync:Float = -99;
	/** The games came apart: both pause, and go on together by themselves once both have **/
	public static var syncing(default, null):Bool = false;
	static var pitch:Float = 1;
	public static var drift(default, null):Float = 0; // ms the guest's song is behind the host's

	/** The other player's notes as they hit or miss them (hit, the note's time, its lane, its Codename strumline or -1): each PlayState sets its own **/
	public static var onRivalNote:(Bool, Float, Int, Int)->Void = null;
	/** Their notes are being told this song: their side waits for those instead of hitting everything by itself **/
	public static var watching(default, null):Bool = false;
	static var skipVoted:Bool = false; // this player wants to skip the cutscene
	static var rivalSkip:Bool = false; // the other one does

	// pausing: held for 2 seconds pauses both games; both resume together, 3 seconds after both said so, at the same spot
	public static inline var PAUSE_HOLD:Float = 2;
	static var holdSince:Float = -1;
	public static var rivalPausing(default, null):Bool = false;
	static var pauseWanted:Bool = false;
	static var pausedNow:Bool = false;
	static var pausePos:Null<Float> = null;
	static var rivalPausePos:Null<Float> = null;
	public static var wantResume(default, null):Bool = false;
	static var rivalWantsResume:Bool = false;
	static var resumeAt:Float = -1;
	static var resumePos:Null<Float> = null;
	static var autoPauseWas:Bool = false;

	// tests run on one PC, where nothing needs the firewall's permission
	static var loopback(get, never):Bool;
	static function get_loopback():Bool return Sys.getEnv('MEGAMIX_LAN_LOOPBACK') != null;

	public static var opponent(default, null):Bool = false; // my side in the match

	/** Seconds, on a clock that doesn't jump: both the pings' times and when to start **/
	static inline function now():Float return Timer.stamp();

	/** The guest wants to swap sides: the host does it, or doesn't **/
	public static var swapAsked(default, null):Bool = false;
	/** The guest wants to pick the next song: the same **/
	public static var pickAsked(default, null):Bool = false;

	/** Swaps both players' sides. The guest asks for it, or takes that back **/
	public static function swapSides()
	{
		if(!hosting)
		{
			swapAsked = !swapAsked;
			send(['ask', 'swap', swapAsked ? 'yes' : 'no']);
			status = swapAsked ? 'Asked $rivalName to swap sides' : sideText();
			return;
		}
		swapAsked = false;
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
		if(!hosting) return;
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
		now(); // its clock starts here
		FlxG.signals.preUpdate.add(update);
		FlxG.signals.postUpdate.add(followHost); // after the song's update: its position is this frame's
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
		#if ACHIEVEMENTS_ALLOWED MegaAchievements.lobbyEntered(true); #end
		lastAnnounce = -9;
		status = 'Lobby open as "${myName()}" on port $PORT, waiting for someone to join';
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
		joinPort = lobby.port != null ? lobby.port : PORT;
		var g:Int = gen;
		Thread.create(() -> {
			var s = new Socket();
			try s.connect(new Host(lobby.ip), lobby.port != null ? lobby.port : PORT) // Host looks a name up, on this thread
			catch(e:Dynamic)
			{
				inbox.add([g, 'failed', lobby.name]);
				return;
			}
			inbox.add([g, 'connected', s]);
		});
	}

	/** Joins a lobby over the internet, at an address typed in: a name or IP, and a port if it isn't PORT (playit.gg gives one). False if it isn't one **/
	public static function joinAddress(text:String):Bool
	{
		var a:Array<String> = LanProto.address(text);
		if(a == null) return false;
		join({name: a.join(':'), ip: a[0], version: '', seen: 0, port: Std.parseInt(a[1])});
		return true;
	}

	/** Leaves the match, or closes the lobby: nothing of it is left for the next one **/
	public static function leave()
	{
		if(connected) send(['bye']);
		#if SMOKE_TEST flushDelayed(true); #end
		#if ACHIEVEMENTS_ALLOWED MegaAchievements.lobbyLeft(); #end
		gen++;
		closeAll();
		hosting = connected = false;
		rivalName = '';
		status = '';
		me = rival = null;
		pendingSong = null;
		pendingWheel = null;
		settings = {speed: 1, winBy: 'competitive'};
		joined = spinOnOpen = librarySent = guestPicks = swapAsked = pickAsked = false;
		rivalFavorites = [];
		rivalSongs = null;
		ModRuntime.lan.clear();
		lastPick = repick = null;
		gettingModNow = rivalTakesFiles = false;
		LanFiles.stop();
		rivalIcon = '|face';
		rivalIsBot = false;
		doing = rivalDoing = '';
		opponent = false;
		seq = 0;
		sync = new LanClock();
		clearMatch();
		loadingSong = false;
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
		#if SMOKE_TEST
		if(DELAY > 0 || JITTER > 0) // tests: a slow, uneven network
		{
			var due:Float = Math.max(lastDue, now() + DELAY + Math.random() * JITTER);
			delayed.push({due: lastDue = due, line: LanProto.line(parts)});
			return;
		}
		#end
		write(LanProto.line(parts));
	}

	static function write(line:String)
	{
		if(socket == null) return;
		try
		{
			socket.output.writeString(line + '\n');
			socket.output.flush();
		}
		catch(e:Dynamic) lost();
	}

	#if SMOKE_TEST
	static final DELAY:Float = Sys.getEnv('MEGAMIX_LAN_DELAY_MS') == null ? 0 : Std.parseFloat(Sys.getEnv('MEGAMIX_LAN_DELAY_MS')) / 1000;
	static final JITTER:Float = Sys.getEnv('MEGAMIX_LAN_JITTER_MS') == null ? 0 : Std.parseFloat(Sys.getEnv('MEGAMIX_LAN_JITTER_MS')) / 1000;
	static var delayed:Array<{due:Float, line:String}> = [];
	static var lastDue:Float = 0;
	static function flushDelayed(all:Bool = false)
		while(delayed.length > 0 && (all || delayed[0].due <= now())) write(delayed.shift().line);
	#end

	static function start(s:Socket)
	{
		socket = s;
		connected = true;
		rival = null;
		doing = rivalDoing = ''; // each tells the other again
		seq = 0; // a new pair counts its songs from the start
		guestPicks = false;
		sync = new LanClock();
		lastPing = -9;
		try s.setFastSend(true) catch(e:Dynamic) {}
		var g:Int = gen;
		Thread.create(() -> {
			// when each line came in, on this thread: the game's frames, and a song loading, aren't in the pings' times
			try while(true)
			{
				var line:String = readLine(s.input);
				inbox.add([g, 'msg', line.split('\t'), s, now()]);
			}
			catch(e:Dynamic) inbox.add([g, 'lost', s]);
		});
		send(['hello', myName(), states.MainMenuState.megaMixVersion, myIcon()]);
		withCatalog(() -> {});
	}

	/** Runs once the mod list is in (fetched once per game); not at all if it can't be **/
	public static function withCatalog(then:Void->Void)
	{
		if(catalog != null) return then();
		MegaUpdater.fetchCatalog(function(list, error)
		{
			if(error != null) return;
			catalog = list;
			then();
		});
	}

	static inline var MAX_LINE:Int = 1 << 20; // bytes: a song list is a few dozen KB; a longer line is someone trying to fill the memory

	/** A line from the other game, at most MAX_LINE long (a longer one ends the connection) **/
	static function readLine(input:haxe.io.Input):String
	{
		var buf = new haxe.io.BytesBuffer();
		while(true)
		{
			var c:Int = input.readByte();
			if(c == 10) break;
			if(buf.length >= MAX_LINE) throw 'a message too long';
			buf.addByte(c);
		}
		var line:String = buf.getBytes().toString();
		return StringTools.endsWith(line, '\r') ? line.substr(0, line.length - 1) : line;
	}

	/** Text from the other game that is only shown: one line, not too long **/
	static function shown(text:String, max:Int = 100):String
		return text == null ? '' : ~/[\x00-\x1F]/g.replace(text, ' ').substr(0, max);

	static function lost()
	{
		var who:String = rivalName.length > 0 ? rivalName : 'The other player';
		if(socket != null) try socket.close() catch(e:Dynamic) {}
		socket = null;
		connected = false;
		if(startFn != null) // waiting for them to load: the song starts alone
		{
			started = true;
			release();
		}
		rivalDoing = '';
		rivalPausing = false;
		guestPicks = swapAsked = pickAsked = false;
		watching = false;
		LanFiles.stop();
		setPitch(1);
		if(hosting) status = '$who left. The lobby is still open'; // its thread accepts the next one
		else status = 'Lost the connection to $who';
		rivalName = '';
	}

	/** Whether this game picks the next song: the host does, unless it handed the pick to the guest; not while the other is still in a song **/
	public static function canPick():Bool
		return connected && LanProto.mayPick(hosting, guestPicks, rivalDoing);

	/** Why this game can't pick now, for the menus **/
	public static function pickText():String
	{
		if(!connected) return '';
		if(LanProto.BUSY.contains(rivalDoing)) return 'Waiting for $rivalName (${doingText(rivalDoing)})';
		if(hosting) return guestPicks ? '$rivalName picks the next song' : 'You pick the song';
		return guestPicks ? 'Your pick! You pick the next song' : '${rivalName} (the host) picks the song';
	}

	/** The host gives the next pick to the guest: that one song. The guest asks for it, or takes that back **/
	public static function passPick()
	{
		if(!connected || guestPicks) return;
		if(!hosting)
		{
			pickAsked = !pickAsked;
			send(['ask', 'pick', pickAsked ? 'yes' : 'no']);
			status = pickAsked ? 'Asked $rivalName to pick the next song' : '';
			return;
		}
		pickAsked = false;
		guestPicks = true;
		send(['pick']);
		status = '$rivalName picks the next song';
	}

	/** The picker's song for both: call before loading it. False if this game can't pick now **/
	public static function pickSong(folder:String, song:String, difficulty:String, codename:Bool):Bool
	{
		if(!canPick()) return false;
		#if SMOKE_TEST debug.SmokeTest.lanLog('PICK $folder/$song/$difficulty codename=$codename'); #end
		seq++;
		matchSpeed = codename ? 1 : settings.speed;
		if(!hosting) guestPicks = false; // the guest's one pick
		LanFiles.sending = false;
		newSong();
		send(['song', seq, folder, song, difficulty, matchSpeed, codename ? 1 : 0, LanFiles.songList(folder, song, codename)]); // the last: for the other game to see whether its copy is the same
		lastPick = [folder, song, difficulty, codename ? '1' : '0'];
		return true;
	}

	static function newSong()
	{
		clearMatch();
		loadingSong = true;
		swapAsked = pickAsked = false;
		pendingWheel = null;
		me = rival = null;
	}

	static function clearMatch()
	{
		started = sentReady = rivalReady = aborted = false;
		watching = skipVoted = rivalSkip = false;
		health = 1;
		startFn = null;
		heldFrames = 0;
		lastSent = '';
		waitSince = bothReadySince = goAt = finishedAt = -1;
		myFinal = rivalFinal = null;
		recorded = false;
		behind = 0;
		hostPos = null;
		lastPos = -9;
		lastSync = -99;
		syncing = false;
		drift = 0;
		leaveNow = null;
		pauseWanted = pausedNow = wantResume = rivalWantsResume = rivalPausing = false;
		pausePos = rivalPausePos = resumePos = null;
		resumeAt = holdSince = -1;
	}

	/** This game doesn't have the other's song **/
	public static function missing(song:String)
	{
		loadingSong = false;
		note('this game does not have $song');
		send(['missing', seq, song]);
	}

	/** The mods to download for a song the other player picked from a mod this game doesn't have: the folder's (and its other part's), from the mod list; null if it isn't there **/
	public static function modsToGet(folder:String):Array<Dynamic>
	{
		if(catalog == null || folder == null || folder.length < 1 || MegaUpdater.modInstalled(folder)) return null;
		var want:Array<String> = [folder, Mods.PARTS.get(folder)].concat([for (part => whole in Mods.PARTS) if(whole == folder) part]);
		var found:Array<Dynamic> = [for (mod in states.ModDownloaderState.catalogMods(catalog)) if(want.contains(mod.folder) && !MegaUpdater.modInstalled(mod.folder)) mod];
		return Lambda.exists(found, mod -> mod.folder == folder) ? found : null;
	}

	/** Whether the other game could take a song of mine over the LAN, from a mod (not the game's own) **/
	public static function rivalTakes(folder:String):Bool
		return rivalTakesFiles && folder != null && folder.length > 0 && LanFiles.onLan();

	/** Whether the other player could download the mod of a song of mine: in the mod list, and none of its songs in theirs (Freeplay offers it) **/
	public static function rivalCanGet(folder:String):Bool
	{
		if(catalog == null || rivalSongs == null || folder == null || folder.length < 1) return false;
		if(!Lambda.exists(states.ModDownloaderState.catalogMods(catalog), mod -> mod.folder == folder)) return false;
		return !Lambda.exists(rivalSongs, key -> StringTools.startsWith(key, folder + '/'));
	}

	/** Getting the mod of the other player's song: asking, downloading (progress 0 to 1), no, failed or done. They see it in their lobby **/
	public static function gettingMod(what:String, progress:Float = 0)
	{
		#if SMOKE_TEST if(what != 'downloading') debug.SmokeTest.lanLog('GETMOD sends $what'); #end
		gettingModNow = what == 'asking' || what == 'downloading';
		if(!gettingModNow)
		{
			if(what == 'done')
			{
				myKeys = null; // the new songs go in the list they get
				librarySent = false;
			}
			if(connected) setDoing('menus'); // before 'done': they pick again at once
		}
		send(['getmod', what, Math.floor(progress * 100)]);
	}

	/** This game couldn't load the song: the other one doesn't start it alone **/
	public static function cantLoad(song:String, error:String = '')
	{
		if(!loadingSong && startFn == null) return;
		loadingSong = false;
		aborted = true;
		note('could not load $song $error');
		send(['cant', seq, song]);
		status = 'Could not load $song';
	}

	// why a song didn't go on, in crash/lan.txt: the lobby only shows the last one
	static function note(why:String)
	{
		#if SMOKE_TEST debug.SmokeTest.lanLog('OUT $why'); #end
		try
		{
			if(!sys.FileSystem.exists('crash')) sys.FileSystem.createDirectory('crash');
			var file = sys.io.File.append('crash/lan.txt', false);
			file.writeString('${Date.now()}: ${BotPlayer.on ? 'the bot' : 'player'}, song $seq: $why (${Type.getClassName(Type.getClass(FlxG.state))}, last: ${FreezeLog.note})\n');
			file.close();
		}
		catch(e:Dynamic) {}
	}

	// the other game won't play this song: out of it
	static function abort(why:String)
	{
		note(why);
		status = why;
		pendingSong = null;
		loadingSong = false;
		aborted = true;
		if(inSong || startFn != null) leaveNow = why; // still loading: holdStart leaves once it's there
		startFn = null;
	}

	/** Called where the song's countdown would start: holds it until both have loaded and the host says go **/
	public static function holdStart(start:Void->Void):Bool
	{
		if(!connected) return false;
		if(aborted)
		{
			if(leaveNow == null) leaveNow = status;
			return true;
		}
		if(started) return false;
		startFn = start;
		if(waitSince < 0) waitSince = now();
		return true;
	}

	static function release()
	{
		var f = startFn;
		startFn = null;
		if(f != null) f();
	}

	/** Out of the song, back to the lobby, saying why **/
	static function giveUp(why:String)
	{
		if(connected && !aborted) send(['quit', seq]);
		abort(why);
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
				if(parts[0] != LanProto.TAG || parts.length < 3) return;
				var lobby:LanLobby = Lambda.find(lobbies, l -> l.ip == m[3] && l.name == parts[1]);
				if(lobby == null) lobbies.push(lobby = {name: parts[1], ip: m[3], version: parts[2], seen: 0});
				lobby.seen = clock;
			case 'accepted':
				if(connected && LanFiles.accepted(m[2])) return; // the other game's second connection, for a song's files
				if(connected || inSong || loadingSong) try cast(m[2], Socket).close() catch(e:Dynamic) {} // 1v1, and not into a song that's on
				else start(m[2]);
			case 'connected':
				stopFinding();
				start(m[2]);
			case 'failed':
				status = 'Could not join ${m[2]}';
			case 'lost':
				if(m[2] == socket) lost();
			case 'msg':
				if(m[3] == socket && LanProto.valid(m[2])) message(m[2], m[4]); // anything else is dropped
			case 'files':
				LanFiles.handle(m[2]);
		}
	}

	static function message(m:Array<String>, arrived:Float)
	{
		inline function f(i:Int):Float return Std.parseFloat(m[i]);
		inline function n(i:Int):Int return Std.parseInt(m[i]);
		if(!LanProto.current(m, seq, hosting, guestPicks)) return; // an earlier song's, or a pick from who doesn't pick

		switch(m[0])
		{
			case 'hello':
				rivalName = shown(m[1], 20);
				rivalIcon = m[3]; // LobbyState only shows an icon this game has
				rivalIsBot = m[4] == 'bot';
				if(hosting)
				{
					joined = true;
					send(['settings', haxe.Json.stringify(settings)]);
				}
				var version:String = m[2] != states.MainMenuState.megaMixVersion ? ' (they have v${shown(m[2], 20)}, you have v${states.MainMenuState.megaMixVersion})' : '';
				opponent = !hosting; // to start with
				#if ACHIEVEMENTS_ALLOWED if(!hosting) MegaAchievements.lobbyEntered(false); #end
				swapAsked = pickAsked = false;
				librarySent = false;
				rivalFavorites = [];
				rivalSongs = null;
				rivalTakesFiles = false;
				status = sideText() + version;
			case 'ping':
				send(['pong', m[1], arrived, now()]);
			case 'pong':
				sync.add(f(1), f(2), f(3), arrived);
			case 'pick':
				guestPicks = true;
				pickAsked = false;
				if(!aborted) status = '$rivalName lets you pick the next song'; // not over why the last song didn't go on (the lobby says who picks anyway)
			case 'song':
				guestPicks = false;
				seq = n(1);
				matchSpeed = Math.max(0.25, Math.min(4, f(5)));
				newSong();
				if(Std.string(m[6]) == '1') ModRuntime.lan.set(m[2], CODENAME); // a mod with both engines' files that their game plays with Codename: so does this one, or its song isn't found
				pendingSong = [m[2], m[3], m[4], m[6] == '1' ? '1' : '0', m[7]]; // a Codename song in their game (which version of its mod to offer); its files (LanFiles)
				if(inSong) leaveNow = '$rivalName picked ${m[3]}'; // still in a song here: out of it, into theirs
			case 'missing':
				abort('$rivalName does not have ${shown(m[2])}');
			case 'cant':
				abort('$rivalName could not load ${shown(m[2])}');
			case 'quit':
				if(myFinal == null) abort('$rivalName left the song');
			case 'ready':
				rivalReady = true;
			case 'go':
				if(!hosting) goAt = sync.known ? sync.toLocal(f(2)) : now() + START_LEAD; // no clock yet (no ping came back): as if it came at once
			case 'pos':
				if(!leads() && sync.known) hostPos = {at: sync.toLocal(f(2)), pos: f(3)};
			case 's':
				if(rivalFinal == null) rival = {score: n(2), misses: n(3), accuracy: f(4)};
			case 'note':
				watching = true;
				if(onRivalNote != null && stats() != null) onRivalNote(m[2] == '1', f(3), n(4), m[5] == null ? -1 : n(5)); // a note can outlast the song
			case 'ring':
				if(inSong && states.PlayState.instance != null) states.PlayState.instance.callOnLuas('onRivalRing', [n(2), f(3)]);
			case 'value':
				if(inSong && states.PlayState.instance != null) states.PlayState.instance.callOnScripts('onRivalValue', [m[2], f(3)]);
			case 'skip':
				rivalSkip = true;
			case 'final':
				rival = rivalFinal = {score: n(2), misses: n(3), accuracy: f(4), exact: LanProto.exact(m), rank: LanProto.rank(m)};
				record();
			case 'doing':
				rivalDoing = m[1];
				if(m[1] != 'playing') rivalPausing = false;
			case 'pausing':
				rivalPausing = m[2] == '1';
			case 'pause':
				rivalPausePos = f(2);
				rivalPausing = false;
				if(!pausedNow)
				{
					pauseWanted = true;
					rivalWantsResume = false;
				}
			case 'desync':
				syncing = true;
				if(!pausedNow) pauseWanted = true;
			case 'resume':
				rivalWantsResume = true;
				checkResume();
			case 'go3':
				if(pausedNow && resumeAt < 0)
				{
					resumeAt = sync.known ? sync.toLocal(f(2)) : now() + 3;
					resumePos = f(3);
				}
			case 'library':
				try
				{
					var library:Dynamic = haxe.Json.parse(m[1]);
					rivalFavorites = [for (key in (library.favorites:Array<Dynamic>)) Std.string(key)];
					rivalSongs = [for (key in (library.songs:Array<Dynamic>)) Std.string(key)];
					rivalTakesFiles = library.files == 1;
				}
				catch(e:Dynamic) {}
			case 'wheel':
				try
				{
					var names:Array<String> = [for (name in (haxe.Json.parse(m[2]):Array<Dynamic>)) Std.string(name)];
					if(names.length > 0 && n(1) >= 0 && n(1) < names.length) pendingWheel = {pick: n(1), names: names, from: m[3]};
				}
				catch(e:Dynamic) {}
			case 'icon':
				rivalIcon = m[1];
			case 'getmod': // they didn't have my song's mod: what they're doing about it
				#if SMOKE_TEST if(m[1] != 'downloading') debug.SmokeTest.lanLog('GETMOD got ${m[1]}'); #end
				var song:String = lastPick != null ? lastPick[1] : 'the song';
				if(LanFiles.sending) switch(m[1]) // they asked this game for its song's files
				{
					case 'asking': status = '$rivalName does not have your copy of $song: offering to send it';
					case 'downloading': status = 'Sending $song to $rivalName ' + bar(n(2));
					case 'no': status = '$rivalName did not take your copy of $song';
					case 'failed': status = 'Could not send $song to $rivalName';
				}
				else switch(m[1])
				{
					case 'asking': status = '$rivalName does not have $song: asking them to download its mod';
					case 'downloading': status = '$rivalName is downloading the mod for $song ' + bar(n(2));
					case 'no': status = '$rivalName did not want to download the mod for $song';
					case 'failed': status = '$rivalName could not download the mod for $song';
				}
				if(m[1] == 'done')
				{
					status = LanFiles.sending ? '$rivalName has $song: starting it' : '$rivalName got the mod: starting $song';
					repick = lastPick; // LobbyState and Freeplay pick it again
					lastPick = null;
				}
			case 'settings':
				if(hosting) return; // the host's to set
				try
				{
					var changed:Dynamic = haxe.Json.parse(m[1]);
					var speed:Float = changed.speed, winBy:String = changed.winBy;
					if(LanProto.finite(speed) && speed >= 0.25 && speed <= 4 && LanProto.WIN_BY.contains(winBy)) settings = {speed: speed, winBy: winBy};
				}
				catch(e:Dynamic) {}
			case 'ask':
				var yes:Bool = m[2] == 'yes';
				if(!hosting) return;
				if(m[1] == 'swap') swapAsked = yes;
				else if(m[1] == 'pick') pickAsked = yes && !guestPicks;
				status = !yes ? sideText() : m[1] == 'swap' ? '$rivalName wants to swap sides' : '$rivalName wants to pick the next song';
			case 'sendme':
				LanFiles.asked(m[2], m[3], m[4]);
			case 'filesgo':
				LanFiles.go(m[1]);
			case 'side':
				swapAsked = false;
				opponent = m[1] == 'opponent';
				status = sideText();
			case 'bye':
				lost();
		}
	}

	static function update()
	{
		clock += FlxG.elapsed;
		#if SMOKE_TEST flushDelayed(); #end
		var m:Array<Dynamic>;
		while((m = inbox.pop(false)) != null) handle(m);

		if(hosting && !connected && !inSong && !loadingSong && announcer != null && clock - lastAnnounce > 1.5)
		{
			lastAnnounce = clock;
			var bytes = haxe.io.Bytes.ofString([LanProto.TAG, myName(), states.MainMenuState.megaMixVersion].join('\t'));
			var to = new Address();
			to.host = new Host(loopback ? '127.0.0.1' : '255.255.255.255').ip;
			to.port = FIND_PORT;
			try announcer.sendTo(bytes, 0, bytes.length, to) catch(e:Dynamic) {}
		}
		lobbies = [for (l in lobbies) if(clock - l.seen < 5) l];
		if(LanFiles.swapped && !connected && !inSong && !loadingSong) LanFiles.restore(); // the match is over: another game's files leave my mods
		if(connected && rivalName.length > 0 && !librarySent) // what I have, for the songs both can play and the wheel
		{
			librarySent = true;
			var favorites:Array<String> = FlxG.save.data.favorites;
			send(['library', haxe.Json.stringify({favorites: favorites == null ? [] : favorites, songs: songKeys(), files: 1})]); // files: it takes a song's files (LanFiles)
		}

		if(connected && now() - lastPing > 0.5) // tiny, and often: the clock between the two stays right
		{
			lastPing = now();
			send(['ping', lastPing]);
		}

		var live:LanStats = stats();
		var over:Bool = (FlxG.state is states.ResultsState) || (myFinal != null && !(FlxG.state is states.LobbyState) && !(FlxG.state is states.FreeplayState));
		if(connected) setDoing(gettingModNow ? 'downloading' : live != null ? songDoing() : over ? 'done' : loadingSong ? 'loading' : 'menus');
		if(connected && FlxG.autoPause) // a game that stops when it isn't the focused window falls behind the other; unfocused it still drops to focusLostFramerate
		{
			autoPauseWas = true;
			FlxG.autoPause = false;
		}
		else if(!connected && autoPauseWas)
		{
			autoPauseWas = false;
			FlxG.autoPause = true;
		}

		#if ACHIEVEMENTS_ALLOWED
		if(FlxG.state is states.ResultsState ? !(cast FlxG.state:states.ResultsState).secret : FlxG.state is states.LobbyState || FlxG.state is states.FreeplayState || FlxG.state is states.MainMenuState)
			MegaAchievements.showEarned(); // not before the results tell who won
		#end

		if(live != null)
		{
			if(!inSong) playSeq = seq;
			if(myFinal == null) me = live;
			var winning:Float = me == null || rival == null ? 1 : 1 + 0.9 * LanProto.lead(me, rival, settings.winBy);
			health += (winning - health) * (1 - Math.exp(-FlxG.elapsed * 4));
			if(connected && started && myFinal == null && rival != null && rival.score > 0 && songEnd() > 0 && rawPos() >= songEnd() / 2)
				behind = Math.max(behind, 1 - live.score / rival.score);
			inSong = true;
			loadingSong = false;
			if(connected && myFinal == null && clock - lastStats > 0.25)
			{
				lastStats = clock;
				var line:String = '${live.score}\t${live.misses}\t${live.accuracy}';
				if(line != lastSent) send(['s', seq, live.score, live.misses, live.accuracy]);
				lastSent = line;
			}
			if(startFn != null) waitToStart();
			if(leaveNow != null && leaveSong != null)
			{
				status = leaveNow;
				leaveNow = null;
				var leave = leaveSong;
				leave();
			}
			if(board != null && FlxG.state == boardState) board.text = boardText();
		}
		else if(inSong)
		{
			inSong = false;
			board = null;
			leaveSong = null;
			onRivalNote = null;
			startFn = null;
			leaveNow = null;
			pauseWanted = pausedNow = false;
			holdSince = -1;
			if(connected && myFinal == null && !aborted && playSeq == seq) send(['quit', seq]); // left the song: they don't wait for me, or play on alone
		}
	}

	// held at the countdown: ready once the first frames are over, the host's go, then the countdown at the moment it said
	static function waitToStart()
	{
		var t:Float = now();
		if(FlxG.keys.justPressed.ESCAPE || (Controls.instance != null && Controls.instance.BACK)) return giveUp('You left before the song started');
		if(!sentReady && ++heldFrames >= 3)
		{
			sentReady = true;
			send(['ready', seq]);
		}
		if(sentReady && rivalReady && bothReadySince < 0) bothReadySince = t;
		if(hosting && bothReadySince >= 0 && goAt < 0)
		{
			goAt = t + START_LEAD + sync.rtt;
			send(['go', seq, goAt]);
		}
		if(goAt >= 0 && t >= goAt)
		{
			started = true;
			var late:Float = (t - goAt) * 1000 * rate();
			release();
			setPos(rawPos() + late - FlxG.elapsed * 1000 * rate()); // started a frame (or a stall) after the moment: as if on it, less the frame the song's update adds
			return;
		}
		if(!rivalReady && t - waitSince > LOAD_TIMEOUT) giveUp('$rivalName took too long to load the song');
		else if(bothReadySince >= 0 && t - bothReadySince > GO_TIMEOUT) giveUp('$rivalName never started the song');
	}

	static function stats():LanStats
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

	/** The song ended here: how it went, for both results screens **/
	public static function finish()
	{
		if(!connected || myFinal != null || !started) return;
		var done:LanStats = stats();
		if(done == null) return;
		done.rank = rank();
		me = myFinal = done;
		finishedAt = now();
		songLength = songEnd();
		longestCombo = maxCombo();
		send(['final', seq, done.score, done.misses, done.accuracy, done.rank, done.exact]);
		record();
	}

	// both finished: the match counts, once, whatever happens after that
	static function record()
	{
		if(recorded || myFinal == null || rivalFinal == null) return;
		recorded = true;
		#if ACHIEVEMENTS_ALLOWED
		MegaAchievements.matchEnd({winBy: settings.winBy, me: myFinal, rival: rivalFinal, name: rivalName, song: null, length: songLength, behind: behind, combo: longestCombo, fair: matchSpeed >= 1});
		#end
	}

	// how long the song is
	static function songEnd():Float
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

	static function maxCombo():Int
	{
		#if CODENAME_ALLOWED if(FlxG.state is funkin.game.PlayState) return @:privateAccess cast(FlxG.state, funkin.game.PlayState).__maxCombo; #end
		return cast(FlxG.state, states.PlayState).maxCombo;
	}

	// my rank, decided here once, so both results screens show the same
	static function rank():String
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

	/** The results wait for the other player's, while they're still playing **/
	public static function awaitingFinal():Bool
		return connected && myFinal != null && rivalFinal == null && ['waiting', 'playing', 'paused'].contains(rivalDoing) && now() - finishedAt < FINAL_TIMEOUT;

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
		if(connected && rivalDoing != 'playing' && rivalDoing.length > 0) text += '  (' + doingText(rivalDoing) + ')';
		if(!started && connected) text += startFn == null ? '' : goAt >= 0 ? '\nStarting together...' : rivalReady ? '\nStarting...' : '\nWaiting for ${rivalName} to load...\n(ESCAPE: leave)';
		else if(!connected) text += '\n(disconnected)';
		if(matchSpeed != settings.speed) text += '\nA Codename song: played at ${matchSpeed}x';
		if(holdSince >= 0) text += '\nHOLD TO PAUSE: ' + Std.int(Math.min(PAUSE_HOLD, Sys.time() - holdSince) * 10) / 10 + ' / $PAUSE_HOLD';
		if(rivalPausing) text += '\n${rivalName} is pausing...';
		return text;
	}

	/** A progress bar for the status line: [#####-----] 50% **/
	public static function bar(percent:Float):String
	{
		var filled:Int = Std.int(Math.max(0, Math.min(20, percent / 5)));
		return '[' + StringTools.lpad('', '#', filled) + StringTools.lpad('', '-', 20 - filled) + '] ${Std.int(percent)}%';
	}

	static function doingText(what:String):String
		return switch(what)
		{
			case 'loading': 'loading the song';
			case 'waiting': 'loaded, waiting';
			case 'paused': 'paused';
			case 'dead': 'died';
			case 'done': 'finished';
			case 'menus': 'in the menus';
			case 'downloading': 'getting a mod';
			default: what;
		}

	static function setDoing(what:String)
	{
		if(what == doing) return;
		doing = what;
		send(['doing', what]);
	}

	static function songDoing():String
	{
		if(myFinal != null) return 'done';
		var sub = FlxG.state.subState;
		if(sub != null && Type.getClassName(Type.getClass(sub)).indexOf('GameOver') >= 0) return 'dead';
		if(pausedNow) return 'paused';
		return started ? 'playing' : 'waiting';
	}

	// ___ the song's clock, in whichever engine plays it: the same for both players, whatever their own note offset ___

	static function rate():Float
		return FlxG.state is states.PlayState ? cast(FlxG.state, states.PlayState).playbackRate : 1;

	@:access(states.PlayState)
	static function songRunning():Bool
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

	static function countingDown():Bool
	{
		#if CODENAME_ALLOWED if(FlxG.state is funkin.game.PlayState) return cast(FlxG.state, funkin.game.PlayState).startingSong; #end
		return FlxG.state is states.PlayState && cast(FlxG.state, states.PlayState).startingSong;
	}

	/** Where the song is, in its audio's time: Codename's songPosition takes the player's own note offset off, which isn't the song's **/
	static function rawPos():Float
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
	static function setPos(time:Float)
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
	static function seek(time:Float)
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
	static function setPitch(to:Float)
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

	/** Each frame, after the song's update: the host (or a game against the bot) tells where its song is, the other follows **/
	static function followHost()
	{
		if(!connected || !started || myFinal != null || !songRunning())
		{
			if(pitch != 1 && FlxG.sound.music != null) setPitch(1);
			return;
		}
		var t:Float = now();
		if(leads())
		{
			if(t - lastPos > 0.25)
			{
				lastPos = t;
				send(['pos', seq, t, rawPos()]);
			}
			return;
		}
		if(hostPos == null) return;
		drift = hostPos.pos + (t - hostPos.at) * 1000 * rate() - rawPos();
		#if SMOKE_TEST if(Math.floor(t) != Math.floor(t - FlxG.elapsed)) debug.SmokeTest.lanLog('SYNC drift ${Math.round(drift)} pitch $pitch countdown ${countingDown()}'); #end
		if(countingDown()) // no audio yet: just its clock
		{
			if(Math.abs(drift) > LanProto.STILL_DRIFT) setPos(rawPos() + drift);
			return;
		}
		if(Math.abs(drift) > LanProto.PAUSE_DRIFT && t - lastSync > 10) // a freeze or a dropped connection: both pause and count back in
		{
			lastSync = t;
			setPitch(1);
			syncing = pauseWanted = true;
			send(['desync', seq]);
			return;
		}
		setPitch(LanProto.nudge(drift));
	}

	/** This player hit or missed a note (its time, lane, and Codename strumline): the other game shows it **/
	public static function sendNote(hit:Bool, time:Float, lane:Int, line:Int = -1)
		if(connected && started) send(['note', seq, hit ? 1 : 0, Math.round(time * 100) / 100, lane, line]);

	/** Called by Triple Trouble's ring script: how many this player has now, and the time of the one just hit (-1 if none) **/
	public static function sendRing(rings:Int, time:Float)
		if(connected && started) send(['ring', seq, rings, Math.round(time * 100) / 100]);

	/** Called by a song's script: a number of this player's that the other game's scripts get in onRivalValue(name, value) **/
	public static function sendValue(name:String, value:Float)
		if(connected && started) send(['value', seq, name, value]);

	// ___ cutscenes: skipped only once both want to ___

	/** Whether the cutscene that's on skips now: this player just asked to (or asked before), and so did the other, or they're past it **/
	public static function skip(asked:Bool):Bool
	{
		if(!connected) return asked;
		if(BotPlayer.on && rivalSkip) asked = true; // the bot has no opinion
		if(asked && !skipVoted)
		{
			skipVoted = true;
			send(['skip', seq]);
		}
		if(!skipVoted || !(rivalSkip || rivalIsBot || (started ? rivalFinal != null : rivalReady))) return false;
		skipVoted = rivalSkip = false; // the next cutscene's another vote
		return true;
	}

	/** What the vote says now, or null **/
	public static function skipText():String
		return !connected ? null : skipVoted ? 'Skip cutscene: 1/2 (waiting for $rivalName)' : rivalSkip ? '$rivalName wants to skip (1/2): hold SPACE' : null;

	public static function clearSkip()
		skipVoted = rivalSkip = false;

	// ___ pausing ___

	/** Each frame while the pause key could pause: true once it has been held long enough **/
	public static function holdToPause(held:Bool):Bool
	{
		if(!held)
		{
			if(holdSince >= 0) send(['pausing', seq, 0]);
			holdSince = -1;
			return false;
		}
		if(holdSince < 0)
		{
			holdSince = Sys.time();
			send(['pausing', seq, 1]);
		}
		if(Sys.time() - holdSince < PAUSE_HOLD) return false;
		holdSince = -1;
		return true;
	}

	/** The other player paused: true once, for this game to pause too **/
	public static function takePause():Bool
	{
		if(!pauseWanted) return false;
		pauseWanted = false;
		return true;
	}

	/** The LAN pause menu opened **/
	public static function onPaused()
	{
		pausedNow = true;
		pauseWanted = wantResume = false;
		resumeAt = -1;
		resumePos = null;
		hostPos = null;
		setPitch(1);
		pausePos = rawPos();
		send(['pause', seq, pausePos]);
	}

	public static function readyToResume()
	{
		if(wantResume || !pausedNow) return; // not paused (any more): resumed this frame
		wantResume = true;
		send(['resume', seq]);
		checkResume();
	}

	static function checkResume()
	{
		if(!pausedNow || !wantResume || resumeAt >= 0) return;
		var alone:Bool = !connected || ['dead', 'done', 'menus', 'loading', ''].contains(rivalDoing);
		if(alone)
		{
			resumeAt = now() + 3;
			resumePos = pausePos;
		}
		else if(rivalWantsResume && hosting) // the host says when and where, so both go on together from the earlier spot
		{
			resumePos = rivalPausePos != null && pausePos != null ? Math.min(pausePos, rivalPausePos) : pausePos;
			resumeAt = now() + 3;
			send(['go3', seq, resumeAt, resumePos]);
		}
	}

	/** Seconds until both resume, or null while waiting **/
	public static function resumeIn():Null<Float>
	{
		checkResume(); // the other player may have left meanwhile
		return resumeAt < 0 ? null : resumeAt - now();
	}

	/** What the pause menu says about the other player **/
	public static function pauseText():String
	{
		if(!connected) return 'The other player left';
		if(wantResume) return rivalWantsResume ? '$rivalName is ready' : 'Waiting for $rivalName to resume...';
		return rivalWantsResume ? '$rivalName wants to resume' : 'Both games are paused';
	}

	/** The countdown ended: call before the pause menu closes, which plays the song on from where this puts it **/
	public static function resumed()
	{
		var pos:Null<Float> = resumePos != null ? resumePos : pausePos;
		if(pos != null) setPos(pos + Math.max(0, now() - resumeAt) * 1000 * rate());
		pausedNow = wantResume = rivalWantsResume = syncing = false;
		pausePos = rivalPausePos = resumePos = null;
		resumeAt = -1;
		hostPos = null;
		lastPos = -9;
	}

	/** One line for Freeplay **/
	public static function summary():String
	{
		if(!hosting && !connected) return status;
		var text:String = connected ? pickText() + '   ' + status : status;
		var result:String = lastResult();
		if(result != null) text += '   ' + result;
		return text;
	}

	/** Who won the last song, by the lobby's rule **/
	public static function lastResult():String
	{
		if(me == null || rival == null) return null;
		var won:Null<Bool> = iWon();
		return 'LAST SONG (by ${settings.winBy}): you ${showStat(me)}, $rivalName ${showStat(rival)}' + (won == true ? ' - YOU WON!' : won == false ? ' - they won' : ' - a tie') + (settings.winBy == 'competitive' ? ' ' + tally(me, rival) : '');
	}

	/** Whether I won the last song by the lobby's rule: null for a tie, or without one **/
	public static function iWon():Null<Bool>
		return me == null || rival == null ? null : LanProto.won(me, rival, settings.winBy);

	/** A match's health, which nobody dies of: who's winning by the lobby's rule, from 0 (the other player) to 2 (this one) **/
	public static var health(default, null):Float = 1;

	/** Competitive: the stats one player won and the other did, as 2-1 **/
	public static function tally(a:LanStats, b:LanStats):String
		return LanProto.points(a, b) + '-' + LanProto.points(b, a);

	/** What the lobby's rule goes by **/
	public static function showStat(s:LanStats):String
		return settings.winBy == 'accuracy' ? '${s.accuracy}%' : settings.winBy == 'misses' ? '${s.misses} misses' : settings.winBy == 'competitive' ? '${s.score}  ${s.accuracy}%  ${s.misses} misses' : '${s.score}';
}
