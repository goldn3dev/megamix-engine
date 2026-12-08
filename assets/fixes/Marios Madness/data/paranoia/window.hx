// The window moves, grows to fill the screen and comes back, as it does in Mario's Madness' own game
var window = FlxG.stage.window;
var screen = null;
var start = null; // where the window was
var pos = {x: 0.0, y: 0.0, w: 0.0, h: 0.0};
var last = null;
var tweens = [];

function onCreate()
{
	PlayState.getCroppedScaleMode(); // leaves fullscreen, and the game puts the window back after the song
}

function begin()
{
	if(start != null) return;
	var bounds = window.display.bounds;
	screen = {x: bounds.x, y: bounds.y, w: bounds.width, h: bounds.height};
	start = {x: window.x, y: window.y, w: window.width, h: window.height};
	if(start.w > screen.w * 0.8 || start.h > screen.h * 0.9) // no room to move
	{
		start.w = screen.w * 2 / 3;
		start.h = start.w * 9 / 16;
		start.x = screen.x + (screen.w - start.w) / 2;
		start.y = screen.y + (screen.h - start.h) / 2;
	}
	pos.x = start.x;
	pos.y = start.y;
	pos.w = start.w;
	pos.h = start.h;
	last = {x: window.x, y: window.y, w: window.width, h: window.height};
}

function stop()
{
	for (tween in tweens) tween.cancel();
	tweens = [];
}

function put(x, y)
{
	pos.x = start.x + x;
	pos.y = start.y + y;
}

function go(to, time, ease, pingpong, delay)
{
	tweens.push(FlxTween.tween(pos, to, time / game.playbackRate, {ease: ease, type: pingpong ? 4 : 8, startDelay: delay / game.playbackRate}));
}

function hold()
{
	for (tween in tweens)
	{
		tween.active = true;
		tween.percent += 0.2;
	}
	new FlxTimer().start(0.1 / game.playbackRate, function(tmr) for (tween in tweens) tween.active = false);
}

function onStepHit()
{
	var step = game.curStep;
	if(step < 320) return;
	begin();

	var farX = start.x - screen.x;
	var farY = start.y - screen.y;
	switch(step)
	{
		case 320: put(-20, 50);
		case 324: put(20, -50);
		case 328: put(100, 100);
		case 332:
			put(100, -100);
			go({x: screen.x + farX / 4, y: screen.y + farY / 4}, 0.2, FlxEase.backIn, false, 0.2);
		case 336:
			stop();
			pos.x = screen.x + farX / 4;
			pos.y = screen.y + farY / 4;
			go({y: start.y + farX / 4}, 3, FlxEase.quadInOut, true, 0);
			go({x: start.x + farX / 2}, 5, FlxEase.quadInOut, true, 0);
		case 384, 392: hold();
		case 400:
			for (tween in tweens)
			{
				tween.active = true;
				tween.percent += 0.2;
			}
		case 448:
			stop();
			go({x: start.x, y: start.y}, 0.5, FlxEase.expoOut, false, 0);
			go({y: start.y + 50}, 5, FlxEase.cubeInOut, true, 0.5);
		case 576: go({x: start.x + 50}, 3, FlxEase.cubeInOut, true, 0);
		case 935:
			stop();
			go({x: start.x, y: start.y}, 0.5, FlxEase.cubeInOut, false, 0);
		case 1008:
			stop();
			go({x: screen.x, y: screen.y, w: screen.w, h: screen.h}, 1.6, FlxEase.expoIn, false, 0);
		case 1024:
			window.borderless = true;
	}
}

function onEvent(name, value1, value2)
{
	if(name != 'Triggers Paranoia' || value1 != '2') return;
	begin();
	window.borderless = false;
	stop();
	go({x: start.x, y: start.y, w: start.w, h: start.h}, 1, FlxEase.expoOut, false, 0);
}

function onUpdatePost(elapsed)
{
	if(start == null) return;
	var w = Math.round(pos.w);
	var h = Math.round(pos.h);
	var x = Math.round(Math.max(screen.x, Math.min(pos.x, screen.x + screen.w - w))); // not off the screen
	var y = Math.round(Math.max(screen.y, Math.min(pos.y, screen.y + screen.h - h)));
	if(w != last.w || h != last.h) window.resize(w, h);
	if(x != last.x || y != last.y) window.move(x, y);
	last = {x: x, y: y, w: w, h: h};
}
