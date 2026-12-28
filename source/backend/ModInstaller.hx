package backend;

import haxe.Json;
import haxe.io.Path;

enum ModKind
{
	PSYCH;
	PSYCH_GAME; // a standalone game's "assets" folder
	CODENAME;
	VSLICE;
	LEATHER;
}

typedef FoundMod = {dir:String, name:String, kind:ModKind};

/**
 * Turns a dropped mod folder, whole FNF game folder or archive into folders inside "mods/".
 * Big media files are hard linked (no extra disk space) and the rest is copied, so the source is never modified.
 * Runs on a background thread: nothing in here may touch Flixel.
**/
#if (cpp && windows)
@:cppFileCode('extern "C" __declspec(dllimport) int __stdcall CreateHardLinkW(const wchar_t*, const wchar_t*, void*);')
#elseif (cpp && (mac || linux))
@:cppFileCode('#include <unistd.h>')
#end
class ModInstaller
{
	static final TEMP:String = 'install_temp';
	static final installing:sys.thread.Mutex = new sys.thread.Mutex(); // a dropped file and a download use the same temporary folders
	static final BUILDING:String = 'install_temp_build';

	static final LINKED:Array<String> = ['png', 'jpg', 'ogg', 'mp3', 'wav', 'mp4', 'webm', 'mkv', 'ttf', 'otf'];
	static final SKIPPED:Array<String> = ['exe', 'dll', 'ndll', 'bat', 'cmd', 'ps1', 'vbs', 'lnk', 'msi', 'url', 'zip', 'rar', '7z', 'fla', 'psd', 'flp', 'xcf', 'aep'];
	static final GENERIC_NAMES:Array<String> = ['bin', 're', 'mods', 'assets', 'export', 'release', 'windows', 'game'];
	static final VANILLA_SONGS:Array<String> = ['2hot', 'blammed', 'blazin', 'bopeebo', 'cocoa', 'dad-battle', 'dadbattle', 'darnell', 'eggnog', 'fresh', 'guns', 'high', 'lit-up', 'milf', 'monster',
		'philly-nice', 'pico', 'roses', 'satin-panties', 'senpai', 'south', 'spookeez', 'stress', 'test', 'thorns', 'tutorial', 'ugh', 'winter-horrorland'];

	/** Returns the names of the installed mods. `log` is called from the installing thread. **/
	public static function install(source:String, log:String->Void):Array<String>
	{
		installing.acquire();
		var installed:Array<String> = [];
		try
		{
			source = fullPath(source);
			if(!FileSystem.exists(source)) throw new haxe.Exception('Could not find $source');
			if((source + '/').toLowerCase().startsWith(fullPath('mods').toLowerCase() + '/'))
				throw new haxe.Exception('That is already in the mods folder.');

			deleteFolder(TEMP);
			if(!FileSystem.isDirectory(source)) source = extract(source, log);

			var found:Array<FoundMod> = [];
			findMods(source, found, 3);
			if(found.length < 1) log('No FNF mod that can be installed was found in ${Path.withoutDirectory(source)}.');
			for (mod in found)
				if(installMod(mod, log)) installed.push(mod.name);
		}
		catch(e:haxe.Exception)
		{
			log(e.message);
			trace(e.details());
		}
		deleteFolder(TEMP);
		installing.release();
		return installed;
	}

