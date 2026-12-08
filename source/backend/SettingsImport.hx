package backend;

#if sys
import haxe.Serializer;
import haxe.Unserializer;
import haxe.io.Path;

typedef GameSettings = {
	var prefs:Map<String, Dynamic>; // by their names in ClientPrefs.data
	var keyboard:Map<String, Array<Int>>;
	var gamepad:Map<String, Array<Int>>;
	var volume:Null<Float>;
	var mute:Null<Bool>;
}

typedef OtherGame = {
	var name:String;
	var time:Float;
	var settings:GameSettings;
}

/**
 * The settings of Psych Engine, games made with it, and the base game, from their saves.
 * Those are read as plain files: an FlxSave would write them again when the game closes.
**/
class SettingsImport
{
	/** Every game there are settings of, the one that was last played first. **/
	public static function find():Array<OtherGame>
	{
		var found:Array<OtherGame> = [];
		function add(name:String, file:String, read:String->GameSettings)
		{
			try
			{
				var settings:GameSettings = read(file);
				if(settings.prefs.iterator().hasNext()) found.push({name: name, time: FileSystem.stat(file).mtime.getTime(), settings: settings});
			}
			catch(e:Dynamic) trace('The settings in $file can\'t be read: $e');
		}

		var saves:String = Path.normalize(lime.system.System.applicationStorageDirectory + '/../../..'); // where FlxSave puts them
		if(FileSystem.exists('$saves/ShadowMario'))
			for (folder in FileSystem.readDirectory('$saves/ShadowMario'))
				if(folder != 'MegaMixEngine' && FileSystem.exists('$saves/ShadowMario/$folder/funkin.sol')) // not this game's, from before SaveFile
					add(switch(folder) { case 'FNFMegaPack': 'FNF Mega Pack'; case 'PsychEngine': 'Psych Engine'; default: folder; }, '$saves/ShadowMario/$folder/funkin.sol', psych);
		if(FileSystem.exists('$saves/FunkinCrew/Funkin1.sol'))
			add("Friday Night Funkin' (base game)", '$saves/FunkinCrew/Funkin1.sol', baseGame);

		found.sort((a, b) -> a.time < b.time ? 1 : -1);
		return found;
	}

	/** This game's own, as a copy. **/
	public static function current():GameSettings
		return Unserializer.run(Serializer.run({
			prefs: [for (key in Reflect.fields(ClientPrefs.data)) key => Reflect.field(ClientPrefs.data, key)],
			keyboard: ClientPrefs.keyBinds,
			gamepad: ClientPrefs.gamepadBinds,
			volume: FlxG.sound.volume,
			mute: FlxG.sound.muted
		}));

	/** Doesn't save them. **/
	public static function apply(settings:GameSettings)
	{
		for (key => value in settings.prefs)
		{
			if(key == 'gameplaySettings')
			{
				var all:Map<String, Dynamic> = ClientPrefs.data.gameplaySettings.copy();
				for (name => setting in (value:Map<String, Dynamic>)) all.set(name, setting);
				value = all;
			}
			Reflect.setField(ClientPrefs.data, key, value);
		}
		ClientPrefs.data.framerate = Std.int(FlxMath.bound(ClientPrefs.data.framerate, 60, 240));
		for (name => keys in settings.keyboard) ClientPrefs.keyBinds.set(name, cast keys.copy());
		for (name => buttons in settings.gamepad) ClientPrefs.gamepadBinds.set(name, cast buttons.copy());
		if(settings.volume != null) FlxG.sound.volume = settings.volume;
		if(settings.mute != null) FlxG.sound.muted = settings.mute;
	}

