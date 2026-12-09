package states;

// The results screen of Friday Night Funkin', adapted from P-Slice Engine's port of it (https://github.com/Psych-Slice/P-Slice), under the Apache License 2.0 (see LICENSE)

import backend.Highscore;
import backend.Song;
import backend.WeekData;
import flixel.FlxState;
import flixel.addons.display.FlxBackdrop;
import flixel.effects.FlxFlicker;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxBitmapFont;
import flixel.group.FlxGroup;
import flixel.text.FlxBitmapText;
import flixel.util.FlxGradient;
import flxanimate.PsychFlxAnimate;
import openfl.display.BitmapData;

typedef Results =
{
	title:String,
	difficulty:String,
	character:String,
	score:Int,
	newHighscore:Bool,
	hits:Map<String, Int>, // how many notes got each rating
	misses:Int,
	maxCombo:Int,
	points:Float, // how good those were, up to 1 for each note that counted
	judged:Float // how many counted
}

@:access(openfl.display.BitmapData)
class ResultsState extends MusicBeatState
{
	// When things happen, in frames at 24 a second
	static final TIMES:Map<String, {music:Int, character:Int, flash:Int, highscore:Int}> = [
		'PERFECT' => {music: 95, character: 95, flash: 129, highscore: 140},
		'EXCELLENT' => {music: 0, character: 97, flash: 122, highscore: 140},
		'GREAT' => {music: 5, character: 95, flash: 109, highscore: 129},
		'GOOD' => {music: 3, character: 95, flash: 107, highscore: 127},
		'SHIT' => {music: 2, character: 95, flash: 186, highscore: 207}
	];

	// `loop` is the frame to go back to from the last one, or from `end`
	static final CHARACTERS:Map<String, Array<{file:String, x:Float, y:Float, loop:Int, ?scale:Float, ?delay:Float, ?end:Int}>> = [
		'bf-PERFECT' => [{file: 'bf/resultsPERFECT/bed', x: 1342, y: 370, loop: 137, end: 149}, {file: 'bf/resultsPERFECT/hearts', x: 1342, y: 370, loop: 43, delay: 4.41}],
		'bf-EXCELLENT' => [{file: 'bf/resultsEXCELLENT', x: 1329, y: 429, loop: 29}],
		'bf-GREAT' => [{file: 'bf/resultsGREAT/gf', x: 802, y: 331, loop: 9, scale: 0.93, delay: 0.25}, {file: 'bf/resultsGREAT/bf', x: 929, y: 363, loop: 15, scale: 0.93}],
		'bf-GOOD' => [{file: 'bf/resultsGOOD/resultGirlfriendGOOD', x: 629, y: 323, loop: 9, delay: 0.91}, {file: 'bf/resultsGOOD/bf', x: 662, y: 371, loop: 14}],
		'bf-SHIT' => [{file: 'bf/resultsSHIT', x: 0, y: 20, loop: 149}],
		'pico-PERFECT' => [{file: 'pico/resultsPERFECT', x: 385, y: 82, loop: 91, scale: 0.88}],
		'pico-EXCELLENT' => [{file: 'pico/resultsGREAT', x: 350, y: 25, loop: 32, scale: 1.25}],
		'pico-GREAT' => [{file: 'pico/resultsGREAT', x: 350, y: 25, loop: 32, scale: 1.25}],
		'pico-GOOD' => [{file: 'pico/resultsGOOD', x: 350, y: 25, loop: 41, scale: 1.25}],
		'pico-SHIT' => [{file: 'pico/resultsSHIT', x: -185, y: -125, loop: 0}]
	];

	/** The results of the song that is ending, before its score is saved. **/
	public static function fromSong(game:PlayState):Results
	{
		var hits:Map<String, Int> = [for (rating in game.ratingsData) rating.name => rating.hits];
		return {
			title: PlayState.SONG.song,
			difficulty: Difficulty.getString(false),
			character: game.boyfriend == null ? '' : game.boyfriend.curCharacter,
			score: game.songScore,
			newHighscore: !game.timeSkipped && !game.cpuControlled && !game.practiceMode && Song.loadedSongName != null && game.songScore > Highscore.getScore(Song.loadedSongName, PlayState.storyDifficulty),
			hits: hits,
			misses: game.songMisses,
			maxCombo: game.maxCombo,
			points: game.totalNotesHit,
			judged: Math.max(game.totalPlayed, sum(hits)) // the bot's notes aren't in the first
		};
	}

