-- Mega Pack: this mod came with its own 960x720 game
function onCreate()
	runHaxeCode([[
		import flixel.FlxG;
		import states.PlayState;
		FlxG.scaleMode = PlayState.getRatioScaleMode();
		FlxG.resizeWindow(960, 720);
		var window = FlxG.stage.window;
		var bounds = window.display.bounds;
		window.move(Std.int(bounds.x + (bounds.width - 960) / 2), Std.int(bounds.y + (bounds.height - 720) / 2));
		FlxG.width = 960; // the window only gets there after this song has loaded
		for (camera in FlxG.cameras.list) camera.width = 960;
	]])
end
