package states;

import backend.WeekData;
import backend.Highscore;
import backend.Song;
import backend.ModRuntime;
import backend.ui.PsychUIInputText;

import objects.HealthIcon;
import objects.NoteSplash;
import objects.MusicPlayer;

import options.GameplayChangersSubstate;
import substates.ResetScoreSubState;

import flixel.math.FlxMath;
import flixel.util.FlxDestroyUtil;
import flixel.group.FlxSpriteGroup;

import openfl.utils.Assets;
import openfl.display.BitmapData;

import haxe.Json;
import flixel.text.FlxText.FlxTextFormat;
import flixel.text.FlxText.FlxTextFormatMarkerPair;

// Mods in a column on the left, the chosen mod's songs as big cards on the right, a search box over them.
// Mouse: click a mod, click a song to pick it and again to play, wheel scrolls whichever column the mouse is over.
class FreeplayState extends MusicBeatState
{
	static inline var TOP:Int = 124; // where the columns start
	static inline var BOTTOM:Int = 668; // where the footer starts
	static inline var BAR:FlxColor = 0xFF15102A; // same bars as the mod downloader
	static inline var MOD_X:Int = 24;
	static inline var MOD_W:Int = 320;
	static inline var MOD_ROW:Int = 62; // row height with the gap
	static inline var SONG_X:Int = 368;
	static inline var SONG_W:Int = 888;
	static inline var SONG_H:Int = 112;
	static inline var SONG_ROW:Int = 126;
	static inline var HEADING:Int = 40; // room for a section's name over its first song
	public static inline var FAVORITES:String = '*favorites'; // as a category; no folder can be named that

	var songs:Array<SongMetadata> = [];
	var allSongs:Array<SongMetadata> = [];

	// Mod folder being browsed ('' is the base game, null is every song)
	public static var category(default, set):String = null;
	static function set_category(value:String):String
	{
		if(value != category) curSelected = 0;
		return category = value;
	}

	private static var curSelected:Int = 0;
	var curDifficulty:Int = -1;
	private static var lastDifficultyName:String = Difficulty.getDefault();

	var scoreBG:FlxSprite;
	var scoreText:FlxText;
	var diffText:FlxText;
	var lerpScore:Int = 0;
	var lerpRating:Float = 0;
	var intendedScore:Int = 0;
	var intendedRating:Float = 0;

	var bg:FlxSprite;
	var intendedColor:Int;

	var missingTextBG:FlxSprite;
	var missingText:FlxText;

	var player:MusicPlayer;
	var bottomText:FlxText; // the music player swaps its own tip in
	var bottomString:String;
	var lanText:FlxText; // LAN play's state
	// songs tested to work fully in LAN play, as mod/song lines (Freeplay's favorite keys)
	static var multiplayerVerified(get, never):Array<String>;
	static var verifiedList:Array<String> = null;
	static function get_multiplayerVerified():Array<String>
	{
		if(verifiedList == null)
		{
			var file:String = 'assets/shared/data/megaMultiplayerVerified.txt';
			verifiedList = FileSystem.exists(file) ? [for (line in File.getContent(file).split('\n')) if(line.trim().length > 0 && !line.trim().startsWith('#')) line.trim()] : [];
		}
		return verifiedList;
	}

	var mods:Array<FreeplayModEntry> = [];
	var modRows:Array<FreeplayModRow> = [];
	var modScroll:Float = 0;
	var modScrollTarget:Float = 0;
	var cards:Array<FreeplaySongCard> = []; // a few cards reused as the list scrolls
	var songScroll:Float = 0;
	var songScrollTarget:Float = 0;
	var tops:Array<Float> = []; // where each song's card is in the list
	var listHeight:Float = 0;
	var splash:NoteSplash;
	var emptyText:FlxText;
	var modNames:Map<String, String> = [];

	var search:PsychUIInputText;
	var searchHint:FlxText;
	var searchWasOn:Bool = false;
	var listTitle:FlxText;
	var countText:FlxText;

	/** The icon of who a song of the current mod is against, read without parsing its whole chart. **/
	static function opponentIcon(song:String):String
	{
		var key:String = Mods.currentModDirectory + '/' + song;
		if(!opponentIcons.exists(key)) opponentIcons.set(key, readOpponentIcon(song));
		return opponentIcons.get(key);
	}
	static var opponentIcons:Map<String, String> = []; // charts are big, and Freeplay opens often

