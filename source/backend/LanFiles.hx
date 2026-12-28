package backend;

import backend.LanProto;
import haxe.Json;
import haxe.io.Bytes;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
import sys.io.FileOutput;
import sys.net.Host;
import sys.net.Socket;
import sys.thread.Deque;
import sys.thread.Thread;

typedef LanWait = {token:String, send:Bool, folder:String, song:String, codename:Bool, have:Bool}

/**
	LAN play: the picker sends its song's files to the other game when that one doesn't have the song, or has another copy of it (an older
	one, or the picker's own cover in a mod both have). Never over the internet: both games check the address their connection really uses.
	Only what the other game doesn't have the same of is sent, and only once its player says yes (told how much, and how many scripts).

	The receiver checks everything: paths inside the mod's folder, no programs or libraries, a size cap, each file's checksum. Files are
	written to lan/incoming and moved into place only once all have come in whole. They last the match: a file one replaces is kept in
	lan/originals, and once the match is over (or when the game next starts, after a crash) the originals go back and the new files are
	deleted, as lan/received.json lists them. Main restores them before MegaUpdater.fixMods, so the fixes see the mods as they are.

	The files go over a second connection to the host's port (the one guests joined: no other port needs the firewall). Each guest end connects
	there; between two guests, the host joins their two connections and passes the bytes on. The host takes them only from this network.
	The match's messages: 'sendme' (the receiver: folder, song, token), 'filesgo' (the picker, ready: token, 1; or 0: it can't send). On that
	connection: a guest's "MEGAMIXFILES <token>" line; the sender's file list ([path, size, crc, or '' for a file compared by its size]); the receiver's list of the
	paths it wants (none: no); then each file: its size, its bytes, its crc.
**/
@:access(backend.Lan)
class LanFiles
{
	static inline var HELLO:String = 'MEGAMIXFILES';
	static inline var LEDGER:String = 'lan/received.json';
	static inline var CHUNK:Int = 1 << 20;
	static inline var MAX_LIST:Int = 64 << 20; // bytes of a file list

	/** My song is being sent to the other game: the lobby says so **/
	public static var sending:Bool = false;
	/** Files of another game's are in my mods now, to put back once the match is over **/
	public static var swapped(default, null):Bool = false;
	static var ownCopy:Array<String> = []; // folder/song: this player plays their own copy of the other's song
	static var expected:LanWait = null; // the receiver's: the song it asked for, until its connection is made
	static var sends:Map<String, LanWait> = []; // the picker's: one per game that asked for its song, by token
	static var tokens:Map<String, Bool> = []; // the host's: the asks it passed on: the only connections it takes for files
	static var pending:Map<String, Socket> = []; // the host's: one guest's end, until the other guest's comes
	static var open:Array<Socket> = []; // the second connections, closed when the match ends
	static var answers:Deque<Int> = new Deque(); // the receiving player's: 0 yes, 1 play my own copy, -1 no
	static var lastProgress:Float = 0;

	// ___ checking: the 'song' message's list of the song's own files, so the other game sees whether its copy is the same ___

	/** The song's own files (charts, audio, scripts) as JSON, for the 'song' message: '' for a song of the game's own **/
	public static function songList(folder:String, song:String, codename:Bool):String
	{
		if(folder == null || folder.length < 1) return '';
		try return Json.stringify(list(folder, song, codename, false)) catch(e:Dynamic) trace('The files of $folder/$song can\'t be listed, so the other game can\'t check its copy: $e');
		return '';
	}

	/** Whether the picker's game could send me its song: it gave its list, and the match is over this network **/
	public static function canGet(folder:String, files:String):Bool
		return files != null && files.length > 0 && LanProto.safePath(folder) && onLan();

	/** Whether the picker's copy of its song isn't this game's: a file of its own missing here, or not the same **/
	public static function differs(folder:String, song:String, files:String):Bool
	{
		if(ownCopy.contains('$folder/$song')) return false;
		try return toGet(folder, Json.parse(files)).length > 0 catch(e:Dynamic) return false;
	}

