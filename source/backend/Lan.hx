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
typedef LanSettings = {speed:Float, winBy:String, mode:String, koth:Bool} // winBy: one of LanProto.WIN_BY; mode: one of LanProto.MODES; koth: King of the Hill. Nobody dies in a match
/** Someone in the lobby. slot: the side they play (0 BF, 1 the opponent; a song with more strumlines can use more), -1 watching **/
typedef LanPerson = {id:Int, name:String, icon:String, slot:Int, bot:Bool}
typedef LanLink = {id:Int, socket:Socket, sync:LanClock, since:Float} // the host's connection to one guest

/**
	LAN play, as Psych Online plays. A player opens a lobby, which the games of the others on the network find by themselves
	(as Minecraft's Open to LAN), and up to three join (LanProto.MAX_PEOPLE). Some play (1v1, 2v2 or 1v2: `people`, each with a slot, the side
	they play) and the rest watch, as BF's player sees the match. The host picks the songs (or hands the next pick to a guest), sides can swap,
	everyone loads the song and starts its countdown at the same moment, the guests' songs follow the host's, and each sees the others' scores.
	The guests only talk to the host, which passes their messages on to the others ('from'). King of the Hill: the loser waits, who waited
	longest plays BF and the winner the opponent. The messages are in LanProto; tools/lanbot/lanbot.py is a stand-in player that speaks them.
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
	/** The other side's players (for whoever watches, the opponent's), as "Ana & Bo" **/
	public static var rivalName(get, never):String;
	/** Everyone in the lobby, me too, in the host's order: those watching wait in it for their turn to play **/
	public static var people(default, null):Array<LanPerson> = [];
	/** Which of them I am: the host is 0 **/
	public static var myId(default, null):Int = 0;
	static var links:Array<LanLink> = []; // the host's: one per guest
	static var nextId:Int = 1;
	static var rosterSeen:Bool = false; // the host said who's in the lobby (tools/lanbot never does: then it's the host and me)
	static var lastPassed:Int = 0; // the last guest the host handed the pick to
	public static var status:String = '';
	public static var lobbies(default, null):Array<LanLobby> = [];
	public static var me(default, null):LanStats = null;
	/** The best of the other side's this song (for whoever watches, the opponent side's) **/
	public static var rival(get, never):LanStats;
	public static var pendingSong:Array<String> = null; // folder, song, difficulty: for Freeplay to start
	public static var pendingWheel:{names:Array<String>, pick:Int, from:String} = null; // the other player spun the wheel: for Freeplay to show
	// what the other player has, for the wheel (Freeplay's favorite keys: mod/song)
	public static var librarySent:Bool = false;
	public static var icon(default, null):String = null; // mine, as mod|icon ('' for the game's own)
	public static var settings:LanSettings = {speed: 1, winBy: 'competitive', mode: '1v1', koth: false}; // the host's to change
	public static var joined:Bool = false; // someone just joined my lobby: it asks for the rules
	public static var spinOnOpen:Bool = false; // Freeplay spins the wheel as it opens
	static var myKeys:Array<String> = null;
	public static var rivalFavorites(default, null):Array<String> = []; // everyone else's
	public static var rivalStale(default, null):Array<String> = []; // mods someone else has an older or unfixed copy of: their songs can be picked, and that game updates or fixes it
	public static var rivalSongs(default, null):Array<String> = null; // the songs everyone else has: null until all said
	static var libraryOf:Map<Int, String> = []; // what each has, as they said it (the host tells whoever joins later)
	/** The mod downloader's list (GitHub), to offer the mod of a song the other player picked. Only its folders come from them, never a link **/
	public static var catalog(default, null):Dynamic = null;
	/** My last pick, and the pick to make again once the other player has downloaded its mod: folder, song, difficulty **/
	static var lastPick:Array<String> = null;
	static var pickedBy:Int = 0; // who picked the song on now: a guest's pick goes back to them when a missing song stops it, so they can start it again
	public static var repick:Array<String> = null;
	/** This game is asked to download, or is downloading, the mod of the other player's song: they can't pick meanwhile **/
	static var gettingModNow:Bool = false;
	/** The other game can take a song's files over the LAN (LanFiles): Freeplay lists the songs it doesn't have too **/
	public static var rivalTakesFiles(default, null):Bool = false;
	static var joinPort:Int = PORT; // the host's, for LanFiles' second connection

	/** Who picks the next song: the host (0), or for one song the guest it handed the pick to **/
	public static var picker(default, null):Int = 0;
	/** The host: a guest picks the next song. A guest: I do **/
	public static var guestPicks(get, never):Bool;
	static function get_guestPicks():Bool return hosting ? picker != 0 : picker == myId;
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
	// each one's part of this song, by id
	static var liveOf:Map<Int, LanStats> = [];
	static var finalOf:Map<Int, LanStats> = [];
	static var readyOf:Map<Int, Bool> = [];
	static var outOf:Map<Int, Bool> = []; // won't play it: don't have it, couldn't load it, left it
	static var waitOn:Map<Int, Bool> = []; // players whose missing song stopped it: it starts again once they all got it
	/** Who picked the song this game was sent last **/
	public static var songFrom(default, null):String = '';
	static var skipOf:Map<Int, Bool> = [];
	static var resumeOf:Map<Int, Bool> = [];
	static var pauseAt:Map<Int, Float> = [];
	static var pausingOf:Map<Int, Bool> = [];
	static var doingOf:Map<Int, String> = [];
	/** Who plays this song, on which side: the lobby as it was when it was picked **/
	static var match:Array<LanPerson> = [];
	static var inSongIds:Array<Int> = []; // everyone in the lobby then, those watching too
	static var playSlot:Null<Int> = null; // my side in this song (null: none yet)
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
	static var finishedAt:Float = -1;

	// for the achievements
	static var recorded:Bool = false; // this match counted
	static var behind:Float = 0; // how far my score was behind in the second half, at most: 0.2 is 20% of theirs
	static var songLength:Float = 0;
	static var longestCombo:Int = 0;

	/** Leaves the song as the pause menu's exit does: each PlayState sets its own **/
	public static var leaveSong:Void->Void = null;

	// what the other player is doing (loading, waiting, playing, paused, dead, done, menus), for the scoreboard and Freeplay
	public static var rivalDoing(get, never):String;
	static var doing:String = '';

	// the guest's song follows the host's: small drifts by playing a little faster or slower, a hitch's by a jump
	static var hostPos:{at:Float, pos:Float} = null; // the host's song position at a time of my clock
	/** The host is tools/lanbot: it runs no scripts (intros, cutscenes), so this game keeps the song's time even as the guest **/
	static function leads():Bool
		return hosting || (person(0) != null && person(0).bot);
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

	// pausing: held for 2 seconds pauses both games; both resume together, 3 seconds after both said so, at the same spot
	public static inline var PAUSE_HOLD:Float = 2;
	static var holdSince:Float = -1;
	public static var rivalPausing(get, never):Bool;
	static var pauseWanted:Bool = false;
	static var pausedNow:Bool = false;
	static var pausePos:Null<Float> = null;
	public static var wantResume(default, null):Bool = false;
	static var resumeAt:Float = -1;
	static var resumePos:Null<Float> = null;
	static var autoPauseWas:Bool = false;

	// tests run on one PC, where nothing needs the firewall's permission
	static var loopback(get, never):Bool;
	static function get_loopback():Bool return Sys.getEnv('MEGAMIX_LAN_LOOPBACK') != null;

	/** My side: the opponent's **/
	public static var opponent(get, never):Bool;
	static function get_opponent():Bool return slotNow() == 1 && !trio;
	/** This song has three parts, each on their own strumline (LanProto.trio): each player picks one and plays it as the BF's side; with two, the computer plays the third **/
	public static var trio(default, null):Bool = false;
	/** Then the part nobody picked, which the computer plays the same on every game ('' if none) **/
	public static var cpuPart(default, null):String = '';
	/** Then the part this game plays, or watches (Lord X's), once everyone picked theirs: its script reads it **/
	public static var part(default, null):String = '';

	/*
		A 3-way song's character select, on its script's own screen, the same on every game: the players take turns (LanProto.TRIO_TURNS),
		each picking a part nobody has. The one picking moves (selectHover) and picks (selectPick); the others see it as it happens.
		Once all have, each match player's slot becomes their part's (LanProto.TRIO_PARTS), so everything after goes by the picks.
		The script reads these:
	*/
	public static var selectHovered(default, null):String = ''; // the part the one picking is on
	public static var selectPicked(default, null):String = ''; // the parts picked so far, in turn, comma separated
	public static var selectMine(default, null):Bool = false; // this game picks now
	public static var selectDone(default, null):Bool = false;
	public static var selectName(default, null):String = ''; // who picks now
	public static var selectList(default, null):String = ''; // the order, for the screen's corner
	static var selectTurns:Array<Int> = []; // ids, in turn
	static var chosen:Array<Int> = []; // the part each has picked, in turn

	public static function selectHover(part:String)
		if(selectMine && free(part)) { send(['select', seq, LanProto.TRIO_PARTS.indexOf(part), 0]); selected(myId, LanProto.TRIO_PARTS.indexOf(part), false); }

	public static function selectPick(part:String)
		if(selectMine && free(part)) { send(['select', seq, LanProto.TRIO_PARTS.indexOf(part), 1]); selected(myId, LanProto.TRIO_PARTS.indexOf(part), true); }

	static function free(part:String):Bool
		return LanProto.TRIO_PARTS.contains(part) && !chosen.contains(LanProto.TRIO_PARTS.indexOf(part));

	static function selected(id:Int, index:Int, picked:Bool)
	{
		if(!trio || selectDone || selectTurns[chosen.length] != id || index < 0 || index > 2 || chosen.contains(index)) return; // not theirs to pick now, or taken
		selectHovered = LanProto.TRIO_PARTS[index];
		if(picked) chosen.push(index);
		showSelect();
	}

	static function showSelect()
	{
		var turn:Int = chosen.length;
		selectDone = turn >= selectTurns.length;
		selectMine = !selectDone && selectTurns[turn] == myId;
		selectName = selectDone ? '' : nameOf(selectTurns[turn]);
		selectPicked = [for (index in chosen) LanProto.TRIO_PARTS[index]].join(',');
		if(selectDone) selectHovered = '';
		else if(!free(selectHovered)) selectHovered = Lambda.find(['MX', 'LordX', 'Hypno'], free); // the screen's order
		selectList = 'PICKING ORDER\n' + [for (i => id in selectTurns) '${i + 1}. ${nameOf(id)}' + (i < turn ? ': ' + LanProto.TRIO_NAMES[chosen[i]] : i == turn ? ' (picking)' : '')].join('\n');
		if(!selectDone || !trio) return;
		for (i => id in selectTurns) Lambda.find(match, p -> p.id == id).slot = chosen[i];
		var left:Array<Int> = [for (index in 0...3) if(!chosen.contains(index)) index];
		cpuPart = left.length == 0 ? '' : LanProto.TRIO_PARTS[left[0]];
		playSlot = slotIn(myId);
		part = LanProto.TRIO_PARTS[Std.int(Math.max(0, playSlot))];
		#if SMOKE_TEST debug.SmokeTest.lanLog('PICKED ' + [for (p in match) '${p.name}:${LanProto.TRIO_PARTS[p.slot]}'].join(' ') + ' me $part'); #end
	}
	/** Then how much of the health bar each part has, by slot (LanProto.TRIO_PARTS): together 1 **/
	public static var shares(default, null):Array<Float> = [1 / 3, 1 / 3, 1 / 3];
	/** I watch this song (as BF's player sees it): nothing I do counts **/
	public static var spectating(get, never):Bool;
	static function get_spectating():Bool return connected && slotNow() < 0;

	static function person(id:Int):LanPerson
	{
		for (p in people) if(p.id == id) return p;
		return null;
	}

	static function nameOf(id:Int):String
	{
		var p:LanPerson = person(id);
		if(p == null) p = Lambda.find(match, q -> q.id == id);
		return p == null ? 'Someone' : p.name;
	}

	/** My side in the lobby now **/
	public static function mySlot():Int
	{
		var p:LanPerson = person(myId);
		return p == null ? 0 : p.slot;
	}

	// the side I play in the last song picked (its results too); before any, the lobby's
	static function slotNow():Int
		return playSlot != null ? playSlot : mySlot();

	static function linkOf(id:Int):LanLink
	{
		for (l in links) if(l.id == id) return l;
		return null;
	}

	static function linkFor(s:Socket):LanLink
	{
		for (l in links) if(l.socket == s) return l;
		return null;
	}

	/** Everyone else in this song, still in the lobby and playing it (or watching) **/
	static function others():Array<Int>
		return [for (id in inSongIds) if(id != myId && person(id) != null && !outOf.exists(id)) id];

	static function slotIn(id:Int):Int
	{
		for (p in match) if(p.id == id) return p.slot;
		return -1;
	}

	static function statsOf(id:Int):LanStats
		return id == myId ? me : finalOf.exists(id) ? finalOf.get(id) : liveOf.get(id);

	/** The best of a side's players this song by the lobby's rule (all the other sides', with against): null if none has stats **/
	public static function sideStats(slot:Int, against:Bool = false):LanStats
		return LanProto.best([for (p in match) if((p.slot == slot) != against && p.slot >= 0 && statsOf(p.id) != null) statsOf(p.id)], settings.winBy);

	/** A side's players this song, as "Ana & Bo" **/
	public static function sideNames(slot:Int):String
		return [for (p in match) if(p.slot == slot) p.name].join(' & ');

	/** Whether a side won this song, by its best against the others' best: null for a tie, or without stats **/
	public static function sideWon(slot:Int):Null<Bool>
	{
		var a:LanStats = sideStats(slot), b:LanStats = sideStats(slot, true);
		return a == null || b == null ? null : LanProto.won(a, b, settings.winBy);
	}

	/** The results' sides: the opponent's on the left, BF's on the right (a 3-way song's third after them); null until all have stats **/
	public static function resultSides():Array<{name:String, stats:LanStats, won:Null<Bool>}>
	{
		var sides = [for (slot in resultSlots()) {name: sideNames(slot), stats: sideStats(slot), won: sideWon(slot)}];
		return Lambda.exists(sides, side -> side.stats == null) ? null : sides;
	}

	/** The sides resultSides gives, in order: a 3-way song's parts that someone played (the opponent's, BF's, then the third) **/
	public static function resultSlots():Array<Int>
		return trio ? [for (slot in [1, 0, 2]) if(Lambda.exists(match, p -> p.slot == slot)) slot] : [1, 0];

	static function get_rival():LanStats
		return slotNow() < 0 ? sideStats(1) : sideStats(slotNow(), true);

	static function get_rivalName():String
	{
		var mine:Int = slotNow();
		var names:Array<String> = [for (p in ((inSong || loadingSong) && match.length > 0 ? match : people)) if(p.id != myId && (mine < 0 ? p.slot == 1 : p.slot >= 0 && p.slot != mine)) p.name];
		if(names.length == 0) names = [for (p in people) if(p.id != myId) p.name];
		return names.join(' & ');
	}

	/** Whoever else is busy with a song (LanProto.BUSY): -1 if nobody **/
	static function busyOne():Int
	{
		for (p in people) if(p.id != myId && LanProto.BUSY.contains(doingOf.get(p.id))) return p.id;
		return -1;
	}

	static function get_rivalDoing():String
	{
		var id:Int = busyOne();
		if(id >= 0) return doingOf.get(id);
		for (p in people) if(p.id != myId && doingOf.exists(p.id)) return doingOf.get(p.id);
		return '';
	}

	static function get_rivalPausing():Bool
		return [for (id => on in pausingOf) if(on && id != myId) id].length > 0;

	/** Seconds, on a clock that doesn't jump: both the pings' times and when to start **/
	static inline function now():Float return Timer.stamp();

	/** The guest wants to swap sides: the host does it, or doesn't **/
	public static var swapAsked(default, null):Bool = false;
	/** The guest wants to pick the next song: the same **/
	public static var pickAsked(default, null):Bool = false;
	static var askedPick:Int = -1; // which guest asked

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
		for (p in people) if(p.slot == 0 || p.slot == 1) p.slot = 1 - p.slot;
		arrange();
		sendRoster();
		status = sideText();
	}

	/** The host: whoever plays waits now, and those who waited longest play **/
	public static function nextPlayers()
	{
		var playing:Array<LanPerson> = [for (p in people) if(p.slot >= 0) p];
		if(!hosting || playing.length == people.length) return;
		for (p in playing)
		{
			people.remove(p);
			p.slot = -1;
			people.push(p);
		}
		arrange();
		sendRoster();
		status = sideText();
	}

	static function sideText():String
	{
		var role:String = switch(mySlot()) { case 0: 'BF'; case 1: 'the opponent'; default: 'watching'; };
		return (people.length <= 2 ? 'Playing with $rivalName' : '${people.length} in the lobby') + ': you are ' + (mySlot() < 0 ? 'watching' : role);
	}

	/** The host: everyone on a side, as the mode has room (those it leaves out wait); a mode needs enough in the lobby, else it's 1v1 **/
	static function arrange()
	{
		if(!hosting) return;
		if(people.length < LanProto.needs(settings.mode))
		{
			settings.mode = '1v1';
			send(['settings', haxe.Json.stringify(settings)]);
		}
		var slots:Array<Int> = LanProto.arrange([for (p in people) p.slot], settings.mode);
		for (i => p in people) p.slot = slots[i];
	}

	/** The host tells each guest who's in the lobby, on which side, and which one they are **/
	static function sendRoster()
	{
		var json:String = haxe.Json.stringify(people);
		for (link in links)
		{
			if(person(link.id) == null) continue; // not said hello yet
			sendTo(link, ['roster', json, link.id]);
			if(person(link.id).bot) sendTo(link, ['side', person(link.id).slot == 1 ? 'opponent' : 'bf']); // tools/lanbot reads no rosters
		}
		mergeLibraries();
	}

	/** What the others all have: the songs everyone has, anyone's favorites **/
	static function mergeLibraries()
	{
		var lists:Array<Array<String>> = [];
		var favorites:Array<String> = [], stale:Array<String> = [], files:Bool = true;
		for (p in people)
		{
			if(p.id == myId) continue;
			try
			{
				var library:Dynamic = haxe.Json.parse(libraryOf.get(p.id));
				lists.push([for (key in (library.songs:Array<Dynamic>)) Std.string(key)]);
				for (key in (library.favorites:Array<Dynamic>)) if(!favorites.contains(Std.string(key))) favorites.push(Std.string(key));
				if(library.stale is Array) for (folder in (library.stale:Array<Dynamic>)) if(!stale.contains(Std.string(folder))) stale.push(Std.string(folder)); // older games give none
				files = files && library.files == 1;
			}
			catch(e:Dynamic)
			{
				lists = null; // not in yet
				break;
			}
		}
		rivalFavorites = favorites;
		rivalStale = stale;
		rivalTakesFiles = lists != null && lists.length > 0 && files;
		if(lists == null || lists.length == 0)
		{
			rivalSongs = null;
			return;
		}
		var all:Array<String> = lists[0];
		for (list in lists.slice(1))
		{
			var has:Map<String, Bool> = [for (key in list) key => true];
			all = [for (key in all) if(has.exists(key)) key];
		}
		rivalSongs = all;
	}

	public static function myName():String
	{
		var name:String = Sys.getEnv('MEGAMIX_LAN_NAME'); // tests: tell two games on one PC apart
		if(name != null) return name;
		if(Achievements.saveSlot.data.lanName != null) return Achievements.saveSlot.data.lanName; // not FlxG.save, which is a Codename mod's while that runs
		return try Host.localhost() catch(e:Dynamic) 'MegaMix';
	}

	public static function setName(name:String)
	{
		FlxG.save.data.lanName = name;
		FlxG.save.flush();
	}

	public static function myIcon():String
	{
		if(icon == null) icon = Achievements.saveSlot.data.lanIcon != null ? Achievements.saveSlot.data.lanIcon : '|icon-bf';
		return icon;
	}

	static var iconPics:Map<Int, {spec:String, pic:openfl.display.BitmapData}> = []; // others' icon pictures their games sent: in memory only
	static var iconAsked:Map<String, Bool> = []; // id|spec: asked for once each (all who have that icon on answer, each once to me)
	static var iconSent:Map<String, Bool> = []; // id|spec: my picture, once to each who asks

	/** Someone's icon picture from their game, for an icon (mod|icon) this game doesn't have: null until it comes, or if it can't (asks once) **/
	public static function iconPic(id:Int, spec:String):openfl.display.BitmapData
	{
		var got = iconPics.get(id);
		if(got != null && got.spec == spec) return got.pic;
		if(connected && id != myId && !iconAsked.exists('$id|$spec'))
		{
			iconAsked.set('$id|$spec', true);
			send(['iconask', spec]);
		}
		return null;
	}

	/** My icon's picture, to everyone (the one who asked doesn't have it): only a file from this game's icon folders, never an animated one **/
	static function sendIcon(asker:Int)
	{
		var spec:String = myIcon();
		if(iconSent.exists('$asker|$spec') || !states.LobbyState.iconChoices().contains(spec)) return;
		iconSent.set('$asker|$spec', true);
		var parts:Array<String> = spec.split('|');
		var dir:String = parts[0] == '' ? 'assets/shared/images/icons' : Paths.mods('${parts[0]}/images/icons');
		try
		{
			if(FileSystem.exists('$dir/${parts[1]}.xml') || FileSystem.stat('$dir/${parts[1]}.png').size > LanProto.ICON_MAX) return; // an animated one's frames aren't split by its size
			send(['iconpng', spec, haxe.crypto.Base64.encode(File.getBytes('$dir/${parts[1]}.png'))]);
		}
		catch(e:Dynamic) {}
	}

	static var pictures:Map<Int, openfl.display.BitmapData> = []; // by person, mine too: what their songs sent, in memory only

	/** Called by a song's script: shows this player's picture to the lobby (the picture alone, made small), once. False while there's no match to send it in **/
	public static function sendPicture(picture:openfl.display.BitmapData):Bool
	{
		if(!connected || !started) return false;
		if(pictures.exists(myId)) return true;
		var small = new openfl.display.BitmapData(128, 128, true, 0);
		small.draw(picture, new openfl.geom.Matrix(128 / picture.width, 0, 0, 128 / picture.height), null, null, null, true);
		pictures.set(myId, small);
		send(['picture', haxe.crypto.Base64.encode(small.encode(small.rect, new openfl.display.PNGEncoderOptions()))]);
		return true;
	}

	/** The picture of who plays a side (0 BF, 1 the opponent) in this song, or null **/
	public static function pictureOf(slot:Int):openfl.display.BitmapData
	{
		for (p in match) if(p.slot == slot) return pictures.get(p.id);
		return null;
	}

	public static function setIcon(spec:String)
	{
		icon = spec;
		Achievements.saveSlot.data.lanIcon = spec; // written to the disk when LobbyState closes: a held key goes through 20 a second
		if(person(myId) != null) person(myId).icon = spec;
		if(hosting) sendRoster();
		else send(['icon', spec]);
	}

	public static function setSettings(changed:LanSettings)
	{
		if(!hosting) return;
		settings = changed;
		send(['settings', haxe.Json.stringify(settings)]);
		arrange();
		sendRoster();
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

	/** Rebuilds my song list (back in the lobby, mods may have been added, fixed or turned off meanwhile): the others get it again if it changed **/
	public static function refreshSongs()
	{
		var before:Array<String> = myKeys;
		myKeys = null;
		if(before != null && before.join('\n') != songKeys().join('\n')) librarySent = false;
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
			server.listen(LanProto.MAX_PEOPLE);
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
		LanUdp.serve(PORT, () -> hosting);
		myId = 0;
		people = [{id: 0, name: myName(), icon: myIcon(), slot: 0, bot: false}];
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
			var s:Socket = lobby.port == null ? null : LanUdp.connect(lobby.ip, lobby.port); // an address typed in can be a UDP tunnel's; first, as a TCP one there could be someone else's
			if(s != null) return inbox.add([g, 'connected', s]);
			s = new Socket();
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
		status = '';
		me = null;
		pendingSong = null;
		pendingWheel = null;
		settings = {speed: 1, winBy: 'competitive', mode: '1v1', koth: false};
		joined = spinOnOpen = librarySent = swapAsked = pickAsked = rosterSeen = false;
		picker = myId = lastPassed = 0;
		askedPick = -1;
		nextId = 1;
		people = [];
		match = [];
		inSongIds = [];
		playSlot = null;
		libraryOf.clear();
		doingOf.clear();
		rivalFavorites = [];
		rivalStale = [];
		rivalSongs = null;
		ModRuntime.lan.clear();
		lastPick = repick = null;
		gettingModNow = rivalTakesFiles = false;
		LanFiles.stop();
		doing = '';
		seq = 0;
		sync = new LanClock();
		clearMatch();
		loadingSong = false;
	}

	static function closeAll()
	{
		for (s in [socket, server, announcer]) if(s != null) try s.close() catch(e:Dynamic) {}
		for (l in links) try l.socket.close() catch(e:Dynamic) {}
		links = [];
		socket = server = null;
		announcer = null;
		iconPics = [];
		iconAsked = [];
		iconSent = [];
		pictures = [];
	}

	/** To the others: a guest's go to the host, the host's to every guest **/
	public static function send(parts:Array<Dynamic>)
		out(LanProto.line(parts), null, null);

	static function sendTo(link:LanLink, parts:Array<Dynamic>)
		if(link != null) out(LanProto.line(parts), link, null);

	// to one guest, or everyone (but one)
	static function out(line:String, to:LanLink, except:LanLink)
	{
		#if SMOKE_TEST
		if(DELAY > 0 || JITTER > 0) // tests: a slow, uneven network
		{
			var due:Float = Math.max(lastDue, now() + DELAY + Math.random() * JITTER);
			delayed.push({due: lastDue = due, line: line, to: to, except: except});
			return;
		}
		#end
		write(line, to, except);
	}

	static function write(line:String, to:LanLink = null, except:LanLink = null)
	{
		if(to != null) return writeTo(to.socket, line);
		if(!hosting) return writeTo(socket, line);
		for (l in links.copy()) if(l != except) writeTo(l.socket, line);
	}

	static function writeTo(s:Socket, line:String)
	{
		if(s == null) return;
		try
		{
			s.output.writeString(line + '\n');
			s.output.flush();
		}
		catch(e:Dynamic) dropped(s);
	}

	// a connection broke
	static function dropped(s:Socket)
	{
		if(hosting) dropLink(linkFor(s));
		else if(s == socket) lost();
	}

	#if SMOKE_TEST
	static final DELAY:Float = Sys.getEnv('MEGAMIX_LAN_DELAY_MS') == null ? 0 : Std.parseFloat(Sys.getEnv('MEGAMIX_LAN_DELAY_MS')) / 1000;
	static final JITTER:Float = Sys.getEnv('MEGAMIX_LAN_JITTER_MS') == null ? 0 : Std.parseFloat(Sys.getEnv('MEGAMIX_LAN_JITTER_MS')) / 1000;
	static var delayed:Array<{due:Float, line:String, to:LanLink, except:LanLink}> = [];
	static var lastDue:Float = 0;
	static function flushDelayed(all:Bool = false)
		while(delayed.length > 0 && (all || delayed[0].due <= now()))
		{
			var d = delayed.shift();
			write(d.line, d.to, d.except);
		}
	#end

	/** A connection: the guest's to the host, or one more guest's to the host **/
	static function start(s:Socket)
	{
		doing = ''; // each tells the others again
		var link:LanLink = null;
		if(hosting)
		{
			if(links.length == 0)
			{
				seq = 0; // a new lobby counts its songs from the start
				picker = 0;
			}
			links.push(link = {id: nextId++, socket: s, sync: new LanClock(), since: clock});
		}
		else
		{
			socket = s;
			seq = 0;
			picker = 0;
			people = [];
			rosterSeen = false;
			sync = new LanClock();
		}
		connected = true;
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
		var hello:Array<Dynamic> = ['hello', myName(), states.MainMenuState.megaMixVersion, myIcon(), '', LanProto.TAG]; // '' where tools/lanbot says 'bot'
		if(link != null) sendTo(link, hello) else send(hello);
		withCatalog(() -> {});
	}

	/** The host: a guest left, or its connection broke **/
	static function dropLink(link:LanLink)
	{
		if(link == null || !links.contains(link)) return;
		try link.socket.close() catch(e:Dynamic) {}
		links.remove(link);
		var who:String = nameOf(link.id), p:LanPerson = person(link.id);
		people.remove(p);
		doingOf.remove(link.id);
		libraryOf.remove(link.id);
		pausingOf.remove(link.id);
		if(askedPick == link.id)
		{
			askedPick = -1;
			pickAsked = false;
		}
		if(picker == link.id) picker = 0;
		connected = links.length > 0;
		if(!connected)
		{
			if(startFn != null) // waiting for them to load: the song starts alone
			{
				started = true;
				release();
			}
			swapAsked = pickAsked = false;
			watching = false;
			LanFiles.stop();
			setPitch(1);
			forgetPicks();
		}
		if(p != null)
		{
			arrange();
			sendRoster();
		}
		mergeLibraries();
		status = p == null ? status : '$who left. The lobby is still open'; // its thread accepts the next one
		someoneLeft();
	}

	// Nobody is left to play what was picked
	static function forgetPicks()
	{
		pendingSong = null;
		pendingWheel = null;
		lastPick = repick = null;
		ModRuntime.lan.clear();
	}

	/** What waits for a player who isn't in the lobby any more **/
	static function someoneLeft()
	{
		// a 3-way song whose parts are still being picked: its turn would never come
		if(trio && !selectDone && !aborted && (inSong || loadingSong || startFn != null) && Lambda.exists(selectTurns, id -> id != myId && person(id) == null))
			abort('A player left while the parts were being picked');

		// the picked song, which they were still downloading
		var gone:Array<Int> = [for (id in waitOn.keys()) if(person(id) == null) id];
		for (id in gone) waitOn.remove(id);
		if(gone.length > 0 && connected && lastPick != null && !waitOn.keys().hasNext())
		{
			repick = lastPick;
			lastPick = null;
		}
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

	/** The guest lost the host **/
	static function lost()
	{
		var who:String = person(0) != null ? nameOf(0) : 'The other player';
		if(socket != null) try socket.close() catch(e:Dynamic) {}
		socket = null;
		connected = false;
		if(startFn != null) // waiting for them to load: the song starts alone
		{
			started = true;
			release();
		}
		doingOf.clear();
		pausingOf.clear();
		picker = 0;
		swapAsked = pickAsked = false;
		watching = false;
		LanFiles.stop();
		setPitch(1);
		status = 'Lost the connection to $who';
		people = [];
		forgetPicks();
		someoneLeft();
	}

	/** Whether this game picks the next song: the host does, unless it handed the pick to the guest; not while the other is still in a song **/
	public static function canPick():Bool
		return connected && LanProto.mayPick(hosting, guestPicks, rivalDoing);

	/** Why this game can't pick now, for the menus **/
	public static function pickText():String
	{
		if(!connected) return '';
		if(busyOne() >= 0) return 'Waiting for ${nameOf(busyOne())} (${doingText(rivalDoing)})';
		if(hosting) return guestPicks ? '${nameOf(picker)} picks the next song' : 'You pick the song';
		return guestPicks ? 'Your pick! You pick the next song' : picker != 0 ? '${nameOf(picker)} picks the next song' : '${nameOf(0)} (the host) picks the song';
	}

	/** The host: who it would hand the next pick to: whoever asked, else the next guest in turn (-1: nobody) **/
	public static function nextPicker():Int
	{
		if(askedPick >= 0 && person(askedPick) != null) return askedPick;
		var guests:Array<Int> = [for (p in people) if(p.id != myId) p.id];
		if(guests.length == 0) return -1;
		for (id in guests) if(id > lastPassed) return id;
		return guests[0];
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
		var to:Int = nextPicker();
		if(to < 0) return;
		pickAsked = false;
		askedPick = -1;
		picker = lastPassed = to;
		send(['pick', to]);
		status = '${nameOf(to)} picks the next song';
	}

	/** The picker's song for both: call before loading it. False if this game can't pick now **/
	public static function pickSong(folder:String, song:String, difficulty:String, codename:Bool):Bool
	{
		if(!canPick()) return false;
		#if SMOKE_TEST debug.SmokeTest.lanLog('PICK $folder/$song/$difficulty codename=$codename'); #end
		seq++;
		matchSpeed = codename ? 1 : settings.speed;
		picker = 0; // a guest's one pick
		LanFiles.sending = false;
		newSong(folder, song, codename);
		send(['song', seq, folder, song, difficulty, matchSpeed, codename ? 1 : 0, LanFiles.songList(folder, song, codename)]); // the last: for the other game to see whether its copy is the same
		lastPick = [folder, song, difficulty, codename ? '1' : '0'];
		pickedBy = myId;
		return true;
	}

	static function newSong(folder:String, song:String, codename:Bool)
	{
		clearMatch();
		loadingSong = true;
		swapAsked = pickAsked = false;
		askedPick = -1;
		pendingWheel = null;
		me = null;
		trio = LanProto.trio(folder, song, codename);
		cpuPart = '';
		var slots:Array<Int> = trio ? LanProto.trioSlots([for (p in people) p.slot]) : [for (p in people) p.slot];
		match = [for (i => p in people) if(slots[i] >= 0) { var q:LanPerson = Reflect.copy(p); q.slot = slots[i]; q; }]; // the lobby can change before the song is over
		inSongIds = [for (p in people) p.id];
		playSlot = trio ? slotIn(myId) : mySlot();
		part = '';
		shares = [1 / 3, 1 / 3, 1 / 3];
		selectTurns = trio ? [for (slot in LanProto.TRIO_TURNS) for (p in match) if(p.slot == slot) p.id] : [];
		chosen = [];
		selectHovered = '';
		showSelect();
	}

	static function clearMatch()
	{
		started = sentReady = aborted = false;
		watching = skipVoted = false;
		liveOf.clear(); finalOf.clear(); readyOf.clear(); outOf.clear(); waitOn.clear(); skipOf.clear(); resumeOf.clear(); pauseAt.clear(); pausingOf.clear();
		health = 1;
		startFn = null;
		heldFrames = 0;
		lastSent = '';
		waitSince = bothReadySince = goAt = finishedAt = -1;
		myFinal = null;
		recorded = false;
		behind = 0;
		hostPos = null;
		lastPos = -9;
		lastSync = -99;
		syncing = false;
		drift = 0;
		leaveNow = null;
		pauseWanted = pausedNow = wantResume = false;
		pausePos = resumePos = null;
		resumeAt = holdSince = -1;
	}

	/** This game doesn't have the other's song; why (whyMissing) and its mod, for their lobby to say **/
	public static function missing(song:String, why:String = '', folder:String = '')
	{
		loadingSong = false;
		if(slotIn(myId) >= 0 && pickedBy != 0) picker = pickedBy; // it stops for me: the guest who picked it starts it again
		note('this game does not have $song ($why)');
		send(['missing', seq, song, why, folder]);
	}

	/**
		Why this game doesn't have a song of the mod: 'outdated' (its copy is another version than the mod downloader's), 'fixes' (MegaMix's fixes
		aren't on it, which can add songs), 'song' (it has the mod, as it should be, without that song), '' (it hasn't the mod)
	**/
	public static function whyMissing(folder:String):String
	{
		if(folder == null || folder.length < 1 || !MegaUpdater.modInstalled(folder)) return '';
		return MegaUpdater.modOutdated(folder) ? 'outdated' : MegaUpdater.fixesMissing(folder) ? 'fixes' : 'song';
	}

	/** What the lobby says when someone doesn't have the song, by whyMissing's reason (older games give none) **/
	static function missingText(who:String, song:String, why:String, folder:String):String
		return switch(why)
		{
			case 'outdated': '$who\'s $folder is an older version, without $song: it needs updating';
			case 'fixes': '$who\'s $folder was missing MegaMix\'s fixes, which add $song: their game is adding them';
			case 'song': '$who has $folder, but not $song';
			default: '$who does not have $song';
		}

	/** The mods to download for a song the other player picked from a mod this game doesn't have, or has an older version of: the folder's (and its other part's), from the mod list; null if it isn't there **/
	public static function modsToGet(folder:String):Array<Dynamic>
	{
		inline function needs(folder:String):Bool return !MegaUpdater.modInstalled(folder) || MegaUpdater.modOutdated(folder); // ModOfferSubState replaces an outdated one
		if(catalog == null || folder == null || folder.length < 1 || !needs(folder)) return null;
		var want:Array<String> = [folder, Mods.PARTS.get(folder)].concat([for (part => whole in Mods.PARTS) if(whole == folder) part]);
		var found:Array<Dynamic> = [for (mod in states.ModDownloaderState.catalogMods(catalog)) if(want.contains(mod.folder) && needs(mod.folder)) mod];
		return Lambda.exists(found, mod -> mod.folder == folder) ? found : null;
	}

	/** Whether the other game could take a song of mine over the LAN, from a mod (not the game's own) **/
	public static function rivalTakes(folder:String):Bool
		return rivalTakesFiles && folder != null && folder.length > 0 && LanFiles.onLan();

	/** Whether the others could download the mod of a song of mine: in the mod list, and none of its songs in what they all have (Freeplay offers it) **/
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
		if(pendingSong == null || pendingSong[3] == '1' || myKeys == null || myKeys.contains(pendingSong[0] + '/' + Paths.formatToSongPath(pendingSong[1])))
			pendingSong = null; // else Freeplay still asks for it (its mod, its files), so this game has it when the song starts again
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
				if(!hosting || links.length + 1 >= LanProto.MAX_PEOPLE || inSong || loadingSong) try cast(m[2], Socket).close() catch(e:Dynamic) {} // full, and not into a song that's on
				else start(m[2]);
			case 'connected':
				stopFinding();
				start(m[2]);
			case 'failed':
				status = 'Could not join ${m[2]}';
			case 'lost':
				dropped(m[2]);
			case 'msg':
				var parts:Array<String> = m[2];
				if(!LanProto.valid(parts)) return; // anything else is dropped
				if(hosting)
				{
					var link:LanLink = linkFor(m[3]);
					if(link == null || parts[0] == 'from') return;
					if(message(parts, m[4], link.id) && RELAYED.contains(parts[0])) // the other guests hear it too
						out(LanProto.line((['from', link.id]:Array<Dynamic>).concat(cast parts)), null, link);
				}
				else if(m[3] == socket)
				{
					if(parts[0] != 'from') message(parts, m[4], 0);
					else if(LanProto.valid(parts.slice(2)) && Std.parseInt(parts[1]) != 0) message(parts.slice(2), m[4], Std.parseInt(parts[1]));
				}
			case 'files':
				LanFiles.handle(m[2]);
		}
	}

	/** What the host passes on from one guest to the others **/
	static final RELAYED:Array<String> = ['library', 'doing', 'wheel', 'song', 'missing', 'cant', 'quit', 'ready', 's', 'final', 'pausing', 'pause', 'resume', 'desync',
		'note', 'skip', 'ring', 'value', 'select', 'iconask', 'iconpng', 'picture', 'getmod', 'sendme', 'filesgo'];
	/** What only the host says **/
	static final HOST_ONLY:Array<String> = ['go', 'go3', 'pos', 'settings', 'side', 'roster', 'pick'];

	/** A message from someone (the host is 0): false if it isn't for now, or not theirs to send **/
	static function message(m:Array<String>, arrived:Float, from:Int):Bool
	{
		inline function f(i:Int):Float return Std.parseFloat(m[i]);
		inline function n(i:Int):Int return Std.parseInt(m[i]);
		if(!LanProto.current(m, seq, hosting, guestPicks)) return false; // an earlier song's, or a pick from who doesn't pick
		if(hosting && (m[0] == 'song' || m[0] == 'wheel') && from != picker) return false; // only the guest with the pick
		if(HOST_ONLY.contains(m[0]) && (hosting || from != 0)) return false;
		if(hosting && m[0] != 'hello' && person(from) == null) return false; // hello first

		switch(m[0])
		{
			case 'hello':
				var name:String = shown(m[1], 20);
				var version:String = m[2] != states.MainMenuState.megaMixVersion ? ' (they have v${shown(m[2], 20)}, you have v${states.MainMenuState.megaMixVersion})' : '';
				if(m[5] != LanProto.TAG) // another protocol: an older or newer game
				{
					var why:String = hosting ? '$name tried to join with another version of MegaMix$version' : '$name\'s lobby is another version of MegaMix$version';
					if(hosting)
					{
						sendTo(linkOf(from), ['bye']);
						dropLink(linkOf(from));
					}
					else
					{
						send(['bye']);
						lost();
					}
					note(why);
					status = why;
					return false;
				}
				librarySent = false; // they get what I have
				swapAsked = pickAsked = false;
				if(hosting)
				{
					var link:LanLink = linkOf(from);
					if(person(from) != null) return false;
					people.push({id: from, name: name, icon: m[3], slot: -1, bot: m[4] == 'bot'}); // LobbyState only shows an icon this game has
					joined = true;
					sendTo(link, ['settings', haxe.Json.stringify(settings)]);
					for (id => library in libraryOf) sendTo(link, ['from', id, 'library', library]); // what the others have
					arrange();
					sendRoster();
					status = '$name joined' + version;
					return true;
				}
				if(!rosterSeen) // the host and me, until its roster says who else (tools/lanbot sends none)
				{
					myId = 1;
					people = [{id: 0, name: name, icon: m[3], slot: 0, bot: m[4] == 'bot'}, {id: 1, name: myName(), icon: myIcon(), slot: 1, bot: false}];
				}
				else if(person(0) != null) person(0).bot = m[4] == 'bot';
				#if ACHIEVEMENTS_ALLOWED MegaAchievements.lobbyEntered(false); #end
				mergeLibraries();
				status = sideText() + version;
			case 'roster':
				try
				{
					var list:Array<Dynamic> = haxe.Json.parse(m[1]);
					var got:Array<LanPerson> = [];
					for (p in list)
					{
						if(!Std.isOfType(p.id, Int) || !Std.isOfType(p.slot, Int) || p.slot < -1 || p.slot > 2) throw 'not a roster';
						got.push({id: p.id, name: shown(Std.string(p.name), 20), icon: Std.string(p.icon), slot: p.slot, bot: p.bot == true});
					}
					if(got.length > LanProto.MAX_PEOPLE || !Lambda.exists(got, p -> p.id == n(2))) return false;
					var was:Int = rosterSeen ? mySlot() : -2;
					rosterSeen = true;
					myId = n(2);
					people = got;
					if(mySlot() != was) status = sideText();
					mergeLibraries();
					someoneLeft();
				}
				catch(e:Dynamic) {}
			case 'ping':
				if(hosting) sendTo(linkOf(from), ['pong', m[1], arrived, now()]);
				else send(['pong', m[1], arrived, now()]);
			case 'pong':
				if(hosting) { if(linkOf(from) != null) linkOf(from).sync.add(f(1), f(2), f(3), arrived); }
				else sync.add(f(1), f(2), f(3), arrived);
			case 'pick':
				var to:Null<Int> = m.length > 1 ? Std.parseInt(m[1]) : null; // tools/lanbot's hand it to me
				picker = to == null ? myId : to;
				pickAsked = false;
				if(!aborted) status = guestPicks ? '${nameOf(0)} lets you pick the next song' : '${nameOf(picker)} picks the next song'; // not over why the last song didn't go on (the lobby says who picks anyway)
			case 'song':
				picker = 0;
				seq = n(1);
				matchSpeed = Math.max(0.25, Math.min(4, f(5)));
				newSong(m[2], m[3], m[6] == '1');
				if(Std.string(m[6]) == '1') ModRuntime.lan.set(m[2], CODENAME); // a mod with both engines' files that their game plays with Codename: so does this one, or its song isn't found
				songFrom = nameOf(from);
				pickedBy = from;
				pendingSong = [m[2], m[3], m[4], m[6] == '1' ? '1' : '0', m[7]]; // a Codename song in their game (which version of its mod to offer); its files (LanFiles)
				if(inSong) leaveNow = '${nameOf(from)} picked ${m[3]}'; // still in a song here: out of it, into theirs
			case 'missing':
				outOf.set(from, true);
				if(slotIn(from) >= 0) waitOn.set(from, true);
				if(slotIn(from) >= 0 && pickedBy != 0) picker = pickedBy; // a guest's pick: theirs again, to start it once the others have it
				if(slotIn(from) >= 0) abort(missingText(nameOf(from), shown(m[2]), m.length > 4 ? shown(m[3]) : '', m.length > 4 ? shown(m[4]) : '')); // one watching just doesn't
			case 'cant':
				outOf.set(from, true);
				if(slotIn(from) >= 0) abort('${nameOf(from)} could not load ${shown(m[2])}');
			case 'quit':
				outOf.set(from, true);
				if(myFinal == null && slotIn(from) >= 0 && !finalOf.exists(from)) abort('${nameOf(from)} left the song');
			case 'ready':
				readyOf.set(from, true);
			case 'go':
				if(!hosting) goAt = sync.known ? sync.toLocal(f(2)) : now() + START_LEAD; // no clock yet (no ping came back): as if it came at once
			case 'pos':
				if(!leads() && sync.known) hostPos = {at: sync.toLocal(f(2)), pos: f(3)};
			case 's':
				if(!finalOf.exists(from)) liveOf.set(from, {score: n(2), misses: n(3), accuracy: f(4)});
			case 'note':
				var slot:Int = slotIn(from), line:Int = m[5] == null ? -1 : n(5);
				// the first player of each side but mine is seen playing (whoever watches sees both)
				if(slot >= 0 && Lambda.find(match, p -> p.slot == slot).id == from && (spectating || slot != slotNow()))
				{
					watching = true;
					if(trio) line = -10 - slot; // Psych: whose part's
					else if(spectating && slot == 0 && line < 0) line = -2; // Psych: BF's notes, which are "mine" for one watching
					if(onRivalNote != null && stats() != null) onRivalNote(m[2] == '1', f(3), n(4), line); // a note can outlast the song
				}
			case 'select':
				selected(from, n(2), n(3) == 1);
			case 'ring':
				if(inSong && states.PlayState.instance != null) states.PlayState.instance.callOnLuas('onRivalRing', [n(2), f(3)]);
			case 'value':
				if(inSong && states.PlayState.instance != null) states.PlayState.instance.callOnScripts('onRivalValue', [m[2], f(3)]);
				#if CODENAME_ALLOWED if(inSong && FlxG.state is funkin.game.PlayState) cast(FlxG.state, funkin.game.PlayState).scripts.call('onRivalValue', [m[2], f(3)]); #end
			case 'skip':
				skipOf.set(from, true);
			case 'final':
				finalOf.set(from, {score: n(2), misses: n(3), accuracy: f(4), exact: LanProto.exact(m), rank: LanProto.rank(m)});
				record();
			case 'doing':
				doingOf.set(from, m[1]);
				if(m[1] != 'playing') pausingOf.remove(from);
			case 'pausing':
				pausingOf.set(from, m[2] == '1');
			case 'pause':
				pauseAt.set(from, f(2));
				pausingOf.remove(from);
				resumeOf.remove(from);
				if(!pausedNow) pauseWanted = true;
				#if SMOKE_TEST debug.SmokeTest.lanLog('PAUSE from ${nameOf(from)}'); #end
			case 'desync':
				syncing = true;
				if(!pausedNow) pauseWanted = true;
			case 'resume':
				resumeOf.set(from, true);
				checkResume();
			case 'go3':
				if(pausedNow && resumeAt < 0)
				{
					resumeAt = sync.known ? sync.toLocal(f(2)) : now() + 3;
					resumePos = f(3);
				}
			case 'library':
				libraryOf.set(from, m[1]);
				mergeLibraries();
			case 'wheel':
				try
				{
					var names:Array<String> = [for (name in (haxe.Json.parse(m[2]):Array<Dynamic>)) Std.string(name)];
					if(names.length > 0 && n(1) >= 0 && n(1) < names.length) pendingWheel = {pick: n(1), names: names, from: m[3]};
				}
				catch(e:Dynamic) {}
			case 'icon':
				if(person(from) != null) person(from).icon = m[1];
				if(hosting) sendRoster();
			case 'iconask':
				if(m[1] == myIcon()) sendIcon(from);
			case 'iconpng': // passed on only when it's a small PNG of the icon they have now
				var bytes:haxe.io.Bytes = person(from) != null && person(from).icon == m[1] ? LanProto.iconPng(m[2]) : null;
				if(bytes == null) return false;
				if(iconAsked.exists('$from|${m[1]}') && (!iconPics.exists(from) || iconPics.get(from).spec != m[1]))
				{
					var pic:openfl.display.BitmapData = try openfl.display.BitmapData.fromBytes(openfl.utils.ByteArray.fromBytes(bytes)) catch(e:Dynamic) null;
					iconPics.set(from, {spec: m[1], pic: pic}); // null if it didn't decode: LobbyState shows 'face'
					#if SMOKE_TEST debug.SmokeTest.lanLog('ICON from ${nameOf(from)}: ${m[1]} ${pic == null ? "did not decode" : pic.width + "x" + pic.height}'); #end
				}
			case 'picture': // the first one counts: one person, one picture
				var bytes:haxe.io.Bytes = person(from) == null || pictures.exists(from) ? null : LanProto.iconPng(m[1]);
				var pic:openfl.display.BitmapData = bytes == null ? null : try openfl.display.BitmapData.fromBytes(openfl.utils.ByteArray.fromBytes(bytes)) catch(e:Dynamic) null;
				if(pic == null) return false;
				pictures.set(from, pic);
				#if SMOKE_TEST debug.SmokeTest.lanLog('PICTURE from ${nameOf(from)}: ${pic.width}x${pic.height}'); #end
			case 'getmod': // they didn't have the picked song's mod: what they're doing about it
				#if SMOKE_TEST if(m[1] != 'downloading') debug.SmokeTest.lanLog('GETMOD got ${m[1]}'); #end
				var song:String = lastPick != null ? lastPick[1] : 'the song';
				var who:String = nameOf(from);
				if(LanFiles.sending) switch(m[1]) // they asked this game for its song's files
				{
					case 'asking': status = '$who does not have your copy of $song: offering to send it';
					case 'downloading': status = 'Sending $song to $who ' + bar(n(2));
					case 'no': status = '$who did not take your copy of $song';
					case 'failed': status = 'Could not send $song to $who';
				}
				else switch(m[1])
				{
					case 'asking': status = '$who does not have $song: asking them to download its mod';
					case 'downloading': status = '$who is downloading the mod for $song ' + bar(n(2));
					case 'no': status = '$who did not want to download the mod for $song';
					case 'failed': status = '$who could not download the mod for $song';
				}
				var stopped:Bool = (m[1] == 'done' || m[1] == 'no' || m[1] == 'failed') && waitOn.remove(from); // once they're through ('asking' and 'downloading' come first); one watching gets it for later: the song isn't held for them
				if(m[1] == 'done' && stopped && lastPick != null && waitOn.keys().hasNext())
					status = '$who got the mod for $song: waiting for the others';
				else if(m[1] == 'done' && stopped && lastPick != null)
				{
					status = LanFiles.sending ? '$who has $song: starting it' : '$who got the mod: starting $song';
					repick = lastPick; // LobbyState and Freeplay pick it again
					lastPick = null;
				}
				else if((m[1] == 'no' || m[1] == 'failed') && stopped) lastPick = null; // it can't go on with them: another's 'done' doesn't start it
			case 'settings':
				try
				{
					var changed:Dynamic = haxe.Json.parse(m[1]);
					var speed:Float = changed.speed, winBy:String = changed.winBy;
					var mode:String = LanProto.MODES.contains(changed.mode) ? changed.mode : '1v1'; // tools/lanbot's have no mode
					if(LanProto.finite(speed) && speed >= 0.25 && speed <= 4 && LanProto.WIN_BY.contains(winBy)) settings = {speed: speed, winBy: winBy, mode: mode, koth: changed.koth == true};
				}
				catch(e:Dynamic) {}
			case 'ask':
				var yes:Bool = m[2] == 'yes';
				if(!hosting) return false;
				if(m[1] == 'swap') swapAsked = yes;
				else if(m[1] == 'pick')
				{
					pickAsked = yes && !guestPicks;
					askedPick = pickAsked ? from : -1;
				}
				status = !yes ? sideText() : m[1] == 'swap' ? '${nameOf(from)} wants to swap sides' : '${nameOf(from)} wants to pick the next song';
			case 'sendme': // passed on to all: the picker's game answers
				if(hosting) LanFiles.seen(m[4]);
				LanFiles.asked(m[2], m[3], m[4]);
			case 'filesgo':
				LanFiles.go(m[1], Std.string(m[2]) != '0');
			case 'side': // tools/lanbot as the host
				swapAsked = false;
				if(!rosterSeen && person(myId) != null)
				{
					person(myId).slot = m[1] == 'opponent' ? 1 : 0;
					if(person(0) != null) person(0).slot = 1 - person(myId).slot;
				}
				status = sideText();
			case 'bye':
				if(hosting) dropLink(linkOf(from));
				else lost();
		}
		return true;
	}

	static function update()
	{
		clock += FlxG.elapsed;
		#if SMOKE_TEST flushDelayed(); #end
		var m:Array<Dynamic>;
		while((m = inbox.pop(false)) != null) handle(m);

		if(hosting && links.length + 1 < LanProto.MAX_PEOPLE && !inSong && !loadingSong && announcer != null && clock - lastAnnounce > 1.5) // while there's room
		{
			lastAnnounce = clock;
			var bytes = haxe.io.Bytes.ofString([LanProto.TAG, myName(), states.MainMenuState.megaMixVersion].join('\t'));
			var to = new Address();
			to.host = new Host(loopback ? '127.0.0.1' : '255.255.255.255').ip;
			to.port = FIND_PORT;
			try announcer.sendTo(bytes, 0, bytes.length, to) catch(e:Dynamic) {}
		}
		lobbies = [for (l in lobbies) if(clock - l.seen < 5) l];
		for (link in links.copy()) if(person(link.id) == null && clock - link.since > 10) dropLink(link); // never said hello, such as a port scanner: it would keep a player's place
		if(LanFiles.swapped && !connected && !inSong && !loadingSong) LanFiles.restore(); // the match is over: another game's files leave my mods
		if(connected && people.length > 1 && !librarySent) // what I have, for the songs all can play and the wheel
		{
			librarySent = true;
			var favorites:Array<String> = Achievements.saveSlot.data.favorites;
			send(['library', haxe.Json.stringify({favorites: favorites == null ? [] : favorites, songs: songKeys(), files: 1,
				stale: [for (folder in Mods.getModDirectories()) if(['outdated', 'fixes'].contains(whyMissing(folder))) folder]})]); // files: it takes a song's files (LanFiles)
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
			if(trio && selectDone) // each player's share of the bar: by how far ahead they are of the others, on average; the computer's part has none
			{
				var all:Array<LanStats> = [for (slot in 0...3) Lambda.exists(match, p -> p.slot == slot) ? sideStats(slot) : null];
				var players:Array<LanStats> = [for (a in all) if(a != null) a];
				var even:Bool = players.length != match.length || players.length < 2; // not everyone's stats yet
				var aims:Array<Float> = [for (slot in 0...3) !Lambda.exists(match, p -> p.slot == slot) ? 0 : even ? 1 / match.length
					: (1 + 0.9 * Lambda.fold(players, (b, sum:Float) -> sum + (b == all[slot] ? 0 : LanProto.lead(all[slot], b, settings.winBy)), 0.0) / (players.length - 1)) / players.length];
				for (i in 0...3) shares[i] += (aims[i] - shares[i]) * (1 - Math.exp(-FlxG.elapsed * 4));
			}
			var view:Int = Std.int(Math.max(0, slotNow())); // one watching sees BF's side as theirs
			var ours:LanStats = sideStats(view), theirs:LanStats = sideStats(view, true);
			var winning:Float = ours == null || theirs == null ? 1 : 1 + 0.9 * LanProto.lead(ours, theirs, settings.winBy);
			health += (winning - health) * (1 - Math.exp(-FlxG.elapsed * 4));
			if(connected && started && myFinal == null && rival != null && rival.score > 0 && songEnd() > 0 && rawPos() >= songEnd() / 2)
				behind = Math.max(behind, 1 - live.score / rival.score);
			inSong = true;
			loadingSong = false;
			if(connected && myFinal == null && !spectating && clock - lastStats > 0.25)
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
		var loading:Array<Int> = [for (id in others()) if(!readyOf.exists(id)) id];
		if(sentReady && loading.length == 0 && bothReadySince < 0) bothReadySince = t;
		if(hosting && bothReadySince >= 0 && goAt < 0)
		{
			var rtt:Float = 0;
			for (l in links) rtt = Math.max(rtt, l.sync.rtt);
			goAt = t + START_LEAD + rtt;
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
		if(hosting && loading.length > 0 && t - waitSince > LOAD_TIMEOUT)
		{
			var late:Array<Int> = [for (id in loading) if(slotIn(id) >= 0) id];
			if(late.length > 0) giveUp('${nameOf(late[0])} took too long to load the song');
			else for (id in loading) outOf.set(id, true); // only watching: the song starts without them
		}
		else if(!hosting && goAt < 0 && t - waitSince > LOAD_TIMEOUT + GO_TIMEOUT) giveUp('${nameOf(0)} never started the song');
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
		if(!spectating) // one watching only sees the results
		{
			finalOf.set(myId, done);
			send(['final', seq, done.score, done.misses, done.accuracy, done.rank, done.exact]);
		}
		record();
	}

	// every player finished: the match counts, once, whatever happens after that
	static function record()
	{
		if(recorded || match.length == 0) return;
		for (p in match) if(!finalOf.exists(p.id)) return;
		recorded = true;
		var mine:Int = slotNow();
		#if ACHIEVEMENTS_ALLOWED
		if(match.length == 2 && mine >= 0 && myFinal != null) // the achievements are 1v1's: a team's match, or one watched, doesn't count
			MegaAchievements.matchEnd({winBy: settings.winBy, me: myFinal, rival: sideStats(mine, true), name: [for (p in match) if(p.slot != mine) p.name].join(' & '), song: null, length: songLength, behind: behind, combo: longestCombo, fair: matchSpeed >= 1});
		#end
		if(hosting) kingOfTheHill();
	}

	/** The host, after a 1v1 song in King of the Hill: the loser waits, who has waited longest plays BF, the winner (the king) the opponent. A tie: the king stays **/
	static function kingOfTheHill()
	{
		var bf:LanPerson = Lambda.find(match, p -> p.slot == 0), king:LanPerson = Lambda.find(match, p -> p.slot == 1);
		if(!settings.koth || settings.mode != '1v1' || people.length < 3 || match.length != 2 || bf == null || king == null || person(bf.id) == null || person(king.id) == null) return;
		var loser:LanPerson = bf;
		if(sideWon(0) == true)
		{
			loser = king;
			king = bf;
		}
		var order:Array<Int> = LanProto.kingOfTheHill([for (p in people) p.id], king.id, loser.id);
		people = [for (id in order) person(id)];
		for (i => p in people) p.slot = i == 0 ? 0 : i == 1 ? 1 : -1;
		arrange();
		sendRoster();
		#if SMOKE_TEST debug.SmokeTest.lanLog('KOTH king ${king.name}, ${loser.name} waits: ' + [for (p in people) '${p.name}:${p.slot}'].join(' ')); #end
		status = 'King of the Hill: ${king.name} stays, ${people[0].name} takes them on';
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
		return connected && myFinal != null && unfinished().length > 0 && now() - finishedAt < FINAL_TIMEOUT;

	/** The players still playing the song, as "Ana, Bo" **/
	public static function unfinished():String
		return [for (p in match) if(p.id != myId && !finalOf.exists(p.id) && ['waiting', 'playing', 'paused'].contains(doingOf.get(p.id))) p.name].join(', ');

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
		var text:String = match.length == 2 && !spectating ? line('YOU', me) + '\n' + line(rivalName.length > 0 ? rivalName.toUpperCase() : 'RIVAL', rival)
			: (spectating ? 'WATCHING\n' : '') + [for (p in match) (trio ? (selectDone ? LanProto.TRIO_PARTS[p.slot].toUpperCase() + ' ' : '') : p.slot == 0 ? 'BF ' : 'OPP ') + line(p.id == myId ? 'YOU' : p.name.toUpperCase(), statsOf(p.id))].join('\n');
		if(connected && rivalDoing != 'playing' && rivalDoing.length > 0) text += '  (' + doingText(rivalDoing) + ')';
		var loading:Array<String> = [for (id in others()) if(!readyOf.exists(id)) nameOf(id)];
		if(!started && connected) text += startFn == null ? '' : goAt >= 0 ? '\nStarting together...' : loading.length == 0 ? '\nStarting...' : '\nWaiting for ${loading.join(", ")} to load...\n(ESCAPE: leave)';
		else if(!connected) text += '\n(disconnected)';
		if(matchSpeed != settings.speed) text += '\nA Codename song: played at ${matchSpeed}x';
		if(holdSince >= 0) text += '\nHOLD TO PAUSE: ' + Std.int(Math.min(PAUSE_HOLD, Sys.time() - holdSince) * 10) / 10 + ' / $PAUSE_HOLD';
		if(rivalPausing) text += '\n' + [for (id => on in pausingOf) if(on && id != myId) nameOf(id)].join(', ') + ' is pausing...';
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
		if(connected && started && !spectating) send(['note', seq, hit ? 1 : 0, Math.round(time * 100) / 100, lane, line]);

	/** Called by Triple Trouble's ring script: how many this player has now, and the time of the one just hit (-1 if none) **/
	public static function sendRing(rings:Int, time:Float)
		if(connected && started && !spectating) send(['ring', seq, rings, Math.round(time * 100) / 100]);

	/** Called by a song's script: a number of this player's that the other game's scripts get in onRivalValue(name, value) **/
	public static function sendValue(name:String, value:Float)
		if(connected && started && !spectating) send(['value', seq, name, value]);

	/** Called by a song's script that just moved the song, as the others' scripts do too: until theirs have, being apart isn't a desync **/
	public static function jumped()
	{
		hostPos = null;
		lastSync = now();
	}

	// ___ cutscenes: skipped only once every player wants to (those watching skip with them) ___

	// the players who haven't asked to skip yet, and aren't past it either
	static function votersLeft():Array<Int>
		return [for (id in others()) if(slotIn(id) >= 0 && !person(id).bot && !skipOf.exists(id) && !(started ? finalOf.exists(id) : readyOf.exists(id))) id];

	/** Whether the cutscene that's on skips now: this player just asked to (or asked before), and so did the others, or they're past it **/
	public static function skip(asked:Bool):Bool
	{
		if(!connected) return asked;
		if(BotPlayer.on && Lambda.count(skipOf) > 0) asked = true; // the bot has no opinion
		if(asked && !skipVoted && !spectating)
		{
			skipVoted = true;
			send(['skip', seq]);
		}
		if((!skipVoted && !spectating) || votersLeft().length > 0) return false;
		skipVoted = false; // the next cutscene's another vote
		skipOf.clear();
		return true;
	}

	/** What the vote says now, or null **/
	public static function skipText():String
	{
		if(!connected || spectating) return null;
		var players:Array<Int> = [for (id in others()) if(slotIn(id) >= 0) id];
		var asked:Array<Int> = [for (id in players) if(skipOf.exists(id)) id];
		var votes:Int = asked.length + (skipVoted ? 1 : 0), all:Int = players.length + 1;
		if(votes == 0) return null;
		return skipVoted ? 'Skip cutscene: $votes/$all (waiting for ${[for (id in votersLeft()) nameOf(id)].join(", ")})' : '${nameOf(asked[0])} wants to skip ($votes/$all): hold SPACE';
	}

	public static function clearSkip()
	{
		skipVoted = false;
		skipOf.clear();
	}

	// ___ pausing ___

	/** Each frame while the pause key could pause: true once it has been held long enough. Whoever watches doesn't pause the match **/
	public static function holdToPause(held:Bool):Bool
	{
		if(!held || spectating)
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

	/** Another player paused: true once, for this game to pause too **/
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
		#if SMOKE_TEST debug.SmokeTest.lanLog('PAUSED at $pausePos'); #end
		if(spectating) readyToResume(); // the players decide
	}

	public static function readyToResume()
	{
		if(wantResume || !pausedNow) return; // not paused (any more): resumed this frame
		#if SMOKE_TEST debug.SmokeTest.lanLog('RESUME wanted'); #end
		wantResume = true;
		send(['resume', seq]);
		checkResume();
	}

	// the others still in the song
	static function stillIn():Array<Int>
		return [for (id in others()) if(['waiting', 'playing', 'paused'].contains(doingOf.get(id))) id];

	static function checkResume()
	{
		if(!pausedNow || !wantResume || resumeAt >= 0) return;
		var inIt:Array<Int> = connected ? stillIn() : [];
		if(inIt.length == 0) // alone
		{
			resumeAt = now() + 3;
			resumePos = pausePos;
		}
		else if(hosting && Lambda.foreach(inIt, id -> resumeOf.exists(id))) // the host says when and where, so all go on together from the earliest spot
		{
			resumePos = pausePos;
			for (id in inIt) if(pauseAt.exists(id) && resumePos != null) resumePos = Math.min(resumePos, pauseAt.get(id));
			resumeAt = now() + 3;
			send(['go3', seq, resumeAt, resumePos]);
		}
	}

	/** Seconds until all resume, or null while waiting **/
	public static function resumeIn():Null<Float>
	{
		checkResume(); // the others may have left meanwhile
		return resumeAt < 0 ? null : resumeAt - now();
	}

	/** What the pause menu says about the others **/
	public static function pauseText():String
	{
		if(!connected) return 'The other player left';
		var inIt:Array<Int> = stillIn();
		var ready:Array<String> = [for (id in inIt) if(resumeOf.exists(id)) nameOf(id)], notYet:Array<String> = [for (id in inIt) if(!resumeOf.exists(id)) nameOf(id)];
		if(wantResume) return notYet.length == 0 ? (ready.length == 1 ? '${ready[0]} is ready' : 'Everyone is ready') : 'Waiting for ${notYet.join(", ")} to resume...';
		return ready.length > 0 ? '${ready.join(", ")} ${ready.length == 1 ? "wants" : "want"} to resume' : inIt.length > 1 ? 'Every game is paused' : 'Both games are paused';
	}

	/** The countdown ended: call before the pause menu closes, which plays the song on from where this puts it **/
	public static function resumed()
	{
		var pos:Null<Float> = resumePos != null ? resumePos : pausePos;
		if(pos != null) setPos(pos + Math.max(0, now() - resumeAt) * 1000 * rate());
		pausedNow = wantResume = syncing = false;
		resumeOf.clear();
		pauseAt.clear();
		pausePos = resumePos = null;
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
		var sides = resultSides();
		if(sides == null) return null;
		var won:Null<Bool> = iWon(), top = Lambda.find(sides, side -> side.won == true), winner:String = top == null ? null : top.name;
		var verdict:String = slotNow() < 0 ? (winner == null ? ' - a tie' : ' - $winner won') : won == true ? ' - YOU WON!' : won == false ? ' - they won' : ' - a tie';
		return 'LAST SONG (by ${settings.winBy}): ' + [for (side in sides) '${side.name} ${showStat(side.stats)}'].join(', ') + verdict + (settings.winBy == 'competitive' && sides.length == 2 ? ' ' + tally(sides[0].stats, sides[1].stats) : '');
	}

	/** Whether my side won the last song by the lobby's rule: null for a tie, without one, or watching **/
	public static function iWon():Null<Bool>
		return slotNow() < 0 ? null : sideWon(slotNow());

	/** A match's health, which nobody dies of: who's winning by the lobby's rule, from 0 (the other side) to 2 (this one; for whoever watches, BF's) **/
	public static var health(default, null):Float = 1;

	/** Competitive: the stats one player won and the other did, as 2-1 **/
	public static function tally(a:LanStats, b:LanStats):String
		return LanProto.points(a, b) + '-' + LanProto.points(b, a);

	/** What the lobby's rule goes by **/
	public static function showStat(s:LanStats):String
		return settings.winBy == 'accuracy' ? '${s.accuracy}%' : settings.winBy == 'misses' ? '${s.misses} misses' : settings.winBy == 'competitive' ? '${s.score}  ${s.accuracy}%  ${s.misses} misses' : '${s.score}';
}
