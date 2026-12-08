package debug;

#if (SMOKE_TEST || RUNTIME_LOG)
import flixel.FlxBasic;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import funkin.backend.system.Conductor;
import funkin.game.PlayState;
import sys.io.File;

using StringTools;

/**
 * Plays a Codename song and writes down what is on screen at each time asked for, as a picture and as numbers.
 * A standalone Codename Engine is built with this same file to compare with, so it can only use what both have.
 */
class CodenameProbe
{
	static var frames:Int = 0;
	static var time:Float = 0;
	static var worst:Float = 0;
	static var slow:Int = 0;
	static var drift:Float = 0;
	static var last:Float = -1;
	static var hits:Int = 0;

	/** The bot, every frame. **/
	public static function play(game:PlayState)
	{
		for (line in game.strumLines) line.cpu = Sys.getEnv('SMOKE_KEYS') == null || line.data.type != PLAYER;
		if(Sys.getEnv('SMOKE_KEYS') != null) pressNotes(game);
		if(Sys.getEnv('SMOKE_PROBE') != null && game.health < 0.6) // would die, as the bot doesn't dodge
		{
			game.health = 1;
			hits++;
		}
	}

	/** Every frame of the song. **/
	public static function frame(game:PlayState)
	{
		var now:Float = haxe.Timer.stamp();
		if(last > 0 && !game.startingSong)
		{
			var ms:Float = (now - last) * 1000;
			frames++;
			time += ms;
			if(ms > 33) slow++;
			if(ms > worst) worst = ms;
			drift = Math.max(drift, Math.abs(Conductor.songPosition - game.inst.time));
		}
		last = now;
	}

	// SMOKE_KEYS: plays the notes with the keys that are bound to them, as a player would
	static function pressNotes(game:PlayState)
	{
		var position:Float = Conductor.songPosition;
		var binds = [funkin.options.Options.P1_NOTE_LEFT, funkin.options.Options.P1_NOTE_DOWN, funkin.options.Options.P1_NOTE_UP, funkin.options.Options.P1_NOTE_RIGHT];
		for (line in game.strumLines)
		{
			if(line.cpu) continue;
			var hold:Array<Bool> = [false, false, false, false];
			for (note in line.notes.members)
				if(note != null && note.alive && !note.avoid && note.strumTime <= position && position < note.strumTime + Math.max(note.sustainLength, 50)) hold[note.noteData] = true;
			for (i => bind in binds) @:privateAccess
			{
				var key = FlxG.keys.getKey(bind[0]);
				if(hold[i] && !key.pressed) key.press();
				else if(!hold[i] && key.pressed) key.release();
			}
		}
	}

	/** `file`.txt with everything that's there, and `file`.jpg. There's no `game` outside of a song. **/
	public static function save(game:Null<PlayState>, file:String)
	{
		var lines:Array<String> = ['options downscroll=${funkin.options.Options.downscroll} shaders=${funkin.options.Options.gameplayShaders} antialiasing=${funkin.options.Options.antialiasing} framerate=${funkin.options.Options.framerate} lowMemory=${funkin.options.Options.lowMemoryMode} gpuBitmaps=${funkin.options.Options.gpuOnlyBitmaps} keys=${[for (line in 1...3) [for (key in ['LEFT', 'DOWN', 'UP', 'RIGHT']) Reflect.field(funkin.options.Options, 'P${line}_NOTE_$key')]]}',
			'window ${FlxG.stage.window.width}x${FlxG.stage.window.height} ${FlxG.stage.window.title} on ${lime.graphics.opengl.GL.getString(lime.graphics.opengl.GL.RENDERER)}'];
		if(game != null)
			lines.push('game stage=${game.curStage} bpm=${Conductor.bpm} speed=${game.scrollSpeed} zoom=${n(game.defaultCamZoom)} hudZoom=${n(game.defaultHudZoom)} events=${game.events.length} scripts=${[for (script in game.scripts.scripts) script.fileName].join(",")}');
		for (i => camera in FlxG.cameras.list)
			lines.push('camera $i at=${n(camera.x)},${n(camera.y)} size=${camera.width}x${camera.height} scroll=${n(camera.scroll.x)},${n(camera.scroll.y)} zoom=${n(camera.zoom)} angle=${n(camera.angle)} alpha=${n(camera.alpha)} visible=${camera.visible} color=${camera.color}'
				+ (camera.filters == null || !camera.filtersEnabled ? '' : ' filters=' + [for (filter in camera.filters) Std.isOfType(filter, openfl.filters.ShaderFilter) ? shader(cast(filter, openfl.filters.ShaderFilter).shader) : name(filter)].join('+')));
		if(game != null) for (i => line in game.strumLines.members)
			lines.push('line $i alpha=${n(line.members[0] == null ? 0 : line.members[0].alpha)} notes=${line.notes.length} vocals=${line.vocals.loaded}');
		members(lines, 'state', FlxG.state);
		if(FlxG.state.subState != null) members(lines, 'substate', FlxG.state.subState);
		File.saveContent('$file.txt', lines.join('\n'));

		var image = FlxG.stage.window.readPixels();
		if(image != null) File.saveBytes('$file.jpg', image.encode(JPEG, 90));
	}

