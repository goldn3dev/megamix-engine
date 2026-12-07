package states;

import backend.WeekData;
import objects.HealthIcon;
import openfl.display.BitmapData;

// First page of Freeplay: one entry per mod, each opening FreeplayState with only that mod's songs
class FreeplayModsState extends MusicBeatState
{
	static var curSelected:Int = 0;

	var entries:Array<FreeplayModEntry> = [];
	var texts:Array<Alphabet> = [];
	var icons:Array<FlxSprite> = [];
	var countText:FlxText;
	var lerpSelected:Float = 0;
	var holdTime:Float = 0;
	var leaving:Bool = false;

	override function create()
	{
		persistentUpdate = true;
		PlayState.isStoryMode = false;
		Mods.loadTopMod();
		WeekData.reloadWeekFiles(false);

		var total:Int = 0;
		for (key in WeekData.weeksList)
		{
			var week:WeekData = WeekData.weeksLoaded.get(key);
			if(week.songs == null || week.songs.length < 1) continue;

			var entry:FreeplayModEntry = Lambda.find(entries, e -> e.folder == Mods.root(week.folder));
			if(entry == null)
			{
				entry = {folder: Mods.root(week.folder), name: Mods.displayName(week.folder), songs: 0, icon: week.songs[0][1]};
				entries.push(entry);
			}
			entry.songs += week.songs.length;
			total += week.songs.length;
		}
		entries.sort((a, b) -> Reflect.compare(a.name.toLowerCase(), b.name.toLowerCase()));
		entries.unshift({folder: null, name: 'All Songs', songs: total, icon: 'bf'});

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.color = 0xFF9271FD;
		bg.screenCenter();
		add(bg);

		for (entry in entries)
		{
			Mods.currentModDirectory = ''; // a mod's own font may lack letters
			var text:Alphabet = new Alphabet(90, 320, entry.name, true);
			text.scaleX = Math.min(1, 880 / text.width);
			texts.push(text);
			add(text);

			var icon:FlxSprite = makeIcon(entry);
			icons.push(icon);
			add(icon);
		}
		Mods.loadTopMod();

		countText = new FlxText(0, FlxG.height - 34, FlxG.width, '', 20);
		countText.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(countText);

		if(curSelected >= entries.length) curSelected = 0;
		lerpSelected = curSelected;
		changeSelection(0);
		updatePositions(0);
		super.create();
	}

	function makeIcon(entry:FreeplayModEntry):FlxSprite
	{
		#if MODS_ALLOWED
		var file:String = Paths.mods('${entry.folder}/pack.png');
		if(entry.folder != null && entry.folder.length > 0 && FileSystem.exists(file))
		{
			var bmp:BitmapData = BitmapData.fromFile(file);
			if(bmp != null)
			{
				// pack.png may be a strip of animated frames, so only the first square is shown
				var size:Int = Std.int(Math.min(bmp.width, bmp.height));
				var icon:FlxSprite = new FlxSprite().loadGraphic(Paths.cacheBitmap(file, bmp), true, size, size);
				icon.setGraphicSize(120, 120);
				icon.updateHitbox();
				icon.antialiasing = ClientPrefs.data.antialiasing;
				return icon;
			}
		}
		#end
		Mods.currentModDirectory = entry.folder == null ? '' : entry.folder;
		return new HealthIcon(entry.icon);
	}

	override function update(elapsed:Float)
	{
		if(FlxG.sound.music != null && FlxG.sound.music.volume < 0.7)
			FlxG.sound.music.volume += 0.5 * elapsed;

		if(!leaving)
		{
			var mult:Int = FlxG.keys.pressed.SHIFT ? 3 : 1;
			if(controls.UI_UP_P || controls.UI_DOWN_P)
			{
				holdTime = 0;
				changeSelection(controls.UI_UP_P ? -mult : mult);
			}
			else if(controls.UI_UP || controls.UI_DOWN)
			{
				var last:Int = Math.floor((holdTime - 0.5) * 10);
				holdTime += elapsed;
				var now:Int = Math.floor((holdTime - 0.5) * 10);
				if(holdTime > 0.5 && now > last) changeSelection((now - last) * (controls.UI_UP ? -mult : mult));
			}
			if(FlxG.mouse.wheel != 0) changeSelection(-mult * FlxG.mouse.wheel);

			if(controls.BACK)
			{
				leaving = true;
				FlxG.sound.play(Paths.sound('cancelMenu'));
				MusicBeatState.switchState(new MainMenuState());
			}
			else if(controls.ACCEPT)
			{
				leaving = true;
				FlxG.sound.play(Paths.sound('confirmMenu'), 0.6);
				FreeplayState.category = entries[curSelected].folder;
				MusicBeatState.switchState(new FreeplayState());
			}
		}
		updatePositions(elapsed);
		super.update(elapsed);
	}

	function changeSelection(change:Int)
	{
		curSelected = FlxMath.wrap(curSelected + change, 0, entries.length - 1);
		if(change != 0) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		for (i => text in texts)
			text.alpha = icons[i].alpha = (i == curSelected) ? 1 : 0.6;

		var songs:Int = entries[curSelected].songs;
		countText.text = songs + (songs == 1 ? ' song' : ' songs') + '   -   To add a mod, drag its folder or a whole FNF game folder onto this window';
	}

	function updatePositions(elapsed:Float)
	{
		lerpSelected = FlxMath.lerp(curSelected, lerpSelected, Math.exp(-elapsed * 9.6));
		for (i => text in texts)
		{
			var icon:FlxSprite = icons[i];
			var dist:Float = i - lerpSelected;
			text.visible = icon.visible = Math.abs(dist) < 4;
			if(!text.visible) continue;

			text.x = 90 + dist * 20;
			text.y = 320 + dist * 156;
			icon.setPosition(text.x + text.width + 12, text.y - 30);
		}
	}
}

typedef FreeplayModEntry = {folder:String, name:String, songs:Int, icon:String};
