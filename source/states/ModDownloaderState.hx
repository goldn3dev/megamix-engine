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
	static inline var BAR:FlxColor = 0xFF15102A; // header and footer: FNF menus put black bars over the art

	// Not ours to host, so they come from GameBanana: these exact files are the tested ones, with the mod's folder at the top of the zip
	static final GAMEBANANA:Array<Dynamic> = [
		{folder: 'Erect Mode', title: 'Erect Remixes', by: "Funkin' Crew, Ledonic", download: 160348691, into: 'mods/', parts: ['https://gamebanana.com/dl/1786340'], cover: 'https://images.gamebanana.com/img/ss/mods/530-90_6a81d73760ef3.jpg'},
		{folder: 'Pico Mix', title: 'Pico Mixes', by: "Funkin' Crew, Ledonic", download: 157314932, into: 'mods/', parts: ['https://gamebanana.com/dl/1786381'], cover: 'https://images.gamebanana.com/img/ss/mods/530-90_6a81d771701f2.jpg'}
	];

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

	public static function label(x:Float, y:Float, width:Float, size:Int, color:FlxColor = 0xFFFFFFFF):FlxText
	{
		var t:FlxText = new FlxText(x, y, width, '', size);
		t.setFormat(Paths.font('vcr.ttf'), size, color, FlxTextAlign.LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		t.borderSize = size >= 20 ? 2 : 1.25;
		t.wordWrap = false;
		t.antialiasing = true;
		return t;
	}

	public static function box(w:Int, h:Int, radius:Int, color:FlxColor, ?line:FlxColor):FlxSprite
	{
		var s:FlxSprite = new FlxSprite().makeGraphic(w, h, FlxColor.TRANSPARENT, true);
		FlxSpriteUtil.drawRoundRect(s, 1, 1, w - 2, h - 2, radius, radius, color, line == null ? null : {thickness: 3, color: line});
		s.antialiasing = true;
		return s;
	}

	override function create()
	{
		FlxG.mouse.visible = true;
		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.setGraphicSize(FlxG.width, FlxG.height);
		bg.updateHitbox();
		bg.color = 0xFF9271FD;
		bg.antialiasing = ClientPrefs.data.antialiasing;
		add(bg);

		grid = new FlxSpriteGroup();
		add(grid);

		// header and footer sit over the grid, so cards scroll under them
		add(new FlxSprite().makeGraphic(FlxG.width, TOP - 10, BAR));
		add(new FlxSprite(0, BOTTOM).makeGraphic(FlxG.width, FlxG.height - BOTTOM, BAR));

		var title:Alphabet = new Alphabet(LEFT - 6, 14, 'Download Mods', true);
		title.setScale(0.7);
		add(title);
		subtitle = label(LEFT, 76, FlxG.width - LEFT * 2, 16, FlxColor.WHITE);
		subtitle.text = firstBoot ? 'No mods yet: pick some below. Had some before? Close the game and copy the mods folder from your old game folder.'
			: 'Download any mod with its button. Every download comes with all of the pack\'s fixes.';
		add(subtitle);
		warning = label(LEFT, 102, FlxG.width - LEFT * 2, 16, 0xFFFFD84A);
		add(warning);

		status = label(LEFT, BOTTOM + 12, 700, 15, FlxColor.WHITE);
		add(status);
		hint = label(FlxG.width - LEFT - 800, BOTTOM + 12, 800, 15, 0xFFBBBBBB);
		hint.alignment = RIGHT;
		add(hint);
		message = label(0, 330, FlxG.width, 28, FlxColor.WHITE);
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
			var mods:Array<Dynamic> = (catalog.mods : Array<Dynamic>).concat(GAMEBANANA);
			for (i => mod in mods)
			{
				var card:ModCard = new ModCard(mod, LEFT + (i % COLS) * (CARD_W + GAP), TOP + Std.int(i / COLS) * (CARD_H + GAP));
				cards.push(card);
				grid.add(card);
				if(mod.cover != null)
					MegaUpdater.fetch(MegaUpdater.modUrl(mod.cover), _ -> {}, function(bytes, error)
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
		var panel:FlxSprite = box(640, 250, 12, 0xFF000000, FlxColor.WHITE);
		panel.screenCenter();
		dialog.add(panel);
		var head:FlxText = label(panel.x + 30, panel.y + 24, 580, 24, 0xFFFFD84A);
		head.text = 'Your game is not up to date';
		dialog.add(head);
		var body:FlxText = label(panel.x + 30, panel.y + 62, 580, 16, FlxColor.WHITE);
		body.wordWrap = true;
		body.text = 'You have ${MegaUpdater.installed() == '' ? 'an unknown version' : MegaUpdater.installed()}, and these mods are made for ${catalog.game}. '
			+ 'They will probably not work until you update, because the fixes they need are in the update.\n\nRestart the game and accept the update when it asks, then come back here.';
		dialog.add(body);
		dialogNo = button(panel.x + 310, panel.y + 186, 'Go back', 0xFF000000);
		dialogYes = button(panel.x + 470, panel.y + 186, 'Download anyway', 0xFF2B8A2B);
		add(dialog);
	}

	function button(x:Float, y:Float, text:String, color:FlxColor):FlxSprite
	{
		var b:FlxSprite = box(150, 40, 8, color, FlxColor.WHITE);
		b.setPosition(x, y);
		dialog.add(b);
		var t:FlxText = label(x, y + 11, 150, 15, FlxColor.WHITE);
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

		bg = ModDownloaderState.box(W, H, 10, 0xD0000000, FlxColor.WHITE); // highlight() tints only the white outline
		add(bg);
		cover = new FlxSprite(PAD, PAD).makeGraphic(COVER_W, COVER_H, 0xFF222222);
		add(cover);

		var title:FlxText = ModDownloaderState.label(PAD + 4, COVER_H + PAD + 10, W - PAD * 2 - 8, 20, FlxColor.WHITE);
		title.text = mod.title;
		add(title);
		var by:FlxText = ModDownloaderState.label(PAD + 4, COVER_H + PAD + 38, W - PAD * 2 - 8, 14, 0xFFBBBBBB);
		by.text = mod.by == null || mod.by == '' ? '' : 'By ${mod.by}';
		add(by);
		info = ModDownloaderState.label(PAD + 4, H - 38, W - 90, 16, FlxColor.WHITE);
		add(info);

		button = new FlxSprite(W - PAD - 46, H - PAD - 46).makeGraphic(46, 46, FlxColor.TRANSPARENT, true);
		FlxSpriteUtil.drawRoundRect(button, 1, 1, 44, 44, 12, 12, 0xFF2B8A2B, {thickness: 3, color: FlxColor.WHITE});
		var line = {thickness: 2.5, color: FlxColor.WHITE};
		FlxSpriteUtil.drawLine(button, 23, 13, 23, 27, line);
		FlxSpriteUtil.drawPolygon(button, [FlxPoint.get(16, 23), FlxPoint.get(30, 23), FlxPoint.get(23, 31)], FlxColor.WHITE);
		FlxSpriteUtil.drawLine(button, 14, 34, 32, 34, line);
		button.antialiasing = true;
		add(button);

		badge = ModDownloaderState.box(92, 28, 8, 0xFF2B8A2B, FlxColor.WHITE);
		badge.setPosition(PAD + COVER_W - 100, PAD + COVER_H - 36);
		add(badge);
		badgeText = ModDownloaderState.label(badge.x - x, badge.y - y + 7, 92, 13, FlxColor.WHITE);
		badgeText.alignment = CENTER;
		badgeText.text = 'Installed';
		add(badgeText);

		barBack = new FlxSprite(PAD + 4, H - 16).makeGraphic(W - 90, 6, 0xFF000000);
		add(barBack);
		bar = new FlxSprite(PAD + 4, H - 16).makeGraphic(W - 90, 6, 0xFF66FF33);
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
		bg.color = on ? FlxColor.WHITE : 0xFF555555;

	public function hoverButton(on:Bool)
		button.color = on && canDownload() ? 0xFFB6FFB6 : FlxColor.WHITE;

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
