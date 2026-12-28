package states;

import backend.ModRuntime;
import flixel.group.FlxSpriteGroup;
import objects.HealthIcon;
import openfl.display.BitmapData;

typedef FreeplayModEntry = {folder:String, name:String, songs:Int, icon:String, ?iconFolder:String, ?codename:Bool};

// One mod in the left column: its pack.png (or its first song's icon), name and song count
class FreeplayModRow extends FlxSpriteGroup
{
	public var bg:FlxSprite;
	var picked:Bool = false;
	var countText:FlxText;
	var outdated:Bool = false; // the game now downloads another version of this mod
	var fixesMissing:Bool = false;

	public function new(entry:FreeplayModEntry)
	{
		super();
		bg = ModDownloaderState.box(320, 54, 8, 0xD0000000, FlxColor.WHITE);
		add(bg);
		var icon:FlxSprite = makeIcon(entry);
		icon.setPosition(7, 4);
		add(icon);
		var name:FlxText = ModDownloaderState.label(62, 8, 248, 18, FlxColor.WHITE);
		name.text = entry.name;
		add(name);
		countText = ModDownloaderState.label(62, 31, 248, 13, 0xFFBBBBBB);
		#if sys
		outdated = entry.folder != null && backend.MegaUpdater.modOutdated(entry.folder);
		fixesMissing = entry.folder != null && backend.MegaUpdater.fixesMissing(entry.folder);
		#end
		count(entry.songs);
		if(entry.codename)
		{
			countText.text += ' - Codename Engine';
			countText.color = ModRuntime.CODENAME_COLOR;
		}
		if(outdated || fixesMissing) countText.color = 0xFFFFA030;
		add(countText);
		highlight(false);
	}

	public function count(songs:Int)
	{
		countText.text = songs + (songs == 1 ? ' song' : ' songs');
		#if sys
		if(fixesMissing) countText.text = 'Fixes missing';
		else if(outdated) countText.text = 'Outdated: replace it in Mods';
		#end
	}

	static function makeIcon(entry:FreeplayModEntry):FlxSprite
	{
		if(entry.folder == FreeplayState.FAVORITES)
		{
			var star:FlxSprite = FreeplaySongCard.makeStar();
			star.color = FreeplaySongCard.GOLD;
			star.setGraphicSize(46, 46);
			star.updateHitbox();
			return star;
		}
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
				icon.setGraphicSize(46, 46);
				icon.updateHitbox();
				icon.antialiasing = ClientPrefs.data.antialiasing;
				return icon;
			}
		}
		#end
		Mods.currentModDirectory = entry.iconFolder == null ? '' : entry.iconFolder;
		var icon:HealthIcon = new HealthIcon(entry.icon);
		icon.autoAdjustOffset = false;
		icon.setGraphicSize(0, 46);
		icon.updateHitbox();
		return icon;
	}

	public function place(x:Float, y:Float)
		setPosition(x, y);

	public function highlight(on:Bool)
	{
		picked = on;
		bg.color = on ? FlxColor.WHITE : 0xFF555555;
	}

	public function hover(on:Bool)
		if(!picked) bg.color = on ? 0xFF999999 : 0xFF555555;
}