	static function installMod(mod:FoundMod, log:String->Void):Bool
	{
		var target:String = Paths.mods(mod.name);
		// only if the game will then also play it with Codename, not one that looks like Psych's too
		var native:Bool = #if CODENAME_ALLOWED mod.kind == CODENAME && ModRuntime.detect(mod.dir).runtime == CODENAME #else false #end;
		var converted:String = null;
		if(native && isDir('$target/codename')) // beside the one that was converted to Psych before
		{
			converted = mod.name;
			mod.name += ' (Codename)';
			target = Paths.mods(mod.name);
		}
		if(FileSystem.exists(target))
		{
			log('${mod.name}: already installed');
			return false;
		}

		log('${mod.name}: installing (${kindName(mod.kind)})...');
		// Put together somewhere else first, so a failed install never leaves half a mod behind
		deleteFolder(BUILDING);
		try
		{
			FileSystem.createDirectory(BUILDING);
			switch(mod.kind)
			{
				case PSYCH:
					addItem(mod.dir, BUILDING);
					for (game in [Path.directory(mod.dir), Path.directory(Path.directory(mod.dir))])
						if(isDir('$game/mods') && isDir('$game/assets')) addGameExtras('$game/assets', BUILDING);
				case PSYCH_GAME: addGameAssets(mod.dir, BUILDING);
				case CODENAME: if(native) addItem(mod.dir, BUILDING); else ModConverter.codename(mod.dir, BUILDING, log);
				case VSLICE: ModConverter.vslice(mod.dir, BUILDING, log);
				case LEATHER: ModConverter.leather(mod.dir, BUILDING, log);
			}

			if(native) // played as it is, so nothing of Psych's is added to it
			{
				FileSystem.rename(BUILDING, target);
				log('${mod.name}: installed. Its songs are in Freeplay, and its own menus start from the Mods menu.');
				if(converted != null)
				{
					if(FileSystem.exists('modsList.txt')) File.saveContent('modsList.txt', [for (line in CoolUtil.coolTextFile('modsList.txt')) line == '$converted|1' ? '$converted|0' : line].join(String.fromCharCode(10)));
					log('$converted: the one that was converted to Psych Engine is turned off now. The Mods menu can turn it on again.');
				}
				return true;
			}

			if(!FileSystem.exists('$BUILDING/pack.json'))
				File.saveContent('$BUILDING/pack.json', Json.stringify({name: mod.name, description: 'Installed from a ${kindName(mod.kind)}.', color: [146, 113, 253]}, '\t'));
			addMissingWeek(BUILDING, mod.name);
			FileSystem.rename(BUILDING, target);
			log('${mod.name}: installed');
			if(mod.kind != PSYCH)
				log('${mod.name}: WARNING: this is not a Psych Engine port, so there is a high chance it will not work right.\n  If it breaks, look for a Psych Engine port of it instead.');
			return true;
		}
		catch(e:haxe.Exception)
		{
			log('${mod.name}: FAILED, ${e.message}');
			trace(e.details());
			deleteFolder(BUILDING);
		}
		return false;
	}

	/**
	 * Makes a mod from its makers' download. `recipe` has files.txt, with where each file comes from and goes to,
	 * and mod, with the files that aren't in the download.
	**/
	public static function rebuild(archive:String, name:String, recipe:String)
	{
		installing.acquire();
		deleteFolder(TEMP);
		deleteFolder(BUILDING);
		try
		{
			var files:Array<Array<String>> = [for (line in File.getContent('$recipe/files.txt').trim().split('\n')) line.trim().split('\t')];
			var root:String = folderWith(extract(fullPath(archive), _ -> {}), files[0][0], 3);
			for (file in files)
			{
				if(root == null || !FileSystem.exists('$root/${file[0]}')) throw new haxe.Exception('its makers changed the download: ${file[0]} is missing');
				addItem('$root/${file[0]}', '$BUILDING/${file[1]}');
			}
			if(isDir('$recipe/mod')) addItem('$recipe/mod', BUILDING);
			FileSystem.rename(BUILDING, Paths.mods(name));
		}
		catch(e:haxe.Exception)
		{
			deleteFolder(TEMP);
			deleteFolder(BUILDING);
			installing.release();
			throw e;
		}
		deleteFolder(TEMP);
		installing.release();
	}

	static function folderWith(dir:String, file:String, depth:Int):String
	{
		if(FileSystem.exists('$dir/$file')) return dir;
		if(depth > 0)
			for (sub in subfolders(dir))
			{
				var found:String = folderWith('$dir/$sub', file, depth - 1);
				if(found != null) return found;
			}
		return null;
	}

