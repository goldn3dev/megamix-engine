package vlc;

// Psych Engine 0.6's video player
class MP4Handler extends hxcodec.flixel.FlxVideo
{
	public var readyCallback:Void->Void;
	public var finishCallback:Void->Void;
	public var volume(default, set):Float = 100;

	public function playVideo(path:String, loop:Bool = false)
	{
		// shortcut: not drawn on the screen itself, until a mod needs more than its bitmapData
		onTextureSetup.add(function() {
			volume = volume;
			if(readyCallback != null) readyCallback();
		}, true);
		onEndReached.add(function() if(finishCallback != null) finishCallback());
		FlxG.signals.preStateSwitch.addOnce(function() {
			FlxG.game.removeChild(this);
			dispose();
		});
		FlxG.game.addChild(this);
		play(path, loop);
	}

	function set_volume(value:Float):Float
	{
		video.volume = Std.int(value);
		return volume = value;
	}
}
