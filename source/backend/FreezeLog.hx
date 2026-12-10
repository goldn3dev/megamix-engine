package backend;

import sys.FileSystem;
import sys.io.File;
import sys.thread.Thread;

#if (cpp && windows && HXCPP_STACK_TRACE)
@:cppFileCode('
#include <excpt.h>
#include <stdio.h>
static hx::StackContext *freezeMainStack = 0;
// The main thread\'s Haxe calls, innermost first, read from the watchdog thread while the main one is stuck.
// __try: a frame that changed under the read gives -1, not a crash.
static int freezeReadStack(char *out, int size)
{
	__try
	{
		hx::StackContext *ctx = freezeMainStack;
		if(!ctx) return 0;
		int n = ctx->mStackFrames.mSize, len = 0;
		hx::StackFrame **frames = ctx->mStackFrames.mPtr;
		for(int i = n - 1; i >= 0 && i >= n - 14 && len < size - 300; i--)
		{
			const hx::StackPosition *p = frames[i]->position;
			int w = _snprintf_s(out + len, size - len, _TRUNCATE, "%s%s.%s:%d", len ? " < " : "", p->className, p->functionName, frames[i]->lineNumber);
			if(w < 0) break;
			len += w;
		}
		return len;
	}
	__except(EXCEPTION_EXECUTE_HANDLER) { return -1; }
}
')
#end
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
		#if (cpp && windows && HXCPP_STACK_TRACE) untyped __cpp__('freezeMainStack = hx::StackContext::getCurrent()'); #end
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
			var logged:Float = 0, again:Float = 0;
			while(true)
			{
				Sys.sleep(1);
				var frame:Float = lastFrame;
				if(Sys.time() - frame < SECONDS || !focused()) continue;
				if(frame != logged)
				{
					logged = frame;
					again = Sys.time() + 5;
					try write(frame, Sys.cpuTime() - cpuThen) catch(e) {}
				}
				else if(Sys.time() >= again) // still stuck: where it is now
				{
					again = Sys.time() + 5;
					try line('    still stopped after ${Math.round(Sys.time() - frame)} s, at ${mainStack()}') catch(e) {}
				}
			}
		});
	}

	static function focused():Bool // it stops on purpose in the background
		return FlxG.game != null && @:privateAccess !FlxG.game._lostFocus;

	static function write(frame:Float, cpu:Float)
	{
		if(!FileSystem.exists('crash')) FileSystem.createDirectory('crash');
		// a switch builds the next state inside the stuck frame, so name that one too
		var now:String = FlxG.state == null ? '' : Type.getClassName(Type.getClass(FlxG.state));
		var into:String = now != '' && !doing.startsWith(now) ? ' (opening $now)' : '';
		var what:String = note != '' ? ', last: $note' : '';
		var stack:String = mainStack();
		line('${Date.now()}: stopped for ${Math.round(Sys.time() - frame)}+ seconds $phase in $doing$into$what, ${Math.round((frame - inputAt) * 10) / 10} s after $input (${Math.round(cpu * 10) / 10} s of processor time, ${Math.round(openfl.system.System.totalMemory / 1048576)} MB)' + (stack != '' ? '\n    at $stack' : ''));
	}

	static function line(text:String)
	{
		var file = File.append('crash/freezes.txt', false);
		file.writeString(text + '\n');
		file.close();
	}

	/** The stuck main thread's Haxe calls, innermost first (Windows builds with stack traces only) **/
	static function mainStack():String
	{
		var s:String = '';
		#if (cpp && windows && HXCPP_STACK_TRACE)
		untyped __cpp__('char buf[4096]; int n = freezeReadStack(buf, 4096); {0} = n > 0 ? ::String::create(buf, n) : n < 0 ? ::String(HX_CSTRING("(unreadable)")) : ::String(HX_CSTRING(""))', s);
		#end
		return s;
	}
}
