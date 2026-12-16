package backend;

import sys.FileSystem;
import sys.io.File;
import sys.io.Process;
import sys.thread.Mutex;
import sys.thread.Thread;

/** Vs Sonic.exe's Fatality: starts one of the programs the mod ships (its pop-ups, health bar and corruption bar windows) and talks to it a line at a time.
	Only those exact files run, checked by their SHA-256: no mod can start anything else through this. **/
#if (cpp && windows)
@:cppFileCode('
#include <windows.h>
#include <set>

static std::set<HWND> placedPopups;
struct PopupFind { DWORD pid; HWND found[128]; int n; };
static BOOL CALLBACK listPopups(HWND h, LPARAM l) {
	PopupFind* f = (PopupFind*)l;
	DWORD pid = 0;
	GetWindowThreadProcessId(h, &pid);
	if (pid == f->pid && IsWindowVisible(h) && f->n < 128) f->found[f->n++] = h;
	return TRUE;
}

// moves each new window of the pop-up program into the free desktop space around the game window (gx, gy, gw, gh); with none, to the side of the window away from your notes (bandL to bandR, inside the window)
static void fatalPlacePopups(int pid, int gx, int gy, int gw, int gh, int bandL, int bandR) {
	PopupFind f;
	f.pid = (DWORD)pid;
	f.n = 0;
	EnumWindows(listPopups, (LPARAM)&f);
	MONITORINFO mi;
	mi.cbSize = sizeof(mi);
	POINT c = { gx + gw / 2, gy + gh / 2 };
	GetMonitorInfoW(MonitorFromPoint(c, MONITOR_DEFAULTTONEAREST), &mi);
	RECT wa = mi.rcWork;
	for (int i = 0; i < f.n; i++) {
		HWND h = f.found[i];
		if (placedPopups.count(h)) continue;
		placedPopups.insert(h);
		RECT r;
		GetWindowRect(h, &r);
		int w = r.right - r.left, ht = r.bottom - r.top;
		RECT room[4] = { { wa.left, wa.top, gx, wa.bottom }, { gx + gw, wa.top, wa.right, wa.bottom }, { wa.left, wa.top, wa.right, gy }, { wa.left, gy + gh, wa.right, wa.bottom } };
		int fits[4], n = 0;
		for (int k = 0; k < 4; k++) if (room[k].right - room[k].left >= w && room[k].bottom - room[k].top >= ht) fits[n++] = k;
		RECT a;
		if (n > 0) a = room[fits[rand() % n]];
		else {
			RECT left = { gx, gy, gx + bandL, gy + gh }, right = { gx + bandR, gy, gx + gw, gy + gh };
			a = (left.right - left.left >= right.right - right.left) ? left : right;
		}
		int x = a.left + (a.right - a.left > w ? rand() % (a.right - a.left - w + 1) : 0);
		int y = a.top + (a.bottom - a.top > ht ? rand() % (a.bottom - a.top - ht + 1) : 0);
		SetWindowPos(h, 0, x, y, 0, 0, SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
	}
}
static void forgetPopups() { placedPopups.clear(); }
')
#end
class LineProcess
{
	static final ALLOWED:Map<String, String> = [
		'PopUp.exe' => '949b5ee786f59a40ca8c872a2044f1160511c3f0d6c0918fc5960095287ab548',
		'HealthBar.exe' => '44b5b426032ce18bf07fc16b85c7e7db46996fc12292e26720c6152447774447',
		'CorruptionBar.exe' => 'ef4667f1d138ccc8f1baef34aa51574ceaad4cc613323976f4bb94fb4f0906ad'
	];
	static var checked:Map<String, Bool> = []; // a file's check, once a session: they're 15-20 MB each
	static var running:Array<LineProcess> = [];
	public static final forceLan:Bool = #if SMOKE_TEST Sys.getEnv('SMOKE_FATAL_LAN') != null #else false #end; // tests: multiplayer's pop-up placement without a match

	public var stdin(default, null):haxe.io.Output;
	var proc:Process;
	var lines:Array<String> = [];
	var lock:Mutex = new Mutex();
	var alive:Bool = true;
	var popups:Bool;

	public function new(path:String, args:Array<String>, readOutput:Bool = true)
	{
		var name:String = haxe.io.Path.withoutDirectory(path);
		var file:String = find(path);
		#if !(cpp && windows) file = null; #end // the mod's Mac and Linux builds aren't checked; on phones its scripts draw the windows in the game
		if(file == null || !ALLOWED.exists(name) || !matches(file, ALLOWED.get(name))) throw 'not one of Fatality\'s programs: $path';

		proc = new Process(file, args);
		stdin = new QueuedOutput(proc.stdin);
		popups = name == 'PopUp.exe';
		if(running.length == 0) lime.app.Application.current.onExit.add(_ -> for(p in running.copy()) p.kill());
		running.push(this);
		var out = proc.stdout, err = proc.stderr;
		Thread.create(() -> {
			try while(true)
			{
				var line:String = out.readLine();
				if(readOutput) { lock.acquire(); lines.push(line); lock.release(); }
			}
			catch(e:Dynamic) {}
			alive = false;
		});
		Thread.create(() -> try while(true) err.readLine() catch(e:Dynamic) {}); // drained, or a full pipe would stop the program
	}

	/** 'contents/FATAL/tools/X' is where the mod's own engine keeps them: here that's the mod's packs/FATAL/tools. **/
	static function find(path:String):String
	{
		var rest:String = path.substr(path.indexOf('/') + 1);
		for (key in [Mods.root(Mods.currentModDirectory) + '/packs/' + rest, Mods.currentModDirectory + '/' + rest.substr(rest.indexOf('/') + 1)])
		{
			var file:String = Paths.mods(key);
			if(FileSystem.exists(file)) return FileSystem.fullPath(file);
		}
		return null;
	}

	static function matches(file:String, hash:String):Bool
	{
		if(!checked.exists(file)) checked.set(file, try haxe.crypto.Sha256.make(File.getBytes(file)).toHex() == hash catch(e:Dynamic) false);
		return checked.get(file);
	}

	public function send(line:String)
	{
		try { stdin.writeString(line + '\n'); stdin.flush(); }
		catch(e:Dynamic) {}
	}

	/** What it has said since the last call. In multiplayer this also keeps the pop-ups out of the way: the scripts call it every frame. **/
	public function poll():Array<String>
	{
		lock.acquire();
		var said:Array<String> = lines;
		lines = [];
		lock.release();
		if(popups && (Lan.connected || forceLan)) placePopups();
		return said;
	}

	function placePopups()
	{
		#if (cpp && windows)
		var game = states.PlayState.instance;
		if(game == null) return;
		var left:Float = FlxG.width, right:Float = 0;
		for (strum in game.myStrums()) { left = Math.min(left, strum.x); right = Math.max(right, strum.x + strum.width); }
		var scale:Float = FlxG.scaleMode.scale.x;
		var window = lime.app.Application.current.window;
		var pid:Int = getPid(), bandL:Int = Std.int(FlxG.game.x + left * scale), bandR:Int = Std.int(FlxG.game.x + right * scale);
		untyped __cpp__('fatalPlacePopups({0}, {1}, {2}, {3}, {4}, {5}, {6})', pid, window.x, window.y, window.width, window.height, bandL, bandR);
		#end
	}

	public function isRunning():Bool
		return alive && proc.exitCode(false) == null;

	public function getPid():Int
		return proc.getPid();

	public function kill()
	{
		running.remove(this);
		(cast stdin:QueuedOutput).stop();
		try proc.kill() catch(e:Dynamic) {}
		#if (cpp && windows) if(popups) untyped __cpp__('forgetPopups()'); #end
	}
}

/** What the scripts write to a program goes out on a thread of its own: a program that stops reading (as they do while they close) would otherwise stop the game on that line for good. **/
class QueuedOutput extends haxe.io.Output
{
	var buffer:haxe.io.BytesBuffer = new haxe.io.BytesBuffer();
	var queue:sys.thread.Deque<haxe.io.Bytes> = new sys.thread.Deque();
	var waiting:Int = 0; // shortcut: lines past 2000 not yet taken are dropped (a program that hangs); fine for these programs' short commands

	public function new(to:haxe.io.Output)
	{
		Thread.create(() -> {
			while(true)
			{
				var line:haxe.io.Bytes = queue.pop(true);
				waiting--;
				if(line == null) break;
				try { to.write(line); to.flush(); }
				catch(e:Dynamic) break;
			}
		});
	}

	override function writeByte(c:Int)
		buffer.addByte(c);

	override function writeBytes(b:haxe.io.Bytes, pos:Int, len:Int):Int
	{
		buffer.addBytes(b, pos, len);
		return len;
	}

	override function flush()
	{
		if(buffer.length == 0) return;
		var bytes = buffer.getBytes();
		buffer = new haxe.io.BytesBuffer();
		if(waiting > 2000) return;
		waiting++;
		queue.add(bytes);
	}

	public function stop()
	{
		waiting++;
		queue.add(null);
	}
}
