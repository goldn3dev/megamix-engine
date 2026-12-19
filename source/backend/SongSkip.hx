package backend;

import flixel.sound.FlxSound;
import flixel.util.FlxStringUtil;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.text.TextField;
import openfl.text.TextFormat;
import states.PlayState;
#if VIDEOS_ALLOWED
import hxvlc.openfl.Video;
#end

/**
	Skip Time of the pause menu. Plays the song up to a point as fast as it can, with the bot, muted and behind a loading screen,
	so that everything the song does on the way there still happens. It's paused again when it gets there.
**/
@:access(flixel.FlxG)
@:access(flixel.system.frontEnds)
class SongSkip
{
	public static inline var WARNING:String = 'WARNING: skipping may break some songs!';
	static inline var STEP:Float = 1 / 60;
	static var screen:SkipScreen = null;

	var target:Float;
	var from:Float = 0;
	var lastAt:Float = 0; // when the song last got further, in case something stops it
	var lastPosition:Float = 0;
	var undo:Array<Void->Void> = null; // null until it starts
	var stopped:Bool = false;
	#if VIDEOS_ALLOWED
	var videos:haxe.ds.ObjectMap<Video, Float> = new haxe.ds.ObjectMap(); // when in the song each one started
	#end

	function new(target:Float)
	{
		this.target = target;
		show(target);
	}

	// What is different in the two engines
	function ready():Bool return false;
	function starting():Bool return false;
	function ended():Bool return false;
	function position():Float return 0;
	function sounds():Array<FlxSound> return [];
	function pressedBack():Bool return false;
	function begin() {}
	function holdVideos() {}
	function step() {}
	function release() {}
	function arrive() {}

	public static function show(target:Float)
	{
		if(screen == null) FlxG.stage.addChild(screen = new SkipScreen());
		screen.text.text = 'Skipping to ' + FlxStringUtil.formatTime(target / 1000);
		screen.place(0);
	}

	public static function hide()
	{
		if(screen != null) screen.close();
		screen = null;
	}

	/** False while something that isn't the song has to be seen: a cutscene before it, or a menu a script opened. **/
	public function running():Bool
	{
		var can:Bool = ready();
		if(screen != null) screen.visible = can;
		return can;
	}

	public function update()
	{
		if(undo == null) start();

		var music:FlxSound = FlxG.sound.music;
		for (sound in sounds()) if(sound.playing && !starting()) sound.pause();
		if(!starting()) music.time = position() - Conductor.offset;
		holdVideos(); // they can't be sped up, so they wait and then jump to where they should be

		var until:Float = Sys.time() + 0.05;
		while(Sys.time() < until)
		{
			if(position() >= Math.min(target, music.length > 0 && !starting() ? music.length - 2000 : target) || ended()) return finish();
			FlxG.elapsed = STEP * FlxG.timeScale;
			FlxG.plugins.update(FlxG.elapsed); // tweens and timers
			step();
			FlxG.cameras.update(FlxG.elapsed);
			if(stopped || !running()) return;
		}

		if(position() > lastPosition)
		{
			lastPosition = position();
			lastAt = Sys.time();
		}
		if(pressedBack() || Sys.time() - lastAt > 10) finish();
		else screen.place((position() - from) / (target - from));
	}

	function start()
	{
		undo = [];
		from = lastPosition = position();
		lastAt = Sys.time();

		var muted:Bool = FlxG.sound.muted, maxElapsed:Float = FlxG.maxElapsed;
		var before:Array<FlxSound> = FlxG.sound.list.members.concat(sounds());
		FlxG.sound.muted = true;
		FlxG.maxElapsed = 0.0001; // the real time that goes by between the steps
		#if VIDEOS_ALLOWED
		for (video in playingVideos()) videos.set(video, position() - haxe.Int64.toInt(video.time));
		Video.onPlay = video -> if(!videos.exists(video)) videos.set(video, position());
		#end
		undo.push(function()
		{
			FlxG.sound.muted = muted;
			FlxG.maxElapsed = maxElapsed;
			for (sound in FlxG.sound.list.members)
				if(sound != null && sound.playing && !sound.looped && sound.onComplete == null && !before.contains(sound)) sound.stop();
			#if VIDEOS_ALLOWED
			Video.onPlay = null;
			#end
		});
		begin();
	}

