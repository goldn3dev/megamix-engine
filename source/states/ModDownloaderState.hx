package states;

#if sys
import backend.MegaUpdater;
import flixel.group.FlxSpriteGroup;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxSpriteUtil;
import openfl.display.BitmapData;

// A store-style grid of the pack's mods from GitHub; each card has its own download button.
// Opens by itself on a fresh install (firstBoot).
class ModDownloaderState extends MusicBeatState
{
	static inline var COLS:Int = 4;
	static inline var CARD_W:Int = 272;
	static inline var CARD_H:Int = 250;
	static inline var GAP:Int = 24;
	static inline var LEFT:Int = 60;
	static inline var TOP:Int = 150; // where the grid starts
	static inline var BOTTOM:Int = 676; // where the footer starts
	static inline var FONT:String = '_sans'; // the system's sans-serif font (Arial on Windows)

	var firstBoot:Bool;
	var catalog:Dynamic;
	var cards:Array<ModCard> = [];
	var grid:FlxSpriteGroup;
	var cur:Int = 0;
	var scroll:Float = 0;
	var scrollTarget:Float = 0;

	var queue:Array<ModCard> = [];
	var busy:Bool = false;
	var installedCount:Int = 0;
	var warned:Bool = false; // the out-of-date warning shows once
	var leaving:Bool = false;
	var loadFailed:Bool = false;

	var subtitle:FlxText;
	var warning:FlxText;
	var status:FlxText;
	var hint:FlxText;
	var message:FlxText; // loading and error text in the middle of the screen
	var dialog:FlxSpriteGroup;
	var dialogYes:FlxSprite;
	var dialogNo:FlxSprite;
	var pending:ModCard; // the card waiting on the warning

	public function new(firstBoot:Bool = false)
	{
		super();
		this.firstBoot = firstBoot;
	}

	public static function label(x:Float, y:Float, width:Float, size:Int, color:FlxColor = 0xFFFFFFFF, bold:Bool = false):FlxText
	{
		var t:FlxText = new FlxText(x, y, width, '', size);
		t.setFormat(FONT, size, color, LEFT);
		t.bold = bold;
		t.wordWrap = false;
		t.antialiasing = true;
		return t;
	}

	public static function box(w:Int, h:Int, radius:Int, color:FlxColor, ?line:FlxColor):FlxSprite
	{
		var s:FlxSprite = new FlxSprite().makeGraphic(w, h, FlxColor.TRANSPARENT, true);
		FlxSpriteUtil.drawRoundRect(s, 1, 1, w - 2, h - 2, radius, radius, color, line == null ? null : {thickness: 2, color: line});
		s.antialiasing = true;
		return s;
	}