	/** How it went since the last time. **/
	public static function status(game:PlayState):String
	{
		var log:String = 'at ${n(Conductor.songPosition)} inst ${n(game.inst.time)} vocals ${[for (line in game.strumLines) if(line.vocals.loaded) n(line.vocals.time)]} drift ${n(drift)} step ${Conductor.curStep} score ${game.songScore} misses ${game.misses} accuracy ${n(game.accuracy)} health ${n(game.health)} saved $hits fps ${n(frames * 1000 / Math.max(time, 1))} worst ${n(worst)} slow $slow memory ${Math.round(cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE) / 1048576)}';
		frames = slow = 0;
		time = worst = drift = 0;
		last = -1;
		return log;
	}

	static function members(lines:Array<String>, path:String, group:Dynamic)
	{
		var all:Array<FlxBasic> = group.members;
		for (i => member in all)
		{
			if(member == null || !member.exists) continue;
			var at:String = '$path/$i';
			var line:String = '$at ${name(member)} visible=${member.visible} cameras=${[for (camera in member.cameras) FlxG.cameras.list.indexOf(camera)]}';
			if(Std.isOfType(member, FlxSprite))
			{
				var sprite:FlxSprite = cast member;
				line += ' at=${n(sprite.x)},${n(sprite.y)} scale=${n(sprite.scale.x)},${n(sprite.scale.y)} offset=${n(sprite.offset.x)},${n(sprite.offset.y)} scroll=${n(sprite.scrollFactor.x)},${n(sprite.scrollFactor.y)} angle=${n(sprite.angle)} alpha=${n(sprite.alpha)} color=${sprite.color} blend=${sprite.blend} flip=${sprite.flipX},${sprite.flipY} aa=${sprite.antialiasing}';
				if(sprite.graphic != null && !Std.isOfType(member, FlxTypedSpriteGroup)) line += ' size=${sprite.frameWidth}x${sprite.frameHeight} frame=${sprite.animation.frameIndex}';
				if(Std.isOfType(member, funkin.backend.FunkinSprite)) line += ' anim=${cast(member, funkin.backend.FunkinSprite).getAnimName()}';
				if(Std.isOfType(member, funkin.game.Character)) line += ' character=${cast(member, funkin.game.Character).curCharacter}';
				if(Std.isOfType(member, flixel.text.FlxText)) line += ' text=' + cast(member, flixel.text.FlxText).text.replace('\n', '|');
				if(Std.isOfType(member, hxvlc.flixel.FlxVideoSprite)) line += ' video=${cast(member, hxvlc.flixel.FlxVideoSprite).bitmap.time}';
				if(sprite.shader != null) line += ' shader=' + shader(sprite.shader);
			}
			lines.push(line);
			if(Std.isOfType(member, funkin.game.StrumLine) || Std.isOfType(member, FlxTypedGroup)) members(lines, at, member);
			else if(Std.isOfType(member, FlxTypedSpriteGroup)) members(lines, at, Reflect.field(member, 'group'));
		}
	}

	static function shader(shader:openfl.display.Shader):String
	{
		var data:Dynamic = shader.data;
		var values:Array<String> = [];
		if(data != null) for (field in Reflect.fields(data))
		{
			if(field.startsWith('openfl_') || field.startsWith('__')) continue;
			var value:Dynamic = Reflect.field(Reflect.field(data, field), 'value');
			if(Std.isOfType(value, Array)) values.push('$field:' + [for (v in (value:Array<Dynamic>)) Std.isOfType(v, Float) ? '${n(v)}' : '$v'].join('/'));
		}
		values.sort(Reflect.compare);
		return '${Std.isOfType(shader, funkin.backend.shaders.CustomShader) ? cast(shader, funkin.backend.shaders.CustomShader).path : name(shader)}{${values.join(";")}}';
	}

	static inline function name(object:Dynamic):String
		return Type.getClassName(Type.getClass(object));

	static inline function n(value:Float):Float
		return Math.round(value * 100) / 100;
}
#end
