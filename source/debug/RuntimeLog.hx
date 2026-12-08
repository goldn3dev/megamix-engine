package debug;

#if RUNTIME_LOG
import flixel.FlxG;
import flixel.FlxState;
import funkin.backend.chart.ChartData.ChartEvent;
import funkin.backend.system.Conductor;
import funkin.game.PlayState;

/**
 * In builds made with -DRUNTIME_LOG: logs/<when>/log.txt gets everything that the game prints, and what happens in Codename's songs.
 * F8 marks where something looks wrong, with a picture and what is on screen in numbers.
 * A standalone Codename Engine is built with this same file to compare with, so it can only use what both have.
 */
class RuntimeLog
{
	static var out:String;
	static var last:Float = 0;
	static var state:FlxState;
	static var subState:FlxState;
	static var game:PlayState;
	static var events:Array<ChartEvent>;
	static var misses:Int;
	static var next:Float;
	static var marks:Int = 0;

	public static function start()
	{
		out = 'logs/' + DateTools.format(Date.now(), '%Y-%m-%d_%H-%M-%S');
		sys.FileSystem.createDirectory(out);
		var file:String = '$out/log.txt';
		untyped __cpp__('freopen({0}.utf8_str(), "w", stdout); setvbuf(stdout, NULL, _IONBF, 0); freopen({0}.utf8_str(), "a", stderr); setvbuf(stderr, NULL, _IONBF, 0)', file);
		FlxG.signals.postUpdate.add(update);
		say('START ${FlxG.stage.application.meta.get("name")} ${FlxG.stage.application.meta.get("version")} ${Date.now()}');
	}

	static function say(text:String)
	{
		var at:String = game == null ? '' : ' song ${clock()} step ${Conductor.curStep}';
		Sys.println('[RUNTIME ${DateTools.format(Date.now(), "%H:%M:%S")}$at] $text');
	}

	static inline function clock():String
		return '${Std.int(Conductor.songPosition / 60000)}m' + Math.round(Conductor.songPosition % 60000 / 10) / 100 + 's';

	static inline function name(object:Dynamic):String
		return object == null ? 'none' : Type.getClassName(Type.getClass(object)) + (Std.isOfType(object, funkin.backend.scripting.ModState) ? ' ' + funkin.backend.scripting.ModState.lastName : '');

	static function update()
	{
		var now:Float = haxe.Timer.stamp();
		var ms:Float = (now - last) * 1000;
		if(last > 0 && ms > 50) say('SLOW FRAME ${Math.round(ms)} ms');
		last = now;

		if(state != FlxG.state || subState != FlxG.state.subState)
		{
			game = PlayState.instance != null && FlxG.state == PlayState.instance ? PlayState.instance : null;
			if(state != FlxG.state)
			{
				events = null;
				misses = 0;
				next = 0;
			}
			state = FlxG.state;
			subState = state.subState;
			say('STATE ${name(state)}, substate ${name(subState)}');
		}

		if(game != null && game.startTimer != null)
		{
			CodenameProbe.frame(game);
			if(events == null)
			{
				events = game.events.copy();
				say('SONG ${PlayState.SONG.meta.name} ${PlayState.difficulty}');
			}
			while(events.length > game.events.length)
			{
				var event:ChartEvent = events.pop();
				say('EVENT ${event.name} ${event.params} for ${Math.round(event.time)}');
			}
			if(misses != game.misses) say('MISSES ${misses = game.misses} health ${game.health}');
			if(Conductor.songPosition >= next)
			{
				next = Conductor.songPosition + 10000;
				say('STATUS ${CodenameProbe.status(game)}');
			}
		}

		if(FlxG.keys.justPressed.F8)
		{
			var mark:String = 'mark ${++marks}' + (game == null ? '' : ' at ${clock()}');
			try CodenameProbe.save(game, '$out/$mark') catch(e:haxe.Exception) say(e.details());
			say('MARK $mark');

			var text = new openfl.text.TextField();
			text.defaultTextFormat = new openfl.text.TextFormat('_sans', 18, 0xFFFFFF);
			text.autoSize = LEFT;
			text.background = true;
			text.backgroundColor = 0;
			text.text = 'Saved $mark';
			FlxG.stage.addChild(text);
			haxe.Timer.delay(() -> FlxG.stage.removeChild(text), 1500);
			last = 0;
		}
	}
}
#end