	/** The host's address, if my connection to it is on this network (never the internet); else null. The host checks each connection that comes **/
	static function hostAddress():String
	{
		var ip:String = try Lan.socket.peer().host.toString() catch(e:Dynamic) null;
		return LanProto.lanAddress(ip, Lan.loopback) ? ip : null;
	}

	public static function onLan():Bool
		return Lan.connected && (Lan.hosting || hostAddress() != null);

	// ___ the receiver ___

	/** Asks the picker for its song's files; have: this game has another copy of the song **/
	public static function get(folder:String, song:String, have:Bool)
	{
		while(answers.pop(false) != null) {}
		var token:String = [for (_ in 0...4) StringTools.hex(Std.random(0x10000), 4)].join('');
		expected = {token: token, send: false, folder: folder, song: song, codename: false, have: have};
		if(Lan.hosting) seen(token);
		Lan.send(['sendme', Lan.seq, folder, song, token]); // before 'getmod', so their lobby says what it is
		Lan.gettingMod('asking');
		Lan.status = 'Asking ${Lan.songFrom} for $song...';
		var g:Int = Lan.gen;
		haxe.Timer.delay(function() if(g == Lan.gen && expected != null && expected.token == token) { expected = null; handle(['failed', 'their game did not send it']); }, 60000);
		#if SMOKE_TEST debug.SmokeTest.lanLog('FILES asks for $folder/$song (have another copy: $have)'); #end
	}

	/** 'filesgo': the picker is ready to send (or can't: not on this network). A guest connects to the host; the host waits for the picker's **/
	public static function go(token:String, ok:Bool)
	{
		if(expected == null || expected.token != token) return;
		if(!ok)
		{
			expected = null;
			return handle(['failed', 'their game can send it only over a home network']);
		}
		if(!Lan.hosting) connect(expected);
	}

	/** The host: an ask it passed on, whose connections it takes for a while **/
	public static function seen(token:String)
	{
		tokens.set(token, true);
		var g:Int = Lan.gen;
		haxe.Timer.delay(function() if(g == Lan.gen && tokens.remove(token) && pending.exists(token)) { close(pending.get(token)); pending.remove(token); }, 90000);
	}

	static function receive(s:Socket, folder:String, song:String, have:Bool, g:Int)
	{
		var got:Array<{path:String, temp:String}> = [];
		var out:FileOutput = null;
		try
		{
			var wanted:Array<Array<Dynamic>> = toGet(folder, Json.parse(readBlock(s)));
			var bytes:Float = 0;
			for (f in wanted) bytes += f[1];
			if(wanted.length > 0) post(g, ['offer', folder, song, have, wanted.length, bytes, [for (f in wanted) if(LanProto.isScript(f[0])) f].length]);
			var answer:Int = wanted.length < 1 ? -2 : answers.pop(true); // -2: nothing differs after all
			writeBlock(s, Json.stringify(answer == 0 ? [for (f in wanted) f[0]] : []));
			if(answer != 0)
			{
				post(g, ['answered', folder, song, answer]);
				close(s);
				return;
			}
			if(!FileSystem.exists('lan/incoming')) FileSystem.createDirectory('lan/incoming');
			var buf:Bytes = Bytes.alloc(CHUNK), done:Float = 0, shown:Float = 0;
			for (i => f in wanted)
			{
				var size:Int = f[1];
				if(Std.parseInt(Lan.readLine(s.input)) != size) throw 'a file came at another size';
				var temp:String = 'lan/incoming/$i.part';
				got.push({path: f[0], temp: temp});
				out = File.write(temp);
				var left:Int = size, c:Int = 0xFFFFFFFF;
				while(left > 0)
				{
					var n:Int = s.input.readBytes(buf, 0, left < CHUNK ? left : CHUNK);
					if(n <= 0) throw 'cut short';
					c = crc(c, buf, n);
					out.writeFullBytes(buf, 0, n);
					left -= n;
					done += n;
					if(haxe.Timer.stamp() - shown > 0.25)
					{
						shown = haxe.Timer.stamp();
						post(g, ['progress', done / bytes]);
					}
				}
				out.close();
				out = null;
				if(Lan.readLine(s.input) != hex(c)) throw '${f[0]} came damaged';
			}
			post(g, ['received', folder, song, got]);
		}
		catch(e:Dynamic)
		{
			if(out != null) try out.close() catch(_:Dynamic) {}
			for (f in got) try FileSystem.deleteFile(f.temp) catch(_:Dynamic) {}
			post(g, ['failed', Std.string(e)]);
		}
		close(s);
	}