	static function readOpponentIcon(song:String):String
	{
		#if MODS_ALLOWED
		var mod:String = Paths.mods(Mods.currentModDirectory);
		var name:String = Paths.formatToSongPath(song);
		var dir:String = '$mod/data/$name';
		if(!FileSystem.exists(dir)) return null;
		for (file in FileSystem.readDirectory(dir))
		{
			var opponent = ~/"player2"\s*:\s*"([^"]+)"/;
			var icon = ~/"healthicon"\s*:\s*"([^"]+)"/;
			if(!file.startsWith(name) || !file.endsWith('.json') || !opponent.match(File.getContent('$dir/$file'))) continue;

			var character:String = '$mod/characters/${opponent.matched(1)}.json';
			if(FileSystem.exists(character) && icon.match(File.getContent(character)) && HealthIcon.find(icon.matched(1)) != null) return icon.matched(1);
		}
		#end
		return null;
	}

	override function create()
	{
		persistentUpdate = true;
		MegaAchievements.freeplayOpened();
		PlayState.isStoryMode = false;
		WeekData.reloadWeekFiles(false);

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence("In the Menus", null);
		#end

		if(WeekData.weeksList.length < 1)
		{
			FlxTransitionableState.skipNextTransIn = true;
			persistentUpdate = false;
			MusicBeatState.switchState(new states.ErrorState("NO WEEKS ADDED FOR FREEPLAY\n\nPress ACCEPT to go to the Week Editor Menu.\nPress BACK to return to Main Menu.",
				function() MusicBeatState.switchState(new states.editors.WeekEditorState()),
				function() MusicBeatState.switchState(new states.MainMenuState())));
			return;
		}

		var icons:Dynamic = haxe.Json.parse(Paths.getTextFromFile('data/freeplayIcons.json', true));
		function iconFor(mod:String, song:String, icon:String):String // some mods have no icons, as their own Freeplay shows none
		{
			var other:String = Reflect.hasField(icons, mod) ? Reflect.field(Reflect.field(icons, mod), Paths.formatToSongPath(song)) : null;
			if(other == null && (icon == null || icon == 'face' || HealthIcon.find(icon) == null)) other = opponentIcon(song);
			return other == null ? icon : other;
		}

		for (i in 0...WeekData.weeksList.length)
		{
			var leWeek:WeekData = WeekData.weeksLoaded.get(WeekData.weeksList[i]);
			if(leWeek.songs == null) continue;
			#if CODENAME_ALLOWED if(leWeek.folder != null && leWeek.folder.length > 0 && ModRuntime.of(Mods.root(leWeek.folder)) == CODENAME) continue; #end // listed below
			WeekData.setDirectoryFromWeek(leWeek);
			for (song in leWeek.songs)
			{
				var colors:Array<Int> = song[2];
				if(colors == null || colors.length < 3)
				{
					colors = [146, 113, 253];
				}
				addSong(song[0], i, iconFor(leWeek.folder, song[0], song[1]), FlxColor.fromRGB(colors[0], colors[1], colors[2]));
			}
		}
		#if CODENAME_ALLOWED
		for (mod in Mods.parseList().enabled)
		{
			if(ModRuntime.of(mod) != CODENAME) continue;
			Mods.currentModDirectory = mod;
			for (song in ModRuntime.codenameSongs(mod))
			{
				var meta:SongMetadata = new SongMetadata(song.name, 0, iconFor(mod, song.id, song.icon), song.color);
				meta.codename = song;
				allSongs.push(meta);
			}
		}
		#end
		Mods.loadTopMod();
		if(backend.Lan.connected && backend.Lan.rivalSongs != null) // LAN play: only the songs both players have, ones whose mod the other can download (or update, or fix), and ones this game can send it
			allSongs = [for (song in allSongs) if(backend.Lan.rivalSongs.contains(favoriteKey(song)) || backend.Lan.rivalCanGet(song.folder) || backend.Lan.rivalStale.contains(song.folder)
				|| backend.Lan.rivalTakes(song.folder)) song];
		orderSongs();

		for (song in allSongs)
		{
			var root:String = Mods.group(song.folder);
			var entry:FreeplayModEntry = Lambda.find(mods, m -> m.folder == root);
			if(entry == null)
			{
				entry = {folder: root, name: modName(song.folder), songs: 0, icon: song.songCharacter, iconFolder: song.folder, codename: song.codename != null};
				mods.push(entry);
			}
			entry.songs++;
		}
		function modKey(mod:FreeplayModEntry):String // the base game and its remixes first
		{
			var first:Int = ['', 'Erect Mode', 'Pico Mix'].indexOf(mod.folder);
			return (first < 0 ? 9 : first) + mod.name.toLowerCase();
		}
		mods.sort((a, b) -> Reflect.compare(modKey(a), modKey(b)));
		mods.unshift({folder: FAVORITES, name: 'Favorites', songs: listFor(FAVORITES, '').length, icon: null});
		mods.unshift({folder: null, name: 'All Songs', songs: listFor(null, '').length, icon: 'bf'});

		songs = listFor(category, '');
		if(songs.length < 1)
		{
			category = null;
			songs = listFor(null, '');
		}

		FlxG.mouse.visible = true;
		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.setGraphicSize(FlxG.width, FlxG.height);
		bg.updateHitbox();
		bg.antialiasing = ClientPrefs.data.antialiasing;
		add(bg);

		for (i => entry in mods)
		{
			var row:FreeplayModRow = new FreeplayModRow(entry);
			modRows.push(row);
			add(row);
		}
		for (i in 0...Math.ceil((BOTTOM - TOP) / SONG_ROW) + 1)
		{
			var card:FreeplaySongCard = new FreeplaySongCard(SONG_W, SONG_H);
			cards.push(card);
			add(card);
		}
		Mods.currentModDirectory = '';
		splash = new NoteSplash(0, 0, NoteSplash.defaultNoteSplash);
		NoteSplash.configs.clear(); // or a mod's own splashes would be animated as these
		splash.inEditor = true; // not the last song's splashes
		splash.scale.set(0.75, 0.75); // the stars are near the edge of the screen
		splash.kill();
		emptyText = ModDownloaderState.label(SONG_X, TOP + 200, SONG_W, 24, FlxColor.WHITE);
		emptyText.alignment = CENTER;
		add(emptyText);

		// header and footer sit over the columns, so rows scroll under them
		add(new FlxSprite().makeGraphic(FlxG.width, TOP - 10, BAR));
		add(new FlxSprite(0, BOTTOM).makeGraphic(FlxG.width, FlxG.height - BOTTOM, BAR));
		add(splash);

		Mods.currentModDirectory = ''; // a mod's own font may lack letters
		var title:Alphabet = new Alphabet(MOD_X - 6, 14, 'Freeplay', true);
		title.setScale(0.7);
		add(title);
		listTitle = ModDownloaderState.label(MOD_X, 80, MOD_W, 20, FlxColor.WHITE);
		add(listTitle);

		search = new PsychUIInputText(SONG_X, 74, 420, '', 20);
		search.textObj.font = Paths.font('vcr.ttf');
		search.textObj.color = FlxColor.WHITE;
		search.behindText.color = 0xFF000000;
		search.bg.color = FlxColor.WHITE;
		search.textObj.text = 'A'; // an empty text has no height
		search.setGraphicSize(422, Std.int(search.textObj.height) + 6);
		search.updateHitbox();
		search.textObj.y = search.y + 3;
		search.textObj.text = '';
		search.onChange = (old, now) -> refreshList(true);
		add(search);
		searchHint = ModDownloaderState.label(SONG_X + 6, 78, 420, 18, 0xFF888888);
		searchHint.text = 'Search songs or mods (click or TAB)';
		add(searchHint);

		scoreText = ModDownloaderState.label(0, 18, 0, 24, FlxColor.WHITE);
		scoreBG = new FlxSprite().makeGraphic(1, 1, FlxColor.TRANSPARENT); // the music player hides it with the texts
		add(scoreBG);
		diffText = ModDownloaderState.label(0, 56, 0, 24, 0xFFFFD84A);
		add(diffText);
		add(scoreText);

		bottomText = ModDownloaderState.label(0, BOTTOM + 8, FlxG.width, 14, FlxColor.WHITE);
		bottomText.alignment = CENTER;
		bottomString = bottomText.text = 'CLICK a song: pick, again: play   ARROWS: song/difficulty   SPACE: listen   CTRL: modifiers   F: favorite   RESET: reset score   Q/E: mod   ESCAPE: back';
		if(backend.Lan.connected) bottomString = bottomText.text = 'LAN PLAY: the host (or whoever it hands the pick) picks the song for both   W: spin the song wheel   F: favorite   ESCAPE: back to the lobby';
		add(bottomText);
		lanText = ModDownloaderState.label(0, BOTTOM - 26, FlxG.width, 16, 0xFFFFD84A);
		lanText.alignment = CENTER;
		add(lanText);
		countText = ModDownloaderState.label(0, BOTTOM + 30, FlxG.width, 13, 0xFFBBBBBB);
		countText.alignment = CENTER;
		add(countText);

		missingTextBG = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		missingTextBG.alpha = 0.6;
		missingTextBG.visible = false;
		add(missingTextBG);

		missingText = new FlxText(50, 0, FlxG.width - 100, '', 24);
		missingText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		missingText.scrollFactor.set();
		missingText.visible = false;
		add(missingText);

		if(curSelected >= songs.length) curSelected = 0;
		bg.color = songs[curSelected].color;
		intendedColor = bg.color;

		curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(lastDifficultyName)));

		player = new MusicPlayer(this);
		add(player);

		refreshList(false);
		revealSong(true);
		var modIndex:Int = Std.int(Math.max(0, Lambda.findIndex(mods, m -> m.folder == category)));
		modScroll = modScrollTarget = FlxMath.bound(modIndex * MOD_ROW - (BOTTOM - TOP) / 2, 0, maxModScroll());
		changeSelection(0, false);
		super.create();
	}

	override function closeSubState()
	{
		if(starting == null) changeSelection(0, false); // not as the fade to the song closes: that would load the selected row's mod (LAN: not the song picked)
		persistentUpdate = true;
		super.closeSubState();
	}

	public function addSong(songName:String, weekNum:Int, songCharacter:String, color:Int)
	{
		// Some mods list a song in more than one week
		for (song in allSongs)
			if(song.folder == Mods.currentModDirectory && Paths.formatToSongPath(song.songName) == Paths.formatToSongPath(songName)) return;

		allSongs.push(new SongMetadata(songName, weekNum, songCharacter, color));
	}

	function modName(folder:String):String
	{
		var root:String = Mods.group(folder);
		if(!modNames.exists(root)) modNames.set(root, Mods.displayName(root));
		return modNames.get(root);
	}

	// A search looks through every mod; 'All Songs' shows each song once
	function listFor(cat:String, query:String):Array<SongMetadata>
	{
		var q:String = query.trim().toLowerCase();
		var list:Array<SongMetadata> = [];
		var seen:Array<String> = [];
		for (song in allSongs)
		{
			if(q.length > 0)
			{
				if(!song.songName.toLowerCase().contains(q) && !modName(song.folder).toLowerCase().contains(q)) continue;
			}
			else if(cat == FAVORITES)
			{
				if(!isFavorite(song)) continue;
			}
			else if(cat != null)
			{
				if(Mods.group(song.folder) != cat) continue;
			}
			else
			{
				var path:String = Paths.formatToSongPath(song.songName);
				if(seen.contains(path)) continue;
				seen.push(path);
			}
			list.push(song);
		}
		if(cat == FAVORITES && q.length < 1) // by mod, as the mods and their songs are listed
		{
			var modOf:Map<SongMetadata, Int> = [for (song in list) song => Lambda.findIndex(mods, m -> m.folder == Mods.group(song.folder))];
			list.sort((a, b) -> modOf[a] != modOf[b] ? modOf[a] - modOf[b] : a.order - b.order);
		}
		else if(cat == null || q.length > 0) list.sort((a, b) -> Reflect.compare(a.songName.toLowerCase(), b.songName.toLowerCase()));
		else list.sort((a, b) -> a.order - b.order);
		return list;
	}

	// The order a mod's songs are played in, as far as freeplayOrder.json has it: the mod's sections with their songs, and the rest in a section with none
	function orderSongs()
	{
		var file:String = Paths.getTextFromFile('data/freeplayOrder.json', true);
		var order:Dynamic = file == null ? {} : Json.parse(file);
		for (i => song in allSongs)
		{
			song.order = 10000 + i;
			var sections:Array<Array<Dynamic>> = Reflect.field(order, Mods.group(song.folder));
			if(sections == null) continue;

			var path:String = Paths.formatToSongPath(song.codename != null ? song.codename.id : song.songName);
			song.section = 'Extras';
			for (s => section in sections)
			{
				var names:Array<String> = section[1];
				var at:Int = Lambda.findIndex(names, name -> Paths.formatToSongPath(name) == path);
				if(names.length < 1 && song.order >= 10000) song.section = section[0];
				if(at < 0) continue;
				song.section = section[0];
				song.order = s * 100 + at;
			}
		}
	}

	static function favoriteKey(song:SongMetadata):String
		return song.folder + '/' + Paths.formatToSongPath(song.codename != null ? song.codename.id : song.songName);

	static function isFavorite(song:SongMetadata):Bool
	{
		var favorites:Array<String> = FlxG.save.data.favorites;
		return favorites != null && favorites.contains(favoriteKey(song));
	}

	function toggleFavorite(index:Int)
	{
		var song:SongMetadata = songs[index];
		var favorites:Array<String> = FlxG.save.data.favorites;
		if(favorites == null) favorites = [];
		var off:Bool = favorites.remove(favoriteKey(song));
		if(!off) favorites.push(favoriteKey(song));
		FlxG.save.data.favorites = favorites;
		backend.FreezeLog.note = 'Freeplay: starred ${song.folder}/${song.songName}';
		backend.Lan.librarySent = false; // the wheel's favorites changed
		FlxG.save.flush();

		FlxG.sound.play(Paths.sound(off ? 'unfav' : 'fav'));
		var card:FreeplaySongCard = Lambda.find(cards, c -> c.visible && c.index == index);
		if(card != null && !off)
		{
			card.star.scale.set(1.6, 1.6);
			splash.revive();
			splash.spawnSplashNote(0, 0, FlxG.random.int(0, 3));
			objects.Note.globalRgbShaders = []; // the next song's are made for its stage
			splash.rgbShader.pixelAmount = 1; // after a pixel song too
			splash.alpha = 1;
			splash.offset.set();
			splash.setPosition(card.star.x + (card.star.width - splash.frameWidth) / 2, card.star.y + (card.star.height - splash.frameHeight) / 2);
		}

		var tab:Int = Lambda.findIndex(mods, m -> m.folder == FAVORITES);
		modRows[tab].count(listFor(FAVORITES, '').length);
		if(off && category == FAVORITES && search.text.trim().length < 1) // it's gone from this list
		{
			if(index == curSelected) curSelected += index + 1 < songs.length ? 1 : -1;
			var scroll:Float = songScrollTarget;
			refreshList(true);
			songScroll = songScrollTarget = FlxMath.bound(scroll, 0, maxSongScroll());
		}
	}

	// newList: the search or mod changed, so the cards start over at the top
	function refreshList(newList:Bool)
	{
		var query:String = search.text;
		if(newList)
		{
			var picked:SongMetadata = songs[curSelected];
			songs = listFor(category, query);
			curSelected = Std.int(Math.max(0, songs.indexOf(picked)));
			layOut();
			songScroll = songScrollTarget = 0;
			revealSong(true);
			for (card in cards) card.index = -1;
		}
		else layOut();
		searchHint.visible = query.length < 1 && PsychUIInputText.focusOn != search;
		scoreText.visible = diffText.visible = songs.length > 0;
		listTitle.text = query.trim().length > 0 ? 'Search results' : (category == null ? 'All Songs' : (category == FAVORITES ? 'Favorites' : modName(category)));
		emptyText.text = songs.length > 0 ? '' : (query.trim().length > 0 ? 'No songs found' : 'Click the star on a song to add it here');
		countText.text = songs.length + (songs.length == 1 ? ' song' : ' songs') + '   -   To add a mod, drag its folder or a whole FNF game folder onto this window';
		for (i => row in modRows) row.highlight(query.trim().length < 1 && mods[i].folder == category);
		if(newList && songs.length > 0) changeSelection(0, false);
	}

	// Songs under their sections' names, in a mod that has them; favorites under their mods'
	function headingOf(index:Int):String
	{
		if(category == null || search.text.trim().length > 0) return '';
		function section(song:SongMetadata):String return category == FAVORITES ? modName(song.folder) : song.section;
		var name:String = section(songs[index]);
		return index == 0 || section(songs[index - 1]) != name ? name : '';
	}

	function layOut()
	{
		tops = [];
		listHeight = 0;
		for (i in 0...songs.length)
		{
			if(headingOf(i) != '') listHeight += HEADING;
			tops.push(listHeight);
			listHeight += SONG_ROW;
		}
	}

	function pickMod(index:Int)
	{
		index = FlxMath.wrap(index, 0, mods.length - 1);
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		category = mods[index].folder;
		backend.FreezeLog.note = 'Freeplay: picked mod ${mods[index].name}';
		curSelected = 0;
		search.text = '';
		var top:Float = index * MOD_ROW;
		if(top < modScrollTarget) modScrollTarget = top;
		if(top + MOD_ROW > modScrollTarget + (BOTTOM - TOP) - 10) modScrollTarget = top + MOD_ROW - (BOTTOM - TOP) + 10;
		songs = []; // nothing to keep selected
		refreshList(true);
	}

	function maxModScroll():Float
		return Math.max(0, mods.length * MOD_ROW - (BOTTOM - TOP) + 10);

	function maxSongScroll():Float
		return Math.max(0, listHeight - (BOTTOM - TOP) + 10);

	// keeps the picked song on screen after a keyboard move
	function revealSong(instant:Bool = false)
	{
		var top:Float = songs.length > 0 ? tops[curSelected] : 0;
		if(top < songScrollTarget + HEADING) songScrollTarget = songs.length > 0 && headingOf(curSelected) != '' ? top - HEADING : Math.min(top, songScrollTarget);
		if(top + SONG_H > songScrollTarget + (BOTTOM - TOP) - 20) songScrollTarget = top + SONG_H - (BOTTOM - TOP) + 20;
		songScrollTarget = FlxMath.bound(songScrollTarget, 0, maxSongScroll());
		if(instant) songScroll = songScrollTarget;
	}

	function placeRows(elapsed:Float)
	{
		modScroll = FlxMath.lerp(modScrollTarget, modScroll, Math.exp(-elapsed * 14));
		for (i => row in modRows) row.place(MOD_X, TOP + 4 + i * MOD_ROW - modScroll);

		songScroll = FlxMath.lerp(songScrollTarget, songScroll, Math.exp(-elapsed * 14));
		var first:Int = 0;
		while(first < songs.length && tops[first] + SONG_ROW < songScroll) first++;
		for (s => card in cards)
		{
			var index:Int = first + s;
			card.visible = card.active = index < songs.length;
			if(!card.visible) continue;
			if(card.index != index)
			{
				card.index = index;
				var song:SongMetadata = songs[index];
				card.show(song.songName, song.songCharacter, song.folder, modName(song.folder), song.codename != null, multiplayerVerified.contains(favoriteKey(song)));
				card.heading.text = headingOf(index);
				card.charts = chartsOf(song);
				card.codename = song.codename != null;
				card.bump = backend.ChartRating.bump(song.folder, song.codename != null ? song.codename.id : song.songName);
			}
			card.showMeter(index == curSelected && Difficulty.list.length > 0 ? Paths.formatToSongPath(Difficulty.getString(curDifficulty, false)) : null);
			card.place(SONG_X, TOP + 4 + tops[index] - songScroll);
			card.showStar(isFavorite(songs[index]), elapsed);
			card.highlight(index == curSelected);
		}
		if(starting != null) Mods.currentModDirectory = starting.folder; // a song is loading: its mod, not the selected row's (LAN: the other player's pick)
		else if(songs.length > 0) Mods.currentModDirectory = songs[curSelected].folder;
	}

	var instPlaying:Int = -1;
	public static var vocals:FlxSound = null;
	public static var opponentVocals:FlxSound = null;
	var holdTime:Float = 0;

	var stopMusicPlay:Bool = false;
	override function update(elapsed:Float)
	{
		if(WeekData.weeksList.length < 1)
			return;

		MegaAchievements.freeplay(elapsed);
		search.active = !player.playingMusic; // a search would change the list under the music player
		if (FlxG.sound.music.volume < 0.7)
			FlxG.sound.music.volume += 0.5 * elapsed;

		lerpScore = Math.floor(FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 24)));
		lerpRating = FlxMath.lerp(intendedRating, lerpRating, Math.exp(-elapsed * 12));

		if (Math.abs(lerpScore - intendedScore) <= 10)
			lerpScore = intendedScore;
		if (Math.abs(lerpRating - intendedRating) <= 0.01)
			lerpRating = intendedRating;

		var ratingSplit:Array<String> = Std.string(CoolUtil.floorDecimal(lerpRating * 100, 2)).split('.');
		if(ratingSplit.length < 2) //No decimals, add an empty space
			ratingSplit.push('');

		while(ratingSplit[1].length < 2) //Less than 2 decimals in it, add decimals then
			ratingSplit[1] += '0';

		// typing in the search box: keys are letters, not menu controls (and ESCAPE/ENTER only leave the box)
		if(PsychUIInputText.focusOn == search && (backend.Lan.pendingSong != null || backend.Lan.pendingWheel != null)) PsychUIInputText.focusOn = null; // LAN play: their song starts
		var searching:Bool = PsychUIInputText.focusOn == search;
		if(searching || searchWasOn)
		{
			if(searching && FlxG.keys.justPressed.ESCAPE) PsychUIInputText.focusOn = null;
			searchWasOn = PsychUIInputText.focusOn == search;
			ClientPrefs.toggleVolumeKeys(!searchWasOn);
			searchHint.visible = search.text.length < 1 && !searchWasOn;
			if(!player.playingMusic) mouseControls();
			clickedPicked = false;
			placeRows(elapsed);
			super.update(elapsed);
			return;
		}

		var shiftMult:Int = 1;
		if(FlxG.keys.pressed.SHIFT) shiftMult = 3;

		if (!player.playingMusic)
		{
			if(isCodename()) scoreText.text = 'CODENAME ENGINE SONG';
			else scoreText.text = Language.getPhrase('personal_best', 'PERSONAL BEST: {1} ({2}%)', [lerpScore, ratingSplit.join('.')]);
			positionHighscore();

			if(songs.length > 1)
			{
				if(FlxG.keys.justPressed.HOME)
				{
					changeSelection(-curSelected);
					holdTime = 0;
				}
				else if(FlxG.keys.justPressed.END)
				{
					changeSelection(songs.length - 1 - curSelected);
					holdTime = 0;
				}
				if (controls.UI_UP_P)
				{
					changeSelection(-shiftMult);
					holdTime = 0;
				}
				if (controls.UI_DOWN_P)
				{
					changeSelection(shiftMult);
					holdTime = 0;
				}

				if(controls.UI_DOWN || controls.UI_UP)
				{
					var checkLastHold:Int = Math.floor((holdTime - 0.5) * 10);
					holdTime += elapsed;
					var checkNewHold:Int = Math.floor((holdTime - 0.5) * 10);

					if(holdTime > 0.5 && checkNewHold - checkLastHold > 0)
						changeSelection((checkNewHold - checkLastHold) * (controls.UI_UP ? -shiftMult : shiftMult));
				}
			}

			if (controls.UI_LEFT_P)
			{
				changeDiff(-1);
				_updateSongLastDifficulty();
			}
			else if (controls.UI_RIGHT_P)
			{
				changeDiff(1);
				_updateSongLastDifficulty();
			}

			if(FlxG.keys.justPressed.Q || FlxG.keys.justPressed.E)
			{
				var cur:Int = Std.int(Math.max(0, Lambda.findIndex(mods, m -> m.folder == category)));
				pickMod(cur + (FlxG.keys.justPressed.Q ? -1 : 1));
			}
			else if(FlxG.keys.justPressed.F && songs.length > 0)
				toggleFavorite(curSelected);
			else if(FlxG.keys.justPressed.TAB)
				PsychUIInputText.focusOn = search;
			else if(FlxG.keys.justPressed.W && backend.Lan.connected && lanMayPick())
				spinWheel();

			mouseControls();
		}

		if (controls.BACK)
		{
			if (player.playingMusic)
			{
				FlxG.sound.music.stop();
				destroyFreeplayVocals();
				FlxG.sound.music.volume = 0;
				instPlaying = -1;

				player.playingMusic = false;
				player.switchPlayMusic();

				FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
				FlxTween.tween(FlxG.sound.music, {volume: 1}, 1);
			}
			else
			{
				persistentUpdate = false;
				FlxG.sound.play(Paths.sound('cancelMenu'));
				MusicBeatState.switchState(backend.Lan.connected || backend.Lan.hosting ? new states.LobbyState() : new MainMenuState()); // LAN play: Freeplay picks the lobby's songs
			}
		}

		if(songs.length < 1) {} // nothing found: only the search, the mods and BACK work
		else if(FlxG.keys.justPressed.CONTROL && !player.playingMusic && !backend.Lan.connected) // LAN: no gameplay changers in a match
		{
			persistentUpdate = false;
			openSubState(new GameplayChangersSubstate());
		}
		else if(isCodename() && controls.RESET && !player.playingMusic) {} // for Psych's scores
		else if(FlxG.keys.justPressed.SPACE)
		{
			if(instPlaying != curSelected && !player.playingMusic)
			{
				destroyFreeplayVocals();
				FlxG.sound.music.volume = 0;

				Mods.currentModDirectory = songs[curSelected].folder;
				backend.FreezeLog.note = 'Freeplay: listening to ${songs[curSelected].folder}/${songs[curSelected].songName}';
				if(isCodename()) listenCodename(songs[curSelected]);
				else {
				var poop:String = Highscore.formatSong(songs[curSelected].songName.toLowerCase(), curDifficulty);
				Song.loadFromJson(poop, songs[curSelected].songName.toLowerCase());
				Paths.streamSounds = true;
				if (PlayState.SONG.needsVoices)
				{
					vocals = new FlxSound();
					try
					{
						var playerVocals:String = getVocalFromCharacter(PlayState.SONG.player1);
						var loadedVocals = Paths.voices(PlayState.SONG.song, (playerVocals != null && playerVocals.length > 0) ? playerVocals : 'Player');
						if(loadedVocals == null) loadedVocals = Paths.voices(PlayState.SONG.song);
						
						if(loadedVocals != null && loadedVocals.length > 0)
						{
							vocals.loadEmbedded(loadedVocals);
							FlxG.sound.list.add(vocals);
							vocals.persist = vocals.looped = true;
							vocals.volume = 0.8;
							vocals.play();
							vocals.pause();
						}
						else vocals = FlxDestroyUtil.destroy(vocals);
					}
					catch(e:Dynamic)
					{
						vocals = FlxDestroyUtil.destroy(vocals);
					}
					
					opponentVocals = new FlxSound();
					try
					{
						//trace('please work...');
						var oppVocals:String = getVocalFromCharacter(PlayState.SONG.player2);
						var loadedVocals = Paths.voices(PlayState.SONG.song, (oppVocals != null && oppVocals.length > 0) ? oppVocals : 'Opponent');
						
						if(loadedVocals != null && loadedVocals.length > 0)
						{
							opponentVocals.loadEmbedded(loadedVocals);
							FlxG.sound.list.add(opponentVocals);
							opponentVocals.persist = opponentVocals.looped = true;
							opponentVocals.volume = 0.8;
							opponentVocals.play();
							opponentVocals.pause();
							//trace('yaaay!!');
						}
						else opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
					}
					catch(e:Dynamic)
					{
						//trace('FUUUCK');
						opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
					}
				}

				FlxG.sound.playMusic(Paths.inst(PlayState.SONG.song), 0.8);
				Paths.streamSounds = false;
				}
				FlxG.sound.music.pause();
				instPlaying = curSelected;

				player.playingMusic = true;
				player.curTime = 0;
				player.switchPlayMusic();
				player.pauseOrResume(true);
			}
			else if (instPlaying == curSelected && player.playingMusic)
			{
				player.pauseOrResume(!player.playing);
			}
		}
		else if ((controls.ACCEPT || clickedPicked) && !player.playingMusic && (!backend.Lan.connected || lanMayPick()))
		{
			var selected:SongMetadata = songs[curSelected];
			var path:String = Paths.formatToSongPath(selected.songName);
			var versions:Array<SongMetadata> = [selected];
			for (song in allSongs)
				if(Paths.formatToSongPath(song.songName) == path && !Lambda.exists(versions, v -> v.folder == song.folder))
					versions.push(song);

			if(versions.length > 1)
			{
				persistentUpdate = false;
				openSubState(new substates.ChoiceSubState('"${selected.songName}" is in ${versions.length} mods', 'Which version do you want to play?',
					[for (v in versions) v.folder.length > 0 ? v.folder : "Friday Night Funkin' (base game)"], num -> pickVersion(versions[num])));
			}
			else pickVersion(selected);
		}
		else if(controls.RESET && !player.playingMusic)
		{
			persistentUpdate = false;
			openSubState(new ResetScoreSubState(songs[curSelected].songName, curDifficulty, songs[curSelected].songCharacter));
			FlxG.sound.play(Paths.sound('scrollMenu'));
		}
		clickedPicked = false;
		lanText.text = backend.Lan.summary();
		if(backend.Lan.spinOnOpen && subState == null && backend.Lan.canPick())
		{
			backend.Lan.spinOnOpen = false;
			spinWheel();
		}
		else if(backend.Lan.pendingWheel != null && subState == null)
		{
			var wheel = backend.Lan.pendingWheel;
			backend.Lan.pendingWheel = null;
			persistentUpdate = false;
			openSubState(new substates.WheelSubState(wheel.names, wheel.pick, wheel.from, null)); // their game starts the song it lands on
		}
		else if(backend.Lan.pendingSong != null && subState == null) lanSong();
		else if(backend.Lan.repick != null && subState == null && backend.Lan.canPick()) // they downloaded my song's mod: it starts again
		{
			var again:Array<String> = backend.Lan.repick;
			backend.Lan.repick = null;
			var song:SongMetadata = Lambda.find(allSongs, s -> s.folder == again[0] && s.songName == again[1]);
			if(song != null) playSong(song, again[2]);
		}

		placeRows(elapsed);
		super.update(elapsed);
	}

	// LAN play: a wheel of both players' favorites (or one's, if the other has none, or every song both have on its hardest difficulty)
	function spinWheel()
	{
		function both(s:SongMetadata):Bool return backend.Lan.rivalSongs == null || backend.Lan.rivalSongs.contains(favoriteKey(s));
		var pool:Array<SongMetadata> = [for (s in allSongs) if((isFavorite(s) || backend.Lan.rivalFavorites.contains(favoriteKey(s))) && (both(s) || backend.Lan.rivalTakes(s.folder))) s];
		var from:String = 'favorites';
		if(pool.length < 1)
		{
			pool = [for (s in allSongs) if(both(s)) s];
			from = 'all songs, hardest difficulty';
		}
		if(pool.length < 1) return;
		var pick:Int = FlxG.random.int(0, pool.length - 1);
		var names:Array<String> = [for (s in pool) s.songName];
		backend.Lan.send(['wheel', pick, haxe.Json.stringify(names), from]);
		persistentUpdate = false;
		openSubState(new substates.WheelSubState(names, pick, from, function() {
			loadDifficulties(pool[pick]);
			playSong(pool[pick], Difficulty.list[Difficulty.list.length - 1]);
		}));
	}

	// LAN play: whether this player picks; if not, says who does
	function lanMayPick():Bool
	{
		if(backend.Lan.canPick()) return true;
		backend.Lan.status = backend.Lan.pickText();
		FlxG.sound.play(Paths.sound('cancelMenu'));
		return false;
	}

	// LAN play: starts the song the other player picked
	function lanSong()
	{
		var picked:Array<String> = backend.Lan.pendingSong;
		backend.Lan.pendingSong = null;
		var song:SongMetadata = Lambda.find(allSongs, s -> s.folder == picked[0] && s.songName == picked[1]);
		var canGet:Bool = backend.LanFiles.canGet(picked[0], picked[4]); // their game can send it, over the LAN
		var other:Bool = song != null && canGet && backend.LanFiles.differs(picked[0], picked[1], picked[4]); // theirs isn't my copy: older, or their own cover
		if(song == null || other)
		{
			var why:String = other ? '' : backend.Lan.whyMissing(picked[0]);
			backend.Lan.missing(picked[1], why, picked[0]);
			backend.Lan.status = other ? 'They picked ${picked[1]}: their copy is not the same as yours' : 'They picked ${picked[1]}, which you do not have';
			if(why == 'fixes') // the fixes come with the game: on they go, no question
			{
				if(!backend.MegaUpdater.fixNow(picked[0]))
					backend.Lan.status = 'They picked ${picked[1]}, which needs MegaMix\'s fixes to ${picked[0]}: they could not be added';
				else
				{
					Mods.updatedOnState = false;
					Mods.pushGlobalMods();
					Mods.loadTopMod();
					backend.Lan.status = 'Added MegaMix\'s fixes to ${picked[0]}, which has ${picked[1]}';
					backend.Lan.gettingMod('done'); // the picker's game picks it again
					return MusicBeatState.switchState(new states.LobbyState()); // Freeplay's list is from before: the lobby opens a new one with their pick
				}
			}
			if(canGet && (other || backend.BotPlayer.on || backend.Lan.modsToGet(picked[0]) == null)) return backend.LanFiles.get(picked[0], picked[1], other); // a mod from the mod list comes from its maker; the bot game takes the LAN copy, as nobody answers its offers
			backend.Lan.withCatalog(function()
			{
				var mods:Array<Dynamic> = backend.Lan.modsToGet(picked[0]);
				if(FlxG.state != this || subState != null) return;
				if(mods == null) // nothing to offer: say why, rather than nothing
				{
					if(why == 'song') backend.Lan.status += '. Your ${picked[0]} has no such song: is your MegaMix up to date?';
					else if(picked[4] != null && picked[4].length > 0 && !canGet) backend.Lan.status += '. Their game can send it only over a home network';
					return;
				}
				persistentUpdate = false; // a mod from the mod list (or a newer version of it): offer to download it
				openSubState(new substates.ModOfferSubState(picked[1], picked[2], picked[3] == '1', mods, picked[0]));
			});
			return;
		}
		if(~/[\/\\]|\.\./.match(picked[2])) // a difficulty is a name, not a path
		{
			backend.Lan.cantLoad(picked[1], 'the difficulty "${picked[2]}" is not a name');
			return;
		}
		if(player.playingMusic)
		{
			FlxG.sound.music.stop();
			destroyFreeplayVocals();
			player.playingMusic = false;
			player.switchPlayMusic();
		}
		if(song.codename != null && backend.Lan.matchSpeed != 1) // their game plays it in Psych at the lobby's speed; Codename plays songs at 1x
		{
			backend.Lan.cantLoad('${picked[1]} (a Codename song here, which plays at 1x only)');
			return;
		}
		lanPicked = true; // theirs: not to be sent back
		playSong(song, picked[2]);
		lanPicked = false;
	}
	var lanPicked:Bool = false;
	var starting:SongMetadata = null; // the song being started, whose mod must stay current until PlayState loads it

	function isCodename():Bool
		return songs.length > 0 && songs[curSelected].codename != null;

	/** A Codename song's audio is in songs/<id>/song/: Inst and Voices, maybe one per difficulty (Inst-hard.ogg). **/
	function listenCodename(song:SongMetadata)
	{
		var dir:String = Paths.mods('${song.folder}/songs/${song.codename.id}/song/');
		var diff:String = Difficulty.getString(curDifficulty, false).toLowerCase();
		function file(name:String):String
		{
			for (path in ['$dir$name-$diff.ogg', '$dir$name.ogg']) if(FileSystem.exists(path)) return path;
			return null;
		}
		var voices:String = file('Voices');
		if(voices != null)
		{
			vocals = new FlxSound().loadEmbedded(openfl.media.Sound.fromAudioBuffer(lime.media.AudioBuffer.fromFile(voices, true)));
			FlxG.sound.list.add(vocals);
			vocals.persist = vocals.looped = true;
			vocals.volume = 0.8;
			vocals.play();
			vocals.pause();
		}
		var inst:String = file('Inst');
		if(inst != null) FlxG.sound.playMusic(openfl.media.Sound.fromAudioBuffer(lime.media.AudioBuffer.fromFile(inst, true)), 0.8);
	}

	var clickedPicked:Bool = false; // the picked song was clicked again: play it
	function mouseControls()
	{
		var inColumns:Bool = FlxG.mouse.y > TOP - 10 && FlxG.mouse.y < BOTTOM;
		var overMods:Bool = inColumns && FlxG.mouse.x < SONG_X - 12;
		var overSongs:Bool = inColumns && FlxG.mouse.x >= SONG_X - 12;

		if(FlxG.mouse.wheel != 0)
		{
			if(overMods) modScrollTarget = FlxMath.bound(modScrollTarget - FlxG.mouse.wheel * MOD_ROW * 2, 0, maxModScroll());
			else songScrollTarget = FlxMath.bound(songScrollTarget - FlxG.mouse.wheel * SONG_ROW, 0, maxSongScroll());
		}

		for (i => row in modRows) row.hover(overMods && FlxG.mouse.overlaps(row.bg));
		var hovered:Int = -1;
		var star:Int = -1;
		for (card in cards)
		{
			var over:Bool = overSongs && card.visible && FlxG.mouse.overlaps(card.bg);
			card.hovered = over;
			if(over) hovered = card.index;
			card.starHovered = over && FlxG.mouse.overlaps(card.star);
			if(card.starHovered) star = card.index;
		}

		if(!FlxG.mouse.justPressed) return;
		if(overMods)
		{
			for (i => row in modRows) if(FlxG.mouse.overlaps(row.bg)) pickMod(i);
		}
		else if(star > -1) toggleFavorite(star);
		else if(hovered == curSelected) clickedPicked = true;
		else if(hovered > -1) changeSelection(hovered - curSelected);
		else if(FlxG.mouse.overlaps(diffText) && Difficulty.list.length > 1)
		{
			changeDiff(FlxG.mouse.x < diffText.x + diffText.width / 2 ? -1 : 1);
			_updateSongLastDifficulty();
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		}
	}

	// A remake with the original song in it too (data/<song>/<song>-2022.json) asks which of the two to play
	function pickVersion(song:SongMetadata)
	{
		var path:String = Paths.formatToSongPath(song.songName);
		if(song.codename != null || !FileSystem.exists(Paths.mods('${song.folder}/data/$path/$path-2022.json'))
			|| !FileSystem.exists(Paths.mods('${song.folder}/songs/$path-2022/Inst.ogg'))) return playSong(song);

		persistentUpdate = false;
		openSubState(new substates.ChoiceSubState('"${song.songName}" has two versions', 'Which version do you want to play?',
			['2022', '2026 (Unofficial)'], num -> playSong(song, num == 0 ? '2022' : null)));
	}

	function playSong(song:SongMetadata, ?difficulty:String)
	{
			backend.FreezeLog.note = 'Freeplay: started ${song.folder}/${song.songName}';
			persistentUpdate = false;
			if(song != songs[curSelected])
			{
				var diff:String = Difficulty.getString(curDifficulty, false);
				loadDifficulties(song);
				curDifficulty = Std.int(Math.max(0, Difficulty.list.indexOf(diff)));
			}

			if(difficulty != null)
			{
				loadDifficulties(song);
				Difficulty.copyFrom([difficulty]);
				curDifficulty = 0;
			}

			if(backend.Lan.connected && !lanPicked && !backend.Lan.pickSong(song.folder, song.songName, Difficulty.getString(curDifficulty, false), song.codename != null)) return; // LAN: only the one who picks

			#if CODENAME_ALLOWED
			if(song.codename != null)
			{
				stopMusicPlay = true;
				destroyFreeplayVocals();
				return backend.CodenameRuntime.start(song.folder, {name: song.codename.id, difficulty: Difficulty.getString(curDifficulty, false)}, () -> backend.Lan.connected || backend.Lan.hosting ? new LobbyState() : new FreeplayState()); // LAN: back to the lobby
			}
			#end

			var songLowercase:String = Paths.formatToSongPath(song.songName);
			var poop:String = Highscore.formatSong(songLowercase, curDifficulty);

			try
			{
				Song.loadFromJson(poop, songLowercase);
				PlayState.isStoryMode = false;
				PlayState.storyDifficulty = curDifficulty;

				trace('CURRENT WEEK: ' + WeekData.getWeekFileName());
			}
			catch(e:haxe.Exception)
			{
				trace('ERROR! ${e.message}');

				var errorStr:String = e.message;
				if(errorStr.contains('There is no TEXT asset with an ID of')) errorStr = 'Missing file: ' + errorStr.substring(errorStr.indexOf(songLowercase), errorStr.length-1); //Missing chart
				else errorStr += '\n\n' + e.stack;

				if(backend.Lan.connected) backend.Lan.cantLoad(song.songName, errorStr); // the other player isn't left waiting for it
				missingText.text = 'ERROR WHILE LOADING CHART:\n$errorStr';
				missingText.screenCenter(Y);
				missingText.visible = true;
				missingTextBG.visible = true;
				FlxG.sound.play(Paths.sound('cancelMenu'));
				return;
			}

			@:privateAccess
			if(PlayState._lastLoadedModDirectory != Mods.currentModDirectory)
			{
				trace('CHANGED MOD DIRECTORY, RELOADING STUFF');
				Paths.freeGraphicsFromMemory();
			}
			starting = song;
			LoadingState.prepareToSong();
			LoadingState.loadAndSwitchState(new PlayState());
			#if !SHOW_LOADING_SCREEN FlxG.sound.music.stop(); #end
			stopMusicPlay = true;

			destroyFreeplayVocals();
			#if (MODS_ALLOWED && DISCORD_ALLOWED)
			DiscordClient.loadModRPC();
			#end
	}

	// Every chart of a song, by difficulty, for the difficulty meter
	static function chartsOf(song:SongMetadata):Array<{diff:String, path:String}>
	{
		var list:Array<{diff:String, path:String}> = [];
		if(song.codename != null)
		{
			var dir:String = Paths.mods('${song.folder}/songs/${song.codename.id}/charts/');
			if(FileSystem.exists(dir))
				for (file in FileSystem.readDirectory(dir))
					if(file.toLowerCase().endsWith('.json')) list.push({diff: file.substr(0, file.length - 5).toLowerCase(), path: dir + file});
			return list;
		}
		Mods.currentModDirectory = song.folder;
		var name:String = Paths.formatToSongPath(song.songName);
		var dir:String = Paths.modFolders('data/$name');
		if(!FileSystem.exists(dir)) dir = haxe.io.Path.directory(Paths.json('$name/$name'));
		if(FileSystem.exists(dir) && FileSystem.isDirectory(dir))
			for (file in FileSystem.readDirectory(dir))
			{
				var lower:String = file.toLowerCase();
				if(lower == '$name.json') list.push({diff: 'normal', path: '$dir/$file'});
				else if(lower.startsWith('$name-') && lower.endsWith('.json')) list.push({diff: lower.substring(name.length + 1, lower.length - 5), path: '$dir/$file'});
			}
		return list;
	}

	// Points the engine at the song's mod and lists only the difficulties it has a chart for
	public static function loadDifficulties(song:SongMetadata)
	{
		Mods.currentModDirectory = song.folder;
		PlayState.storyWeek = song.week;
		if(song.codename != null) return Difficulty.copyFrom(song.codename.difficulties);
		Difficulty.loadFromWeek();

		var path:String = Paths.formatToSongPath(song.songName);
		var playable:Array<String> = [];
		for (i => diff in Difficulty.list)
			if(FileSystem.exists(Paths.json('$path/$path' + Difficulty.getFilePath(i))))
				playable.push(diff);
		if(playable.length < 1) // the week lists difficulties the song doesn't have, so go by its charts
		{
			var folder:String = Paths.modFolders('data/$path');
			if(FileSystem.exists(folder))
				for (file in FileSystem.readDirectory(folder))
				{
					var name:String = file.toLowerCase();
					if(name == '$path.json') playable.push('Normal');
					else if(name.startsWith('$path-') && name.endsWith('.json')) playable.push(name.substring(path.length + 1, name.length - 5));
				}
		}
		if(playable.length > 0) Difficulty.copyFrom(playable);
	}
	
	function getVocalFromCharacter(char:String)
	{
		try
		{
			var path:String = Paths.getPath('characters/$char.json', TEXT);
			#if MODS_ALLOWED
			var character:Dynamic = Json.parse(File.getContent(path));
			#else
			var character:Dynamic = Json.parse(Assets.getText(path));
			#end
			return character.vocals_file;
		}
		catch (e:Dynamic) {}
		return null;
	}

	public static function destroyFreeplayVocals() {
		if(vocals != null) vocals.stop();
		vocals = FlxDestroyUtil.destroy(vocals);

		if(opponentVocals != null) opponentVocals.stop();
		opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
	}

	function changeDiff(change:Int = 0)
	{
		if (player.playingMusic || songs.length < 1)
			return;

		curDifficulty = FlxMath.wrap(curDifficulty + change, 0, Difficulty.list.length-1);
		#if !switch
		intendedScore = Highscore.getScore(songs[curSelected].songName, curDifficulty);
		intendedRating = Highscore.getRating(songs[curSelected].songName, curDifficulty);
		#end

		lastDifficultyName = Difficulty.getString(curDifficulty, false);
		var displayDiff:String = Difficulty.getString(curDifficulty);
		if (Difficulty.list.length > 1)
			diffText.text = '< ' + displayDiff.toUpperCase() + ' >';
		else
			diffText.text = displayDiff.toUpperCase();

		positionHighscore();
		missingText.visible = false;
		missingTextBG.visible = false;
	}

	function changeSelection(change:Int = 0, playSound:Bool = true)
	{
		if (player.playingMusic || songs.length < 1)
			return;

		curSelected = FlxMath.wrap(curSelected + change, 0, songs.length-1);
		revealSong();
		_updateSongLastDifficulty();
		if(playSound) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);

		var newColor:Int = songs[curSelected].color;
		if(newColor != intendedColor)
		{
			intendedColor = newColor;
			FlxTween.cancelTweensOf(bg);
			FlxTween.color(bg, 1, bg.color, intendedColor);
		}

		backend.FreezeLog.note = 'Freeplay: selected ${songs[curSelected].folder}/${songs[curSelected].songName}';
		loadDifficulties(songs[curSelected]);

		var savedDiff:String = songs[curSelected].lastDifficulty;
		var lastDiff:Int = Difficulty.list.indexOf(lastDifficultyName);
		if(savedDiff != null && !Difficulty.list.contains(savedDiff) && Difficulty.list.contains(savedDiff))
			curDifficulty = Math.round(Math.max(0, Difficulty.list.indexOf(savedDiff)));
		else if(Difficulty.hardest() > -1)
			curDifficulty = Difficulty.hardest();
		else if(lastDiff > -1)
			curDifficulty = lastDiff;
		else if(Difficulty.list.contains(Difficulty.getDefault()))
			curDifficulty = Difficulty.list.indexOf(Difficulty.getDefault());
		else
			curDifficulty = 0;

		changeDiff();
		_updateSongLastDifficulty();
	}

	inline private function _updateSongLastDifficulty()
		if(songs.length > 0) songs[curSelected].lastDifficulty = Difficulty.getString(curDifficulty, false);

	private function positionHighscore()
	{
		scoreText.x = FlxG.width - scoreText.width - 24;
		diffText.x = FlxG.width - diffText.width - 24;
	}

	override function destroy():Void
	{
		super.destroy();
		backend.ChartRating.save();

		if(PsychUIInputText.focusOn == search) PsychUIInputText.focusOn = null;
		ClientPrefs.toggleVolumeKeys(true);
		FlxG.mouse.visible = false;
		FlxG.autoPause = ClientPrefs.data.autoPause;
		if (!FlxG.sound.music.playing && !stopMusicPlay)
			FlxG.sound.playMusic(Paths.music('freakyMenu'));
	}
}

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

class SongMetadata
{
	public var songName:String = "";
	public var week:Int = 0;
	public var songCharacter:String = "";
	public var color:Int = -7179779;
	public var folder:String = "";
	public var lastDifficulty:String = null;
	public var order:Int = 0; // among its mod's songs
	public var section:String = '';
	public var codename:CodenameSong = null; // set if it's a Codename Engine mod's

	public function new(song:String, week:Int, songCharacter:String, color:Int)
	{
		this.songName = song;
		this.week = week;
		this.songCharacter = songCharacter;
		this.color = color;
		this.folder = Mods.currentModDirectory;
		if(this.folder == null) this.folder = '';
	}
}
