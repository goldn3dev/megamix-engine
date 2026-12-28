package backend;

enum abstract Runtime(String) to String
{
	var PSYCH = 'psych';
	var CODENAME = 'codename';
}

typedef Detected = {
	runtime:Runtime,
	sure:Bool, // false if it looks like both, or like neither
	why:String
}

typedef CodenameSong = {id:String, name:String, icon:String, color:FlxColor, difficulties:Array<String>}

/** Which engine a mod is for. **/
class ModRuntime
{
	/** In a LAN match: the engine the other player's game plays a mod with, which this game follows (Lan clears it) **/
	public static var lan:Map<String, Runtime> = [];

	public static inline var CODENAME_COLOR:FlxColor = 0xFFC9A0FF; // of the labels in the menus

	/** The engine to play a mod with: the one picked by hand, or else the one it looks like it's for. **/
	public static function of(folder:String):Runtime
	{
		if(lan.exists(folder)) return lan.get(folder);
		var picked:Null<String> = overrides().get(folder);
		if(picked != null) return cast picked;
		return FileSystem.exists(Paths.mods('$folder/pack.json')) ? PSYCH : detect(Paths.mods(folder)).runtime;
	}

	/** Picks the engine for a mod by hand; null leaves it to detection. Kept in the game's save, never in the mod. **/
	public static function pick(folder:String, runtime:Null<Runtime>)
	{
		var map:Map<String, String> = overrides();
		if(runtime == null) map.remove(folder);
		else map.set(folder, runtime);
		Achievements.saveSlot.data.modRuntimes = map;
		Achievements.saveSlot.flush();
	}

	public static function picked(folder:String):Bool
		return overrides().exists(folder);

	static function overrides():Map<String, String>
	{
		var map:Map<String, String> = Achievements.saveSlot.data.modRuntimes; // not FlxG.save, which is a Codename mod's while that runs
		return map == null ? [] : map;
	}

	public static function detect(dir:String):Detected
	{
		// ModConverter's: made for Codename once, for Psych now
		if(isDir('$dir/codename') && FileSystem.exists('$dir/pack.json')) return {runtime: PSYCH, sure: true, why: 'was converted to Psych'};

		var psych:Array<String> = [];
		var codename:Array<String> = [];

		if(FileSystem.exists('$dir/pack.json')) psych.push('pack.json');
		for (folder in ['weeks', 'characters', 'stages'])
			if(anyFile('$dir/$folder', '.json')) psych.push('$folder/*.json');
		for (song in folders('$dir/data'))
			if(anyFile('$dir/data/$song', '.lua') || Lambda.exists(FileSystem.readDirectory('$dir/data/$song'), file -> file.startsWith(song) && file.endsWith('.json')))
			{
				psych.push('data/$song');
				break;
			}

		for (song in folders('$dir/songs'))
			if(FileSystem.exists('$dir/songs/$song/charts') || FileSystem.exists('$dir/songs/$song/meta.json'))
			{
				codename.push('songs/$song/charts');
				break;
			}
		for (folder in ['characters', 'stages', 'weeks/weeks'])
			if(anyFile('$dir/data/$folder', '.xml')) codename.push('data/$folder/*.xml');
		for (file in ['data/config/modpack.ini', 'data/global.hx', 'data/states'])
			if(FileSystem.exists('$dir/$file')) codename.push(file);

		if(codename.length < 1)
			return {runtime: PSYCH, sure: psych.length > 0, why: psych.length > 0 ? 'has ${psych.join(", ")}' : 'has no songs, characters or stages of either engine'};
		if(psych.length < 1)
			return {runtime: CODENAME, sure: true, why: 'has ${codename.join(", ")}'};
		return {runtime: PSYCH, sure: false, why: 'has Psych\'s ${psych.join(", ")} and Codename\'s ${codename.join(", ")}'};
	}

