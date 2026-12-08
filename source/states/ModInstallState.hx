package states;

import backend.ModInstaller;
import sys.thread.Mutex;
import sys.thread.Thread;

// Installs whatever was dropped on the window, showing progress
class ModInstallState extends MusicBeatState
{
	static var pending:Array<String> = [];

	var lines:Array<String> = [];
	var mutex:Mutex = new Mutex();
	var changed:Bool = false;
	var working:Bool = false;
	var logText:FlxText;

	public static function listen()
	{
		lime.app.Application.current.window.onDropFile.add(function(path:String, _, _, _)
		{
			// Never throw away a song in progress or unsaved editor work
			var state:String = Type.getClassName(Type.getClass(FlxG.state));
			#if CODENAME_ALLOWED if(backend.CodenameRuntime.mod != null) return; #end
			if(state == 'states.PlayState' || state == 'states.LoadingState' || state.startsWith('states.editors.')) return;

			start(path);
		});
	}

	public static function start(path:String)
	{
		pending.push(path);
		if(pending.length == 1 && !Std.isOfType(FlxG.state, ModInstallState))
			MusicBeatState.switchState(new ModInstallState());
	}

	override function create()
	{
		FlxG.autoPause = false;
		Mods.loadTopMod();

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xFF40356B;
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.screenCenter();
		add(bg);

		logText = new FlxText(40, 30, FlxG.width - 80, '', 20);
		logText.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(logText);
		super.create();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(!working && pending.length > 0)
		{
			working = true;
			var paths:Array<String> = pending;
			pending = [];
			log('Heads up: a mod you add yourself has a high chance of not working unless it is a Psych Engine port.\nThe mods from Mod Downloader on the main menu are the tested ones.\n');
			log('Installing, this can take a minute...');
			Thread.create(function()
			{
				var count:Int = 0;
				for (path in paths) count += ModInstaller.install(path, log).length;
				working = false;
				log(count == 1 ? '1 mod installed.' : '$count mods installed.');
			});
		}

		mutex.acquire();
		if(changed)
		{
			changed = false;
			logText.text = lines.slice(Std.int(Math.max(0, lines.length - 22))).join('\n') + (working ? '' : '\n\nDrop another folder here, or press ENTER to go to Freeplay.');
		}
		mutex.release();

		if(!working && pending.length < 1 && (controls.ACCEPT || controls.BACK))
		{
			FlxG.autoPause = ClientPrefs.data.autoPause;
			Mods.updatedOnState = false;
			Mods.pushGlobalMods();
			MusicBeatState.switchState(new FreeplayState());
		}
	}

	function log(line:String)
	{
		mutex.acquire();
		lines.push(line);
		changed = true;
		mutex.release();
	}
}
