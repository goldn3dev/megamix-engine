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

/** Which engine a mod is for. **/
class ModRuntime
{
	/** The engine to play a mod with: the one picked by hand, or else the one it looks like it's for. **/
	public static function of(folder:String):Runtime
	{
		var picked:Null<String> = overrides().get(folder);
		return picked == null ? detect(Paths.mods(folder)).runtime : cast picked;
	}

	/** Picks the engine for a mod by hand; null leaves it to detection. Kept in the game's save, never in the mod. **/
	public static function pick(folder:String, runtime:Null<Runtime>)
	{
		var map:Map<String, String> = overrides();
		if(runtime == null) map.remove(folder);
		else map.set(folder, runtime);
		FlxG.save.data.modRuntimes = map;
		FlxG.save.flush();
	}

	public static function picked(folder:String):Bool
		return overrides().exists(folder);

	static function overrides():Map<String, String>
		return FlxG.save.data.modRuntimes == null ? [] : FlxG.save.data.modRuntimes;

	public static function detect(dir:String):Detected
	{
		var psych:Array<String> = [];
		var codename:Array<String> = [];

		if(FileSystem.exists('$dir/pack.json')) psych.push('pack.json');
		for (folder in ['weeks', 'characters', 'stages'])
			if(anyFile('$dir/$folder', '.json')) psych.push('$folder/*.json');
		for (song in folders('$dir/data'))
			if(anyFile('$dir/data/$song', '.lua') || FileSystem.exists('$dir/data/$song/$song.json'))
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
