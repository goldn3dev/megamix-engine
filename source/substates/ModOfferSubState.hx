package substates;

import backend.Lan;
import backend.MegaUpdater;
import flixel.graphics.FlxGraphic;
import openfl.display.BitmapData;
import states.ModDownloaderState;

// LAN play: the other player picked a song from a mod this game doesn't have, which the mod list has. Asks to download it (with
// the pack's fixes, as Download Mods does); once it's in, the other game picks the song again and both play it.
class ModOfferSubState extends MusicBeatSubstate
{
	static inline var COVER_W:Int = 480;
	static inline var COVER_H:Int = 270;

	var mods:Array<Dynamic>;
	var title:String;
	var original:String = null; // the Codename original's link, when their song is the Codename version
	var options:Array<FlxText> = [];
	var curSelected:Int = 0;
	var question:FlxText;
	var cover:FlxSprite;
	var barBack:FlxSprite;
	var bar:FlxSprite;
	var state:String = 'asking'; // asking, downloading, failed, done
	var lastSent:Float = -1;
	#if SMOKE_TEST var shown:Float = 0; #end
	var gone:Bool = false; // closed (the connection was lost): the download goes on, out of sight

	public function new(song:String, difficulty:String, codename:Bool, mods:Array<Dynamic>, folder:String)
	{
		super();
		this.mods = mods;
		var main:Dynamic = Lambda.find(mods, mod -> mod.folder == folder);
		title = Mods.withoutPort(main.title);
		var size:Float = 0;
		for (mod in mods) size += mod.download;
		#if (windows && CODENAME_ALLOWED)
		var from = ModDownloaderState.ORIGINALS.get(folder);
		if(codename && from != null) // they play the Codename original: the same, not the Psych port
		{
			this.mods = [main];
			original = from.url;
			size = from.size;
		}
		#end

		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		bg.alpha = 0.9;
		bg.scrollFactor.set();
		add(bg);

		addLine(40, '${Lan.rivalName} wants to play $song - $difficulty\nfrom the mod $title', 30);
		cover = new FlxSprite((FlxG.width - COVER_W) / 2, 130).makeGraphic(COVER_W, COVER_H, 0xFF222222);
		cover.scrollFactor.set();
		add(cover);
		if(main.cover != null)
			MegaUpdater.fetch(MegaUpdater.modUrl(main.cover), _ -> {}, function(bytes, error)
			{
				if(bytes == null || cover == null || !cover.exists) return;
				try
				{
					cover.loadGraphic(FlxGraphic.fromBitmapData(BitmapData.fromBytes(bytes)));
					cover.setGraphicSize(COVER_W, COVER_H);
					cover.updateHitbox();
					cover.setPosition((FlxG.width - COVER_W) / 2, 130);
					cover.antialiasing = true;
				}
				catch(e:Dynamic) {}
			});
		var update:Bool = Lambda.exists(mods, mod -> MegaUpdater.modOutdated(mod.folder));
		question = addLine(420, update ? 'Yours is an older version. Download the current one to play? (${ModCard.gb(size)})' : 'Would you like to download the mod to play? (${ModCard.gb(size)})', 26);
		for (i => choice in ['Yes', 'No'])
		{
			var option:FlxText = addLine(480, choice, 36);
			option.fieldWidth = 200;
			option.x = FlxG.width / 2 + (i == 0 ? -230 : 30);
			options.push(option);
		}
		barBack = new FlxSprite((FlxG.width - 600) / 2, 490).makeGraphic(600, 14, 0xFF000000);
		bar = new FlxSprite(barBack.x, barBack.y).makeGraphic(600, 14, 0xFF66FF33);
		bar.origin.set(0, 0);
		for (s in [barBack, bar]) { s.scrollFactor.set(); s.visible = false; add(s); }
		changeSelection();
		Lan.gettingMod('asking');
	}