	/** What of the other game's list this game doesn't have the same of. Every entry is checked first: one that's wrong refuses the whole **/
	static function toGet(folder:String, files:Dynamic):Array<Array<Dynamic>>
	{
		if(!LanProto.safePath(folder)) throw 'the mod "$folder" is not a folder name';
		if(!(files is Array) || (files:Array<Dynamic>).length > LanProto.MAX_FILES) throw 'not a list of files';
		var want:Array<Array<Dynamic>> = [], bytes:Float = 0, seen:Map<String, Bool> = [];
		for (f in (files:Array<Dynamic>))
		{
			if(!(f is Array) || !(f[0] is String) || !(f[1] is Int) || !(f[2] is String) || f[1] < 0 || f[2].length > 8 || !LanProto.safePath(f[0]))
				throw 'a file not to take: ${Std.string(f).substr(0, 100)}';
			var key:String = (f[0]:String).toLowerCase(); // Windows: one file
			if(seen.exists(key)) throw '${f[0]} twice';
			seen.set(key, true);
			var mine:String = '${Paths.mods(folder)}/${f[0]}';
			if(FileSystem.exists(mine) && !FileSystem.isDirectory(mine) && FileSystem.stat(mine).size == f[1] && (f[2] == '' || crcFile(mine) == f[2])) continue;
			want.push(f);
			bytes += f[1];
		}
		if(bytes > LanProto.MAX_SEND) throw 'too big (${Math.round(bytes / 1e7) / 100} GB)';
		return want;
	}

	// ___ the picker, sending ___

	/** 'sendme': the other game asks for the song this one just picked: only that one, and only over this network **/
	public static function asked(folder:String, song:String, token:String)
	{
		var pick:Array<String> = Lan.lastPick;
		if(pick == null || pick[0] != folder || pick[1] != song || !LanProto.safePath(folder)) return;
		if(!onLan()) return Lan.send(['filesgo', token, 0]);
		#if SMOKE_TEST debug.SmokeTest.lanLog('FILES sends $folder/$song'); #end
		sending = true;
		var e:LanWait = {token: token, send: true, folder: folder, song: song, codename: pick[3] == '1', have: false};
		sends.set(token, e);
		Lan.send(['filesgo', token, 1]);
		if(!Lan.hosting) connect(e);
	}

	static function send(s:Socket, folder:String, song:String, codename:Bool)
	{
		var input:sys.io.FileInput = null;
		try
		{
			var files:Array<Array<Dynamic>> = list(folder, song, codename, true);
			writeBlock(s, Json.stringify(files));
			var sizes:Map<String, Int> = [for (f in files) (f[0]:String) => (f[1]:Int)];
			var wanted:Array<Dynamic> = Json.parse(readBlock(s));
			var buf:Bytes = Bytes.alloc(CHUNK);
			for (p in wanted)
			{
				var path:String = Std.string(p);
				if(!sizes.exists(path)) throw 'asked for $path, which is not on the list';
				var left:Int = sizes.get(path), c:Int = 0xFFFFFFFF;
				input = File.read('${Paths.mods(folder)}/$path');
				s.output.writeString('$left\n');
				while(left > 0)
				{
					var n:Int = input.readBytes(buf, 0, left < CHUNK ? left : CHUNK);
					if(n <= 0) throw 'cut short';
					c = crc(c, buf, n);
					s.output.writeFullBytes(buf, 0, n);
					left -= n;
				}
				input.close();
				input = null;
				s.output.writeString(hex(c) + '\n');
			}
			s.output.flush();
			s.input.readByte(); // the receiver closes once it has all
		}
		catch(e:Dynamic)
		{
			trace('Sending $folder: $e');
			if(input != null) try input.close() catch(_:Dynamic) {}
		}
		close(s);
	}