	static function extract(archive:String, log:String->Void):String
	{
		log('Extracting ${Path.withoutDirectory(archive)}...');
		var target:String = '$TEMP/' + safeName(Path.withoutExtension(Path.withoutDirectory(archive)));
		FileSystem.createDirectory(target);
		// the system's own tar (bsdtar on Windows and Mac) reads zip, rar and 7z, and refuses entries that point outside the target folder
		if(run(MegaUpdater.tool('tar'), ['-xf', archive, '-C', target]) != 0)
			throw new haxe.Exception('Could not extract that file. Extract it yourself and drop the folder instead.');
		return target;
	}

	static function kindName(kind:ModKind):String
	{
		return switch(kind)
		{
			case PSYCH: 'Psych Engine mod';
			case PSYCH_GAME: 'standalone game, without effects built into its .exe';
			case CODENAME: 'Codename Engine mod';
			case VSLICE: 'base game mod, without scripted effects';
			case LEATHER: 'Leather Engine mod, without scripted effects';
		}
	}

	// ---- finding mods ----

	static function findMods(dir:String, found:Array<FoundMod>, depth:Int)
	{
		var hasMods:Bool = isDir('$dir/mods');
		var hasAssets:Bool = isDir('$dir/assets');
		if(!hasMods && !hasAssets)
		{
			var kind:ModKind = classify(dir);
			if(kind != null) add(found, dir, kind);
			else if(depth > 0)
				for (sub in subfolders(dir)) findMods('$dir/$sub', found, depth - 1);
			return;
		}

		if(hasMods)
		{
			var loose:ModKind = classify('$dir/mods');
			if(loose != null && (songIds('$dir/mods').length > 0 || list('$dir/mods/weeks').length > 1)) add(found, '$dir/mods', loose);
			for (sub in subfolders('$dir/mods'))
			{
				if(Mods.ignoreModFolders.contains(sub.toLowerCase())) continue;
				var kind:ModKind = classify('$dir/mods/$sub');
				if(kind != null) add(found, '$dir/mods/$sub', kind);
			}
		}

		if(hasAssets)
		{
			var kind:ModKind = classify('$dir/assets');
			if(kind == null) return;

			// Skip engines that only carry the base game, or a second copy of what their mods folder has
			var known:Array<String> = VANILLA_SONGS.copy();
			for (mod in found)
				if(mod.dir.startsWith('$dir/mods')) known = known.concat(songIds(mod.dir));
			if(Lambda.exists(songIds('$dir/assets'), song -> !known.contains(song)))
				add(found, '$dir/assets', kind == PSYCH ? PSYCH_GAME : kind);
		}
	}

	static function add(found:Array<FoundMod>, dir:String, kind:ModKind)
	{
		var parts:Array<String> = dir.split('/');
		while(parts.length > 1 && GENERIC_NAMES.contains(parts[parts.length - 1].toLowerCase())) parts.pop();

		var base:String = safeName(parts[parts.length - 1]);
		var name:String = base;
		var num:Int = 2;
		while(Lambda.exists(found, f -> f.name == name)) name = '$base (${num++})';
		found.push({dir: dir, name: name, kind: kind});
	}

	static function classify(dir:String):ModKind
	{
		if(isDir('$dir/data/song data')) return LEATHER;
		for (song in subfolders('$dir/data/songs'))
			if(FileSystem.exists('$dir/data/songs/$song/$song-metadata.json')) return VSLICE;

		var songs:Array<String> = subfolders('$dir/songs');
		for (song in songs)
			if(isDir('$dir/songs/$song/charts')) return CODENAME;
		#if CODENAME_ALLOWED if(ModRuntime.detect(dir).runtime == CODENAME) return CODENAME; #end // only menus, say

		if(songs.length > 0 && isDir('$dir/data')) return PSYCH;
		if(Lambda.exists(list('$dir/weeks'), file -> file.endsWith('.json'))) return PSYCH;
		if(FileSystem.exists('$dir/pack.json') && Lambda.exists(subfolders(dir), sub -> Mods.ignoreModFolders.contains(sub.toLowerCase()))) return PSYCH;
		return null;
	}

