package mobile;

import backend.ClientPrefs;
import flixel.FlxG;
import flixel.FlxState;
import flixel.input.keyboard.FlxKey;
import openfl.Lib;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.KeyboardEvent;
import openfl.events.TouchEvent;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;
import openfl.ui.Keyboard;
import openfl.ui.Multitouch;
import openfl.ui.MultitouchInputMode;

typedef TouchButton = {x:Float, y:Float, w:Float, h:Float, key:Int, color:Int, ?lane:Bool, ?arrow:Int, ?label:String}

/**
 * On-screen touch controls. Touches become synthetic stage keyboard events, so FlxG.keys,
 * Psych's PlayState stage listeners, Lua/HScript mods and the Codename runtime all see plain key presses.
 * Gameplay (a *PlayState on top): 4 full-height lanes + pause. Anything else: D-pad + A/B.
 */
class TouchControls extends Sprite
{
	public static var instance:TouchControls;
	/** Hidden and inert unless true. init() sets it on mobile only; set it by hand to test on desktop. */
	public static var enabled:Bool = false;

	static final LANE_COLORS = [0xC24B99, 0x00FFFF, 0x12FA05, 0xF9393F];
	static final ARROWS:Array<Int> = [FlxKey.LEFT, FlxKey.DOWN, FlxKey.UP, FlxKey.RIGHT];
	static final BINDS = ['note_left', 'note_down', 'note_up', 'note_right'];

	var buttons:Array<TouchButton> = [];
	var touches:Map<Int, TouchButton> = []; // touchPointID -> button under that finger
	var keyCount:Map<Int, Int> = []; // keyCode -> fingers holding it
	var gameplay:Null<Bool> = null; // null until the first layout

	public static function init():Void
	{
		if (instance != null) return;
		Multitouch.inputMode = MultitouchInputMode.TOUCH_POINT; // TouchEvents with ids for every finger, not just the first-touch mouse
		instance = new TouchControls();
		Lib.current.stage.addChild(instance); // on the stage itself, above Main and its FPS counter
		#if mobile
		enabled = true;
		#end
	}

	function new()
	{
		super();
		// Never be a hit target: touches are read on the stage (they bubble there), and nothing here should take focus or block the mouse.
		mouseEnabled = mouseChildren = false;
		var st = Lib.current.stage;
		st.addEventListener(TouchEvent.TOUCH_BEGIN, onTouch);
		st.addEventListener(TouchEvent.TOUCH_MOVE, onTouch);
		st.addEventListener(TouchEvent.TOUCH_END, onTouchEnd);
		st.addEventListener(Event.RESIZE, _ -> if (gameplay != null) layout());
		st.addEventListener(Event.DEACTIVATE, _ -> releaseAll());
		addEventListener(Event.ENTER_FRAME, onFrame);
	}

	function onFrame(_):Void
	{
		visible = enabled;
		if (!enabled)
		{
			releaseAll();
			return;
		}
		if (parent != null && parent.getChildIndex(this) < parent.numChildren - 1) parent.addChild(this); // stay above anything added later

		// The deepest open substate decides, so the pause/game-over menus get the pad and the chart editor's EditorPlayState gets lanes.
		var s:FlxState = FlxG.state;
		while (s != null && s.subState != null) s = s.subState;
		var play = s != null && StringTools.endsWith(Type.getClassName(Type.getClass(s)), "PlayState");
		if (play != gameplay)
		{
			gameplay = play;
			layout();
		}
	}

	function layout():Void
	{
		releaseAll();
		removeChildren();
		buttons = [];
		var w:Float = Lib.current.stage.stageWidth, h:Float = Lib.current.stage.stageHeight;
		if (gameplay)
		{
			var p = Math.max(150, h * 0.16); // big enough to hit with a thumb
			buttons.push({x: w - p, y: 0, w: p, h: p, key: FlxKey.ENTER, color: 0x000000, label: "II"}); // first, so it wins over the right lane
			for (i in 0...4) buttons.push({x: w * i / 4, y: 0, w: w / 4, h: h, key: noteKey(i), color: LANE_COLORS[i], lane: true});
		}
		else
		{
			var s = h * 0.11, g = s * 0.15, m = h * 0.05;
			var cx = m + s * 1.5 + g, cy = h - m - s * 1.5 - g; // D-pad centre
			buttons.push({x: cx - s * 1.5 - g, y: cy - s / 2, w: s, h: s, key: FlxKey.LEFT, color: 0x000000, arrow: 0});
			buttons.push({x: cx - s / 2, y: cy + s / 2 + g, w: s, h: s, key: FlxKey.DOWN, color: 0x000000, arrow: 1});
			buttons.push({x: cx - s / 2, y: cy - s * 1.5 - g, w: s, h: s, key: FlxKey.UP, color: 0x000000, arrow: 2});
			buttons.push({x: cx + s / 2 + g, y: cy - s / 2, w: s, h: s, key: FlxKey.RIGHT, color: 0x000000, arrow: 3});
			buttons.push({x: w - m - s, y: h - m - s * 1.7, w: s, h: s, key: FlxKey.ENTER, color: 0x12FA05, label: "A"});
			buttons.push({x: w - m - s * 2.3, y: h - m - s, w: s, h: s, key: FlxKey.ESCAPE, color: 0xF9393F, label: "B"});
		}
		for (b in buttons)
			if (b.label != null)
			{
				var t = new TextField();
				t.defaultTextFormat = new TextFormat("_sans", Std.int(b.h * 0.45), 0xFFFFFF, true, null, null, null, null, TextFormatAlign.CENTER);
				t.selectable = t.mouseEnabled = false;
				t.width = b.w;
				t.height = b.h;
				t.text = b.label;
				t.y = b.y + (b.h - t.textHeight) / 2 - 2;
				t.x = b.x;
				t.alpha = 0.8;
				addChild(t);
			}
		draw();
	}

