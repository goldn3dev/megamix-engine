package states;

import backend.ModRuntime;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText.FlxTextFormat;
import flixel.text.FlxText.FlxTextFormatMarkerPair;
import objects.HealthIcon;

// A big song row: icon, name and the mod it is from
class FreeplaySongCard extends FlxSpriteGroup
{
	public var bg:FlxSprite;
	public var index:Int = -1; // which song it shows
	var icon:HealthIcon;
	var title:FlxText;
	var from:FlxText;
	public var heading:FlxText; // over the card, if it's the first of a section
	public var star:FlxSprite;
	var h:Int;
	// the difficulty meter: green to red, with a mark where the song is
	static inline var METER_W:Int = 220;
	static inline var METER_H:Int = 18;
	var meterBar:FlxSprite;
	var marker:FlxSprite;
	var meterX:Float;
	public var charts:Array<{diff:String, path:String}> = []; // the song's, for the meter
	public var codename:Bool = false;
	public var bump:Float = 0;

	public function new(w:Int, h:Int)
	{
		super();
		this.h = h;
		bg = ModDownloaderState.box(w, h, 12, 0xD0000000, FlxColor.WHITE);
		add(bg);
		icon = new HealthIcon('bf');
		icon.autoAdjustOffset = false;
		add(icon);
		meterX = w - 108 - METER_W;
		title = ModDownloaderState.label(136, 24, meterX - 150, 32, FlxColor.WHITE);
		add(title);
		from = ModDownloaderState.label(138, 68, meterX - 150, 16, 0xFFBBBBBB);
		add(from);
		var frame:FlxSprite = ModDownloaderState.box(METER_W + 8, METER_H + 8, 6, 0xFF000000, 0xFF000000);
		frame.setPosition(meterX - 4, (h - METER_H) / 2 - 4);
		add(frame);
		meterBar = flixel.util.FlxGradient.createGradientFlxSprite(METER_W, METER_H, [0xFF2EE06A, 0xFFF2E33A, 0xFFFF8A2E, 0xFFFF2E4A], 1, 0);
		meterBar.setPosition(meterX, (h - METER_H) / 2);
		add(meterBar);
		marker = new FlxSprite().makeGraphic(6, METER_H + 18, FlxColor.WHITE);
		marker.y = (h - marker.height) / 2;
		add(marker);
		heading = ModDownloaderState.label(6, -33, w, 22, FlxColor.WHITE);
		add(heading);
		star = makeStar();
		star.setPosition(w - 78, (h - 52) / 2);
		add(star);
	}

	public static inline var GOLD:FlxColor = 0xFFFFD84A;
	static final VERIFIED_TAG = new FlxTextFormatMarkerPair(new FlxTextFormat(0xFF66FF66), '#');
	public static function makeStar():FlxSprite
	{
		var star:FlxSprite = new FlxSprite().makeGraphic(52, 52, FlxColor.TRANSPARENT, true);
		flixel.util.FlxSpriteUtil.drawPolygon(star, [for (i in 0...10) FlxPoint.get(26 + Math.sin(i * Math.PI / 5) * (i % 2 == 0 ? 24 : 10.5), 28 - Math.cos(i * Math.PI / 5) * (i % 2 == 0 ? 24 : 10.5))], FlxColor.WHITE, {thickness: 2, color: FlxColor.BLACK});
		star.antialiasing = true;
		return star;
	}

	public function show(song:String, character:String, folder:String, modName:String, codename:Bool, verified:Bool)
	{
		title.text = song;
		title.size = 32;
		while(title.textField.textWidth > title.fieldWidth - 4 && title.size > 14) title.size -= 2; // a long name gets smaller, not cut
		from.color = codename ? ModRuntime.CODENAME_COLOR : 0xFFBBBBBB;
		from.applyMarkup((codename ? '$modName - Codename Engine' : modName) + (verified ? '   #MULTIPLAYER VERIFIED#' : ''), [VERIFIED_TAG]);
		Mods.currentModDirectory = folder; // the icon comes from the song's mod
		@:privateAccess icon.char = ''; // two mods can have different icons under one name
		icon.changeIcon(character);
		icon.setGraphicSize(0, h - 8);
		icon.updateHitbox();
		icon.setPosition(x + 12, y + 4);
	}

	public function place(x:Float, y:Float)
		setPosition(x, y);

	/** Shows the rating of the picked difficulty, or of the hardest chart if none is picked; dim while it's being worked out **/
	public function showMeter(difficulty:String)
	{
		var rating:Null<Float> = null;
		var all:Bool = true;
		for (chart in charts)
		{
			var r:Null<Float> = backend.ChartRating.get(chart.path, codename);
			if(r == null) { all = false; continue; }
			if(difficulty != null && chart.diff == difficulty) { rating = r; all = true; break; }
			if(rating == null || r > rating) rating = r;
		}
		meterBar.alpha = rating != null && all ? 1 : 0.35;
		marker.visible = rating != null;
		if(rating != null) marker.x = x + meterX + Math.min(1, rating + bump) * METER_W - marker.width / 2;
	}

	public var starHovered:Bool = false;
	public function showStar(on:Bool, elapsed:Float)
	{
		star.color = on ? GOLD : (starHovered ? 0xFFBBBBBB : 0xFF555555);
		var size:Float = FlxMath.lerp(starHovered ? 1.15 : 1, star.scale.x, Math.exp(-elapsed * 10));
		star.scale.set(size, size);
	}

	public var hovered:Bool = false; // set by the mouse
	public function highlight(picked:Bool)
		bg.color = picked ? FlxColor.WHITE : (hovered ? 0xFF999999 : 0xFF555555);
}
