package backend;

import flixel.sound.FlxSound;
import flixel.util.FlxStringUtil;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.text.TextField;
import openfl.text.TextFormat;
import states.PlayState;

/**
	Skip Time of the pause menu. Plays the song up to a point as fast as it can, with the bot, muted and behind a loading screen,
	so that everything the song does on the way there still happens. It's paused again when it gets there.
**/
@:access(states.PlayState)
@:access(flixel.FlxG)
@:access(flixel.system.frontEnds)
class SongSkip
{
	static inline var STEP:Float = 1 / 60;
	static var screen:SkipScreen = null;

	var game:PlayState;
	var target:Float;
	var from:Float = 0;
	var lastAt:Float = 0; // when the song last got further, in case something stops it
	var lastPosition:Float = 0;
	var undo:Array<Void->Void> = null; // null until it starts
	var videos:haxe.ds.ObjectMap<Dynamic, Float> = new haxe.ds.ObjectMap(); // when in the song each one started

	public function new(game:PlayState, target:Float)
	{
		this.game = game;
		this.target = target;
		show(target);
	}

	public static function show(target:Float)
	{
		if(screen == null) FlxG.stage.addChild(screen = new SkipScreen());
		screen.text.text = 'Skipping to ' + FlxStringUtil.formatTime(target / 1000);
		screen.place(0);
	}

	static function hide()
	{
		if(screen != null) screen.close();
		screen = null;
	}

	/** False while something that isn't the song has to be seen: a cutscene before it, or a menu a script opened. **/
	public function running():Bool
	{
		var can:Bool = game.startedCountdown && !game.paused && game.subState == null && !game.isDead;
		if(screen != null) screen.visible = can;
		return can;
	}

	public function update()
	{
		if(undo == null) start();

		var music:FlxSound = FlxG.sound.music;
		for (sound in [music, game.vocals, game.opponentVocals]) if(sound.playing && !game.startingSong) sound.pause();
		if(!game.startingSong) music.time = Conductor.songPosition - Conductor.offset;

		game.pauseVideos(true); // they can't be sped up, so they wait and then jump to where they should be
		for (video in game.pausedVideos) if(!videos.exists(video)) videos.set(video, Conductor.songPosition);

		var until:Float = Sys.time() + 0.05;
		while(Sys.time() < until)
		{
			if(Conductor.songPosition >= Math.min(target, music.length > 0 && !game.startingSong ? music.length - 2000 : target) || game.endingSong) return finish();
			FlxG.elapsed = STEP * FlxG.timeScale;
			FlxG.plugins.update(FlxG.elapsed); // tweens and timers
			game.updateOnce(FlxG.elapsed);
			FlxG.cameras.update(FlxG.elapsed);
			if(game.skip != this || !running()) return;
		}

		if(Conductor.songPosition > lastPosition)
		{
			lastPosition = Conductor.songPosition;
			lastAt = Sys.time();
		}
		if(Controls.instance.BACK || Sys.time() - lastAt > 10) finish();
		else screen.place((Conductor.songPosition - from) / (target - from));
	}

	function start()
	{
		undo = [];
		from = lastPosition = Conductor.songPosition;
		lastAt = Sys.time();

		var muted:Bool = FlxG.sound.muted, maxElapsed:Float = FlxG.maxElapsed, bot:Bool = game.cpuControlled, practice:Bool = game.practiceMode;
		FlxG.sound.muted = true;
		FlxG.maxElapsed = 0.0001; // the real time that goes by between the steps
		game.cpuControlled = game.practiceMode = true;
		undo.push(function()
		{
			FlxG.sound.muted = muted;
			FlxG.maxElapsed = maxElapsed;
			game.cpuControlled = bot;
			game.practiceMode = practice;
		});

		// what the bot hits isn't the player's
		var stats:Array<String> = ['songScore', 'songHits', 'songMisses', 'totalPlayed', 'totalNotesHit', 'combo', 'maxCombo'];
		var values:Array<Dynamic> = [for (stat in stats) Reflect.field(game, stat)];
		var hits:Array<Int> = [for (rating in game.ratingsData) rating.hits];
		var sounds:Array<FlxSound> = FlxG.sound.list.members.copy();
		undo.push(function()
		{
			for (i => stat in stats) Reflect.setField(game, stat, values[i]);
			for (i => rating in game.ratingsData) if(i < hits.length) rating.hits = hits[i];
			for (sound in FlxG.sound.list.members)
				if(sound != null && sound.playing && !sound.looped && sound.onComplete == null && !sounds.contains(sound) && sound != game.vocals && sound != game.opponentVocals) sound.stop();
		});
	}

	function finish()
	{
		stop();
		if(game.endingSong) return;
		if(game.health < 1) game.health = 1;
		game.RecalculateRating(false);
		if(!game.startingSong) FlxG.sound.music.time = Conductor.songPosition - Conductor.offset; // resuming puts the voices there too
		#if VIDEOS_ALLOWED
		for (video => started in videos)
		{
			var video:hxvlc.openfl.Video = cast video;
			var time:Float = haxe.Int64.toInt(video.time) + (Conductor.songPosition - started), length:Int = haxe.Int64.toInt(video.length);
			if(length > 0) video.time = haxe.Int64.ofInt(Std.int(Math.min(time, length - 100)));
		}
		#end
		game.openPauseMenu();
	}

	/** Puts everything back, wherever the song is. **/
	public function stop()
	{
		if(undo != null) while(undo.length > 0) undo.pop()();
		if(PlayState.skipTarget < 0) hide(); // or the next one uses it
		game.skip = null;
	}
}

class SkipScreen extends Sprite
{
	public var text:TextField;
	var logo:Bitmap;

	public function new()
	{
		super();
		logo = new Bitmap(BitmapData.fromFile(Paths.getSharedPath('images/loading_screen/icon.png')), null, true);
		addChild(logo);
		text = new TextField();
		text.defaultTextFormat = new TextFormat(openfl.utils.Assets.getFont('assets/fonts/vcr.ttf').fontName, 32, 0xFFFFFF, null, null, null, null, null, CENTER);
		text.selectable = text.mouseEnabled = false;
		text.width = 800;
		text.height = 60;
		addChild(text);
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
		text.scaleX = text.scaleY = scale;
		text.x = (w - 800 * scale) / 2;
		text.y = h * 0.78;
	}

	public function close()
	{
		if(parent != null) parent.removeChild(this);
		logo.bitmapData.dispose();
	}
}