	/** Those of a week so far, with one more song. **/
	public static function plus(week:Results, song:Results):Results
	{
		if(week == null) return song;
		for (rating => hits in song.hits) week.hits.set(rating, (week.hits.exists(rating) ? week.hits.get(rating) : 0) + hits);
		week.score += song.score;
		week.misses += song.misses;
		week.maxCombo = Std.int(Math.max(week.maxCombo, song.maxCombo));
		week.points += song.points;
		week.judged += song.judged;
		week.character = song.character;
		return week;
	}

	/** Those of the whole week, before its score is saved. **/
	public static function ofWeek(week:Results):Results
	{
		var name:String = WeekData.weeksList[PlayState.storyWeek];
		var data:WeekData = WeekData.weeksLoaded.get(name);
		if(data != null) week.title = data.storyName;
		week.newHighscore = !ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay') && PlayState.campaignScore > Highscore.getWeekScore(name, PlayState.storyDifficulty);
		return week;
	}

	/** The state to switch to after a song: this one, unless it had no notes. **/
	public static function open(results:Results, next:Void->FlxState):FlxState
	{
		if(results.judged > 0)
		{
			FlxG.sound.music.stop();
			return new ResultsState(results, next);
		}
		FlxG.sound.playMusic(Paths.music('freakyMenu'));
		return next();
	}

	static function sum(hits:Map<String, Int>):Int
	{
		var all:Int = 0;
		for (count in hits) all += count;
		return all;
	}

	var results:Results;
	var next:Void->FlxState;

	var rank:String;
	var percentage:Int;

	var back:FlxGroup; // the rank's name, over and over
	var middle:FlxGroup;
	var names:FlxGroup;
	var front:FlxGroup;

	var bgFlash:FlxSprite;
	var title:FlxBitmapText;
	var difficulty:FlxSprite;
	var percent:ClearPercent;

	var loaded:Array<FlxGraphic> = [];
	var songs:Array<String> = [];
	var failed:Bool = false;
	var leaving:Bool = false;

	public function new(results:Results, next:Void->FlxState)
	{
		super();
		this.results = results;
		this.next = next;

		var accuracy:Float = FlxMath.bound(results.points / results.judged, 0, 1);
		percentage = Math.floor(accuracy * 100);
		rank = accuracy == 1 || results.misses + hits('bad') + hits('shit') == 0 ? 'PERFECT' : accuracy >= 0.9 ? 'EXCELLENT' : accuracy >= 0.8 ? 'GREAT' : accuracy >= 0.6 ? 'GOOD' : 'SHIT';
	}

	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();
		// whatever the song left behind
		FlxG.timeScale = FlxG.animationTimeScale = 1;
		FlxG.game.setFilters([]);
		if(FlxG.sound.music != null) FlxG.sound.music.stop();

		FlxTransitionableState.skipNextTransOut = true;
		super.create();
		persistentUpdate = true;