	/** The mod's files the other game could need: whole, all but other songs' (their charts and audio); else only the song's own. Each [path, size, crc or ''] **/
	static function list(folder:String, song:String, codename:Bool, whole:Bool):Array<Array<Dynamic>>
	{
		var root:String = Paths.mods(folder);
		var mine:Array<String> = songDirs(folder, song, codename);
		var others:Array<String> = [for (dir in dirs('$root/songs')) if(!mine.contains('songs/$dir')) dir.toLowerCase()];
		var files:Array<Array<Dynamic>> = [];
		function walk(rel:String)
		{
			for (name in FileSystem.readDirectory('$root/$rel'))
			{
				var path:String = '$rel$name', parts:Array<String> = path.split('/');
				if(files.length >= LanProto.MAX_FILES || name.charAt(0) == '.') continue; // .git and the like
				if(parts.length == 2 && ['songs', 'data'].contains(parts[0].toLowerCase()) && others.contains(name.toLowerCase())) continue; // another song's: Psych keeps its charts in data/<song>
				var full:String = '$root/$path';
				if(FileSystem.isDirectory(full)) walk('$path/');
				else if(LanProto.safePath(path))
				{
					var size:Int = FileSystem.stat(full).size;
					if(size >= 0) files.push([path, size, LanProto.isText(path) ? crcFile(full) : '']); // shortcut: Haxe's sizes are 32-bit, so a file over 2 GB is left out
				}
			}
		}
		if(whole) walk('');
		else for (dir in mine) walk('$dir/');
		return files;
	}

	// the song's own folders: data/<song> and songs/<song> (a Codename song has all in songs/<id>), and its versions' (<song>-2022)
	static function songDirs(folder:String, song:String, codename:Bool):Array<String>
	{
		var key:String = Paths.formatToSongPath(song);
		#if CODENAME_ALLOWED
		if(codename) for (s in ModRuntime.codenameSongs(folder)) if(s.name == song) key = Paths.formatToSongPath(s.id);
		#end
		return [for (top in ['songs', 'data']) for (dir in dirs('${Paths.mods(folder)}/$top'))
			if(Paths.formatToSongPath(dir) == key || StringTools.startsWith(Paths.formatToSongPath(dir), '$key-')) '$top/$dir'];
	}

	static function dirs(path:String):Array<String>
		return FileSystem.exists(path) && FileSystem.isDirectory(path) ? [for (name in FileSystem.readDirectory(path)) if(FileSystem.isDirectory('$path/$name')) name] : [];

	// ___ the second connection ___

	/** A guest connects to the host, at the address of the match's connection: the receiver's or sender's side, as e says **/
	static function connect(e:LanWait)
	{
		var ip:String = hostAddress(), port:Int = Lan.joinPort, g:Int = Lan.gen;
		if(e.send) sends.remove(e.token) else expected = null;
		if(ip == null)
		{
			if(!e.send) handle(['failed', 'not on this network']);
			return;
		}
		var s:Socket = new Socket();
		open.push(s);
		Thread.create(() -> {
			try
			{
				s.connect(new Host(ip), port);
				s.output.writeString('$HELLO\t${e.token}\n');
				s.output.flush();
			}
			catch(err:Dynamic)
			{
				close(s);
				if(!e.send) post(g, ['failed', 'could not connect: $err']);
				return;
			}
			run(s, e, g);
		});
	}

