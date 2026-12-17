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
			judged: Math.max(game.totalPlayed, sum(hits) + game.songMisses) // the bot's notes aren't in the first; a mod's own misses may not be either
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
		if(results.judged > 0 || backend.Lan.connected) // LAN: the match's results, even with no notes of mine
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

	/** A song's script: multiplayer says one of these lines when Boyfriend's player loses that song **/
	public static var bfLost:{song:String, font:String, color:FlxColor, lines:Array<String>} = null;

	public function new(results:Results, next:Void->FlxState)
	{
		super();
		this.results = results;
		this.next = next;

		rank = rankFor(results);
		percentage = Math.floor(accuracyOf(results) * 100);
		if(rank != 'PERFECT' && percentage >= 100) percentage = 99; // a miss or a bad isn't 100%, whatever a mod did to the points
	}

	static function accuracyOf(song:{points:Float, judged:Float}):Float
		return song.judged > 0 ? FlxMath.bound(song.points / song.judged, 0, 1) : 0;

	/** The rank of a song that went like this **/
	public static function rankFor(song:{hits:Map<String, Int>, misses:Int, points:Float, judged:Float}):String
		return rankOf(accuracyOf(song), song.misses + (song.hits.get('bad') ?? 0) + (song.hits.get('shit') ?? 0) == 0);

	static function rankOf(accuracy:Float, clean:Bool):String
		return clean ? 'PERFECT' : accuracy >= 0.9 ? 'EXCELLENT' : accuracy >= 0.8 ? 'GREAT' : accuracy >= 0.6 ? 'GOOD' : 'SHIT';

	static function versusOn():Bool
		return backend.Lan.connected && backend.Lan.resultSides() != null && backend.Lan.me != null;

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
		if(backend.Lan.awaitingFinal()) // multiplayer: the other player is still finishing the song; the winner is decided by both final results
		{
			waiting = new FlxText(0, FlxG.height / 2 - 30, FlxG.width, '', 32);
			waiting.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			add(waiting);
			return;
		}
		begin();
	}

	var waiting:FlxText = null;
	var roll:WinnerRoll = null; // multiplayer: who won, before the results
	var rolled:Bool = false;
	/** Multiplayer: it isn't told yet who won **/
	public var secret(get, never):Bool;
	function get_secret():Bool return waiting != null || roll != null;
	function begin()
	{
		if(versusOn())
		{
			if(!rolled && !backend.Lan.trio) // a 3-way song's three are all on its results
			{
				rolled = true;
				add(roll = new WinnerRoll());
				return;
			}
			if(backend.Lan.me.rank != null) rank = backend.Lan.me.rank; // multiplayer: as the other player's screen shows it
			if(backend.Lan.iWon() == false) rank = 'SHIT'; // the loser gets the loss
			else if(backend.Lan.iWon() == null) rank = 'GOOD'; // and a tie, the same for both
		}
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
		var lan:Bool = versusOn(); // multiplayer: both players, either side of a lightning bolt
		var who:String = !lan && results.character != null && results.character.toLowerCase().startsWith('pico') ? 'pico' : 'bf'; // multiplayer: BF's on both sides, Pico's don't fit
		if(lan) backend.Lan.trio ? versus3() : versus();
		names = layer(lan ? 0 : 525); // is cut off on the left, where one player's categories are
		front = layer();

		bgFlash = FlxGradient.createGradientFlxSprite(FlxG.width, FlxG.height, [0xFFFFF1A6, 0xFFFFF1BE], 90);
		bgFlash.visible = false;
		middle.add(bgFlash);

		if(!lan) addCharacter(middle, who, rank);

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

		if(!lan) popIn(sparrow(-15, -180, 'soundSystem', 'sound system'), 8); // multiplayer: it would cover the left player
		popIn(sparrow(FlxG.width - 1480, -10, 'results', 'results instance 1'), 6);
		if(!lan) { // multiplayer: the other player's animation is where these are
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
		}
		wait(times.character, showPercent);

		// not in the middle of the animation
		image('rankText/rankText$rankName');
		image('rankText/rankScroll$rankName');
		wait(times.flash, () -> lan ? flash(14) : showRank(rankName));

		var song:String = 'results' + (rank == 'GREAT' || rank == 'GOOD' ? 'NORMAL' : rank) + (who == 'pico' ? '-pico' : '');
		song = '$song/$song';
		songs.push(song);
		if(FileSystem.exists(Paths.getSharedPath('music/$song-intro.ogg'))) songs.unshift('$song-intro');
		for (file in songs) Paths.music(file, false);
		wait(times.music, playSong.bind(0));
	}

	// A character's animation for a rank, from TIMES' character frame on
	function addCharacter(group:FlxGroup, who:String, rank:String)
	{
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
			group.add(sprite);
			wait(TIMES.get(rank).character + (part.delay == null ? 0 : part.delay * 24), function()
			{
				sprite.visible = sprite.active = true;
				if(Std.isOfType(sprite, PsychFlxAnimate)) cast(sprite, PsychFlxAnimate).anim.play('', true);
				else sprite.animation.play('idle', true);
			});
		}
	}

	// Multiplayer: the middle of BF's animation for each rank, and how much it shrinks to fit half the screen (measured at 0.5 zoom)
	static final FIT:Map<String, {x:Float, y:Float, zoom:Float}> = [
		'PERFECT' => {x: 920, y: 500, zoom: 0.8},
		'EXCELLENT' => {x: 920, y: 520, zoom: 0.62},
		'GREAT' => {x: 926, y: 354, zoom: 0.8},
		'GOOD' => {x: 930, y: 444, zoom: 0.85},
		'SHIT' => {x: 946, y: 440, zoom: 0.7}
	];

	// where the lightning bolt crosses the screen: x at its top and at its bottom
	static inline var BOLT_TOP:Float = 760;
	static inline var BOLT_BOTTOM:Float = 520;
	static final BOLT_ZIG:Array<Array<Float>> = [[0, 0], [0.3, 70], [0.33, -45], [0.63, 70], [0.66, -45], [1, 0]]; // down it: how far along, and a jog to the side (SideMask takes the four in between)

	/**
		Multiplayer: the opponent side's player on the left and the BF side's on the right, as they played, each with their own rank's animation
		and scrolling rank (the loser gets the loss), a lightning bolt between them, and who won over each.
	**/
	function versus()
	{
		// each side as its best player played (a team's), the loser with the loss and a tie the same for both
		var sides:Array<{rank:String, who:String, name:String, stats:backend.Lan.LanStats, won:Null<Bool>}> = [for (side in backend.Lan.resultSides())
			{rank: side.won == false ? 'SHIT' : side.won == null ? 'GOOD' : side.stats.rank != null ? side.stats.rank : rankOf(side.stats.accuracy / 100, side.stats.accuracy >= 100 && side.stats.misses == 0), // an older game doesn't say
				who: 'bf', name: side.name, stats: side.stats, won: side.won}];
		var raw:String = #if SMOKE_TEST Sys.getEnv('SMOKE_RESULTS_RAW') #else null #end; // the test measures one rank's animation where it's made to be
		if(raw == '') raw = null;
		if(raw != null && raw.contains(',')) { sides[0].rank = raw.split(',')[0]; sides[1].rank = raw.split(',')[1]; raw = null; } // or two ranks, as they're shown
		if(raw != null) for (side in sides) side.rank = raw;
		var top:FlxGroup = null;
		for (i => side in sides)
		{
			if(raw != null && i == 1) continue;
			var lines:FlxGroup = layer();
			var group:FlxGroup = layer();
			var camera:FlxCamera = group.camera;
			var fit = FIT.get(side.rank);
			camera.zoom = fit.zoom; // into the middle of its half, under the names
			camera.focusOn(FlxPoint.weak(fit.x + (FlxG.width / 2 - (i == 0 ? 290 : 990)) / fit.zoom, fit.y + (FlxG.height / 2 - 500) / fit.zoom));
			var mask:SideMask = new SideMask();
			mask.side.value = [i == 0 ? 1.0 : -1.0];
			mask.line.value = [BOLT_TOP, BOLT_BOTTOM];
			mask.at.value = [for (z in BOLT_ZIG.slice(1, 5)) z[0]];
			mask.jog.value = [for (z in BOLT_ZIG.slice(1, 5)) z[1]];
			mask.screen.value = [FlxG.width, FlxG.height];
			if(raw == null) camera.filters = lines.camera.filters = [new openfl.filters.ShaderFilter(mask)];
			else { camera.scroll.set(); camera.zoom = 0.5; }

			var name:String = side.rank == 'SHIT' ? 'LOSS' : side.rank;
			for (row in 0...12)
			{
				var line:FlxBackdrop = new FlxBackdrop(image('rankText/rankScroll$name'), X, 10, 0);
				line.setPosition(0, 60 + 67.5 * row);
				line.velocity.x = row % 2 == 0 ? -7 : 7;
				line.visible = false;
				wait(TIMES.get(side.rank).flash, () -> line.visible = true);
				lines.add(line);
			}
			addCharacter(group, side.who, side.rank);
		}

		top = layer();
		var bolt:FlxSprite = new FlxSprite(BOLT_BOTTOM - 120, -20).makeGraphic(Std.int(BOLT_TOP - BOLT_BOTTOM + 240), FlxG.height + 40, FlxColor.TRANSPARENT, true);
		var edge:Array<FlxPoint> = [];
		for (w in [34, -34])
		{
			var points:Array<FlxPoint> = [for (z in BOLT_ZIG) FlxPoint.get(FlxMath.lerp(BOLT_TOP, BOLT_BOTTOM, z[0]) + z[1] + w - bolt.x, z[0] * (FlxG.height + 40))];
			if(w < 0) points.reverse();
			edge = edge.concat(points);
		}
		flixel.util.FlxSpriteUtil.drawPolygon(bolt, edge, 0xFFF2F2F2, {thickness: 6, color: FlxColor.BLACK});
		bolt.scale.y = 0;
		FlxTween.tween(bolt.scale, {y: 1}, 0.35, {ease: FlxEase.expoOut, startDelay: 0.3});
		top.add(bolt);

		for (i => side in sides)
		{
			var verdict:String = side.won == null ? 'TIE' : side.won ? 'WINNER' : 'LOSER';
			var label:FlxText = new FlxText(i == 0 ? 30 : FlxG.width - 590, i == 0 ? 240 : 190, 560, i == 0 ? '$verdict  ${side.name}' : '${side.name}  $verdict', 44);
			label.setFormat(Paths.font('vcr.ttf'), 44, side.won == true ? 0xFFFFD84A : FlxColor.WHITE, i == 0 ? LEFT : RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			label.borderSize = 3;
			var stat:FlxText = new FlxText(label.x, label.y + 52, 560, backend.Lan.showStat(side.stats) + (backend.Lan.settings.winBy == 'competitive' ? '\n' + backend.Lan.tally(side.stats, sides[1 - i].stats) : '') + ' (by ${backend.Lan.settings.winBy})', 26);
			stat.setFormat(Paths.font('vcr.ttf'), 26, FlxColor.WHITE, i == 0 ? LEFT : RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			stat.borderSize = 2;
			for (text in [label, stat])
			{
				text.alpha = 0;
				wait(TIMES.get(side.rank).character, () -> FlxTween.tween(text, {alpha: 1}, 0.3));
				top.add(text);
			}
		}

		if(sides[1].won == false && bfLost != null && bfLost.song == results.title && bfLost.lines.length > 0)
			wait(TIMES.get(sides[1].rank).character, taunt.bind(top, top.members.indexOf(bolt) + 1, FlxG.random.getObject(bfLost.lines)));
	}

	// Multiplayer, a 3-way song (Lan.trio): the three, best first, each with their part, verdict and stats
	function versus3()
	{
		var top:FlxGroup = layer();
		var sides = backend.Lan.resultSides(), rule:String = backend.Lan.settings.winBy;
		var parts:Array<String> = [for (slot in backend.Lan.resultSlots()) backend.LanProto.TRIO_NAMES[slot]]; // the parts someone played, as resultSides has them
		var order:Array<Int> = [for (i in 0...sides.length) i];
		order.sort((a, b) -> { var won:Null<Bool> = backend.LanProto.won(sides[a].stats, sides[b].stats, rule); won == true ? -1 : won == false ? 1 : a - b; });
		for (row => i in order)
		{
			var side = sides[i];
			var verdict:String = side.won == true ? 'WINNER' : side.won == null ? 'TIE' : sides.length == 2 ? 'LOSER' : '${row + 1}${row == 1 ? "ND" : "RD"}';
			var label:FlxText = new FlxText(60, 250 + row * 130, FlxG.width - 120, '$verdict  ${side.name} (${parts[i]})', 44);
			label.setFormat(Paths.font('vcr.ttf'), 44, side.won == true ? 0xFFFFD84A : FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			label.borderSize = 3;
			var stat:FlxText = new FlxText(label.x, label.y + 52, label.fieldWidth, backend.Lan.showStat(side.stats) + ' (by $rule)', 26);
			stat.setFormat(Paths.font('vcr.ttf'), 26, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			stat.borderSize = 2;
			for (text in [label, stat])
			{
				text.alpha = 0;
				wait(8 + row * 6, () -> FlxTween.tween(text, {alpha: 1}, 0.3));
				top.add(text);
			}
		}
	}

	// Types a line in Undertale's box under the title, behind the names
	function taunt(group:FlxGroup, at:Int, line:String)
	{
		var box:FlxSprite = new FlxSprite(380, 212).makeGraphic(520, 137, FlxColor.WHITE);
		var bullet:FlxText = new FlxText(box.x + 27, box.y + 18, 0, '*', 24);
		var text:FlxText = new FlxText(bullet.x + 29, bullet.y, 440, '', 24);
		for (said in [bullet, text])
		{
			said.setFormat(bfLost.font, 24, bfLost.color);
			said.antialiasing = false;
		}
		for (i => part in [box, new FlxSprite(box.x + 5, box.y + 5).makeGraphic(510, 127, FlxColor.BLACK), bullet, text]) group.insert(at + i, part);
		FlxTween.num(0, line.length, line.length / 24, null, typed -> text.text = line.substr(0, Std.int(typed)));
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
		if(waiting != null)
		{
			if(controls.BACK) return leave();
			if(backend.Lan.awaitingFinal()) { waiting.text = 'Waiting for ${backend.Lan.unfinished()} to finish the song...\n\nESCAPE: back to the lobby'; return; }
			remove(waiting, true).destroy();
			waiting = null;
			begin();
			return;
		}

		var enter:Bool = controls.ACCEPT || controls.BACK || controls.PAUSE || FlxG.keys.justPressed.ENTER || FlxG.keys.justPressed.ESCAPE || FlxG.mouse.justPressed;
		if(roll != null)
		{
			if(!roll.done && !enter) return;
			remove(roll, true).destroy();
			roll = null;
			begin();
			return;
		}
		if(failed || enter) return leave();

		if(!scrolling) return;
		var far:Float = elapsed * 190 * speed;
		var angle:Float = title.angle * Math.PI / 180;
		for (sprite in [difficulty, percent, title])
		{
			sprite.x -= Math.cos(angle) * far;
			sprite.y -= Math.sin(angle) * far;
		}
		if(title.x + title.width >= (versusOn() ? 0 : 100)) return;
		if(!versusOn()) return dropNames(3, true);
		var back:Float = FlxG.width - difficulty.x; // multiplayer: across the whole screen, back in on the right along the same line
		for (sprite in [difficulty, percent, title])
		{
			sprite.x += back;
			sprite.y += Math.tan(angle) * back;
		}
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
		MusicBeatState.switchState(backend.Lan.connected || backend.Lan.hosting ? new LobbyState() : next()); // multiplayer: back to the lobby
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

/** Multiplayer: rolls what the lobby's rule goes by, a stat at a time, then the two names, slower and slower, onto who won. **/
private class WinnerRoll extends FlxGroup
{
	static inline var ROW:Float = 1.2; // seconds a stat rolls for
	static inline var NAMES:Float = 2.4; // and the names
	static inline var FLIPS:Int = 18;

	public var done:Bool = false;

	var time:Float = -0.6;
	var stats:Array<String>; // the rule's
	var players:Array<backend.Lan.LanStats>; // the opponent's side is on the left, as on the results after this
	var names:Array<FlxText> = [];
	var values:Array<Array<FlxText>> = [];
	var score:FlxText; // competitive: how many stats each won so far
	var verdict:FlxText;
	var winner:Int = -1; // none: a tie
	var landed:Int = 0; // how many stats have
	var step:Int = -1;
	var over:Bool = false;

	public function new()
	{
		super();
		var sides = backend.Lan.resultSides(), rule:String = backend.Lan.settings.winBy;
		stats = rule == 'competitive' ? backend.LanProto.STATS : [rule];
		players = [for (side in sides) side.stats];
		var won:Null<Bool> = backend.LanProto.won(players[0], players[1], rule);
		if(won != null) winner = won ? 0 : 1;

		add(FlxGradient.createGradientFlxSprite(FlxG.width, FlxG.height, [0xFF2B1B52, 0xFF0B0618], 90));
		label(0, 50, FlxG.width, 40, 0xFFFFD84A).text = 'WHO WON?';
		for (i in 0...2)
		{
			var name:FlxText = label(i == 0 ? 40 : 740, 150, 500, 40);
			name.text = sides[i].name;
			names.push(name);
		}
		score = label(540, 150, 200, 40);
		score.text = rule == 'competitive' ? '0 - 0' : 'VS';
		for (i => stat in stats)
		{
			var y:Float = stats.length == 1 ? 350 : 270 + i * 90;
			label(480, y, 320, 30, 0xFFBBBBBB).text = stat.toUpperCase();
			values.push([for (x in [40, 740]) label(x, y - 8, 500, 44)]);
		}
		verdict = label(0, 560, FlxG.width, 72, 0xFFFFD84A);
		verdict.text = winner < 0 ? "IT'S A TIE!" : '${names[winner].text} WINS!' + (rule == 'competitive' ? '  ' + backend.Lan.tally(players[winner], players[1 - winner]) : '');
		if(verdict.textField.textWidth > FlxG.width - 80) verdict.size = Std.int(72 * (FlxG.width - 80) / verdict.textField.textWidth); // a long name
		verdict.visible = false;
	}

	function label(x:Float, y:Float, width:Float, size:Int, color:FlxColor = FlxColor.WHITE):FlxText
	{
		var text:FlxText = new FlxText(x, y, width, '', size);
		text.setFormat(Paths.font('vcr.ttf'), size, color, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		text.borderSize = 3;
		add(text);
		return text;
	}

	function show(stat:String, value:Float):String
		return stat == 'accuracy' ? '${FlxMath.roundDecimal(value, 2)}%' : '${Std.int(value)}';

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(done) return;
		time += elapsed;
		var rowsEnd:Float = ROW * stats.length + 0.4;
		if(time < 0) return;
		if(landed < stats.length)
		{
			var stat:String = stats[landed];
			if(time < ROW * (landed + 1))
			{
				var now:Int = Math.floor(time / 0.06); // a new number, and a tick
				if(now == step) return;
				step = now;
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
				for (text in values[landed])
					text.text = show(stat, stat == 'accuracy' ? FlxG.random.float(50, 100) : FlxG.random.int(0, stat == 'misses' ? 99 : Std.int(Math.max(99999, Math.max(players[0].score, players[1].score)))));
				return;
			}
			var won:Null<Bool> = backend.LanProto.won(players[0], players[1], stat);
			for (i => text in values[landed])
			{
				text.text = show(stat, stat == 'accuracy' ? players[i].accuracy : stat == 'misses' ? players[i].misses : players[i].score);
				text.color = won == null ? FlxColor.WHITE : won == (i == 0) ? 0xFFFFD84A : 0xFF888888;
				pop(text);
			}
			landed++;
			if(stats.length > 1)
			{
				var soFar:Array<Int> = [for (i in 0...2) [for (s in stats.slice(0, landed)) if(backend.LanProto.won(players[i], players[1 - i], s) == true) s].length];
				score.text = '${soFar[0]} - ${soFar[1]}';
				if(won != null) pop(score);
			}
			FlxG.sound.play(Paths.sound('clickText'));
			step = -1;
			return;
		}
		if(time < rowsEnd) return;

		if(!over)
		{
			var at:Float = Math.min(1, (time - rowsEnd) / NAMES);
			var now:Int = Math.floor(FLIPS * FlxEase.quadOut(at));
			if(now != step)
			{
				step = now;
				var lit:Int = (FLIPS - now + Std.int(Math.max(0, winner))) % 2; // the last flip is the winner's
				for (i => name in names) name.color = i == lit ? 0xFFFFD84A : 0xFF666666;
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.7);
			}
			if(at < 1) return;

			over = true;
			for (i => name in names)
			{
				name.color = winner < 0 || i == winner ? 0xFFFFD84A : 0xFF666666;
				if(winner < 0 || i == winner) pop(name);
			}
			verdict.visible = true;
			pop(verdict);
			FlxG.sound.play(Paths.sound('confirmMenu'));
			if(ClientPrefs.data.flashing) FlxG.camera.flash(0x80FFFFFF, 0.5);
		}
		if(time > rowsEnd + NAMES + 1.8) done = true;
	}

	function pop(text:FlxText)
	{
		FlxTween.cancelTweensOf(text.scale);
		text.scale.set(1.3, 1.3);
		FlxTween.tween(text.scale, {x: 1, y: 1}, 0.4, {ease: FlxEase.backOut});
	}

	override function destroy()
	{
		for (text in members) if(Std.isOfType(text, FlxText)) FlxTween.cancelTweensOf(cast(text, FlxText).scale);
		super.destroy();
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

// Multiplayer's results: a camera keeps only its side of the lightning bolt, cut down the bolt's middle so the bolt covers the cut
private class SideMask extends flixel.system.FlxAssets.FlxShader
{
	@:glFragmentSource('
		#pragma header
		uniform float side;
		uniform vec2 line;
		uniform vec4 at;
		uniform vec4 jog;
		uniform vec2 screen;

		void main()
		{
			vec2 uv = openfl_TextureCoordv;
			float t = (uv.y * screen.y + 20.0) / (screen.y + 40.0); // the bolt goes 20 past the top and bottom
			float x = mix(line.x, line.y, t);
			if(t < at.x) x += jog.x * t / at.x;
			else if(t < at.y) x += mix(jog.x, jog.y, (t - at.x) / (at.y - at.x));
			else if(t < at.z) x += mix(jog.y, jog.z, (t - at.y) / (at.z - at.y));
			else if(t < at.w) x += mix(jog.z, jog.w, (t - at.z) / (at.w - at.z));
			else x += jog.w * (1.0 - t) / (1.0 - at.w);
			if((uv.x * screen.x - x) * side > 0.0) gl_FragColor = vec4(0.0);
			else gl_FragColor = flixel_texture2D(bitmap, uv);
		}')
	public function new()
	{
		super();
	}
}
