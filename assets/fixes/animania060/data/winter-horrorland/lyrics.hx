// The song's words
import flixel.FlxG;
import flixel.text.FlxText;
import flixel.text.FlxTextBorderStyle;
import flixel.text.FlxTextFormat;
import haxe.Json;

var lines = []; // [from, to, text, [[first letter, last letter, color, size]]]
var next = 0;
var shown = null;
var text = null;

function onCreatePost()
{
	lines = Json.parse(Paths.getTextFromFile('data/winter-horrorland/lyrics.json'));
	text = new FlxText(0, 0, FlxG.width, '', 26);
	text.setFormat(Paths.font('vcr.ttf'), 26, 0xFFFFFFFF, 'center');
	text.setBorderStyle(FlxTextBorderStyle.OUTLINE, 0xFF000000, 2);
	text.scrollFactor.set();
	text.alpha = 0.8;
	text.cameras = [game.camHUD];
	text.visible = false;
	game.add(text);
}

function onUpdate(elapsed)
{
	if(shown != null && Conductor.songPosition >= shown[1])
	{
		shown = null;
		text.visible = false;
	}
	var line = null;
	while(next < lines.length && Conductor.songPosition >= lines[next][0]) line = lines[next++];
	if(line == null) return;

	shown = line;
	text.clearFormats();
	text.text = line[2];
	if(line[3] != null)
		for (part in line[3])
			text.addFormat(new FlxTextFormat(part[2] == null ? 0xFFFFFF : Std.parseInt('0x' + part[2]), part[3] == null ? 26 : part[3]), part[0], part[1]);
	text.y = ClientPrefs.data.downScroll ? 230 : 490 - text.height;
	text.visible = true;
}
