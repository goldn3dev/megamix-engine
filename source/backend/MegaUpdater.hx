package backend;

#if sys
import haxe.io.Bytes;
import haxe.io.Path;
import lime.net.HTTPRequest;
import sys.FileSystem;
import sys.io.File;

// Updates from the newest GitHub release: its MegaMixEngine-update.zip (updater/make_megamix.py) holds the changed files, laid out like the game folder
class MegaUpdater
{
	public static inline var REPO:String = 'goldn3dev/megamix-engine';

	public static var latest:String = null; // the release tag, once one newer than this install is found
	static var zipUrl:String = null;

	// mods load from the working folder; on Mac that is the app's Contents/Resources (lime moves there), not the binary's folder
	public static function dir():String return #if windows Path.directory(Sys.programPath()) #else Path.removeTrailingSlashes(Sys.getCwd()) #end;

	/** Whether the game can save files in its own folder (not when macOS runs the app from a read-only copy). **/
	public static function writable():Bool
	{
		var test:String = '${dir()}/.megamix-write-test';
		try { File.saveContent(test, ''); FileSystem.deleteFile(test); return true; }
		catch(_:Dynamic) return false;
	}

	public static function installed():String
		return FileSystem.exists('${dir()}/version.txt') ? File.getContent('${dir()}/version.txt').trim() : '';