	static function songIds(dir:String):Array<String>
		return subfolders('$dir/songs').concat(subfolders('$dir/data/songs')).map(song -> Paths.formatToSongPath(song));

	// ---- building the mod folder ----

	// Older games spread their files over assets/, assets/preload, assets/shared and one folder per week
	static function addGameAssets(assets:String, target:String)
	{
		if(isDir('$assets/data/songData')) // Mario's Madness
			for (song in subfolders('$assets/data/songData'))
				addItem('$assets/data/songData/$song', '$target/data/$song');

		var roots:Array<String> = [assets];
		for (sub in subfolders(assets))
			if(!Mods.ignoreModFolders.contains(sub.toLowerCase()) && (isDir('$assets/$sub/images') || isDir('$assets/$sub/data')))
				roots.push('$assets/$sub');

		for (root in roots)
			for (folder in Mods.ignoreModFolders)
				if(isDir('$root/$folder')) addItem('$root/$folder', '$target/$folder');
	}

	// Files a mod's own game has that this one doesn't
	static function addGameExtras(assets:String, target:String)
	{
		for (folder in ['characters', 'custom_events', 'custom_notetypes', 'data', 'fonts', 'images', 'music', 'shaders', 'sounds', 'stages', 'videos'])
			for (root in ['$assets/shared', assets]) addExtras('$root/$folder', folder, target);
	}

	static function addExtras(from:String, path:String, target:String)
	{
		for (item in list(from))
		{
			if(FileSystem.isDirectory('$from/$item')) addExtras('$from/$item', '$path/$item', target);
			else if(!FileSystem.exists('assets/shared/$path/$item') && !FileSystem.exists('assets/$path/$item')) addItem('$from/$item', '$target/$path/$item');
		}
	}

	/** Links or copies a file or a whole folder. Files already at the target are kept. **/
	public static function addItem(from:String, to:String)
	{
		if(FileSystem.isDirectory(from))
		{
			for (item in FileSystem.readDirectory(from)) addItem('$from/$item', '$to/$item');
			return;
		}

		var ext:String = Path.extension(from).toLowerCase();
		if(SKIPPED.contains(ext) || FileSystem.exists(to)) return;

		FileSystem.createDirectory(Path.directory(to));
		if(!LINKED.contains(ext) || !hardLink(from, to)) File.copy(from, to);
	}

	// Fails harmlessly (then the file is copied) when the mod is on another drive
	#if (cpp && windows)
	@:functionCode('return CreateHardLinkW(to.wchar_str(), from.wchar_str(), 0) != 0;')
	#elseif (cpp && (mac || linux))
	@:functionCode('return ::link(from.utf8_str(), to.utf8_str()) == 0;')
	#end
	static function hardLink(from:String, to:String):Bool
		return false;

