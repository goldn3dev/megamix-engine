package substates;

import backend.Lan;
import flixel.FlxCamera;
import flixel.FlxSubState;
import flixel.text.FlxText;
import flixel.util.FlxColor;

/**
	The pause menu of a LAN match, in Psych and Codename songs alike: both games pause together, and resume together
	3 seconds after both players said so. The engines' own pause menus would let one player restart or skip alone.
**/
class LanPauseSubState extends FlxSubState
{
	var cam:FlxCamera;
	var title:FlxText;
	var info:FlxText;
	var count:FlxText;

	override function create()
	{
		super.create();
		cam = new FlxCamera();
		cam.bgColor = 0x99000000;
		FlxG.cameras.add(cam, false);
		cameras = [cam];
		title = line(FlxG.height * 0.25, 64);
		title.text = 'PAUSED';
		info = line(FlxG.height * 0.45, 28);
		count = line(FlxG.height * 0.62, 110);
		Lan.onPaused();
	}

	function line(y:Float, size:Int):FlxText
	{
		var text:FlxText = new FlxText(0, y, FlxG.width, '', size);
		text.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		text.borderSize = 2;
		text.scrollFactor.set();
		add(text);
		return text;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		var left:Null<Float> = Lan.resumeIn();
		if(left != null)
		{
			info.text = 'Resuming together';
			count.text = Std.string(Math.max(1, Math.ceil(left)));
			if(left <= 0)
			{
				Lan.resumed(); // first: closing plays the song on from where this puts it
				close();
			}
			return;
		}
		info.text = Lan.pauseText() + '\n\n' + (Lan.wantResume ? 'Ready' : 'ENTER: ready to resume') + '\nESCAPE: leave the song';
		var controls = backend.Controls.instance;
		if(FlxG.keys.justPressed.ENTER || (controls != null && controls.ACCEPT)) Lan.readyToResume();
		else if((FlxG.keys.justPressed.ESCAPE || (controls != null && controls.BACK)) && Lan.leaveSong != null) Lan.leaveSong();
	}

	override function destroy()
	{
		if(FlxG.cameras.list.contains(cam)) FlxG.cameras.remove(cam);
		super.destroy();
	}
}