	/** A Codename mod's [Common] settings, such as NAME and DESCRIPTION. **/
	public static function codenameInfo(folder:String):Map<String, String>
	{
		#if CODENAME_ALLOWED
		var file:String = Paths.mods('$folder/data/config/modpack.ini');
		if(FileSystem.exists(file))
		{
			var info = funkin.backend.utils.IniUtil.parseString(File.getContent(file)).get('Common');
			if(info != null) return info;
		}
		#end
		return [];
	}

	/** The songs of a Codename mod, that it lists for its own freeplay or else all. **/
	public static function codenameSongs(folder:String):Array<CodenameSong>
	{
		var dir:String = Paths.mods('$folder/songs');
		var ids:Array<String> = null;
		for (list in ['data/config/freeplaySonglist.txt', 'data/freeplaySonglist.txt'])
			if(ids == null && FileSystem.exists(Paths.mods('$folder/$list')))
				ids = [for (line in CoolUtil.coolTextFile(Paths.mods('$folder/$list'))) if(line.length > 0 && !line.startsWith('#')) line];
		if(ids == null) ids = [];
		var listed:Array<String> = [for (id in ids) id.toLowerCase()];
		// songs a mod plays some other way, like a credits song: "mod/song" lines
		var hidden:String = 'assets/shared/data/megaHiddenSongs.txt';
		var skip:Array<String> = FileSystem.exists(hidden) ? [for (line in CoolUtil.coolTextFile(hidden)) line.trim().toLowerCase()] : [];
		for (id in folders(dir)) // some mods leave songs out of their list, to find them another way
			if(!listed.contains(id.toLowerCase()) && isDir('$dir/$id/charts') && !skip.contains('$folder/$id'.toLowerCase())) ids.push(id);

		var songs:Array<CodenameSong> = [];
		for (id in ids)
		{
			var meta:Dynamic = {};
			try
			{
				if(FileSystem.exists('$dir/$id/meta.json')) meta = haxe.Json.parse(File.getContent('$dir/$id/meta.json'));
			}
			catch(e:haxe.Exception) trace('$folder: songs/$id/meta.json: ${e.message}');

			var diffs:Array<String> = meta.difficulties;
			if(diffs != null && isDir('$dir/$id/charts')) // some list one they have no chart for, which would open an empty song
			{
				var charts:Array<String> = [for (file in FileSystem.readDirectory('$dir/$id/charts')) file.toLowerCase()];
				diffs = diffs.filter(diff -> charts.contains('${diff.toLowerCase()}.json'));
			}
			if(diffs == null || diffs.length < 1)
			{
				if(!isDir('$dir/$id/charts')) continue;
				diffs = [for (file in FileSystem.readDirectory('$dir/$id/charts')) if(file.toLowerCase().endsWith('.json') && file.toLowerCase() != 'events.json') file.substr(0, file.length - 5)];
				var order:Array<String> = ['easy', 'normal', 'hard'];
				diffs.sort((a, b) -> order.indexOf(a.toLowerCase()) - order.indexOf(b.toLowerCase()));
			}
			if(diffs.length < 1) continue;

			var color:Null<FlxColor> = meta.color == null ? null : (meta.color is String ? FlxColor.fromString(meta.color) : meta.color);
			songs.push({id: id, name: meta.displayName == null ? id : meta.displayName, icon: meta.icon == null ? 'face' : meta.icon,
				color: color == null ? 0xFF9271FD : color, difficulties: diffs});
		}
		return songs;
	}

	static function folders(dir:String):Array<String>
		return isDir(dir) ? [for (file in FileSystem.readDirectory(dir)) if(isDir('$dir/$file')) file] : [];

	static function anyFile(dir:String, ext:String):Bool
	{
		if(isDir(dir))
			for (file in FileSystem.readDirectory(dir))
				if(file.toLowerCase().endsWith(ext)) return true;
		return false;
	}

	static function isDir(dir:String):Bool
		return FileSystem.exists(dir) && FileSystem.isDirectory(dir);
}