	override function create()
	{
		FlxG.mouse.visible = true;
		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF0E131D));

		grid = new FlxSpriteGroup();
		add(grid);

		// header and footer sit over the grid, so cards scroll under them
		add(new FlxSprite().makeGraphic(FlxG.width, TOP - 10, 0xFF0E131D));
		add(new FlxSprite(0, BOTTOM).makeGraphic(FlxG.width, FlxG.height - BOTTOM, 0xFF0E131D));
		add(new FlxSprite(0, TOP - 11).makeGraphic(FlxG.width, 1, 0xFF232C3D));
		add(new FlxSprite(0, BOTTOM).makeGraphic(FlxG.width, 1, 0xFF232C3D));

		var title:FlxText = label(LEFT, 26, 800, 34, FlxColor.WHITE, true);
		title.text = 'Mod Downloader';
		add(title);
		subtitle = label(LEFT, 72, FlxG.width - LEFT * 2, 16, 0xFFA9B3C6);
		subtitle.text = firstBoot ? 'Welcome! The game comes without mods: pick the ones you want. You can get more any time from Download Mods on the main menu.'
			: 'Download any mod with its button. Every download comes with all of the pack\'s fixes.';
		add(subtitle);
		warning = label(LEFT, 100, FlxG.width - LEFT * 2, 15, 0xFFFFC857, true);
		add(warning);

		status = label(LEFT, BOTTOM + 12, 700, 15, FlxColor.WHITE);
		add(status);
		hint = label(FlxG.width - LEFT - 800, BOTTOM + 12, 800, 15, 0xFF8691A6);
		hint.alignment = RIGHT;
		add(hint);
		message = label(0, 330, FlxG.width, 20, FlxColor.WHITE);
		message.alignment = CENTER;
		message.wordWrap = true;
		add(message);

		load();
		super.create();
	}

	function load()
	{
		message.text = 'Loading the mod list...';
		hint.text = 'ESCAPE: ' + (firstBoot ? 'skip for now' : 'back');
		MegaUpdater.fetchCatalog(function(data:Dynamic, error:String)
		{
			if(leaving) return;
			if(error != null)
			{
				message.text = '$error\n\nPress ENTER or click to try again, or ESCAPE to go back.';
				loadFailed = true;
				return;
			}
			message.text = '';
			catalog = data;
			var have:String = MegaUpdater.installed();
			if(have != catalog.game)
				warning.text = 'Your game is not up to date (${have == '' ? 'unknown version' : have}; these mods are made for ${catalog.game}). Mods will probably not work until you update.';
			var mods:Array<Dynamic> = catalog.mods;
			for (i => mod in mods)
			{
				var card:ModCard = new ModCard(mod, LEFT + (i % COLS) * (CARD_W + GAP), TOP + Std.int(i / COLS) * (CARD_H + GAP));
				cards.push(card);
				grid.add(card);
				if(mod.cover != null)
					MegaUpdater.fetch('${MegaUpdater.MODS_URL}/${mod.cover}', _ -> {}, function(bytes, error)
					{
						if(leaving || bytes == null) return;
						try card.setCover(BitmapData.fromBytes(bytes)) catch(e:Dynamic) {}
					});
			}
			refreshHint();
			select(0);
		});
	}

	function refreshHint()
	{
		hint.text = busy ? 'Please keep this screen open while mods download.'
			: 'Click a download button or press ENTER   ARROWS / WHEEL: move   ESCAPE: ' + (firstBoot ? 'skip for now' : 'back');
	}

	function select(i:Int)
	{
		if(cards.length == 0) return;
		cur = Std.int(FlxMath.bound(i, 0, cards.length - 1));
		for (j => card in cards) card.highlight(j == cur);
	}

	function maxScroll():Float
	{
		var rows:Int = Math.ceil(cards.length / COLS);
		return Math.max(0, rows * (CARD_H + GAP) - GAP - (BOTTOM - TOP) + 20);
	}

	// keeps the selected card on screen after a keyboard move
	function reveal()
	{
		var top:Float = Std.int(cur / COLS) * (CARD_H + GAP);
		if(top < scrollTarget) scrollTarget = top;
		if(top + CARD_H > scrollTarget + (BOTTOM - TOP) - 20) scrollTarget = top + CARD_H - (BOTTOM - TOP) + 20;
		scrollTarget = FlxMath.bound(scrollTarget, 0, maxScroll());
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(leaving) return;

		if(dialog != null)
		{
			var yes:Bool = controls.ACCEPT || (FlxG.mouse.justPressed && FlxG.mouse.overlaps(dialogYes));
			var no:Bool = controls.BACK || (FlxG.mouse.justPressed && FlxG.mouse.overlaps(dialogNo));
			if(yes || no) closeDialog(yes);
			return;
		}

		if(catalog == null)
		{
			if(loadFailed && (controls.ACCEPT || FlxG.mouse.justPressed)) MusicBeatState.resetState();
			else if(controls.BACK) leave();
			return;
		}

		if(FlxG.mouse.wheel != 0) scrollTarget = FlxMath.bound(scrollTarget - FlxG.mouse.wheel * 90, 0, maxScroll());
		scroll = FlxMath.lerp(scrollTarget, scroll, Math.exp(-elapsed * 14));
		grid.y = -scroll;

		var move:Int = (controls.UI_RIGHT_P ? 1 : 0) - (controls.UI_LEFT_P ? 1 : 0) + (controls.UI_DOWN_P ? COLS : 0) - (controls.UI_UP_P ? COLS : 0);
		if(move != 0 && cards.length > 0)
		{
			select(cur + move);
			reveal();
			FlxG.sound.play(Paths.sound('scrollMenu'));
		}

		// the mouse only counts inside the grid area, not over the header or footer
		var inGrid:Bool = FlxG.mouse.y > TOP - 10 && FlxG.mouse.y < BOTTOM;
		if(FlxG.mouse.justMoved && inGrid)
			for (i => card in cards) if(i != cur && FlxG.mouse.overlaps(card.bg)) select(i);
		for (card in cards) card.hoverButton(inGrid && FlxG.mouse.overlaps(card.button));

		if(controls.ACCEPT && cards.length > 0) request(cards[cur]);
		else if(FlxG.mouse.justPressed && inGrid)
		{
			for (card in cards) if(card.button.visible && FlxG.mouse.overlaps(card.button)) request(card);
		}
		else if(controls.BACK)
		{
			if(busy) status.text = 'Mods are still downloading: please wait for them to finish.';
			else leave();
		}
	}

	function request(card:ModCard)
	{
		if(!card.canDownload()) return;
		if(!warned && MegaUpdater.installed() != catalog.game)
		{
			pending = card;
			openDialog();
			return;
		}
		enqueue(card);
	}

	function enqueue(card:ModCard)
	{
		FlxG.sound.play(Paths.sound('confirmMenu'));
		card.setState(QUEUED);
		queue.push(card);
		if(!busy) next();
	}

	function next()
	{
		if(queue.length == 0)
		{
			busy = false;
			status.text = installedCount > 0 ? 'Done! ${installedCount == 1 ? '1 mod' : '$installedCount mods'} installed. They are on the mods list now.' : '';
			refreshHint();
			return;
		}
		busy = true;
		refreshHint();
		var card:ModCard = queue.shift();
		var left:Int = queue.length;
		card.setState(DOWNLOADING);
		MegaUpdater.downloadMod(card.mod,
			function(p:Float)
			{
				if(leaving) return;
				card.progress(p);
				status.text = 'Downloading ${card.mod.title}... ${Math.floor(p * 100)}%' + (left > 0 ? '   ($left more waiting)' : '');
			},
			function(error:String)
			{
				if(leaving) return;
				if(error != null)
				{
					card.setState(FAILED);
					FlxG.sound.play(Paths.sound('cancelMenu'));
					status.text = '${card.mod.title} could not be installed: $error';
				}
				else
				{
					card.setState(INSTALLED);
					installedCount++;
					Mods.updatedOnState = false; // new folders get added to the mod list
				}
				next();
			});
	}

	function openDialog()
	{
		dialog = new FlxSpriteGroup();
		dialog.add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xB0000000));
		var panel:FlxSprite = box(640, 250, 18, 0xFF182030, 0xFF3A4660);
		panel.screenCenter();
		dialog.add(panel);
		var head:FlxText = label(panel.x + 30, panel.y + 24, 580, 22, 0xFFFFC857, true);
		head.text = 'Your game is not up to date';
		dialog.add(head);
		var body:FlxText = label(panel.x + 30, panel.y + 62, 580, 16, 0xFFD6DCE8);
		body.wordWrap = true;
		body.text = 'You have ${MegaUpdater.installed() == '' ? 'an unknown version' : MegaUpdater.installed()}, and these mods are made for ${catalog.game}. '
			+ 'They will probably not work until you update, because the fixes they need are in the update.\n\nRestart the game and accept the update when it asks, then come back here.';
		dialog.add(body);
		dialogNo = button(panel.x + 330, panel.y + 186, 'Go back', 0xFF2A3447);
		dialogYes = button(panel.x + 480, panel.y + 186, 'Download anyway', 0xFF6D5DE8);
		add(dialog);
	}

	function button(x:Float, y:Float, text:String, color:FlxColor):FlxSprite
	{
		var b:FlxSprite = box(140, 40, 10, color);
		b.setPosition(x, y);
		dialog.add(b);
		var t:FlxText = label(x, y + 10, 140, 15, FlxColor.WHITE, true);
		t.alignment = CENTER;
		t.text = text;
		dialog.add(t);
		return b;
	}

	function closeDialog(yes:Bool)
	{
		remove(dialog, true);
		dialog.destroy();
		dialog = null;
		if(yes)
		{
			warned = true;
			enqueue(pending);
		}
		else FlxG.sound.play(Paths.sound('cancelMenu'));
		pending = null;
	}

	function leave()
	{
		leaving = true;
		FlxG.save.data.megaModsPicked = true;
		FlxG.save.flush();
		FlxG.sound.play(Paths.sound('cancelMenu'));
		FlxG.mouse.visible = false;
		MusicBeatState.switchState(new MainMenuState());
	}
}