	function finish()
	{
		stop();
		if(ended()) return;
		if(!starting()) FlxG.sound.music.time = position() - Conductor.offset; // resuming puts the voices there too
		#if VIDEOS_ALLOWED
		for (video => started in videos)
		{
			var length:Int = haxe.Int64.toInt(video.length);
			if(length > 0) video.time = haxe.Int64.ofInt(Std.int(Math.min(position() - started, length - 100)));
		}
		#end
		arrive();
	}

	/** Puts everything back, wherever the song is. **/
	public function stop()
	{
		stopped = true;
		if(undo != null) while(undo.length > 0) undo.pop()();
		if(PlayState.skipTarget < 0) hide(); // or the next one uses it
		release();
	}

	#if VIDEOS_ALLOWED
	public static function playingVideos():Array<Video>
	{
		var list:Array<Video> = [];
		function walk(parent:openfl.display.DisplayObjectContainer)
			for (i in 0...parent.numChildren)
			{
				var child = parent.getChildAt(i);
				if(child is Video)
				{
					var video:Video = cast child;
					if(video.isPlaying && !@:privateAccess video.paused) list.push(video); // a pause takes a moment: a clip that's only being preloaded isn't one
				}
				else if(child is openfl.display.DisplayObjectContainer) walk(cast child);
			}
		walk(FlxG.stage);
		return list;
	}
	#end
}

@:access(states.PlayState)
class PsychSkip extends SongSkip
{
	var game:PlayState;

	public function new(game:PlayState, target:Float)
	{
		super(target);
		this.game = game;
	}

	override function ready():Bool return game.startedCountdown && !game.paused && game.subState == null && !game.isDead;
	override function starting():Bool return game.startingSong;
	override function ended():Bool return game.endingSong;
	override function position():Float return Conductor.songPosition;
	override function sounds():Array<FlxSound> return [FlxG.sound.music, game.vocals, game.opponentVocals];
	override function pressedBack():Bool return Controls.instance.BACK;
	override function holdVideos() game.pauseVideos(true);
	override function step() game.updateOnce(FlxG.elapsed);
	override function release() game.skip = null;

	override function begin()
	{
		var bot:Bool = game.cpuControlled, practice:Bool = game.practiceMode;
		game.cpuControlled = game.practiceMode = true;

		// what the bot hits isn't the player's
		var stats:Array<String> = ['songScore', 'songHits', 'songMisses', 'totalPlayed', 'totalNotesHit', 'combo', 'maxCombo'];
		var values:Array<Dynamic> = [for (stat in stats) Reflect.field(game, stat)];
		var hits:Array<Int> = [for (rating in game.ratingsData) rating.hits];
		undo.push(function()
		{
			game.cpuControlled = bot;
			game.practiceMode = practice;
			for (i => stat in stats) Reflect.setField(game, stat, values[i]);
			for (i => rating in game.ratingsData) if(i < hits.length) rating.hits = hits[i];
		});
	}

	override function arrive()
	{
		if(game.health < 1) game.health = 1;
		game.RecalculateRating(false);
		game.openPauseMenu();
	}
}

#if CODENAME_ALLOWED
@:access(funkin.game.PlayState)
@:access(funkin.backend.system.Conductor)
class CodenameSkip extends SongSkip
{
	var game:funkin.game.PlayState;
	#if VIDEOS_ALLOWED
	var held:Array<Video> = [];
	#end

	public function new(game:funkin.game.PlayState, target:Float)
	{
		super(target);
		this.game = game;
	}

	override function ready():Bool return game.startedCountdown && !game.paused && game.subState == null && !game.inCutscene;
	override function starting():Bool return game.startingSong;
	override function ended():Bool return game.endingSong;
	override function position():Float return funkin.backend.system.Conductor.songPosition;
	override function sounds():Array<FlxSound> return [game.inst, game.vocals].concat([for (line in game.strumLines.members) line.vocals]);
	override function pressedBack():Bool return funkin.options.PlayerSettings.solo.controls.BACK;
	override function release() game.__skip = null;

