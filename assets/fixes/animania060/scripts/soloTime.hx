// "It's solo time!": game.triggerEvent('SoloTime', suffix), '' or '-xmas'

var FASTER = 0.5;

// Loading it mid-song would stutter
function onCreatePost()
{
	var suffix = game.songName == 'bopeebo' ? '' : (['cocoa', 'eggnog'].contains(game.songName) ? '-xmas' : null);
	if (suffix == null) return;
	Paths.image('ui/times/solo_time' + suffix);
	Paths.sound('gameplay/solo_time/solotime' + suffix);
}

function onEvent(name, suffix, value2, time)
{
	if (name != 'SoloTime') return;
	if (suffix == null) suffix = '';
	FlxG.sound.play(Paths.sound('gameplay/solo_time/solotime' + suffix));

	slantedLine(100, 140, 300);
	slantedLine(350, 60, 650);
	slantedLine(560, 15, 950);
	blackBar(-FlxG.height / 4, -FlxG.height / 6);
	blackBar(FlxG.height, FlxG.height - FlxG.height / 8);

	var text = new FlxSprite();
	text.frames = Paths.getSparrowAtlas('ui/times/solo_time' + suffix);
	text.animation.addByPrefix('anim', 'solo_time', 24 / FASTER, false);
	text.animation.onFinish.add(function(_) FlxTween.tween(text, {alpha: 0}, 0.5, {onComplete: function(_) drop(text)}));
	text.animation.play('anim', true);
	text.scale.set(0.75, 0.75);
	text.y = (FlxG.height - text.height) / 2;
	text.x = -120;
	text.angle = FlxG.random.float(-2, 2);
	text.antialiasing = ClientPrefs.data.antialiasing;
	FlxTween.tween(text, {x: text.x + 20, angle: 0}, FASTER, {ease: FlxEase.cubeOut});
	put(text);
}

function put(spr)
{
	spr.cameras = [game.camHUD];
	spr.scrollFactor.set();
	game.insert(game.members.indexOf(game.uiGroup), spr);
}

function drop(spr)
{
	game.remove(spr, true);
	spr.destroy();
}

function blackBar(from, to)
{
	var bar = new FlxSprite(0, from);
	bar.makeGraphic(FlxG.width, Std.int(FlxG.height / 4), FlxColor.BLACK);
	put(bar);

	var time = 10 / 24 * FASTER;
	FlxTween.tween(bar, {y: to}, time, {startDelay: 4 / 24 * FASTER, ease: FlxEase.quadOut, onComplete: function(_) {
		FlxTween.tween(bar, {y: from}, time, {startDelay: 30 / 24 * FASTER, ease: FlxEase.quadOut, onComplete: function(_) drop(bar)});
	}});
}

function slantedLine(x, width, moveEnd)
{
	var line = new FlxSprite(x, -100);
	line.makeGraphic(1, Std.int(FlxG.height * 1.75), FlxColor.BLACK);
	line.angle = -20;
	line.scale.x = 0.001;
	line.updateHitbox();
	put(line);

	var out = 38 / 24 * FASTER + 0.25;
	FlxTween.tween(line.scale, {x: width}, 9 / 24 * FASTER, {startDelay: 0.25, ease: FlxEase.quadOut});
	FlxTween.tween(line, {x: x + 180}, 10 / 24 * FASTER, {startDelay: 0.25, ease: FlxEase.quadOut});
	FlxTween.tween(line.scale, {x: 0}, 9 / 24 * FASTER, {startDelay: out, ease: FlxEase.quadOut});
	FlxTween.tween(line, {x: x + moveEnd}, 10 / 24 * FASTER, {startDelay: out, ease: FlxEase.quadOut, onComplete: function(_) drop(line)});
}