		try build() catch(e:haxe.Exception)
		{
			trace('The results screen: ${e.message}');
			#if SMOKE_TEST debug.SmokeTest.note('RESULTS ${e.message}'); #end
			FlxTimer.globalManager.clear();
			failed = true;
		}
	}

	function build()
	{
		var times = TIMES.get(rank);
		var rankName:String = rank == 'SHIT' ? 'LOSS' : rank;

		add(FlxGradient.createGradientFlxSprite(FlxG.width, FlxG.height, [0xFFFECC5C, 0xFFFDC05C], 90));
		back = layer();
		back.camera.angle = -3.8;
		middle = layer();
		names = layer(525); // is cut off on the left
		front = layer();

		bgFlash = FlxGradient.createGradientFlxSprite(FlxG.width, FlxG.height, [0xFFFFF1A6, 0xFFFFF1BE], 90);
		bgFlash.visible = false;
		middle.add(bgFlash);

		var who:String = results.character != null && results.character.toLowerCase().startsWith('pico') ? 'pico' : 'bf';
		for (part in CHARACTERS.get('$who-$rank'))
		{
			var file:String = 'results-${part.file}';
			var sprite:FlxSprite;
			if(FileSystem.exists(path('$file.xml'))) sprite = sparrow(part.x, part.y, file, '', part.loop);
			else
			{
				var atlas:PsychFlxAnimate = new PsychFlxAnimate(part.x, part.y);
				atlas.loadAtlasEx(image('$file/spritemap1'), path('$file/spritemap1.json'), path('$file/Animation.json'));
				atlas.anim.loopType = Loop;
				atlas.anim.onFrame.add(frame -> if(frame == 0 || frame == part.end) atlas.anim.curFrame = part.loop);
				sprite = atlas;
			}
			if(part.scale != null) sprite.scale.set(part.scale, part.scale);
			sprite.visible = sprite.active = false;
			middle.add(sprite);
			wait(times.character + (part.delay == null ? 0 : part.delay * 24), function()
			{
				sprite.visible = sprite.active = true;
				if(Std.isOfType(sprite, PsychFlxAnimate)) cast(sprite, PsychFlxAnimate).anim.play('', true);
				else sprite.animation.play('idle', true);
			});
		}

		var font:FlxBitmapFont = FlxBitmapFont.fromMonospace(image('tardlingSpritesheet'), 'AaBbCcDdEeFfGgHhiIJjKkLlMmNnOoPpQqRrSsTtUuVvWwXxYyZz:1234567890', FlxPoint.get(49, 62));
		var diff:String = 'diff_' + Paths.formatToSongPath(results.difficulty);
		if(FileSystem.exists(path('$diff.png'))) difficulty = new FlxSprite(image(diff));
		else difficulty = text(results.difficulty, font, -11);
		title = text(results.title, font, -15);
		percent = new ClearPercent(0, 0, image('clearPercent/clearPercentTextSmall'), frames('clearPercent/clearPercentNumberSmall'), true);
		names.add(difficulty);
		names.add(title);
		dropNames(1, false);

		var topBar:FlxSprite = new FlxSprite(image('topBarBlack'));
		topBar.y = -topBar.height;
		FlxTween.tween(topBar, {y: 0}, 7 / 24, {ease: FlxEase.quartOut, startDelay: 3 / 24});
		front.add(topBar);

		popIn(sparrow(-15, -180, 'soundSystem', 'sound system'), 8);
		popIn(sparrow(FlxG.width - 1480, -10, 'results', 'results instance 1'), 6);
		popIn(sparrow(-135, 135, 'ratingsPopin', 'Categories'), 21);
		popIn(sparrow(-180, 515, 'scorePopin', 'tally score'), 36);
		if(results.newHighscore) popIn(sparrow(44, 557, 'highscoreNew', 'highscoreAnim0', 16), times.highscore);

		var digits:FlxAtlasFrames = frames('tallieNumber');
		var tallies:Array<{x:Float, y:Float, number:Int, color:FlxColor}> = [
			{x: 375, y: 150, number: sum(results.hits), color: FlxColor.WHITE},
			{x: 375, y: 200, number: results.maxCombo, color: FlxColor.WHITE},
			{x: 230, y: 277, number: hits('sick'), color: 0xFF89E59E},
			{x: 210, y: 331, number: hits('good'), color: 0xFF89C9E5},
			{x: 190, y: 385, number: hits('bad'), color: 0xFFE6CF8A},
			{x: 220, y: 439, number: hits('shit'), color: 0xFFE68C8A},
			{x: 260, y: 493, number: results.misses, color: 0xFFC68AE6}
		];
		for (i => tally in tallies)
		{
			var counter:Tally = new Tally(tally.x, tally.y, digits, tally.color);
			front.add(counter);
			wait((1.2 + 0.3 * i) * 24, () -> FlxTween.num(0, tally.number, 0.5, {ease: FlxEase.quartOut}, number -> counter.show(Math.round(number))));
		}

		var score:FlxSpriteGroup = new FlxSpriteGroup();
		var scoreText:String = results.score > 0 ? '${results.score}' : '';
		for (i in 0...10)
		{
			var digit:Null<Int> = Std.parseInt(scoreText.charAt(i - 10 + scoreText.length));
			var sprite:ScoreDigit = new ScoreDigit(70 + 65 * i, 610, frames('score-digital-numbers'));
			score.add(sprite);
			if(digit == null) continue;
			sprite.animation.play('GONE');
			wait(37 + Math.max(0, i - 1), () -> sprite.spin(digit, Math.max(0, scoreText.length - (i - 1))));
		}
		score.visible = false;
		front.add(score);

		var bigPercent:ClearPercent = new ClearPercent(FlxG.width / 2 + 190, FlxG.height / 2 - 70, image('clearPercent/clearPercentText'), frames('clearPercent/clearPercentNumberRight'), false);
		wait(37, function()
		{
			score.visible = true;
			countPercent(bigPercent);
		});
		wait(times.character, showPercent);

		// not in the middle of the animation
		image('rankText/rankText$rankName');
		image('rankText/rankScroll$rankName');
		wait(times.flash, () -> showRank(rankName));

		var song:String = 'results' + (rank == 'GREAT' || rank == 'GOOD' ? 'NORMAL' : rank) + (who == 'pico' ? '-pico' : '');
		song = '$song/$song';
		songs.push(song);
		if(FileSystem.exists(Paths.getSharedPath('music/$song-intro.ogg'))) songs.unshift('$song-intro');
		for (file in songs) Paths.music(file, false);
		wait(times.music, playSong.bind(0));
	}

	function playSong(index:Int)
	{
		FlxG.sound.playMusic(Paths.music(songs[index], false), 1, index == songs.length - 1);
		FlxG.sound.music.onComplete = index == songs.length - 1 ? null : () -> wait(0, playSong.bind(index + 1));
	}

	function flash(frames:Float)
	{
		if(!ClientPrefs.data.flashing) return;
		bgFlash.visible = true;
		bgFlash.alpha = 1;
		FlxTween.tween(bgFlash, {alpha: 0}, frames / 24);
	}

	function countPercent(counter:ClearPercent)
	{
		flash(5);
		middle.insert(1, counter);
		var shown:Int = Std.int(Math.max(0, percentage - 36));
		counter.show(shown);
		FlxTween.num(shown, percentage, 58 / 24, {ease: FlxEase.quartOut, onComplete: function(_)
		{
			FlxG.sound.play(Paths.sound('confirmMenu'));
			counter.show(percentage);
			whiten(counter);
			FlxTween.tween(counter, {alpha: 0}, 0.5, {startDelay: 0.75, ease: FlxEase.quartOut});
		}}, function(number)
		{
			if(Std.int(number) == shown) return;
			shown = Std.int(number);
			counter.show(shown);
			FlxG.sound.play(Paths.sound('scrollMenu'));
		});
	}

	function showPercent()
	{
		names.add(percent);
		percent.show(percentage);
		whiten(percent);
		wait(60, () -> scrolling = true);
	}

	function whiten(counter:ClearPercent)
	{
		counter.white(true);
		new FlxTimer().start(0.4, _ -> counter.white(false));
	}

	function showRank(name:String)
	{
		flash(14);

		var vertical:FlxBackdrop = new FlxBackdrop(image('rankText/rankText$name'), Y, 0, 30);
		vertical.setPosition(FlxG.width - 44, 100);
		middle.add(vertical);
		FlxFlicker.flicker(vertical, 2 / 24 * 3, 2 / 24, true);
		wait(30, () -> vertical.velocity.y = -80);

		for (i in 0...12)
		{
			var line:FlxBackdrop = new FlxBackdrop(image('rankText/rankScroll$name'), X, 10, 0);
			line.setPosition(FlxG.width / 2 - 320, 60 + 67.5 * i);
			line.velocity.x = i % 2 == 0 ? -7 : 7;
			back.add(line);
		}
	}

	var scrolling:Bool = false;
	var speed:Float = 1;

	function dropNames(delay:Float, scroll:Bool)
	{
		scrolling = false;
		difficulty.setPosition(555, -difficulty.height);
		percent.setPosition(difficulty.x + difficulty.width + 60, -percent.height);
		title.setPosition(percent.x + 94, -title.height);
		FlxTween.tween(difficulty, {y: 122}, 0.5, {ease: FlxEase.expoOut, startDelay: 0.8});
		FlxTween.tween(percent, {y: 117}, 0.5, {ease: FlxEase.expoOut, startDelay: 0.85});
		FlxTween.tween(title, {y: 97 - 10 * title.text.length / 15}, 0.5, {ease: FlxEase.expoOut, startDelay: 0.9});

		new FlxTimer().start(delay, function(_)
		{
			speed = 0;
			FlxTween.num(0, 1, 0.7, {ease: FlxEase.quadIn}, value -> speed = value);
			scrolling = scroll;
		});
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(leaving) return;

		if(failed || controls.ACCEPT || controls.BACK || controls.PAUSE || FlxG.keys.justPressed.ENTER || FlxG.keys.justPressed.ESCAPE || FlxG.mouse.justPressed) return leave();

		if(!scrolling) return;
		var far:Float = elapsed * 190 * speed;
		var angle:Float = title.angle * Math.PI / 180;
		for (sprite in [difficulty, percent, title])
		{
			sprite.x -= Math.cos(angle) * far;
			sprite.y -= Math.sin(angle) * far;
		}
		if(title.x + title.width < 100) dropNames(3, true);
	}

	function leave()
	{
		leaving = true;
		var music:FlxSound = FlxG.sound.music;
		if(music != null && music.playing)
		{
			music.onComplete = null;
			FlxTween.tween(music, {volume: 0}, 0.8);
			#if FLX_PITCH FlxTween.tween(music, {pitch: 3}, 0.1, {onComplete: _ -> FlxTween.tween(music, {pitch: 0.5}, 0.4)}); #end
		}
		if(failed) FlxTransitionableState.skipNextTransIn = true;
		MusicBeatState.switchState(next());
	}

	override function destroy()
	{
		FlxG.sound.playMusic(Paths.music('freakyMenu'), 0.7);
		FlxG.sound.music.onComplete = null;
		#if FLX_PITCH FlxG.sound.music.pitch = 1; #end
		for (song in songs) Paths.currentTrackedSounds.remove(Paths.getSharedPath('music/$song.ogg'));

		super.destroy();
		for (graphic in loaded)
		{
			if(graphic.bitmap != null && graphic.bitmap.__texture != null) graphic.bitmap.__texture.dispose();
			FlxG.bitmap.remove(graphic);
		}
	}

	function wait(frames:Float, then:Void->Void)
		new FlxTimer().start(frames / 24, _ -> then());

	inline function hits(rating:String):Int
		return results.hits.exists(rating) ? results.hits.get(rating) : 0;

	function layer(x:Int = 0):FlxGroup
	{
		var camera:FlxCamera = new FlxCamera(x, 0, FlxG.width - x, FlxG.height);
		camera.scroll.x = x;
		camera.bgColor = FlxColor.TRANSPARENT;
		FlxG.cameras.add(camera, false);

		var group:FlxGroup = new FlxGroup();
		group.cameras = [camera];
		add(group);
		return group;
	}

	// None of it comes from mods, which may have other pictures by these names
	inline function path(file:String):String
		return Paths.getSharedPath('images/resultScreen/$file');

	function image(file:String):FlxGraphic
	{
		var key:String = path('$file.png');
		var graphic:FlxGraphic = FlxG.bitmap.get(key);
		if(graphic != null && graphic.bitmap != null) return graphic;

		var bitmap:BitmapData = FileSystem.exists(key) ? BitmapData.fromFile(key) : null;
		if(bitmap == null) throw '$key is missing';
		graphic = FlxG.bitmap.add(bitmap, false, key);
		graphic.persist = true; // until this state is destroyed
		loaded.push(graphic);
		return graphic;
	}

	function frames(file:String):FlxAtlasFrames
		return FlxAtlasFrames.fromSparrow(image(file), File.getContent(path('$file.xml')));

	function sparrow(x:Float, y:Float, file:String, prefix:String, ?loop:Int):FlxSprite
	{
		var sprite:FlxSprite = new FlxSprite(x, y);
		sprite.frames = frames(file);
		sprite.animation.addByPrefix('idle', prefix, 24, false);
		if(loop != null) sprite.animation.onFinish.add(_ -> sprite.animation.play('idle', true, false, loop));
		return sprite;
	}

	function popIn(sprite:FlxSprite, at:Float)
	{
		sprite.visible = false;
		front.add(sprite);
		wait(at, function()
		{
			sprite.visible = true;
			sprite.animation.play('idle');
		});
	}

	function text(text:String, font:FlxBitmapFont, spacing:Int):FlxBitmapText
	{
		var sprite:FlxBitmapText = new FlxBitmapText(0, 0, text.replace('-', ' '), font);
		sprite.letterSpacing = spacing;
		sprite.angle = -4.4;
		return sprite;
	}
}