	override function holdVideos()
	{
		#if VIDEOS_ALLOWED
		for (video in SongSkip.playingVideos())
		{
			video.pause();
			if(!held.contains(video)) held.push(video);
		}
		#end
	}

	override function step()
	{
		if(!game.startingSong) funkin.backend.system.Conductor.songPosition += FlxG.elapsed * 1000; // the music would do that
		funkin.backend.system.Conductor.update();
		game.__updateOnce(FlxG.elapsed);
	}

	// Notes that a strumline hits by itself aren't in the score
	override function begin()
	{
		var canDie:Bool = game.canDie, canDadDie:Bool = game.canDadDie;
		var lines = game.strumLines.members.copy();
		var cpu:Array<Bool> = [for (line in lines) line.cpu];
		game.canDie = game.canDadDie = false;
		for (line in lines) line.cpu = true;
		undo.push(function()
		{
			game.canDie = canDie;
			game.canDadDie = canDadDie;
			for (i => line in lines) line.cpu = cpu[i];
		});
	}

	override function arrive()
	{
		var half:Float = game.maxHealth / 2;
		game.health = funkin.game.PlayState.opponentMode ? Math.min(game.health, half) : Math.max(game.health, half);
		if(!game.startingSong) for (sound in sounds()) // a song that was restarted still has its beginning ready to play, which setting the time doesn't change
		{
			sound.prepare(0);
			sound.prepare(position() + funkin.backend.system.Conductor.songOffset);
		}
		game.__afterSkip = function() // once it's unpaused
		{
			#if VIDEOS_ALLOWED
			for (video in held) video.resume();
			#end
		};
		game.pauseGame();
		if(!game.paused) // a script didn't want that
		{
			game.__unpaused();
			game.resyncVocals();
		}
	}
}
#end

class SkipScreen extends Sprite
{
	public var text:TextField;
	var warning:TextField;
	var logo:Bitmap;

	public function new()
	{
		super();
		logo = new Bitmap(BitmapData.fromFile(Paths.getSharedPath('images/loading_screen/icon.png')), null, true);
		addChild(logo);
		text = addText(32, 0xFFFFFF);
		warning = addText(24, 0xFFD84A);
		warning.text = SongSkip.WARNING;
	}

	function addText(size:Int, color:Int):TextField
	{
		var text:TextField = new TextField();
		text.defaultTextFormat = new TextFormat(openfl.utils.Assets.getFont('assets/fonts/vcr.ttf').fontName, size, color, null, null, null, null, null, CENTER);
		text.selectable = text.mouseEnabled = false;
		text.width = 800;
		text.height = 60;
		addChild(text);
		return text;
	}

	public function place(progress:Float)
	{
		var w:Float = FlxG.stage.stageWidth, h:Float = FlxG.stage.stageHeight, scale:Float = h / 720;
		graphics.clear();
		graphics.beginFill(0x15102A);
		graphics.drawRect(0, 0, w, h);
		graphics.beginFill(0x000000);
		graphics.drawRect(w * 0.12, h * 0.9, w * 0.76, 25 * scale);
		graphics.beginFill(0xD16FFF);
		graphics.drawRect(w * 0.12 + 5 * scale, h * 0.9 + 5 * scale, (w * 0.76 - 10 * scale) * FlxMath.bound(progress, 0, 1), 15 * scale);
		graphics.endFill();

		logo.scaleX = logo.scaleY = h * 0.5 / logo.bitmapData.height;
		logo.x = (w - logo.width) / 2;
		logo.y = h * 0.15;
		text.scaleX = text.scaleY = warning.scaleX = warning.scaleY = scale;
		text.x = warning.x = (w - 800 * scale) / 2;
		warning.y = h * 0.04;
		text.y = h * 0.78;
	}

	public function close()
	{
		if(parent != null) parent.removeChild(this);
		logo.bitmapData.dispose();
	}
}
