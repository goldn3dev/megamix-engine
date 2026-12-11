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
	var resume:FlxText;
	var leave:FlxText;
	var mouseWas:Bool;
	var locked:Float = 1; // seconds its keys do nothing: the player is still holding the one that paused

	override function create()
	{
		super.create();
		cam = new FlxCamera();
		cam.bgColor = 0x99000000;
		FlxG.cameras.add(cam, false);
		cameras = [cam];
		title = line(FlxG.height * 0.25, 64);
		title.text = Lan.syncing ? 'Desynced. Syncing....' : 'PAUSED';
		info = line(FlxG.height * 0.45, 28);
		count = line(FlxG.height * 0.62, 110);
		resume = line(FlxG.height * 0.6, 28);
		leave = line(FlxG.height * 0.67, 28);
		leave.text = 'ESCAPE: leave the song';
		mouseWas = FlxG.mouse.visible;
		#if !mobile FlxG.mouse.visible = true; #end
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
			resume.visible = leave.visible = false;
			count.text = Std.string(Math.max(1, Math.ceil(left)));
			if(left <= 0)
			{
				Lan.resumed(); // first: closing plays the song on from where this puts it
				close();
			}
			return;
		}
		info.text = Lan.syncing ? '' : Lan.pauseText();
		leave.visible = true;
		resume.visible = !Lan.syncing;
		if(Lan.syncing)
		{
			title.text = 'Desynced. Syncing....';
			if(locked <= 0) Lan.readyToResume(); // a second, to read it
		}
		resume.text = Lan.wantResume ? 'Ready' : 'ENTER: ready to resume';
		var pressed:Bool = #if mobile false #else FlxG.mouse.justPressed #end; // a phone's taps are keys here already (mobile.TouchControls)
		var overResume:Bool = resume.visible && !Lan.wantResume && over(resume), overLeave:Bool = over(leave);
		locked -= elapsed;
		if(locked > 0) return;
		var controls = backend.Controls.instance;
		if(FlxG.keys.justPressed.ENTER || (pressed && overResume) || (controls != null && controls.ACCEPT)) Lan.readyToResume();
		else if((FlxG.keys.justPressed.ESCAPE || (pressed && overLeave) || (controls != null && controls.BACK)) && Lan.leaveSong != null) Lan.leaveSong();
	}

	function over(text:FlxText):Bool
	{
		var is:Bool = FlxG.mouse.overlaps(text, cam);
		text.color = is ? 0xFFFFD84A : FlxColor.WHITE;
		return is;
	}

	override function destroy()
	{
		FlxG.mouse.visible = mouseWas;
		if(FlxG.cameras.list.contains(cam)) FlxG.cameras.remove(cam);
		super.destroy();
	}
}