	/** The host got a connection while files are asked for: a game's second one, from this network, after its token. True if it's taken here **/
	public static function accepted(s:Socket):Bool
	{
		if(!Lan.hosting || !tokens.keys().hasNext()) return false;
		var g:Int = Lan.gen;
		Thread.create(() -> {
			try
			{
				s.setTimeout(10);
				var ip:String = s.peer().host.toString(), line:String = Lan.readLine(s.input);
				if(!LanProto.lanAddress(ip, Lan.loopback) || !StringTools.startsWith(line, '$HELLO\t')) throw 'not a game on this network';
				s.setTimeout(3600); // the receiving player may take a while to say yes
				post(g, ['conn', line.substr(HELLO.length + 1), s]);
			}
			catch(err:Dynamic) close(s);
		});
		return true;
	}

	/** The host, on the game's thread: a connection for files goes to this game's end, or joins the other guest's **/
	static function route(token:String, s:Socket)
	{
		var g:Int = Lan.gen, e:LanWait = expected != null && expected.token == token ? expected : sends.get(token);
		open.push(s);
		if(e != null)
		{
			if(e.send) sends.remove(token) else expected = null;
			tokens.remove(token);
			Thread.create(() -> run(s, e, g));
		}
		else if(pending.exists(token))
		{
			var other:Socket = pending.get(token);
			pending.remove(token);
			tokens.remove(token);
			Thread.create(() -> pump(other, s));
			Thread.create(() -> pump(s, other));
		}
		else if(tokens.exists(token)) pending.set(token, s);
		else close(s);
	}

	/** Between two guests: what one sends goes on to the other, until either closes **/
	static function pump(from:Socket, to:Socket)
	{
		var buf:Bytes = Bytes.alloc(CHUNK);
		try while(true)
		{
			var n:Int = from.input.readBytes(buf, 0, CHUNK);
			if(n <= 0) break;
			to.output.writeFullBytes(buf, 0, n);
			to.output.flush();
		}
		catch(e:Dynamic) {}
		close(from);
		close(to);
	}

	static function run(s:Socket, e:LanWait, g:Int)
		if(e.send) send(s, e.folder, e.song, e.codename) else receive(s, e.folder, e.song, e.have, g);

	static function writeBlock(s:Socket, text:String)
	{
		var b:Bytes = Bytes.ofString(text);
		s.output.writeString('${b.length}\n');
		s.output.writeFullBytes(b, 0, b.length);
		s.output.flush();
	}

	static function readBlock(s:Socket):String
	{
		var n:Null<Int> = Std.parseInt(Lan.readLine(s.input));
		if(n == null || n < 0 || n > MAX_LIST) throw 'a list too long';
		return s.input.read(n).toString();
	}

	static function close(s:Socket)
		try s.close() catch(e:Dynamic) {}

	static function post(g:Int, what:Array<Dynamic>)
		Lan.inbox.add([g, 'files', what]);

	/** The match ended: nothing of a sending is left waiting **/
	public static function stop()
	{
		expected = null;
		sends.clear();
		tokens.clear();
		for (s in pending) close(s);
		pending.clear();
		sending = false;
		ownCopy = [];
		answers.add(-1);
		for (s in open) close(s);
		open = [];
	}

	// ___ on the game's thread: what the threads say ___

