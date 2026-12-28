package backend;

import flixel.util.FlxSave;
import haxe.DynamicAccess;
import haxe.Json;
import sys.FileSystem;
import sys.io.File;

/**
	Every save of the game is a section of one file, and a Codename mod can only get to its own (`FlxSave.room`).

	A save goes to a `.new` file first and only then takes the file's place, so a crash can't leave half a file.
	`.backup` is the file as it was when the game was last opened.
	shortcut: two copies of the game open at once overwrite each other's, as the file is only read when one starts
**/
class SaveFile
{
	static var path:String;
	static var sections:DynamicAccess<String>;
	static var unsaved:Bool = false;
	static final temp:String = StringTools.hex(Std.random(0x7FFFFFFF)) + '.new'; // its own for each copy of the game that is open

	public static function init(folder:String)
	{
		path = '$folder/save.json';
		sections = null;
		unsaved = false;
		try if(!FileSystem.exists(folder)) FileSystem.createDirectory(folder) catch(e:haxe.Exception) trace('Save folder: ${e.message}');

		var files:Array<String> = [path];
		try for (file in FileSystem.readDirectory(folder)) if(file.startsWith('save.json.') && file.endsWith('new')) files.push('$folder/$file')
		catch(e:haxe.Exception) trace('Save folder: ${e.message}');
		files.push('$path.backup');
		for (file in files)
			if((sections = load(file)) != null)
			{
				try if(file == path) File.copy(path, '$path.backup') catch(e:haxe.Exception) trace('Save backup: ${e.message}');
				break;
			}
			else if(file == path && FileSystem.exists(path))
				try File.copy(path, '$path.broken') catch(e:haxe.Exception) trace('Broken save: ${e.message}');

		if(sections == null) sections = {};
		FlxSave.read = id -> sections[id];
		FlxSave.write = write;
	}

	static function load(file:String):DynamicAccess<String>
	{
		if(!FileSystem.exists(file)) return null;
		var text:String = null;
		for (_ in 0...20) // another program, such as an antivirus, can have it for a moment
			try { text = File.getContent(file); break; } catch(e:haxe.Exception) Sys.sleep(0.05);
		try return Json.parse(text) catch(e:haxe.Exception) trace('$file: ${e.message}');
		return null;
	}

	static function write(id:String, data:String)
	{
		if(BotPlayer.on || sections[id] == data && !unsaved) return;
		sections[id] = data;
		unsaved = true;
		try
		{
			File.saveContent('$path.$temp', Json.stringify(sections));
			if(FileSystem.exists(path)) FileSystem.deleteFile(path);
			FileSystem.rename('$path.$temp', path);
			unsaved = false;
		}
		catch(e:haxe.Exception) trace('Cannot save, the next save tries again: ${e.message}');
	}

	#if SMOKE_TEST
	/** In `folder`, which must not be there yet. **/
	public static function selfTest(folder:String)
	{
		function check(ok:Bool, what:String) if(!ok) throw 'SaveFile: $what';
		function open(room:String):FlxSave
		{
			FlxSave.room = room;
			var save:FlxSave = new FlxSave();
			save.bind('same', 'test');
			return save;
		}

		var was:Array<Dynamic> = [path, sections, unsaved];
		init(folder);
		var psych:FlxSave = open(null), a:FlxSave = open('mods/a'), b:FlxSave = open('mods/b');
		psych.data.x = 'psych';
		a.data.x = 'a';
		check(b.data.x == null, 'a mod sees another\'s');
		b.data.x = 'b';
		for (save in [psych, a, b]) save.flush();
		b.erase();
		for (save in [psych, a, b]) save.destroy();

		init(folder);
		check(open(null).data.x == 'psych' && open('mods/a').data.x == 'a' && open('mods/b').data.x == null, 'not kept, or erased by another');
		for (room in [null, 'mods/a', 'mods/b']) open(room).destroy();

		File.saveContent(path, File.getContent(path).substr(0, 20));
		init(folder);
		check(open('mods/a').data.x == 'a' && FileSystem.exists('$path.broken'), 'the backup was not used');
		for (room in [null, 'mods/a', 'mods/b']) open(room).destroy();

		function change(value:String) { var save:FlxSave = open('mods/a'); save.data.y = value; save.flush(); }
		change('saved over the broken one');
		FileSystem.deleteFile('$path.backup');
		for (name in ['1234.new', 'new']) // closed after the file was deleted, before the new one took its place; by this version, and by older ones
		{
			FileSystem.rename(path, '$path.$name');
			init(folder);
			check(open('mods/a').data.x == 'a', '$name was not used');
			change(name);
			check(FileSystem.exists(path), 'not saved again after $name');
			FileSystem.deleteFile('$path.$name');
		}

		FlxSave.room = null;
		path = cast was[0];
		sections = cast was[1];
		unsaved = cast was[2];
	}
	#end
}