	public static function check()
	{
		cleanUp();
		if(!ClientPrefs.data.checkForUpdates) return;
		#if SMOKE_TEST if(Sys.args()[0] == '--smoke') return; #end // test runs would use up GitHub's 60 checks an hour that players on this network share
		var request:HTTPRequest<String> = new HTTPRequest<String>('https://api.github.com/repos/$REPO/releases/latest');
		request.userAgent = 'MegaMixEngine-Updater';
		request.load().onComplete(function(body:String)
		{
			try
			{
				var release:Dynamic = haxe.Json.parse(body);
				var assets:Array<Dynamic> = release.assets;
				for (asset in assets) if(#if mac asset.name.endsWith('-mac.zip') #else asset.name == 'MegaMixEngine-update.zip' #end) zipUrl = asset.browser_download_url;
				var tag:String = release.tag_name;
				if(zipUrl != null && tag != null && tag != installed()) latest = tag;
			}
			catch(e:Dynamic) trace('update check: $e');
			if(zipUrl == null) checkDownloads(); // e.g. GitHub's limit of 60 an hour for a network
		}).onError(function(e)
		{
			trace('update check failed: $e');
			checkDownloads();
		});
	}

	// Without GitHub's API: the newest release's version.txt (make_megamix.py), from its download links, which have no hourly limit
	static function checkDownloads()
	{
		var request:HTTPRequest<String> = new HTTPRequest<String>('https://github.com/$REPO/releases/latest/download/version.txt');
		request.userAgent = 'MegaMixEngine-Updater';
		request.load().onComplete(function(body:String)
		{
			var tag:String = body == null ? '' : body.trim();
			if(!~/^v[0-9A-Za-z.\-]{1,30}$/.match(tag) || tag == installed()) return; // a release without one gives GitHub's error page
			zipUrl = #if mac 'https://github.com/$REPO/releases/download/$tag/MegaMix-Engine-$tag-mac.zip' #else 'https://github.com/$REPO/releases/latest/download/MegaMixEngine-update.zip' #end;
			latest = tag;
		}).onError(e -> trace('update check from the downloads failed: $e'));
	}

	public static function download(progress:Float->Void, done:String->Void)
	{
		#if mac // the release's whole Mac app: the update zip holds Windows files
		var file:String = '${Path.directory(app())}/.megamix-update.zip';
		var part:Float = 0;
		var error:String = null;
		var finished:Bool = false;
		sys.thread.Thread.create(function()
		{
			try
			{
				try FileSystem.deleteFile(file) catch(e:haxe.Exception) {}
				error = curlFile(zipUrl, file, p -> part = p);
				if(error == null) error = replaceApp(file);
			}
			catch(e:haxe.Exception) error = e.message;
			try FileSystem.deleteFile(file) catch(e:haxe.Exception) {}
			finished = true;
		});
		var timer:haxe.Timer = new haxe.Timer(200);
		timer.run = function()
		{
			if(!finished) return progress(part);
			timer.stop();
			done(error);
		};
		#else
		fetch(zipUrl, progress, function(bytes:Bytes, error:String)
		{
			if(error == null) try error = install(bytes, latest) catch(e:Dynamic) error = '$e';
			done(error);
		});
		#end
	}

	#if mac
	/** The .app this game runs from: its binary is in Contents/MacOS. **/
	static function app():String
		return Path.directory(Path.directory(Path.directory(Sys.programPath())));

	static inline var OLD_APP:String = '.megamix-old.app';

	static inline var MODS_FOLDER:String = 'MegaMix Mods';

	/**
	 * Keeps the mods in a "MegaMix Mods" folder beside the app, with Contents/Resources/mods a link to it, so every `mods/` path
	 * still works. macOS checks every file of an app it hasn't opened before, and each update is a new app: with the mods inside,
	 * that took many minutes. A mods folder inside the app is moved out once (same disk: a rename).
	 */
	public static function modsOutside()
	{
		var app:String = app();
		if(!app.endsWith('.app')) return;
		var outside:String = '${Path.directory(app)}/$MODS_FOLDER';
		var link:String = '${dir()}/mods';
		var target:String = linkTarget(link);
		if(target != null && FileSystem.exists(target)) return; // already outside (also if the player put the folder elsewhere)
		var moved:Bool = false;
		try
		{
			if(target == null && FileSystem.exists(link) && FileSystem.exists(outside))
			{
				// a fresh app beside the player's mods: its own files (the template, readme) go out; a mod in both places
				// is never overwritten, and then the inside folder stays as it is
				for (name in FileSystem.readDirectory(link))
				{
					var from:String = '$link/$name', to:String = '$outside/$name';
					if(!FileSystem.exists(to)) FileSystem.rename(from, to);
					else if(!FileSystem.isDirectory(from) && !FileSystem.isDirectory(to)) { FileSystem.deleteFile(to); FileSystem.rename(from, to); }
				}
				if(FileSystem.readDirectory(link).length > 0) throw 'a mod is both inside the app and in $MODS_FOLDER';
				FileSystem.deleteDirectory(link);
			}
			else if(target == null && FileSystem.exists(link))
			{
				FileSystem.rename(link, outside);
				moved = true;
			}
			else
			{
				if(!FileSystem.exists(outside)) FileSystem.createDirectory(outside);
				if(target != null) FileSystem.deleteFile(link); // points at a folder that's gone
			}
			if(Sys.command('/bin/ln', ['-s', outside, link]) != 0) throw 'the link could not be made';
		}
		catch(e:Dynamic)
		{
			if(moved && !FileSystem.exists(link)) try FileSystem.rename(outside, link) catch(_:Dynamic) {}
			trace('mods stay inside the app: $e');
		}
	}

	/** Where a symbolic link points, or null if the path isn't one. **/
	static function linkTarget(path:String):String
	{
		var p = new sys.io.Process('/usr/bin/readlink', [path]);
		var out:String = p.stdout.readAll().toString().trim();
		var code:Int = p.exitCode();
		p.close();
		return code == 0 && out.length > 0 ? out : null;
	}

	/**
	 * Unpacks a release's Mac zip beside this app, moves this app's mods and everything else of the player's in Contents/Resources
	 * (all a release doesn't ship, plus mods/ and modsList.txt) into it, and swaps the two apps. Returns an error, or null;
	 * on an error the player's files are back where they were.
	**/
	public static function replaceApp(zip:String):String
	{
		var app:String = app();
		if(!app.endsWith('.app')) return 'the game is not running from its .app';
		var parent:String = Path.directory(app);
		var stage:String = '$parent/.megamix-update';
		Sys.command('/bin/rm', ['-rf', stage, '$parent/$OLD_APP']);
		// ditto keeps the app's signature and file modes, which haxe.zip doesn't
		if(Sys.command(tool('ditto'), ['-x', '-k', zip, stage]) != 0) return 'the download could not be unpacked: is the drive full?';
		var fresh:String = null;
		for (name in FileSystem.readDirectory(stage)) if(name.endsWith('.app')) fresh = '$stage/$name';
		var res:String = dir();
		var freshRes:String = '$fresh/Contents/Resources';
		if(fresh == null || !FileSystem.exists('$freshRes/version.txt') || !FileSystem.exists('$fresh/Contents/MacOS'))
		{
			Sys.command('/bin/rm', ['-rf', stage]);
			return 'the download is not a MegaMix app';
		}

		var moved:Array<String> = [];
		function undo()
		{
			var back:Bool = true;
			for (name in moved) try FileSystem.rename('$freshRes/$name', '$res/$name') catch(e:Dynamic) back = false;
			if(back) Sys.command('/bin/rm', ['-rf', stage]); // otherwise some of the player's files are still in it
		}
		try
		{
			for (name in FileSystem.readDirectory(res))
			{
				var keep:Bool = name == 'mods' || name == 'modsList.txt' || !FileSystem.exists('$freshRes/$name');
				if(!keep) continue;
				if(FileSystem.exists('$freshRes/$name')) Sys.command('/bin/rm', ['-rf', '$freshRes/$name']);
				FileSystem.rename('$res/$name', '$freshRes/$name');
				moved.push(name);
			}
		}
		catch(e:Dynamic)
		{
			undo();
			return "the game's files could not be moved to the new version: " + e;
		}

		try FileSystem.rename(app, '$parent/$OLD_APP')
		catch(e:Dynamic)
		{
			undo();
			return "the game's app could not be changed: is it in a folder you can write to?";
		}
		try FileSystem.rename(fresh, app)
		catch(e:Dynamic)
		{
			FileSystem.rename('$parent/$OLD_APP', app);
			undo();
			return 'the new version could not be put in place: $e';
		}
		Sys.command('/bin/rm', ['-rf', stage]);
		return null; // the old app goes at the next start (cleanUp): this one still runs from it
	}
	#end

	public static function fetch(url:String, progress:Float->Void, done:(Bytes, String)->Void)
	{
		var request:HTTPRequest<Bytes> = new HTTPRequest<Bytes>(url);
		request.userAgent = 'MegaMixEngine-Updater';
		request.load()
			.onProgress((got, total) -> progress(total > 0 ? got / total : 0))
			.onComplete(bytes -> done(bytes, null))
			.onError(e -> done(null, 'download failed: $e'));
	}

	// The mod downloader's list, and the mods that don't come from their makers: the "mods" pre-release
	public static inline var MODS_URL:String = 'https://github.com/goldn3dev/megamix-engine/releases/download/mods';

	public static function modUrl(file:String):String
		return file.startsWith('https://') ? file : '$MODS_URL/$file';

	public static function fetchCatalog(done:(Dynamic, String)->Void)
	{
		var request:HTTPRequest<String> = new HTTPRequest<String>('$MODS_URL/catalog.json');
		request.userAgent = 'MegaMixEngine-Updater';
		request.load()
			.onComplete(function(body:String)
			{
				var catalog:Dynamic = null;
				try catalog = haxe.Json.parse(body) catch(e:Dynamic) {}
				done(catalog, catalog == null || catalog.mods == null ? 'the mod list could not be read' : null);
			})
			.onError(e -> done(null, 'The mod list could not be loaded from GitHub.\nCheck your internet connection, or try again in a few minutes.'));
	}

	/** Fixes to mods that come with the game: assets/fixes has a folder for each, whose megamix-fixes.txt is different in every version of them. **/
	public static function fixMods()
	{
		var held:String = '${dir()}/$HELD';
		if(FileSystem.isDirectory(held)) for (mod in FileSystem.readDirectory(held)) try restoreHeld(mod) catch(e:Dynamic) trace('putting back $mod: $e'); // the game closed during an update
		var fixes:String = '${dir()}/assets/fixes';
		if(FileSystem.exists(fixes)) for (mod in FileSystem.readDirectory(fixes)) if(FileSystem.isDirectory('$fixes/$mod')) try fixMod(mod) catch(e:Dynamic) trace('fixing $mod: $e');
	}

	static function fixList(mod:String):Dynamic
	{
		try return Reflect.field(once('${dir()}/assets/fixes/manifest.json', File.getContent, haxe.Json.parse), mod)
		catch(e:Dynamic) return null;
	}

	static var read:Map<String, {stamp:String, made:Dynamic}> = [];

	// What `make` gets out of a file, again only when the file has changed: Freeplay asks for every mod each time it opens
	static function once<T>(file:String, load:String->T, make:T->Dynamic):Dynamic
	{
		var stat = FileSystem.stat(file), stamp:String = '${stat.size}|${stat.mtime.getTime()}';
		var had = read.get(file);
		if(had == null || had.stamp != stamp) read.set(file, had = {stamp: stamp, made: make(load(file))});
		return had.made;
	}

	static function matches(file:String, hash:String):Bool
	{
		try return FileSystem.exists(file) && once(file, File.getBytes, bytes -> haxe.crypto.Sha256.make(bytes).toHex()) == hash
		catch(e:Dynamic) return false;
	}

	/** Check the shipped fixes and the installed copies, even if their version marker says they were applied. **/
	public static function fixesMissing(mod:String):Bool
	{
		if(mod == null || mod.length == 0 || !modInstalled(mod)) return false;
		var list:Dynamic = fixList(mod);
		if(list == null) return FileSystem.exists('${dir()}/assets/fixes/$mod') || !FileSystem.exists('${dir()}/assets/fixes/manifest.json');
		for (file in Reflect.fields(list))
		{
			var hash:String = Reflect.field(list, file);
			if(!matches('${dir()}/assets/fixes/$mod/$file', hash) || !matches('${dir()}/mods/$mod/$file', hash)) return true;
		}
		return false;
	}

	/** Puts the shipped fixes on one mod now (LAN play: the other player's song needs them): true if they're all on it after **/
	public static function fixNow(mod:String):Bool
	{
		try fixMod(mod) catch(e:Dynamic) trace('fixing $mod: $e');
		return !fixesMissing(mod);
	}

	static function fixMod(mod:String)
	{
		var from:String = '${dir()}/assets/fixes/$mod', to:String = '${dir()}/mods/$mod', version:String = 'megamix-fixes.txt';
		if(!FileSystem.exists('$from/$version') || !modInstalled(mod) || modOutdated(mod)) return; // fixes are for the version the game downloads now
		var list:Dynamic = fixList(mod);
		if(list == null) return;
		for (file in Reflect.fields(list)) if(!matches('$from/$file', Reflect.field(list, file))) return;
		if(!fixesMissing(mod)) return;

		function copy(sub:String)
			for (name in FileSystem.readDirectory('$from$sub'))
			{
				if(name == version) continue;
				if(FileSystem.isDirectory('$from$sub/$name'))
				{
					FileSystem.createDirectory('$to$sub/$name');
					copy('$sub/$name');
				}
				else put('$to$sub/$name', File.getBytes('$from$sub/$name'), []);
			}
		copy('');
		put('$to/$version', File.getBytes('$from/$version'), []); // last: if something went wrong, it's tried again
	}

	// A mod whose download stopped partway still has this file, and gets downloaded again in full
	static inline var UNFINISHED:String = 'download-unfinished.txt';

	// A mod made from its makers' download remembers which one, so a game update that switches it (a new port) can say so
	static inline var FROM:String = 'megamix-source.txt';

	/** True when the game now downloads another version of this mod than the one installed. **/
	public static function modOutdated(folder:String):Bool
	{
		#if desktop
		var from = source(folder);
		if(from == null || !modInstalled(folder)) return false; // runs before the save is loaded: nothing here may read it
		var mod:String = '${dir()}/mods/$folder';
		try
		{
			if(FileSystem.exists('$mod/$FROM')) { var had:String = File.getContent('$mod/$FROM'); return had != from.url && (from.older == null || !from.older.contains(had)); }
			if(from.keepSongs == true && !FileSystem.exists('$mod/pack.json')) // its original, installed by hand or as the Codename version: old if it lacks a song the download has
				return Lambda.exists(songsOf(folder), song -> !FileSystem.isDirectory('$mod/songs/$song'));
			var fixes:Dynamic = fixList(folder);
			if(fixes != null && onlyFixes(mod, fixes)) return true; // a download that had nowhere to come from left just the fixes
			// installed before mods remembered that: the pack.json it was made with tells
			var made:String = '${dir()}/assets/sources/$folder/mod/pack.json', fixed:String = '${dir()}/assets/fixes/$folder/pack.json';
			if(!FileSystem.exists(made) || !FileSystem.exists('$mod/pack.json')) return false;
			function read(file:String):String return File.getContent(file).split('').join('').trim(); // git may have changed its line endings
			var have:String = read('$mod/pack.json');
			return have != read(made) && !(FileSystem.exists(fixed) && have == read(fixed));
		}
		catch(e:Dynamic) return false;
		#else
		return false;
		#end
	}

	static function onlyFixes(dir:String, fixes:Dynamic, sub:String = ''):Bool
	{
		for (name in FileSystem.readDirectory('$dir$sub'))
		{
			var rel:String = sub.length > 0 ? '${sub.substr(1)}/$name' : name;
			if(FileSystem.isDirectory('$dir$sub/$name') ? !onlyFixes(dir, fixes, '$sub/$name') : !Reflect.hasField(fixes, rel)) return false;
		}
		return true;
	}

	public static function outdatedMods():Array<String>
	{
		#if desktop
		var list:String = '${dir()}/assets/sources/sources.json';
		if(FileSystem.exists(list)) try return [for (folder in Reflect.fields(once(list, File.getContent, haxe.Json.parse))) if(modOutdated(folder)) folder] catch(e:Dynamic) {}
		#end
		return [];
	}

	static var songLists:Map<String, Array<String>> = [];

	// The song folders a mod's recipe makes
	static function songsOf(folder:String):Array<String>
	{
		if(!songLists.exists(folder))
		{
			var songs:Array<String> = [];
			for (line in File.getContent('${dir()}/assets/sources/$folder/files.txt').split('\n'))
			{
				var to:Array<String> = (line.split('\t')[1] ?? '').trim().split('/');
				if(to.length > 2 && to[0] == 'songs' && !songs.contains(to[1])) songs.push(to[1]);
			}
			songLists.set(folder, songs);
		}
		return songLists.get(folder);
	}

	// Where replaceMod puts the old version of a mod that keeps its songs, until the new one is in
	static inline var HELD:String = 'update-held';

	/** Replacing an outdated mod: it goes, except one whose songs stay (sources.json's keepSongs), which waits aside for the new version. **/
	public static function replaceMod(folder:String):String
	{
		var from = source(folder);
		var mod:String = '${dir()}/mods/$folder', held:String = '${dir()}/$HELD/$folder';
		if(from == null || from.keepSongs != true || !safeFolder(folder) || FileSystem.exists('$mod/pack.json')) return uninstallMod(folder); // a Psych port's songs don't fit the original
		if(FileSystem.exists(held)) return 'its last update is unfinished: restart the game first';
		try
		{
			FileSystem.createDirectory('${dir()}/$HELD');
			FileSystem.rename(mod, held);
		}
		catch(e:Dynamic) return 'its folder is in use, or can\'t be changed';
		return null;
	}

	// The old version replaceMod put aside: with the new one in, its songs replace the new one's; without it (the download failed), it goes back whole
	static function restoreHeld(folder:String)
	{
		var mod:String = '${dir()}/mods/$folder', held:String = '${dir()}/$HELD/$folder';
		if(!safeFolder(folder) || !FileSystem.isDirectory(held)) return;
		if(!modInstalled(folder))
		{
			if(FileSystem.exists(mod)) uninstallMod(folder); // the rest of a download that stopped partway
			FileSystem.rename(held, mod);
			return;
		}
		if(FileSystem.isDirectory('$held/songs'))
			for (song in FileSystem.readDirectory('$held/songs'))
				if(FileSystem.isDirectory('$held/songs/$song'))
				{
					if(FileSystem.exists('$mod/songs/$song')) removeFolder('$mod/songs/$song');
					FileSystem.rename('$held/songs/$song', '$mod/songs/$song');
				}
		removeFolder(held);
	}

	public static function modInstalled(folder:String):Bool
		return FileSystem.isDirectory('${dir()}/mods/$folder') && !FileSystem.exists('${dir()}/mods/$folder/$UNFINISHED');

	// Downloads and installs a mod's parts one after another; progress runs from 0 to 1 over all of them
	public static function downloadMod(mod:Dynamic, progress:Float->Void, done:String->Void)
	{
		var parts:Array<String> = mod.parts;
		var folder:String = mod.folder;
		if(!safeFolder(folder)) return done('the mod list has a bad folder name: $folder');
		#if desktop
		var from = source(folder);
		if(from != null)
			return downloadArchive(folder, from.url, function(file:String)
			{
				ModInstaller.rebuild(file, folder, '${dir()}/assets/sources/$folder');
				File.saveContent('${dir()}/mods/$folder/$FROM', from.url);
				restoreHeld(folder);
				fixMod(folder);
				return null;
			}, progress, function(error:String)
			{
				if(error != null) try restoreHeld(folder) catch(e:Dynamic) error += ', and its old version could not be put back: restart the game';
				done(error);
			});
		#end
		if(parts == null || parts.length == 0) return done('this version of the game does not know where to get it: update the game first');
		var marker:String = '${dir()}/mods/$folder/$UNFINISHED';
		try
		{
			FileSystem.createDirectory(Path.directory(marker));
			File.saveContent(marker, 'The mod downloader was still putting this mod in place.');
		}
		catch(e:Dynamic) return done('could not write to the mods folder: $e');
		function next(i:Int)
		{
			if(i >= parts.length)
			{
				FileSystem.deleteFile(marker);
				return done(try { fixMod(folder); null; } catch(e:Dynamic) '$e');
			}
			fetch(modUrl(parts[i]), p -> progress((i + p) / parts.length), function(bytes:Bytes, error:String)
			{
				if(error == null) try error = install(bytes, null, mod.into) catch(e:Dynamic) error = '$e';
				if(error != null) return done(error);
				next(i + 1);
			});
		}
		next(0);
	}

	/** Where the makers of a mod have it, if it isn't downloaded from our GitHub; assets/sources says which of its files to use. **/
	// older: earlier downloads its fixes still fit, so those installs stay; keepSongs: updating an install keeps the songs it has and adds the new ones
	public static function source(folder:String):{url:String, size:Float, ?older:Array<String>, ?keepSongs:Bool}
	{
		#if desktop
		var list:String = '${dir()}/assets/sources/sources.json';
		if(FileSystem.exists(list)) return Reflect.field(once(list, File.getContent, haxe.Json.parse), folder);
		#end
		return null;
	}

	#if desktop
	/** Downloads the original of a Codename mod from its makers, and installs it as if it was dropped on the window. **/
	public static function downloadOriginal(folder:String, url:String, progress:Float->Void, done:String->Void)
		downloadArchive(folder, url, function(file:String)
		{
			var last:String = '';
			var names:Array<String> = ModInstaller.install(file, line -> last = line);
			return names.length < 1 ? last : (names.contains(folder) ? null : 'it was installed as ${names.join(", ")}');
		}, progress, done);

	// install is given the file, returns an error or null, and runs on another thread
	static function downloadArchive(folder:String, url:String, install:String->String, progress:Float->Void, done:String->Void)
	{
		var error:String = null;
		if(modInstalled(folder)) error = 'it is already installed';
		else if(FileSystem.exists('${dir()}/mods/$folder')) error = uninstallMod(folder); // the rest of a download that stopped partway
		if(error != null) return done(error);

		// to a file, with the system's own curl: these are bigger than what fits in Bytes
		var file:String = '${dir()}/original-download.zip';
		var part:Float = 0;
		var finished:Bool = false;
		sys.thread.Thread.create(function()
		{
			try
			{
				try FileSystem.deleteFile(file) catch(e:haxe.Exception) {} // a game closed mid-download leaves one, maybe of another mod: -C - would carry on from it
				error = curlFile(url.startsWith('gamejolt:') ? gameJolt(url.substr(9)) : url, file, p -> part = p);
				if(error == null)
				{
					part = 1;
					error = install(file);
				}
			}
			catch(e:haxe.Exception) error = e.message;
			try FileSystem.deleteFile(file) catch(e:haxe.Exception) {}
			finished = true;
		});

		var timer:haxe.Timer = new haxe.Timer(200);
		timer.run = function()
		{
			if(!finished) return progress(part);
			timer.stop();
			done(error);
		};
	}

	// curl runs on its own: without this it would carry on downloading after the game closes
	static var downloads:Array<sys.io.Process> = [];
	static var downloadsLock:sys.thread.Mutex = new sys.thread.Mutex();

	/** Stops every download curl is doing for the game (when it closes). **/
	public static function stopDownloads()
	{
		downloadsLock.acquire();
		for (curl in downloads) try curl.kill() catch(e:Dynamic) {}
		downloads = [];
		downloadsLock.release();
	}

	/** Downloads to a file with the system's own curl (on the calling thread); returns an error, or null. **/
	static function curlFile(url:String, file:String, progress:Float->Void):String
	{
		// a connection that goes quiet for a minute is dropped and picked up again where it stopped (-C -), not waited on forever
		var curl = new sys.io.Process(tool('curl'), ['-fL#', '--retry', '5', '-C', '-', '--speed-limit', '1000', '--speed-time', '60', '-o', file, url]);
		downloadsLock.acquire();
		downloads.push(curl);
		downloadsLock.release();
		var number:String = '';
		try while(true) // it draws a bar that ends in how many percent it has
		{
			var char:String = String.fromCharCode(curl.stderr.readByte());
			if('0123456789.'.contains(char)) number += char;
			else
			{
				if(char == '%') progress(Std.parseFloat(number) / 100);
				number = '';
			}
		}
		catch(e:haxe.io.Eof) {}
		var code:Int = curl.exitCode();
		downloadsLock.acquire();
		downloads.remove(curl);
		downloadsLock.release();
		curl.close();
		var failed:Bool = code != 0;
		var why:String = curlError(code);
		if(!failed) // Google Drive has a web page for it when a file was downloaded too much
		{
			var start = File.read(file);
			var first:Int = start.readByte();
			while(first == ' '.code || first == '\t'.code || first == '\r'.code || first == '\n'.code) first = start.readByte(); // GameBanana's page starts with spaces
			failed = first == '<'.code;
			start.close();
			why = 'its host sent a web page instead: it was downloaded too much today, or its makers replaced the file and the game needs an update';
		}
		return failed ? 'the download failed ($why), try again later' : null;
	}
	#end

	// GameJolt gives out links that work for a while, so one is asked for each time (by the build's number)
	static function gameJolt(build:String):String
	{
		var curl = new sys.io.Process(tool('curl'), ['-sf', '--retry', '3', '-X', 'POST', '-H', 'Content-Type: application/json', '-d', '{}',
			'https://gamejolt.com/site-api/web/discover/games/builds/get-download-url/$build']);
		var answer:String = curl.stdout.readAll().toString();
		curl.close();
		var link:String = try haxe.Json.parse(answer).payload.url catch(e:Dynamic) null;
		if(link == null) throw new haxe.Exception('GameJolt did not give its download link, try again later');
		return link;
	}

	// What curl's exit code means, for the message a player can pass on
	static function curlError(code:Int):String
		return switch(code)
		{
			case 6 | 7: 'no connection to its host';
			case 18 | 56: 'the connection dropped partway';
			case 22: 'its host refused it';
			case 23: 'the file could not be written: is the drive full?';
			case 28: 'its host stopped sending it';
			case 33: 'its host cannot carry on a download that stopped';
			case 35 | 60: 'a secure connection failed: antivirus or an old Windows?';
			default: 'curl error $code';
		}

	/** One of the system's own programs: Windows keeps them in System32, Mac and Linux in /usr/bin. **/
	public static function tool(name:String):String
		return #if windows Sys.getEnv('SystemRoot') + '/System32/$name.exe' #else '/usr/bin/$name' #end;

	static function safeFolder(folder:String):Bool
		return folder != null && folder.trim().length > 0 && folder != '.' && !folder.contains('/') && !folder.contains('\\') && safe('mods/$folder');

	/** Deletes a mod's folder; returns an error, or null. **/
	public static function uninstallMod(folder:String):String
	{
		if(!safeFolder(folder)) return 'the mod list has a bad folder name: $folder';
		// moved out of mods first: that works for all of it or, if something in it is open, for nothing
		return removeFolder('${dir()}/mods/$folder');
	}

	static function removeFolder(path:String):String
	{
		var trash:String = '${dir()}/uninstalled-${Std.int(Date.now().getTime() / 1000)}-${Std.random(100000)}';
		try FileSystem.rename(path, trash)
		catch(e:Dynamic) return 'its folder is in use, or can\'t be changed';
		// the system's own commands, which unlike a loop here don't follow a link to a folder elsewhere
		#if windows new sys.io.Process('rmdir /s /q "' + Path.normalize(trash).split('/').join('\\') + '"');
		#else new sys.io.Process('rm', ['-rf', trash]); #end
		return null;
	}

	/**
	 * Puts a zip's files into the game folder; returns an error, or null once everything is in place.
	 * With a version it is an update: it records the version, and skips fixes for mods this install doesn't have
	 * (the mod downloader's copies already carry them). `into` is the folder the zip's files go in, when not the game's own.
	**/
	public static function install(bytes:Bytes, ?version:String, ?into:String):String
	{
		var root:String = dir();
		var entries = haxe.zip.Reader.readZip(new haxe.io.BytesInput(bytes));
		for (entry in entries)
		{
			if(into != null) entry.fileName = into + entry.fileName;
			if(!safe(entry.fileName.split('\\').join('/'))) return 'unsafe path in the download: ${entry.fileName}';
		}

		inline function wanted(name:String):Bool
		{
			var parts:Array<String> = name.split('/');
			return version == null || parts.length < 3 || parts[0] != 'mods' || FileSystem.isDirectory('$root/mods/${parts[1]}');
		}

		var old:Array<String> = [];
		for (entry in entries)
		{
			var name:String = entry.fileName.split('\\').join('/');
			if(name.endsWith('/')) continue;
			if(name == 'deleted.txt')
			{
				for (line in unzip(entry).toString().split('\n'))
				{
					var name:String = line.trim();
					if(name.length > 0 && safe(name) && FileSystem.exists('$root/$name') && !FileSystem.isDirectory('$root/$name')) put('$root/$name', null, old);
				}
				continue;
			}
			if(!wanted(name)) continue;
			var path:String = '$root/$name';
			FileSystem.createDirectory(Path.directory(path));
			put(path, unzip(entry), old); // one file at a time: a mod part can be hundreds of MB
			entry.data = null;
		}
		if(old.length > 0) File.saveContent('$root/update-cleanup.txt', old.join('\n'));
		if(version != null) File.saveContent('$root/version.txt', version);
		return null;
	}

	// Not Reader.unzip: this hxcpp can't unzip empty files, and when unzipping fails, what isn't closed crashes the game later
	static function unzip(entry:haxe.zip.Entry):Bytes
	{
		if(entry.fileSize == 0) return Bytes.alloc(0);
		if(!entry.compressed) return entry.data;
		var data:Bytes = Bytes.alloc(entry.fileSize);
		var zip = new haxe.zip.Uncompress(-15);
		var whole:Bool = false;
		try
		{
			var result = zip.execute(entry.data, 0, data, 0);
			whole = result.done && result.write == data.length;
		}
		catch(e:Dynamic) {}
		zip.close();
		if(!whole) throw 'the download is damaged (${entry.fileName})';
		return data;
	}

	static function safe(name:String):Bool
		return name.length > 0 && !name.startsWith('/') && name.indexOf(':') < 0 && !name.split('/').contains('..');

	// Writes beside the file and swaps it in: files in mods/ can be hard links to the original downloads,
	// which writing in place would change, and the running game's exe and libraries can only be renamed
	static function put(path:String, data:Bytes, old:Array<String>)
	{
		if(data != null) File.saveBytes('$path.new', data);
		if(FileSystem.exists(path))
			try FileSystem.deleteFile(path)
			catch(e:Dynamic)
			{
				if(FileSystem.exists('$path.old')) FileSystem.deleteFile('$path.old');
				FileSystem.rename(path, '$path.old');
				old.push('$path.old');
			}
		if(data != null) FileSystem.rename('$path.new', path);
	}

	static function cleanUp()
	{
		#if mac Sys.command('/bin/rm', ['-rf', '${Path.directory(app())}/$OLD_APP']); #end
		var list:String = '${dir()}/update-cleanup.txt';
		if(!FileSystem.exists(list)) return;
		for (path in File.getContent(list).split('\n')) try if(path.length > 0 && FileSystem.exists(path)) FileSystem.deleteFile(path) catch(e:Dynamic) {}
		FileSystem.deleteFile(list);
	}

	public static function restart()
	{
		#if mac new sys.io.Process('/usr/bin/open', ['-n', app()]); // the swapped-in app, started the way Finder does
		#else new sys.io.Process(Sys.programPath(), []); #end
		Sys.exit(0);
	}
}
#end
