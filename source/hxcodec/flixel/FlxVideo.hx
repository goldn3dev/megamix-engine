package hxcodec.flixel;

import hxvlc.openfl.Video;

// The video library older Psych mods use, played by the one that replaced it
class FlxVideo extends openfl.display.Sprite
{
	public var bitmapData:openfl.display.BitmapData;
	public var onTextureSetup:lime.app.Event<Void->Void>;
	public var onEndReached:lime.app.Event<Void->Void>;

	var video:Video = new Video();

	public function new()
	{
		super();
		video.visible = false;
		video.forceRendering = true;
		video.onFormatSetup.add(function() bitmapData = video.bitmapData);
		onTextureSetup = cast video.onFormatSetup;
		onEndReached = cast video.onEndReached;
		addChild(video);
	}

	public function play(path:String, loop:Bool = false)
	{
		if(video.load(FileSystem.absolutePath(path), loop ? [':input-repeat=65535'] : [])) video.play();
	}

	public function pause() video.pause();
	public function resume() video.resume();
	public function stop() video.stop();
	public function dispose() video.dispose();
}