	public static function handle(m:Array<Dynamic>)
	{
		if(!Lan.connected) // gone meanwhile
		{
			if(m[0] == 'conn') close(m[2]);
			if(m[0] == 'received') for (f in (m[3]:Array<Dynamic>)) try FileSystem.deleteFile(f.temp) catch(e:Dynamic) {}
			return;
		}
		#if SMOKE_TEST if(m[0] != 'progress') debug.SmokeTest.lanLog('FILES ${m[0]} ${[for (i in 1...m.length) m[i] is Array ? '${(m[i]:Array<Dynamic>).length} files' : Std.string(m[i])].join(" ")}'); #end
		var who:String = Lan.songFrom;
		switch(m[0])
		{
			case 'conn': route(m[1], m[2]);
			case 'offer': offer(m[1], m[2], m[3], m[4], m[5], m[6]);
			case 'progress':
				Lan.status = 'Receiving the song from $who ' + Lan.bar(m[1] * 100);
				if(haxe.Timer.stamp() - lastProgress >= 1)
				{
					lastProgress = haxe.Timer.stamp();
					Lan.gettingMod('downloading', m[1]);
				}
			case 'answered':
				if(m[3] == 1) ownCopy.push('${m[1]}/${m[2]}'); // their game picks it again, and this one plays its own
				Lan.gettingMod(m[3] == 1 ? 'done' : m[3] == -2 ? 'failed' : 'no');
				Lan.status = m[3] == 1 ? 'Playing your own copy of ${m[2]}' : m[3] == -2 ? 'Nothing of ${m[2]} to receive' : 'You did not take ${m[2]} from $who';
			case 'received':
				try install(m[1], m[3])
				catch(e:Dynamic)
				{
					Lan.gettingMod('failed');
					Lan.status = 'Could not put ${m[2]} in place: $e';
					return;
				}
				Mods.updatedOnState = false; // a mod this game didn't have goes in the list
				Mods.pushGlobalMods();
				Mods.loadTopMod();
				Lan.gettingMod('done');
				Lan.status = 'Got ${m[2]} from $who: their game starts it';
				MusicBeatState.switchState(new states.LobbyState()); // Freeplay's list is from before: the lobby opens a new one with their pick
			case 'failed':
				Lan.gettingMod('failed');
				Lan.status = 'Could not receive the song: ${m[1]}';
		}
	}

	static function offer(folder:String, song:String, have:Bool, count:Int, bytes:Float, scripts:Int)
	{
		var who:String = Lan.songFrom;
		var size:String = bytes >= 1e9 ? '${Math.round(bytes / 1e7) / 100} GB' : '${Math.max(0.1, Math.round(bytes / 1e5) / 10)} MB';
		var question:String = '$count file${count == 1 ? '' : 's'} ($size) of their copy of the mod $folder' + (have ? ', which is not the same as yours' : '') + '.'
			+ (scripts > 0 ? '\n$scripts ${scripts == 1 ? 'is a script' : 'are scripts'}: code from $who that runs while you play.' : '')
			+ '\nThey are removed when the match ends.';
		var choices:Array<String> = have ? ['Use theirs', 'Play my own copy', 'No'] : ['Yes', 'No'];
		var picks:Array<Int> = have ? [0, 1, -1] : [0, -1];
		if(BotPlayer.on) return answers.add(0); // the bot game takes theirs: nobody is there to answer, and it's put back after the match
		Lan.status = '$who wants to send you $song';
		FlxG.state.persistentUpdate = false;
		var ask = new substates.ChoiceSubState('$who wants to send you $song', question, choices, i -> answers.add(picks[i]), () -> answers.add(-1));
		FlxG.state.openSubState(ask);
		#if SMOKE_TEST // SMOKE_LANSEND=yes|own|no answers it, after a picture of it
		var answer:String = Sys.getEnv('SMOKE_LANSEND');
		if(answer != null) new flixel.util.FlxTimer().start(2, _ -> {
			debug.SmokeTest.picture('lansend');
			debug.SmokeTest.lanLog('FILES offered $count files, $bytes bytes, $scripts scripts: $answer');
			ask.close();
			answers.add(answer == 'yes' ? 0 : answer == 'own' ? 1 : -1);
		});
		#end
	}

