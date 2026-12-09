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

	public static function start()
	{
		lastFrame = Sys.time();
		FlxG.signals.preUpdate.add(function()
		{
			lastFrame = Sys.time();
			cpuThen = Sys.cpuTime();
			doing = Type.getClassName(Type.getClass(FlxG.state)) + (FlxG.state.subState == null ? '' : ' + ' + Type.getClassName(Type.getClass(FlxG.state.subState)));
		});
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
		file.writeString('${Date.now()}: stopped for ${Math.round(Sys.time() - frame)}+ seconds in $doing (${Math.round(cpu * 10) / 10} s of processor time, ${Math.round(openfl.system.System.totalMemory / 1048576)} MB)\n');
		file.close();
	}
}
