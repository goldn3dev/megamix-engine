package backend;

import sys.FileSystem;
import sys.io.File;
import sys.thread.Thread;

/** Writes to crash/freezes.txt when the game stops responding: what it was doing, and whether it was busy or the computer wasn't letting it run. **/
class FreezeLog
{
	static inline var SECONDS:Float = 3;
	static var lastFrame:Float = 0;
	static var cpuThen:Float = 0;
	static var doing:String = '';
	static var phase:String = 'updating'; // which part of the frame: a stall between frames is the sound, the window or the system, not the game's own code
	static var input:String = 'starting';
	static var inputAt:Float = 0;
	/** What a menu last started, for the log: the click's own effect. **/
	public static var note:String = '';

	public static function start()
	{
		lastFrame = inputAt = Sys.time();
		FlxG.signals.preUpdate.add(function()
		{
			lastFrame = Sys.time();
			phase = 'updating';
			cpuThen = Sys.cpuTime();
			doing = Type.getClassName(Type.getClass(FlxG.state)) + (FlxG.state.subState == null ? '' : ' + ' + Type.getClassName(Type.getClass(FlxG.state.subState)));
		});
		function pressed(what:String)
		{
			input = what;
			inputAt = Sys.time();
		}
		FlxG.stage.addEventListener('keyDown', (e:openfl.events.KeyboardEvent) -> pressed(flixel.input.keyboard.FlxKey.toStringMap.get(e.keyCode)));
		FlxG.stage.addEventListener('mouseDown', _ -> pressed('a click'));
		FlxG.stage.addEventListener('mouseWheel', _ -> pressed('the mouse wheel'));
		FlxG.signals.preDraw.add(() -> phase = 'drawing');
		FlxG.signals.postDraw.add(() -> phase = 'between frames');
		Thread.create(function()
		{
			var logged:Float = 0;
			while(true)
			{
				Sys.sleep(1);
				var frame:Float = lastFrame;
				if(frame == logged || Sys.time() - frame < SECONDS || !focused()) continue;
				logged = frame;
				try write(frame, Sys.cpuTime() - cpuThen) catch(e) {}
			}
		});
	}

	static function focused():Bool // it stops on purpose in the background
		return FlxG.game != null && @:privateAccess !FlxG.game._lostFocus;

	static function write(frame:Float, cpu:Float)
	{
		if(!FileSystem.exists('crash')) FileSystem.createDirectory('crash');
		var file = File.append('crash/freezes.txt', false);
		// a switch builds the next state inside the stuck frame, so name that one too
		var now:String = FlxG.state == null ? '' : Type.getClassName(Type.getClass(FlxG.state));
		var into:String = now != '' && !doing.startsWith(now) ? ' (opening $now)' : '';
		var what:String = note != '' ? ', last: $note' : '';
		file.writeString('${Date.now()}: stopped for ${Math.round(Sys.time() - frame)}+ seconds $phase in $doing$into$what, ${Math.round((frame - inputAt) * 10) / 10} s after $input (${Math.round(cpu * 10) / 10} s of processor time, ${Math.round(openfl.system.System.totalMemory / 1048576)} MB)\n');
		file.close();
	}
}