enum CardState
{
	AVAILABLE;
	QUEUED;
	DOWNLOADING;
	INSTALLED;
	FAILED;
}

class ModCard extends FlxSpriteGroup
{
	static inline var W:Int = 272;
	static inline var H:Int = 250;
	static inline var PAD:Int = 10;
	static inline var COVER_W:Int = W - PAD * 2;
	static inline var COVER_H:Int = 141; // 16:9

	public var mod:Dynamic;
	public var bg:FlxSprite;
	public var button:FlxSprite;
	var cover:FlxSprite;
	var badge:FlxSprite;
	var badgeText:FlxText;
	var info:FlxText;
	var barBack:FlxSprite;
	var bar:FlxSprite;
	var state:CardState = AVAILABLE;

	public function new(mod:Dynamic, x:Float, y:Float)
	{
		super(x, y);
		this.mod = mod;

		bg = ModDownloaderState.box(W, H, 16, FlxColor.WHITE);
		add(bg);
		cover = new FlxSprite(PAD, PAD).makeGraphic(COVER_W, COVER_H, 0xFF1C2433);
		add(cover);

		var title:FlxText = ModDownloaderState.label(PAD + 4, COVER_H + PAD + 10, W - PAD * 2 - 8, 18, FlxColor.WHITE, true);
		title.text = mod.title;
		add(title);
		var by:FlxText = ModDownloaderState.label(PAD + 4, COVER_H + PAD + 36, W - PAD * 2 - 8, 14, 0xFF8F9AB0);
		by.text = mod.by == null || mod.by == '' ? '' : 'By ${mod.by}';
		add(by);
		info = ModDownloaderState.label(PAD + 4, H - 38, W - 90, 14, 0xFFB8C1D3);
		add(info);

		button = new FlxSprite(W - PAD - 46, H - PAD - 46).makeGraphic(46, 46, FlxColor.TRANSPARENT, true);
		FlxSpriteUtil.drawRoundRect(button, 1, 1, 44, 44, 12, 12, 0xFF222B3C, {thickness: 2, color: 0xFF56627A});
		var line = {thickness: 2.5, color: FlxColor.WHITE};
		FlxSpriteUtil.drawLine(button, 23, 13, 23, 27, line);
		FlxSpriteUtil.drawPolygon(button, [FlxPoint.get(16, 23), FlxPoint.get(30, 23), FlxPoint.get(23, 31)], FlxColor.WHITE);
		FlxSpriteUtil.drawLine(button, 14, 34, 32, 34, line);
		button.antialiasing = true;
		add(button);

		badge = ModDownloaderState.box(92, 28, 14, 0xFF6D5DE8);
		badge.setPosition(PAD + COVER_W - 100, PAD + COVER_H - 36);
		add(badge);
		badgeText = ModDownloaderState.label(badge.x - x, badge.y - y + 6, 92, 13, FlxColor.WHITE, true);
		badgeText.alignment = CENTER;
		badgeText.text = 'Installed';
		add(badgeText);

		barBack = new FlxSprite(PAD + 4, H - 16).makeGraphic(W - 90, 6, 0xFF2A3346);
		add(barBack);
		bar = new FlxSprite(PAD + 4, H - 16).makeGraphic(W - 90, 6, 0xFF7C6CF0);
		bar.origin.set(0, 0);
		add(bar);

		setState(MegaUpdater.modInstalled(mod.folder) ? INSTALLED : AVAILABLE);
		highlight(false);
	}