	// Songs that no visible week mentions would be unreachable, so they get a Freeplay-only week
	static function addMissingWeek(dir:String, name:String)
	{
		var listed:Array<String> = [];
		for (file in list('$dir/weeks'))
		{
			if(!file.endsWith('.json')) continue;
			var week:Dynamic = readJson('$dir/weeks/$file');
			if(week == null || week.songs == null || week.hideFreeplay == true) continue;
			var songs:Array<Dynamic> = week.songs;
			for (song in songs) listed.push(Paths.formatToSongPath('' + song[0]));
		}

		var songs:Array<Dynamic> = [];
		var diffs:Array<String> = [];
		for (folder in subfolders('$dir/songs'))
		{
			var id:String = Paths.formatToSongPath(folder);
			if(listed.contains(id)) continue;

			var chart:String = null;
			for (file in list('$dir/data/$id'))
			{
				var lower:String = file.toLowerCase();
				if(!lower.endsWith('.json') || !lower.startsWith(id)) continue;
				var diff:String = lower.substring(id.length, lower.length - 5);
				if(diff.length > 0 && !diff.startsWith('-')) continue;

				chart = '$dir/data/$id/$file';
				diff = diff.length < 2 ? 'normal' : diff.substr(1);
				if(!diffs.contains(diff)) diffs.push(diff);
			}
			if(chart != null) songs.push([folder.replace('-', ' '), songIcon(dir, chart), [146, 113, 253]]);
		}
		if(songs.length < 1) return;

		FileSystem.createDirectory('$dir/weeks');
		File.saveContent('$dir/weeks/megapack-extra.json', Json.stringify({
			songs: songs, weekCharacters: ['dad', 'bf', 'gf'], weekBackground: '', weekBefore: '', storyName: '', weekName: name,
			startUnlocked: true, hiddenUntilUnlocked: false, hideStoryMode: true, hideFreeplay: false, difficulties: difficultyList(diffs)
		}, '\t'));
	}

	public static function difficultyList(diffs:Array<String>):String
	{
		final order:Array<String> = ['easy', 'normal', 'hard'];
		diffs.sort((a, b) -> (order.contains(a) ? order.indexOf(a) : 3) - (order.contains(b) ? order.indexOf(b) : 3));
		return diffs.map(diff -> diff.charAt(0).toUpperCase() + diff.substr(1)).join(', ');
	}

	static function songIcon(dir:String, chart:String):String
	{
		var song:Dynamic = readJson(chart);
		if(song != null && song.song != null && !Std.isOfType(song.song, String)) song = song.song;
		if(song == null || song.player2 == null) return 'face';
		var char:Dynamic = readJson('$dir/characters/${song.player2}.json');
		return (char != null && char.healthicon != null) ? char.healthicon : song.player2;
	}

	// ---- files ----

	public static function readJson(path:String):Dynamic
	{
		if(!FileSystem.exists(path)) return null;
		try
		{
			var raw:String = File.getContent(path);
			if(raw.charCodeAt(0) == 0xFEFF) raw = raw.substr(1);
			var end:Int = Std.int(Math.max(raw.lastIndexOf('}'), raw.lastIndexOf(']'))); // some chart editors leave junk at the end
			return Json.parse(raw.substr(0, end + 1));
		}
		catch(e:Dynamic) trace('Unreadable JSON $path: $e');
		return null;
	}

	public static function isDir(path:String):Bool
		return FileSystem.exists(path) && FileSystem.isDirectory(path);

	public static function list(dir:String):Array<String>
		return isDir(dir) ? FileSystem.readDirectory(dir) : [];

	public static function subfolders(dir:String):Array<String>
		return list(dir).filter(item -> FileSystem.isDirectory('$dir/$item'));

	static function fullPath(path:String):String
		return Path.removeTrailingSlashes(Path.normalize(FileSystem.absolutePath(path)));

	static function safeName(name:String):String
	{
		name = ~/[<>:"\/\\|?*]/g.replace(name, '').trim();
		while(name.endsWith('.')) name = name.substr(0, name.length - 1);
		return (name.length < 1 || Mods.ignoreModFolders.contains(name.toLowerCase())) ? 'Mod $name' : name;
	}

	// Only ever given the two temporary folders above. rmdir and rm because, unlike deleting by hand, they never follow a link out of the folder
	static function deleteFolder(dir:String)
		if(isDir(dir)) #if windows run('rmdir /s /q "$dir"') #else run('/bin/rm', ['-rf', dir]) #end;

	// Sys.command would open a console window over the game
	static function run(program:String, ?args:Array<String>):Int
	{
		var process = new sys.io.Process(program, args);
		// what it prints has to be read, or it waits forever once the pipe is full
		sys.thread.Thread.create(() -> try process.stderr.readAll() catch(e:Dynamic) {});
		process.stdout.readAll();
		var code:Int = process.exitCode();
		process.close();
		return code;
	}
}
