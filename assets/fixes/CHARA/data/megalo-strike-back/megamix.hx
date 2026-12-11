import backend.Lan;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.util.FlxTimer;
import states.ResultsState;
import substates.GameOverSubstate;

// The song's textboxes, drawn from text.txt (which says how it's written) in place of the mod's, which are pictures of text.
// steps: when each part of it starts typing; end: when the box goes; mod: the mod's own, hidden
var BOXES = [
	{id: 1, steps: [1], end: 48, mod: ['deathBox1', 'deathBox2', 'deathBox3', 'deathBox4', 'deathBox5', 'deathBox6', 'deathBox7', 'deathBox8', 'deathBox9', 'deathBoxMax', 'textBoxWin']},
	{id: 2, steps: [400, 407], end: 416, mod: ['textbox1']},
	{id: 3, steps: [1312, 1324, 1340], end: 1356, mod: ['textbox2']},
	{id: 4, steps: [1520], end: 1548, mod: ['textbox3']},
	{id: 5, steps: [1872, 1904], end: 1936, mod: ['textbox4']},
	{id: 6, steps: [2064, 2082], end: 2128, mod: ['textbox5']},
	{id: 7, steps: [2160], end: 2184, mod: ['textbox6']}
];
var GAME_OVER = [8, 9, 10, 11, 12];
var COLORS = ['white' => 0xFFFFFFFF, 'red' => 0xFFFF0000, 'purple' => 0xFFD535D9, 'yellow' => 0xFFFFFF00, 'blue' => 0xFF42FCFF, 'green' => 0xFF00C000, 'orange' => 0xFFFCA600];

var texts = [for (i in 0...20) ''];
var box = null; // the one on screen
var sprites = [];
var pieces = [];
var typed = 0;
var total = 0;
var speed = 0;
var shown = []; // the numbers of those that were

function onCreate()
{
	var file = Paths.getTextFromFile('data/megalo-strike-back/text.txt');
	if (file == null) return;
	var id = 0;
	for (written in file.split('\n'))
	{
		var line = StringTools.trim(written);
		var number = Std.parseInt(line.split('.')[0]);
		if (line.substr(0, 3) == 'BF:') texts[id] = StringTools.trim(line.substr(3));
		else if (line.substr(0, 6) == 'CHARA:')
		{
			var theirs = StringTools.trim(line.substr(6));
			if (game.opponentPlay && theirs.length > 0) texts[id] = theirs;
		}
		else if (number != null) id = number;
	}
	GAME_OVER = [for (id in GAME_OVER) if (texts[id] != '') id];
	if (game.opponentPlay) BOXES[1].end = 440; // theirs is longer

	// multiplayer: one of the game over's on the results when Boyfriend loses, the same for both players
	var lines = [];
	for (id in GAME_OVER)
	{
		var plain = '';
		for (bit in texts[id].split('[')) plain += bit.substr(bit.indexOf(']') + 1);
		lines.push(StringTools.trim(plain));
	}
	if (lines.length > 0) lines = [lines[Lan.seq % lines.length]];
	ResultsState.bfLost = {song: PlayState.SONG.song, font: Paths.font('DTM-Mono.ttf'), color: 0xFFFF0000, lines: lines};
}

function onUpdatePost(elapsed)
{
	if (game.isDead) return lost(elapsed);
	if (box != null && game.curStep >= box.end)
	{
		for (sprite in sprites) game.remove(sprite);
		box = null;
	}
	for (next in BOXES)
	{
		if (game.curStep < next.steps[0] || game.curStep >= next.end) continue;
		var due = next.id != 3; // the mod shows that one only if your health is good
		for (tag in next.mod)
		{
			var theirs = game.getLuaObject(tag);
			if (theirs == null) continue;
			if (theirs.alpha > 0) due = true;
			theirs.visible = false;
		}
		if (!due || shown.indexOf(next.id) >= 0 || texts[next.id] == '') continue;
		shown.push(next.id);
		box = next;
		sprites = [];
		var y = ClientPrefs.data.downScroll ? 30 : 450;
		addTo(game, new FlxSprite(43, y + 3).makeGraphic(867, 228, 0xFFFFFFFF));
		addTo(game, new FlxSprite(52, y + 12).makeGraphic(849, 210, 0xFF000000));
		layOut(game, texts[next.id], 88, y + 36, 33, true);
		var seconds = (next.end - next.steps[0]) * Conductor.stepCrochet / 1000 / game.playbackRate;
		speed = Math.max(30, total / seconds / 0.6);
	}
	if (box == null) return;
	var part = -1;
	for (step in box.steps) if (game.curStep >= step) part++;
	typeOut(elapsed, part >= box.steps.length - 1 ? 99 : part);
}