	// First bound key for the lane; arrows if the bind is missing or NONE.
	static function noteKey(i:Int):Int
	{
		var binds = ClientPrefs.keyBinds.get(BINDS[i]);
		if (binds != null) for (k in binds) if (k != FlxKey.NONE) return k;
		return ARROWS[i];
	}

	function draw():Void
	{
		graphics.clear();
		for (b in buttons)
		{
			var held = false;
			for (t in touches) if (t == b) held = true;
			if (b.lane)
			{
				graphics.lineStyle(2, b.color, 0.3);
				graphics.beginFill(b.color, held ? 0.25 : 0.08);
				graphics.drawRect(b.x, b.y, b.w, b.h);
				graphics.endFill();
				continue;
			}
			graphics.lineStyle(3, 0xFFFFFF, 0.5);
			graphics.beginFill(b.color, held ? 0.6 : 0.3);
			graphics.drawRoundRect(b.x, b.y, b.w, b.h, b.w * 0.35);
			graphics.endFill();
			graphics.lineStyle();
			if (b.arrow != null)
			{
				var cx = b.x + b.w / 2, cy = b.y + b.h / 2, r = b.w * 0.25;
				var a = [Math.PI, Math.PI / 2, -Math.PI / 2, 0][b.arrow]; // left, down, up, right (y points down)
				graphics.beginFill(0xFFFFFF, 0.8);
				graphics.moveTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r);
				graphics.lineTo(cx + Math.cos(a + 2.4) * r, cy + Math.sin(a + 2.4) * r);
				graphics.lineTo(cx + Math.cos(a - 2.4) * r, cy + Math.sin(a - 2.4) * r);
				graphics.endFill();
			}
		}
	}

	function hit(x:Float, y:Float):TouchButton
	{
		for (b in buttons) if (x >= b.x && x < b.x + b.w && y >= b.y && y < b.y + b.h) return b;
		return null;
	}

	// BEGIN and MOVE alike: a finger sliding to another lane/button releases the old key and presses the new one.
	function onTouch(e:TouchEvent):Void
	{
		if (!enabled || gameplay == null) return;
		var b = hit(e.stageX, e.stageY), old = touches.get(e.touchPointID);
		if (b == old) return;
		if (old != null) release(old.key);
		if (b == null) touches.remove(e.touchPointID);
		else
		{
			touches.set(e.touchPointID, b);
			press(b.key);
			if (b.lane != true) backend.Haptics.menu();
		}
		draw();
	}

	function onTouchEnd(e:TouchEvent):Void
	{
		var old = touches.get(e.touchPointID);
		if (old == null) return;
		touches.remove(e.touchPointID);
		release(old.key);
		draw();
	}

	function press(key:Int):Void
	{
		var n = keyCount.exists(key) ? keyCount.get(key) : 0;
		keyCount.set(key, n + 1);
		if (n == 0) send(KeyboardEvent.KEY_DOWN, key); // only the first finger on a key sends KEY_DOWN
	}

	function release(key:Int):Void
	{
		var n = keyCount.exists(key) ? keyCount.get(key) : 0;
		if (n > 1) keyCount.set(key, n - 1);
		else if (n == 1)
		{
			keyCount.remove(key);
			send(KeyboardEvent.KEY_UP, key);
		}
	}

	function releaseAll():Void
	{
		if (!keyCount.keys().hasNext() && !touches.keys().hasNext()) return;
		for (key in keyCount.keys()) send(KeyboardEvent.KEY_UP, key);
		keyCount.clear();
		touches.clear();
		draw();
	}

	static function send(type:String, key:Int):Void
	{
		// charCode built the way the real native key path builds it: FlxKeyboard remaps by "charCode_keyCode"
		// on native, and charCode 0 would turn letters into other keys there (e.g. "0_65" -> END).
		var charCode = @:privateAccess Keyboard.__getCharCode(key);
		Lib.current.stage.dispatchEvent(new KeyboardEvent(type, true, false, charCode, key));
	}
}
