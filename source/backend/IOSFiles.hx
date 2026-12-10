package backend;

#if ios
import haxe.io.Path;
import lime.system.System;

/**
	On iOS the app's own files are read-only and only Documents shows up in the Files app, so the game runs from Documents
	(mods/ goes there) and reads assets/ through a link into the app. The app's folder moves with every install, so the
	link is made again each time the game opens.
**/
@:cppFileCode('#include <unistd.h>')
class IOSFiles
{
	public static function init()
	{
		var docs = Path.addTrailingSlash(System.documentsDirectory);
		Sys.setCwd(docs);
		var target = Path.join([System.applicationDirectory, 'assets', 'assets']); // lime puts the game's files one folder down in the app
		var link = docs + 'assets';
		untyped __cpp__('unlink({0}.utf8_str())', link);
		var failed:Int = untyped __cpp__('symlink({0}.utf8_str(), {1}.utf8_str())', target, link);
		if(failed != 0) trace('assets link failed: $target');
		if(!sys.FileSystem.exists('mods')) sys.FileSystem.createDirectory('mods');
	}
}
#end