// the game over screen's
function lost(elapsed)
{
	var theirs = game.getLuaObject('goText');
	if (theirs == null) return;
	theirs.visible = false;
	if (shown.indexOf(0) < 0 && GAME_OVER.length > 0)
	{
		shown.push(0);
		layOut(GameOverSubstate.instance, texts[GAME_OVER[FlxG.random.int(0, GAME_OVER.length - 1)]], 249, 486, 20, false);
		speed = 12;
	}
	typeOut(elapsed, 99);
}

// Pieces of rows, each in one color
function layOut(place, text, x, y, wide, bullets)
{
	var letters = [];
	var color = 0xFFFFFFFF;
	var part = 0;
	var first = true; // of a new line
	var i = 0;
	while (i < text.length)
	{
		var c = text.charAt(i);
		var close = c == '[' ? text.indexOf(']', i) : -1;
		if (close > 0)
		{
			var named = COLORS.get(text.substring(i + 1, close).toLowerCase());
			if (named != null) color = named;
			i = close;
		}
		else if (c == '/' || c == '|')
		{
			part++;
			if (c == '/') first = true;
		}
		else if (c != ' ' || (!first && letters[letters.length - 1].c != ' '))
		{
			letters.push({c: c, color: color, part: part, first: first});
			first = false;
		}
		i++;
	}

	pieces = [];
	typed = 0;
	total = letters.length;
	var row = -1;
	var col = 0;
	for (i in 0...letters.length)
	{
		var letter = letters[i];
		var word = 0; // how long the word it starts is
		if (letter.c != ' ' && (letter.first || letters[i - 1].c == ' '))
			while (i + word < letters.length && letters[i + word].c != ' ' && (word == 0 || !letters[i + word].first)) word++;
		var said = letter.c;
		var at = -1;
		if (letter.first) { row++; at = 0; if (bullets) said = '* ' + said; }
		else if (word > 0 && col + word > wide) { row++; at = bullets ? 2 : 0; }
		if (at >= 0) col = at;
		var last = pieces.length > 0 ? pieces[pieces.length - 1] : null;
		if (at < 0 && last.color == letter.color && last.part == letter.part) { last.text += said; last.letters++; }
		else
		{
			var sprite = new FlxText(x + col * 24, y + row * 54, 0, '', 40);
			sprite.setFormat(Paths.font('DTM-Mono.ttf'), 40, letter.color);
			sprite.antialiasing = false;
			pieces.push({text: said, letters: 1, color: letter.color, part: letter.part, sprite: sprite});
			addTo(place, sprite);
		}
		col += said.length;
	}
}

function typeOut(elapsed, part)
{
	typed += elapsed * speed * game.playbackRate;
	var left = 0;
	for (piece in pieces)
	{
		if (piece.part > part) { typed = Math.min(typed, left); break; }
		var many = Math.floor(Math.min(piece.letters, typed - left));
		left += piece.letters;
		if (many <= 0) continue;
		var said = piece.text.substr(0, many + piece.text.length - piece.letters); // a bullet comes with its first letter
		if (piece.sprite.text != said) piece.sprite.text = said;
	}
}

function addTo(place, sprite)
{
	sprite.scrollFactor.set();
	sprite.cameras = [game.camOther];
	place.add(sprite);
	sprites.push(sprite);
}

// The end's window moves left and right: the mod's does so only with a setting of its own game
var SWAY = [-300, 200, -100, 50, -25, 0];
var home = null;
var off = 0;

function onStepHit()
{
	if (game.curStep < 2693 || home != null) return;
	var window = FlxG.stage.window;
	home = {x: window.x, y: window.y, game: FlxG.game.x, whole: FlxG.fullscreen};
	sway(0);
}

function sway(i)
{
	FlxTween.num(off, SWAY[i], 0.1, {ease: i == 0 ? FlxEase.quadOut : FlxEase.quadInOut}, moveTo);
	if (i + 1 < SWAY.length) new FlxTimer().start(0.2, function(_) sway(i + 1));
}

function moveTo(x)
{
	off = x;
	if (home.whole) FlxG.game.x = home.game + x; // a full screen can't move: its picture does
	else FlxG.stage.window.move(Std.int(home.x + x), home.y);
}

function onDestroy()
	if (home != null && off != 0) moveTo(0);