	/** Moves the files that came in into the mod, keeping what each replaces: the ledger first, so a crash loses no original **/
	static function install(folder:String, files:Array<{path:String, temp:String}>)
	{
		var ledger:Array<Dynamic> = readLedger();
		var known:Map<String, Bool> = [for (e in ledger) if(e.mod == folder) (e.path:String).toLowerCase() => true]; // came earlier this match: their originals are kept already
		for (f in files)
			if(!known.exists(f.path.toLowerCase())) ledger.push({mod: folder, path: f.path, original: FileSystem.exists('${Paths.mods(folder)}/${f.path}')});
		writeLedger(ledger);
		swapped = true;
		for (f in files)
		{
			var target:String = '${Paths.mods(folder)}/${f.path}', kept:String = 'lan/originals/$folder/${f.path}';
			if(FileSystem.exists(target))
			{
				if(known.exists(f.path.toLowerCase())) FileSystem.deleteFile(target);
				else move(target, kept);
			}
			move(f.temp, target);
		}
		#if SMOKE_TEST debug.SmokeTest.lanLog('FILES installed ${files.length} in mods/$folder'); #end
	}

	/** Puts back what another game's files replaced and deletes the rest: once a match is over, and as the game starts (after a crash) **/
	public static function restore()
	{
		swapped = false;
		if(FileSystem.exists('lan/incoming')) for (name in FileSystem.readDirectory('lan/incoming')) try FileSystem.deleteFile('lan/incoming/$name') catch(e:Dynamic) {}
		if(!FileSystem.exists(LEDGER) && !FileSystem.exists('$LEDGER.new')) return;
		var left:Array<Dynamic> = [];
		for (e in readLedger())
		{
			var mod:String = e.mod, path:String = e.path;
			if(!LanProto.safePath(mod) || !LanProto.safePath(path)) continue;
			var target:String = '${Paths.mods(mod)}/$path', kept:String = 'lan/originals/$mod/$path';
			try
			{
				if(e.original != true)
				{
					if(FileSystem.exists(target)) FileSystem.deleteFile(target);
					prune(Path.directory(target), 'mods');
				}
				else if(FileSystem.exists(kept)) // else it never moved: what's there is the original
				{
					if(FileSystem.exists(target)) FileSystem.deleteFile(target);
					move(kept, target);
					prune(Path.directory(kept), 'lan');
				}
			}
			catch(err:Dynamic) left.push(e); // in use: next time
		}
		if(left.length > 0) writeLedger(left);
		else for (file in [LEDGER, '$LEDGER.new']) if(FileSystem.exists(file)) FileSystem.deleteFile(file);
		Lan.myKeys = null;
		Mods.updatedOnState = false;
		#if SMOKE_TEST debug.SmokeTest.lanLog('FILES restored the mods (${left.length} left for next time)'); #end
	}

	static function readLedger():Array<Dynamic>
	{
		var file:String = FileSystem.exists(LEDGER) ? LEDGER : '$LEDGER.new'; // closed between the two steps of writeLedger
		if(!FileSystem.exists(file)) return [];
		var ledger:Dynamic = try Json.parse(File.getContent(file)) catch(e:Dynamic) null;
		if(ledger is Array) return ledger;
		trace('$file can\'t be read: what a match replaced stays in lan/originals'); // kept, to put back by hand
		File.copy(file, '$LEDGER.broken');
		return [];
	}

	// All of it or none, as with the save file
	static function writeLedger(ledger:Array<Dynamic>)
	{
		File.saveContent('$LEDGER.new', Json.stringify(ledger));
		if(FileSystem.exists(LEDGER)) FileSystem.deleteFile(LEDGER);
		FileSystem.rename('$LEDGER.new', LEDGER);
	}

