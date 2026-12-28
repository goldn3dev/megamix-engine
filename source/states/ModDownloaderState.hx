package states;

#if sys
import backend.MegaUpdater;
import backend.ModRuntime;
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

	#if CODENAME_ALLOWED
	// Mods that the list only has as ports to Psych Engine, and where their makers have the originals
	public static final ORIGINALS:Map<String, {url:String, size:Float}> = [
		'gorefield' => {url: 'https://drive.usercontent.google.com/download?id=1ucAICcQ8VAZZIImKGcQB1FXM72gf94C_&export=download&confirm=t', size: 1502409138},
		'MCM' => {url: 'https://drive.usercontent.google.com/download?id=16guQgAGUUU5xnK3uX8fztAAuU1VdMj0p&export=download&confirm=t', size: 901875054},
		'TENNATUNES' => {url: 'https://gamebanana.com/dl/1494621', size: 121091626}
	];
	#end

	// Mods that aren't in the list yet
	static final MORE:Array<Dynamic> = [
		{folder: 'Hypno\'s Lullaby REBOOT Demo', title: 'Hypno\'s Lullaby REBOOT', by: 'The Hypno\'s Lullaby team, FelixBand', download: 364310504, into: 'mods/',
			parts: ['https://gamebanana.com/dl/1914101'], cover: 'https://images.gamebanana.com/img/ss/mods/530-90_6b0ed41d11681.jpg'}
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
	var updateOffered:Bool = false;
	var failure:String;
	var installedCount:Int = 0;
	var leaving:Bool = false;
	var loadFailed:Bool = false;
	var confirming:ModCard = null; // the card that was asked to uninstall its mod once
	var confirmingFor:Float = 0;
	var replacing:ModCard = null; // the outdated card that was asked to be replaced once
	var replaceNow:Array<String>; // folders the player already agreed to replace

	var subtitle:FlxText;
	var status:FlxText;
	var hint:FlxText;
	var message:FlxText; // loading and error text in the middle of the screen

	public function new(firstBoot:Bool = false, ?replaceNow:Array<String>)
	{
		super();
		this.firstBoot = firstBoot;
		this.replaceNow = replaceNow;
	}

	/** Every mod the list has, each folder on its own, with its download size **/
	public static function catalogMods(catalog:Dynamic):Array<Dynamic>
	{
		var mods:Array<Dynamic> = (catalog.mods:Array<Dynamic>).copy();
		if(catalog.extra != null) mods = mods.concat(catalog.extra); // ones not on our GitHub, which older versions can't download
		for (mod in MORE) if(!Lambda.exists(mods, m -> m.folder == mod.folder)) mods.push(mod);
		for (mod in mods)
		{
			var source = MegaUpdater.source(mod.folder);
			if(source != null) mod.download = source.size;
		}
		return mods;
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

		status = label(LEFT, BOTTOM + 12, FlxG.width - LEFT * 2, 15, FlxColor.WHITE);
		add(status);
		hint = label(FlxG.width - LEFT - 800, BOTTOM + 12, 800, 15, 0xFFBBBBBB);
		hint.alignment = RIGHT;
		add(hint);
		message = label(0, 330, FlxG.width, 28, FlxColor.WHITE);
		message.alignment = CENTER;
		message.wordWrap = true;
		add(message);

		#if (windows || mac) MegaUpdater.check(); #end // a new game version is offered here too, not only on the main menu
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
			var mods:Array<Dynamic> = catalogMods(catalog);
			for (mod in mods.copy()) // one card for a mod that comes in two folders
			{
				mod.title = Mods.withoutPort(mod.title);
				var whole:Dynamic = Lambda.find(mods, m -> m.folder == Mods.PARTS.get(mod.folder));
				if(whole == null) continue;
				mods.remove(whole);
				mod.also = whole;
				mod.download += whole.download;
			}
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
			if(replaceNow != null) for (card in cards) if(Lambda.exists(card.mods(), mod -> replaceNow.contains(mod.folder))) replaceMod(card);
		});
	}

	function refreshHint()
	{
		hint.text = busy ? 'Please keep this screen open while mods download.'
			: 'Click a button or press ENTER   DELETE: uninstall   ARROWS / WHEEL: move   ' + (firstBoot ? 'ESCAPE: skip for now' : 'TAB: installed mods   ESCAPE: back');
	}

	function select(i:Int)
	{
		if(cards.length == 0) return;
		cur = Std.int(FlxMath.bound(i, 0, cards.length - 1));
		for (j => card in cards) card.highlight(j == cur);
		if(confirming != null && confirming != cards[cur]) cancelUninstall();
		if(replacing != null && replacing != cards[cur]) { replacing = null; status.text = ''; }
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

		#if windows
		if(!updateOffered && !busy && subState == null && MegaUpdater.latest != null)
		{
			updateOffered = true;
			persistentUpdate = false;
			return openSubState(new substates.OutdatedSubState());
		}
		#end

		if(FlxG.keys.justPressed.TAB && !firstBoot && !busy && !leaving) // turning mods on and off, and which engine plays each
		{
			leaving = true;
			FlxG.save.flush();
			MusicBeatState.switchState(new ModsMenuState());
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
		confirmingFor += elapsed;
		hint.visible = status.textField.textWidth + hint.textField.textWidth < FlxG.width - LEFT * 2 - 20; // not on top of each other

		if(controls.ACCEPT && cards.length > 0) request(cards[cur]);
		else if(FlxG.keys.justPressed.DELETE && cards.length > 0) uninstall(cards[cur]);
		else if(FlxG.mouse.justPressed && inGrid)
		{
			for (card in cards)
			{
				if(!FlxG.mouse.overlaps(card.button)) continue;
				if(card.installed()) uninstall(card);
				else request(card);
			}
		}
		else if(controls.BACK)
		{
			if(confirming != null) cancelUninstall();
			else if(busy) status.text = 'Mods are still downloading: please wait for them to finish.';
			else leave();
		}
	}

	function request(card:ModCard)
	{
		if(card.outdated)
		{
			if(replacing != card)
			{
				replacing = card;
				confirmingFor = 0;
				status.text = '${card.mod.title} is outdated. Press ENTER again to replace it with the new version.';
				FlxG.sound.play(Paths.sound('scrollMenu'));
			}
			else if(confirmingFor >= 0.5) replaceMod(card);
			return;
		}
		if(!card.canDownload()) return;
		#if CODENAME_ALLOWED
		var original = ORIGINALS.get(card.mod.folder);
		if(original != null)
			return openSubState(new substates.ChoiceSubState(card.mod.title, 'Which version do you want?',
				['Psych Engine version, ${ModCard.gb(card.mod.download)}', 'Original Codename Engine version, ${ModCard.gb(original.size)} (experimental)'],
				picked -> enqueue(card, picked == 1 ? original.url : null)));
		#end
		enqueue(card);
	}

	function enqueue(card:ModCard, ?original:String)
	{
		card.original = original;
		FlxG.sound.play(Paths.sound('confirmMenu'));
		card.setState(QUEUED);
		queue.push(card);
		if(busy) return;
		failure = null;
		next();
	}

	function uninstall(card:ModCard)
	{
		if(!card.installed()) return;
		if(confirming != card)
		{
			confirming = card;
			confirmingFor = 0;
			hint.text = '';
			status.text = 'Uninstall ${card.mod.title}? This deletes its folder. Do it again to confirm, or ESCAPE to keep it.';
			FlxG.sound.play(Paths.sound('scrollMenu'));
			return;
		}
		if(confirmingFor < 0.5) return; // a double click
		cancelUninstall();
		var error:String = null;
		for (mod in card.mods()) if(error == null) error = MegaUpdater.uninstallMod(mod.folder);
		FlxG.sound.play(Paths.sound('cancelMenu'));
		if(error != null)
		{
			status.text = '${card.mod.title} could not be uninstalled: $error';
			return;
		}
		card.setState(AVAILABLE);
		status.text = '${card.mod.title} was uninstalled.';
		Mods.updatedOnState = false;
		Mods.pushGlobalMods();
		Mods.loadTopMod();
	}

	// the old version goes (or waits aside, for a mod that keeps its songs) and the new one downloads; scores and saves aren't in the mod's folder, so they stay
	function replaceMod(card:ModCard)
	{
		replacing = null;
		var error:String = null;
		for (mod in card.mods()) if(error == null) error = MegaUpdater.replaceMod(mod.folder);
		if(error != null)
		{
			status.text = '${card.mod.title} could not be replaced: $error';
			return;
		}
		card.setState(AVAILABLE);
		enqueue(card);
	}

	function cancelUninstall()
	{
		confirming = null;
		status.text = '';
		refreshHint();
	}

	function next()
	{
		if(queue.length == 0)
		{
			busy = false;
			status.text = failure != null ? failure : installedCount > 0 ? 'Done! ${installedCount == 1 ? '1 mod' : '$installedCount mods'} installed.' : '';
			refreshHint();
			return;
		}
		busy = true;
		refreshHint();
		var card:ModCard = queue.shift();
		var left:Int = queue.length;
		card.setState(DOWNLOADING);
		function progress(p:Float)
		{
			if(leaving) return;
			card.progress(p);
			status.text = (p < 1 ? 'Downloading ${card.mod.title}... ${Math.floor(p * 100)}%' : 'Installing ${card.mod.title}...') + (left > 0 ? '   ($left more waiting)' : '');
		}
		function done(error:String)
		{
			if(leaving) return;
			if(error != null)
			{
				card.setState(FAILED);
				FlxG.sound.play(Paths.sound('cancelMenu'));
				failure = '${card.mod.title} could not be installed: $error';
			}
			else
			{
				card.setState(INSTALLED);
				installedCount++;
				Mods.updatedOnState = false; // new folders get added to the mod list
			}
			next();
		}
		#if CODENAME_ALLOWED
		if(card.original != null) return MegaUpdater.downloadOriginal(card.mod.folder, card.original, progress, done);
		#end
		var mods:Array<Dynamic> = card.mods().filter(mod -> !MegaUpdater.modInstalled(mod.folder));
		var count:Int = 0;
		function nextPart(error:String)
		{
			if(error != null || count >= mods.length) return done(error);
			var before:Int = count++;
			MegaUpdater.downloadMod(mods[before], p -> progress((before + p) / mods.length), nextPart);
		}
		nextPart(null);
	}

	override function destroy()
	{
		leaving = true; // also for a file dropped on the window: downloads go on, but have nothing here to show it on
		super.destroy();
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
	public var original:String; // where to download the Codename version, if that was picked
	public var outdated:Bool = false; // installed, but the game now downloads another version
	public var bg:FlxSprite;
	public var button:FlxSprite; // downloads, or uninstalls once it's installed
	var trash:FlxSprite;
	var cover:FlxSprite;
	var badge:FlxSprite;
	var badgeText:FlxText;
	var engine:FlxSprite;
	var engineText:FlxText;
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

		trash = new FlxSprite(button.x - x, button.y - y).makeGraphic(46, 46, FlxColor.TRANSPARENT, true);
		FlxSpriteUtil.drawRoundRect(trash, 1, 1, 44, 44, 12, 12, 0xFFA02B2B, {thickness: 3, color: FlxColor.WHITE});
		FlxSpriteUtil.drawLine(trash, 13, 15, 33, 15, line);
		FlxSpriteUtil.drawLine(trash, 20, 12, 26, 12, line);
		FlxSpriteUtil.drawPolygon(trash, [FlxPoint.get(15, 18), FlxPoint.get(31, 18), FlxPoint.get(29, 35), FlxPoint.get(17, 35)], FlxColor.WHITE);
		trash.antialiasing = true;
		add(trash);

		badge = ModDownloaderState.box(92, 28, 8, 0xFF2B8A2B, FlxColor.WHITE);
		badge.setPosition(PAD + COVER_W - 100, PAD + COVER_H - 36);
		add(badge);
		badgeText = ModDownloaderState.label(badge.x - x, badge.y - y + 7, 92, 13, FlxColor.WHITE);
		badgeText.alignment = CENTER;
		badgeText.text = 'Installed';
		add(badgeText);

		engine = ModDownloaderState.box(142, 28, 8, 0xFF5B3A8C, FlxColor.WHITE);
		engine.setPosition(PAD + 6, PAD + COVER_H - 36);
		add(engine);
		engineText = ModDownloaderState.label(engine.x - x, engine.y - y + 7, 142, 13, FlxColor.WHITE);
		engineText.alignment = CENTER;
		add(engineText);

		barBack = new FlxSprite(PAD + 4, H - 16).makeGraphic(W - 90, 6, 0xFF000000);
		add(barBack);
		bar = new FlxSprite(PAD + 4, H - 16).makeGraphic(W - 90, 6, 0xFF66FF33);
		bar.origin.set(0, 0);
		add(bar);

		setState(Lambda.foreach(mods(), mod -> MegaUpdater.modInstalled(mod.folder)) ? INSTALLED : AVAILABLE);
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

	public function mods():Array<Dynamic>
		return mod.also == null ? [mod] : [mod, mod.also];

	public function canDownload():Bool
		return state == AVAILABLE || state == FAILED;

	public function installed():Bool
		return state == INSTALLED;

	public function highlight(on:Bool)
		bg.color = on ? FlxColor.WHITE : 0xFF555555;

	public function hoverButton(on:Bool)
	{
		button.color = on && canDownload() ? 0xFFB6FFB6 : FlxColor.WHITE;
		trash.color = on ? 0xFFFFB6B6 : FlxColor.WHITE;
	}

	public function progress(p:Float)
		bar.scale.x = FlxMath.bound(p, 0, 1);

	public function setState(s:CardState)
	{
		state = s;
		var installed:Bool = s == INSTALLED;
		outdated = installed && Lambda.exists(mods(), mod -> MegaUpdater.modOutdated(mod.folder));
		var missing:Bool = installed && Lambda.exists(mods(), mod -> MegaUpdater.fixesMissing(mod.folder));
		badge.visible = badgeText.visible = installed;
		#if CODENAME_ALLOWED
		engineText.text = installed ? 'Codename' : 'Psych or Codename';
		engine.visible = engineText.visible = installed ? ModRuntime.of(mod.folder) == CODENAME : ModDownloaderState.ORIGINALS.exists(mod.folder);
		#else
		engine.visible = engineText.visible = false;
		#end
		button.visible = canDownload();
		trash.visible = installed;
		barBack.visible = bar.visible = s == DOWNLOADING || s == QUEUED;
		progress(0);
		var size:String = gb(mod.download);
		info.text = switch(s)
		{
			case AVAILABLE: size;
			case QUEUED: 'Waiting...';
			case DOWNLOADING: 'Downloading...';
			case INSTALLED: missing ? 'Fixes missing' : (outdated ? 'Outdated: ENTER to replace' : size);
			case FAILED: 'Failed - click to try again';
		}
		info.color = outdated || missing ? 0xFFFFA030 : FlxColor.WHITE;
	}

	public static function gb(bytes:Float):String
		return bytes >= 1e9 ? '${Math.round(bytes / 1e7) / 100} GB' : '${Math.max(1, Math.round(bytes / 1e6))} MB';
}
#end