	static function psych(file:String):GameSettings
	{
		var save:Dynamic = Unserializer.run(File.getContent(file));
		var settings:GameSettings = {prefs: [], keyboard: [], gamepad: [], volume: number(save.volume), mute: save.mute is Bool ? save.mute : null};
		for (key in Reflect.fields(ClientPrefs.defaultData))
		{
			var value:Dynamic = Reflect.field(save, key);
			if(key == 'gameplaySettings')
			{
				if(!(value is haxe.ds.StringMap)) continue;
				var known:Map<String, Dynamic> = [];
				for (name => setting in (value:Map<String, Dynamic>))
					if(sameKind(ClientPrefs.defaultData.gameplaySettings.get(name), setting)) known.set(name, setting);
				settings.prefs.set(key, known);
			}
			else if(sameKind(Reflect.field(ClientPrefs.defaultData, key), value)) settings.prefs.set(key, value);
		}

		var controls:String = Path.directory(file) + '/controls_v3.sol';
		if(FileSystem.exists(controls))
		{
			var binds:Dynamic = Unserializer.run(File.getContent(controls));
			function read(from:Dynamic, into:Map<String, Array<Int>>, ours:String->Bool)
				if(from is haxe.ds.StringMap)
					for (name => keys in (from:Map<String, Dynamic>)) if(ours(name) && keys is Array) into.set(name, ints(keys));
			read(binds.keyboard, settings.keyboard, name -> ClientPrefs.keyBinds.exists(name));
			read(binds.gamepad, settings.gamepad, name -> ClientPrefs.gamepadBinds.exists(name));
		}
		return settings;
	}

	// The save also holds a Newgrounds login, which is none of our business: only take what is asked for by name
	static function baseGame(file:String):GameSettings
	{
		var save:Dynamic = Unserializer.run(File.getContent(file));
		var options:Dynamic = save.options;
		var settings:GameSettings = {prefs: [], keyboard: [], gamepad: [], volume: number(save.volume), mute: save.mute is Bool ? save.mute : null};
		for (theirs => ours in ['downscroll' => 'downScroll', 'framerate' => 'framerate', 'flashingLights' => 'flashing', 'zoomCamera' => 'camZooms',
			'autoPause' => 'autoPause', 'enabledDiscordRPC' => 'discordRPC', 'globalOffset' => 'noteOffset'])
		{
			var value:Dynamic = Reflect.field(options, theirs);
			if(sameKind(Reflect.field(ClientPrefs.defaultData, ours), value)) settings.prefs.set(ours, value);
		}
		if(options.unlockedFramerate == true) settings.prefs.set('framerate', 240);
		if(options.debugDisplay is String) settings.prefs.set('showFPS', options.debugDisplay != 'Off');

		function read(device:String, into:Map<String, Array<Int>>, ours:String->Bool)
			for (player in ['p2', 'p1']) // the first player's count more
			{
				var theirs:Dynamic = Reflect.field(Reflect.field(options.controls, player), device);
				if(theirs == null) continue;
				for (name in Reflect.fields(theirs))
				{
					var keys:Dynamic = Reflect.field(theirs, name);
					// it has up to three for each, where the last two are the ones that Psych has
					if(ours(name.toLowerCase()) && keys is Array && keys.length > 0) into.set(name.toLowerCase(), ints(keys).slice(-2));
				}
			}
		if(options.controls != null)
		{
			read('keyboard', settings.keyboard, name -> ClientPrefs.keyBinds.exists(name));
			read('gamepad', settings.gamepad, name -> ClientPrefs.gamepadBinds.exists(name));
		}
		return settings;
	}

	static function ints(keys:Array<Dynamic>):Array<Int>
		return [for (key in keys) if(key is Int && key >= 0) (key:Int)];

	static function number(value:Dynamic):Null<Float>
		return value is Float ? FlxMath.bound(value, 0, 1) : null;

	// A setting can have the same name in another version of Psych, and not be the same thing
	static function sameKind(ours:Dynamic, theirs:Dynamic):Bool
	{
		if(ours is Array)
		{
			if(!(theirs is Array) || ours.length != theirs.length) return false;
			for (i in 0...ours.length) if(!sameKind(ours[i], theirs[i])) return false;
			return true;
		}
		return (ours is Bool && theirs is Bool) || (ours is String && theirs is String) || (ours is Float && theirs is Float);
	}
}
#end