/** One of the numbers next to the ratings. **/
private class Tally extends FlxSpriteGroup
{
	var digits:FlxAtlasFrames;
	var tint:FlxColor;

	public function new(x:Float, y:Float, digits:FlxAtlasFrames, tint:FlxColor)
	{
		super(x, y);
		this.digits = digits;
		this.tint = tint;
	}

	public function show(number:Int)
	{
		for (i => digit in '$number'.split(''))
		{
			if(i >= members.length)
			{
				var sprite:FlxSprite = new FlxSprite(43 * i);
				sprite.frames = digits;
				for (n in 0...10) sprite.animation.addByPrefix('$n', '$n small', 24, false);
				sprite.color = tint;
				add(sprite);
			}
			members[i].animation.play(digit);
		}
	}
}

/** The clear percentage, with its text. **/
private class ClearPercent extends FlxSpriteGroup
{
	var small:Bool;

	public function new(x:Float, y:Float, text:FlxGraphic, digits:FlxAtlasFrames, small:Bool)
	{
		super(x, y);
		this.small = small;
		add(new FlxSprite(small ? 40 : 0, 0, text));
		for (i in 0...3)
		{
			var sprite:FlxSprite = new FlxSprite();
			sprite.frames = digits;
			for (n in 0...10) sprite.animation.addByPrefix('$n', 'number $n 0', 24, false);
			add(sprite);
		}
	}