	#if SMOKE_TEST
	/** A song's files come in twice and leave again: what they replaced is back, also after a crash halfway. In a mod folder of its own **/
	public static function selfTest()
	{
		function check(ok:Bool, what:String) if(!ok) throw 'LanFiles: $what';
		var mod:String = '__lantest', dir:String = Paths.mods(mod);
		if(FileSystem.exists(dir) || FileSystem.exists(LEDGER)) throw 'LanFiles: a match, or an earlier test, was not cleaned up';
		function put(path:String, text:String) { FileSystem.createDirectory(Path.directory(path)); File.saveContent(path, text); }
		function has(name:String):String return FileSystem.exists('$dir/$name') ? File.getContent('$dir/$name') : null;
		function came(files:Map<String, String>) install(mod, [for (name => text in files) { var temp:String = 'lan/incoming/${name.split('/').join('_')}.part'; put(temp, text); {path: name, temp: temp}; }]);

		put('$dir/songs/a/Inst.ogg', 'mine');
		put('$dir/scripts/keep.lua', 'mine too');
		came(['songs/a/Inst.ogg' => 'theirs', 'songs/a/new/extra.lua' => 'new']);
		check(has('songs/a/Inst.ogg') == 'theirs' && has('songs/a/new/extra.lua') == 'new' && swapped, 'not installed');
		came(['songs/a/Inst.ogg' => 'theirs, later']);
		put('lan/incoming/left.part', 'of a download that stopped');
		restore();
		check(has('songs/a/Inst.ogg') == 'mine' && has('scripts/keep.lua') == 'mine too', 'the player\'s own files are not back');
		check(!FileSystem.exists('$dir/songs/a/new') && !FileSystem.exists(LEDGER) && !FileSystem.exists('lan/incoming/left.part'), 'something stayed');

		// closed after the ledger was written: one file moved, the other didn't
		writeLedger([{mod: mod, path: 'songs/a/Inst.ogg', original: true}, {mod: mod, path: 'scripts/keep.lua', original: true}, {mod: '../out', path: 'x', original: false}]);
		FileSystem.rename(LEDGER, '$LEDGER.new');
		move('$dir/songs/a/Inst.ogg', 'lan/originals/$mod/songs/a/Inst.ogg');
		restore();
		check(has('songs/a/Inst.ogg') == 'mine' && has('scripts/keep.lua') == 'mine too', 'not put back after a crash');
		for (name in ['songs/a/Inst.ogg', 'scripts/keep.lua']) { FileSystem.deleteFile('$dir/$name'); prune(Path.directory('$dir/$name'), 'mods'); }
		check(!FileSystem.exists(dir), 'the test\'s mod stayed');
	}
	#end

	static function move(from:String, to:String)
	{
		FileSystem.createDirectory(Path.directory(to));
		FileSystem.rename(from, to);
	}

	// empty folders left by deleted files, up to (not) the top one
	static function prune(dir:String, top:String)
		while(StringTools.startsWith(dir, '$top/') && FileSystem.exists(dir) && FileSystem.readDirectory(dir).length == 0)
		{
			FileSystem.deleteDirectory(dir);
			dir = Path.directory(dir);
		}

	// ___ CRC-32, a table's way: checks each file came whole, and tells text files apart ___

	static final TABLE:Array<Int> = [for (i in 0...256) { var t:Int = i; for (_ in 0...8) t = (t >>> 1) ^ (-(t & 1) & 0xEDB88320); t; }];

	static function crc(c:Int, b:Bytes, n:Int):Int
	{
		for (i in 0...n) c = TABLE[(c ^ b.get(i)) & 0xFF] ^ (c >>> 8);
		return c;
	}

	static function hex(c:Int):String
		return StringTools.hex(c ^ 0xFFFFFFFF, 8);

	static function crcFile(path:String):String
	{
		var input = File.read(path), buf:Bytes = Bytes.alloc(64 << 10), c:Int = 0xFFFFFFFF;
		try while(true)
		{
			var n:Int = input.readBytes(buf, 0, buf.length);
			if(n <= 0) break;
			c = crc(c, buf, n);
		}
		catch(e:haxe.io.Eof) {}
		input.close();
		return hex(c);
	}
}