	public function setCover(bitmap:BitmapData)
	{
		cover.loadGraphic(FlxGraphic.fromBitmapData(bitmap));
		cover.setGraphicSize(COVER_W, COVER_H);
		cover.updateHitbox();
		cover.antialiasing = true;
		cover.setPosition(x + PAD, y + PAD);
	}

	public function canDownload():Bool
		return state == AVAILABLE || state == FAILED;

	public function highlight(on:Bool)
		bg.color = on ? 0xFF243049 : 0xFF161D2A;

	public function hoverButton(on:Bool)
		button.color = on && canDownload() ? 0xFFB9AEFF : FlxColor.WHITE;

	public function progress(p:Float)
		bar.scale.x = FlxMath.bound(p, 0, 1);

	public function setState(s:CardState)
	{
		state = s;
		var installed:Bool = s == INSTALLED;
		badge.visible = badgeText.visible = installed;
		button.visible = canDownload();
		barBack.visible = bar.visible = s == DOWNLOADING || s == QUEUED;
		progress(0);
		var size:String = gb(mod.download);
		info.text = switch(s)
		{
			case AVAILABLE: size;
			case QUEUED: 'Waiting...';
			case DOWNLOADING: 'Downloading...';
			case INSTALLED: size; // the badge on the cover says installed
			case FAILED: 'Failed - click to try again';
		}
	}

	static function gb(bytes:Float):String
		return bytes >= 1e9 ? '${Math.round(bytes / 1e7) / 100} GB' : '${Math.max(1, Math.round(bytes / 1e6))} MB';
}
#end
