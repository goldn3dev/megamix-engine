package backend;

#if sys
import haxe.io.Bytes;
import haxe.io.Path;
import lime.net.HTTPRequest;
import sys.FileSystem;
import sys.io.File;

// Updates from the newest GitHub release of the pack: its update.zip holds the changed files, laid out like the game folder
class MegaUpdater
{
	public static inline var REPO:String = 'goldn3dev/fnf-mega-mix-psych';

	public static var latest:String = null; // the release tag, once one newer than this install is found
	static var zipUrl:String = null;

	static function dir():String return Path.directory(Sys.programPath());

	public static function installed():String
		return FileSystem.exists('${dir()}/version.txt') ? File.getContent('${dir()}/version.txt').trim() : '';

	public static function check()
	{
		cleanUp();
		if(!ClientPrefs.data.checkForUpdates) return;
		var request:HTTPRequest<String> = new HTTPRequest<String>('https://api.github.com/repos/$REPO/releases/latest');
		request.userAgent = 'FNFMegaPack-Updater';
		request.load().onComplete(function(body:String)
		{
			try
			{
				var release:Dynamic = haxe.Json.parse(body);
				var assets:Array<Dynamic> = release.assets;
				for (asset in assets) if(asset.name == 'update.zip') zipUrl = asset.browser_download_url;
				var tag:String = release.tag_name;
				if(zipUrl != null && tag != null && tag != installed()) latest = tag;
			}
			catch(e:Dynamic) trace('update check: $e');
		}).onError(e -> trace('update check failed: $e'));
	}

	public static function download(progress:Float->Void, done:String->Void)
	{
		var request:HTTPRequest<Bytes> = new HTTPRequest<Bytes>(zipUrl);
		request.userAgent = 'FNFMegaPack-Updater';
		request.load()
			.onProgress((got, total) -> progress(total > 0 ? got / total : 0))
			.onComplete(function(bytes:Bytes)
			{
				var error:String = null;
				try error = install(bytes) catch(e:Dynamic) error = '$e';
				done(error);
			})
			.onError(e -> done('download failed: $e'));
	}

	// Returns an error, or null once everything is in place
	public static function install(bytes:Bytes):String
	{
		var root:String = dir();
		var entries = haxe.zip.Reader.readZip(new haxe.io.BytesInput(bytes));
		var files:Array<{name:String, data:Bytes}> = [];
		for (entry in entries)
		{
			var name:String = entry.fileName.split('\\').join('/');
			if(name.endsWith('/')) continue;
			if(!safe(name)) return 'unsafe path in the update: $name';
			files.push({name: name, data: haxe.zip.Reader.unzip(entry)});
		}

		var old:Array<String> = [];
		for (file in files)
		{
			if(file.name == 'deleted.txt')
			{
				for (line in file.data.toString().split('\n'))
				{
					var name:String = line.trim();
					if(name.length > 0 && safe(name) && FileSystem.exists('$root/$name') && !FileSystem.isDirectory('$root/$name')) put('$root/$name', null, old);
				}
				continue;
			}
			var path:String = '$root/${file.name}';
			FileSystem.createDirectory(Path.directory(path));
			put(path, file.data, old);
		}
		if(old.length > 0) File.saveContent('$root/update-cleanup.txt', old.join('\n'));
		File.saveContent('$root/version.txt', latest);
		return null;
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
		var list:String = '${dir()}/update-cleanup.txt';
		if(!FileSystem.exists(list)) return;
		for (path in File.getContent(list).split('\n')) try if(path.length > 0 && FileSystem.exists(path)) FileSystem.deleteFile(path) catch(e:Dynamic) {}
		FileSystem.deleteFile(list);
	}

	public static function restart()
	{
		new sys.io.Process(Sys.programPath(), []);
		Sys.exit(0);
	}
}
#end