	public function show(number:Int)
	{
		var digits:Array<String> = '$number'.split('');
		for (i in 0...3)
		{
			var sprite:FlxSprite = members[i + 1];
			sprite.visible = i < digits.length;
			if(!sprite.visible) continue;

			var place:Int = i + 2 - digits.length; // two digits are in the middle
			sprite.setPosition(x + place * (small ? 32 : 72) - (small ? 24 : 0), y + (small ? place * -4 : 72));
			sprite.animation.play(digits[i]);
		}
	}

	public function white(on:Bool)
		for (i in 0...3) members[i + 1].setColorTransform(1, 1, 1, 1, on ? 255 : 0, on ? 255 : 0, on ? 255 : 0);
}

private class ScoreDigit extends FlxSprite
{
	static final NAMES:Array<String> = ['ZERO', 'ONE', 'TWO', 'THREE', 'FOUR', 'FIVE', 'SIX', 'SEVEN', 'EIGHT', 'NINE'];

	var digit:Int = -1;

	public function new(x:Float, y:Float, frames:FlxAtlasFrames)
	{
		super(x, y);
		this.frames = frames;
		for (name in NAMES) animation.addByPrefix(name, '$name DIGITAL', 24, false);
		for (name in ['DISABLED', 'GONE']) animation.addByPrefix(name, name, 24, false);
		animation.play('DISABLED');
	}

	public function spin(last:Int, delay:Float)
	{
		animation.play('DISABLED', true);
		new FlxTimer().start(1 / 24, function(timer)
		{
			show((digit + 1) % 10);
			if(timer.loopsLeft > 0) return;
			FlxTween.num(0, last, 23 / 24, {ease: FlxEase.quadOut, onComplete: function(_)
			{
				show(last);
				new FlxTimer().start(delay / 24, _ -> animation.play(NAMES[last], true)); // glows
			}}, number -> show(Math.floor(number)));
		}, 41);
	}

	function show(number:Int)
	{
		if(number == digit) return;
		animation.play(NAMES[number], true, false, digit < 0 ? 0 : 4); // only the first one glows
		digit = number;
	}
}