	function addLine(y:Float, text:String, size:Int):FlxText
	{
		var line:FlxText = new FlxText(40, y, FlxG.width - 80, text, size);
		line.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		line.scrollFactor.set();
		add(line);
		return line;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(state == 'asking' && backend.BotPlayer.on) return answerNo(); // the bot game has nobody to answer, and won't download a mod
		#if SMOKE_TEST // SMOKE_GETMOD=yes|no answers it, after a picture of it
		shown += elapsed;
		if(state == 'asking' && Sys.getEnv('SMOKE_GETMOD') != null && shown > 2)
		{
			debug.SmokeTest.picture('getmod');
			debug.SmokeTest.lanLog('GETMOD offered ${mods.map(m -> m.folder).join(",")} as ${original != null ? "original" : "pack"}: ${Sys.getEnv("SMOKE_GETMOD")}');
			if(Sys.getEnv('SMOKE_GETMOD') == 'yes') download() else answerNo();
			return;
		}
		if(state == 'failed' && shown > 0) { debug.SmokeTest.lanLog('GETMOD failed: ${question.text}'); shown = -1e9; }
		#end
		switch(state)
		{
			case 'asking':
				if(controls.UI_LEFT_P || controls.UI_UP_P) changeSelection(-1);
				if(controls.UI_RIGHT_P || controls.UI_DOWN_P) changeSelection(1);
				var clicked:Bool = false;
				for (i => option in options)
				{
					if(!FlxG.mouse.overlaps(option)) continue;
					if((FlxG.mouse.justMoved || FlxG.mouse.justPressed) && i != curSelected) changeSelection(i - curSelected);
					clicked = FlxG.mouse.justPressed;
				}
				if(controls.BACK || ((controls.ACCEPT || clicked) && curSelected == 1)) answerNo();
				else if(controls.ACCEPT || clicked) download();
			case 'failed':
				if(controls.ACCEPT || controls.BACK || FlxG.mouse.justPressed) close();
			default: // downloading: it can't be stopped partway; done: off to the lobby
		}
	}

	function answerNo()
	{
		FlxG.sound.play(Paths.sound('cancelMenu'));
		Lan.gettingMod('no');
		close();
	}

	function download()
	{
		FlxG.sound.play(Paths.sound('confirmMenu'));
		state = 'downloading';
		for (option in options) option.visible = false;
		barBack.visible = bar.visible = true;
		progress(0);
		for (mod in mods) if(MegaUpdater.modOutdated(mod.folder)) // the old version goes first, as the mod downloader replaces it
		{
			var error:String = MegaUpdater.uninstallMod(mod.folder);
			if(error != null) return failed('could not remove the old version: $error');
		}
		function finished(error:String)
		{
			if(error != null) return failed(error);
			state = 'done';
			Mods.updatedOnState = false; // the new folders go in the mod list
			Mods.pushGlobalMods();
			Mods.loadTopMod();
			Lan.gettingMod('done');
			if(gone) return;
			question.text = '$title is installed! ${Lan.rivalName}\'s game starts the song';
			MusicBeatState.switchState(new states.LobbyState()); // Freeplay's list is from before the mod: the lobby opens a new one with their pick
		}
		#if (windows && CODENAME_ALLOWED)
		if(original != null) return MegaUpdater.downloadOriginal(mods[0].folder, original, progress, finished);
		#end
		var count:Int = 0;
		function nextPart(error:String)
		{
			if(error != null || count >= mods.length) return finished(error);
			var before:Int = count++;
			MegaUpdater.downloadMod(mods[before], p -> progress((before + p) / mods.length), nextPart);
		}
		nextPart(null);
	}

	function failed(error:String)
	{
		Lan.gettingMod('failed');
		if(gone) return;
		state = 'failed';
		FlxG.sound.play(Paths.sound('cancelMenu'));
		question.text = '$title could not be installed: $error\nENTER: back';
	}

	function progress(p:Float)
	{
		if(state != 'downloading' || gone) return;
		bar.scale.x = Math.max(0, Math.min(1, p));
		question.text = p < 1 ? 'Downloading $title... ${Math.floor(p * 100)}%' : 'Installing $title...';
		var t:Float = haxe.Timer.stamp();
		if(t - lastSent >= 1) // their lobby shows it; once a second is plenty
		{
			lastSent = t;
			Lan.gettingMod('downloading', p);
		}
	}

	override function destroy()
	{
		gone = true;
		super.destroy();
	}

	function changeSelection(change:Int = 0)
	{
		curSelected = FlxMath.wrap(curSelected + change, 0, options.length - 1);
		for (i => option in options)
			option.color = (i == curSelected) ? FlxColor.YELLOW : FlxColor.GRAY;
		if(change != 0) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
	}
}
