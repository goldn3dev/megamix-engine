package mobile;

import backend.ClientPrefs;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxState;
import flixel.group.FlxGroup;
import flixel.input.keyboard.FlxKey;
import lime.ui.MouseWheelMode;
import objects.Alphabet;
import openfl.Lib;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.KeyboardEvent;
import openfl.events.MouseEvent;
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
 * Gameplay (a *PlayState on top): 4 full-height lanes + pause. Anything else: a BACK button, and one finger for the menu:
 * a drag steps the selection (up/down as UP/DOWN, or as mouse-wheel ticks in WHEEL_MENUS; left/right as LEFT/RIGHT),
 * a tap clicks the mouse there, picks the row of a Psych Alphabet list (tap it again: ENTER), and is ENTER in TAP_ACCEPTS.
 * SDL's own touch-to-mouse is off, so a drag never clicks.
 */
class TouchControls extends Sprite
{
	public static var instance:TouchControls;
	/** Hidden and inert unless true. init() sets it on mobile only; set it by hand to test on desktop. */
	public static var enabled:Bool = false;

	/** Gameplay: game pixels between the middles of two of your strums, as FNF's mobile version spaces them (1.575 x 112 x 1.097).
	 * PlayState.mobileStrum puts the strums there, centred, and each touch lane runs between the midpoints around its strum. */
	public static inline final LANE_PITCH:Float = 193.5;

	static final LANE_COLORS = [0xC24B99, 0x00FFFF, 0x12FA05, 0xF9393F];
	static final ARROWS:Array<Int> = [FlxKey.LEFT, FlxKey.DOWN, FlxKey.UP, FlxKey.RIGHT];
	static final BINDS = ['note_left', 'note_down', 'note_up', 'note_right'];

	var buttons:Array<TouchButton> = [];
	var touches:Map<Int, TouchButton> = []; // touchPointID -> button under that finger
	var keyCount:Map<Int, Int> = []; // keyCode -> fingers holding it
	var gameplay:Null<Bool> = null; // null until the first layout

	// Menus whose list scrolls by the mouse wheel (Freeplay scrolls the column under the finger)
	static final WHEEL_MENUS = ['FreeplayState', 'StoryMenuState', 'AchievementsMenuState', 'ModsMenuState', 'ModDownloaderState', 'LanguageSubState'];
	// Menus with no tap or click of their own, where a tap is ENTER on what the drags selected
	static final TAP_ACCEPTS = ['StoryMenuState', 'GameOverSubstate', 'FlashingState', 'SetupState', 'ErrorState', 'ModInstallState', 'OutdatedSubState',
		'OutdatedModsSubState', 'ResetScoreSubState', 'MultiplayerState', 'LobbyState', 'LanPauseSubState'];
	static inline final TAP:Int = -1; // in the queue: a mouse click at tapX/tapY

	var finger:Null<Int> = null; // touchPointID of the menu finger
	var startX:Float = 0;
	var startY:Float = 0;
	var lastX:Float = 0; // where the last step was counted from
	var lastY:Float = 0;
	var axis:Int = 0; // 0: not moved yet (a tap), 1: up/down, 2: left/right
	var queue:Array<Int> = []; // keys (or TAP) to press, each for one frame: a press and its release in the same frame would not count
	var held:Null<Int> = null; // pressed last frame, released this one
	var tapX:Float = 0;
	var tapY:Float = 0;
	var tapState:FlxState; // the menu the tap was on
	var target:Alphabet; // a tapped row: UP/DOWN go on until it is the selected one
	var targetDir:Int = 0;
	var cursorHidden:Bool = false;

	public static function init():Void
	{
		if (instance != null) return;
		Multitouch.inputMode = MultitouchInputMode.TOUCH_POINT; // TouchEvents with ids for every finger, not just the first-touch mouse
		instance = new TouchControls();
		Lib.current.stage.addChild(instance); // on the stage itself, above Main and its FPS counter
		#if mobile
		enabled = true;
		lime.system.System.setHint("SDL_TOUCH_MOUSE_EVENTS", "0"); // taps click through menuFrame(): a finger dragging over a menu must not click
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

		if (!cursorHidden && FlxG.mouse != null) // menus that show the mouse would leave a cursor where the last tap was
		{
			FlxG.mouse.load(new BitmapData(1, 1, true, 0));
			cursorHidden = true;
		}

		// The deepest open substate decides, so the pause/game-over menus get the menu controls and the chart editor's EditorPlayState gets lanes.
		var play = StringTools.endsWith(menuName(deepest()), "PlayState");
		if (play != gameplay)
		{
			gameplay = play;
			layout();
		}
		if (!gameplay) menuFrame();
	}

	static function deepest():FlxState
	{
		var s:FlxState = FlxG.state;
		while (s != null && s.subState != null) s = s.subState;
		return s;
	}

	static function menuName(s:FlxState):String
	{
		var name = s == null ? "" : Type.getClassName(Type.getClass(s));
		return name.substr(name.lastIndexOf(".") + 1);
	}

	// One key (or click) a frame, each let go the next frame
	function menuFrame():Void
	{
		if (held != null)
		{
			if (held == TAP)
			{
				mouse(MouseEvent.MOUSE_UP, tapX, tapY);
				if (deepest() == tapState) tapped(tapState);
			}
			else send(KeyboardEvent.KEY_UP, held);
			held = null;
			return;
		}
		if (queue.length == 0 && target != null)
		{
			if (!target.exists || !target.visible || target.targetY == 0 || (target.targetY > 0 ? 1 : -1) != targetDir || deepest() != tapState)
				target = null; // there, or it can't be selected (a heading the selection skips)
			else queue.push(targetDir > 0 ? FlxKey.DOWN : FlxKey.UP);
		}
		if (queue.length == 0) return;
		held = queue.shift();
		if (held == TAP)
		{
			mouse(MouseEvent.MOUSE_MOVE, tapX, tapY);
			mouse(MouseEvent.MOUSE_DOWN, tapX, tapY);
		}
		else send(KeyboardEvent.KEY_DOWN, held);
	}

	// After a tap's click: a list row gets selected (or chosen, if it was already), or the menu gets ENTER if it takes no taps itself
	function tapped(s:FlxState):Void
	{
		var row = tappedRow(s);
		if (row == null)
		{
			if (TAP_ACCEPTS.contains(menuName(s))) queue.push(FlxKey.ENTER);
		}
		else if (row.targetY == 0) queue.push(FlxKey.ENTER);
		else
		{
			target = row;
			targetDir = row.targetY > 0 ? 1 : -1;
		}
	}

	// The row of an Alphabet list (Psych's menus set targetY to the row's distance from the selected one) nearest the tap's height.
	// cam: the camera the group draws on, as a group's cameras are its members' unless they have their own.
	static function tappedRow(group:FlxGroup, ?cam:FlxCamera):Alphabet
	{
		var own = @:privateAccess group._cameras;
		if (own != null && own.length > 0) cam = own[0];
		if (cam == null) cam = FlxG.camera;
		var rows:Array<Alphabet> = [];
		for (member in group.members)
		{
			if (member == null || !member.exists || !member.visible) continue;
			if (Std.isOfType(member, Alphabet)) rows.push(cast member);
			else if (Std.isOfType(member, FlxTypedGroup))
			{
				var found = tappedRow(cast member, cam);
				if (found != null) return found;
			}
		}
		if (rows.length < 2 || !Lambda.exists(rows, r -> r.targetY != rows[0].targetY)) return null; // a title, not a list
		var best:Alphabet = null, bestDist = Math.POSITIVE_INFINITY;
		for (row in rows)
		{
			var rc = @:privateAccess row._cameras, c = cam;
			if (rc != null && rc.length > 0) c = rc[0];
			var dist = Math.abs(FlxG.mouse.getViewPosition(c).y - row.getScreenPosition(null, c).y - row.height / 2);
			if (dist < row.height * 1.25 && dist < bestDist) // rows are far apart in some menus: a tap between two goes to the nearer
			{
				best = row;
				bestDist = dist;
			}
		}
		return best;
	}

	function menuTouch(e:TouchEvent):Void
	{
		if (e.type == TouchEvent.TOUCH_BEGIN)
		{
			finger = e.touchPointID;
			startX = lastX = e.stageX;
			startY = lastY = e.stageY;
			axis = 0;
			return;
		}
		var step = Lib.current.stage.stageHeight * 0.09;
		var wheel = WHEEL_MENUS.contains(menuName(deepest()));
		if (axis == 0)
		{
			var dx = e.stageX - startX, dy = e.stageY - startY;
			if (Math.max(Math.abs(dx), Math.abs(dy)) < step * 0.4) return;
			axis = Math.abs(dy) >= Math.abs(dx) ? 1 : 2;
			target = null;
			if (axis == 1 && wheel) mouse(MouseEvent.MOUSE_MOVE, startX, startY); // the wheel scrolls what is under the finger
		}
		// a finger going down shows what is above: UP, or the wheel turned up
		while (axis == 1 && Math.abs(e.stageY - lastY) >= step)
		{
			var down = e.stageY > lastY;
			lastY += down ? step : -step;
			if (wheel) @:privateAccess Lib.current.stage.__onMouseWheel(0, down ? 1 : -1, MouseWheelMode.LINES);
			else if (queue.length < 8) queue.push(down ? FlxKey.UP : FlxKey.DOWN);
		}
		while (axis == 2 && Math.abs(e.stageX - lastX) >= step)
		{
			var right = e.stageX > lastX;
			lastX += right ? step : -step;
			if (queue.length < 8) queue.push(right ? FlxKey.RIGHT : FlxKey.LEFT);
		}
	}

	function menuTouchEnd(e:TouchEvent):Void
	{
		finger = null;
		if (axis != 0) return;
		tapX = e.stageX;
		tapY = e.stageY;
		tapState = deepest();
		target = null;
		queue.push(TAP);
	}

	// As the stage gets a real mouse's events, so FlxG.mouse (position, buttons) and the stage's own targets see it
	static function mouse(type:String, x:Float, y:Float):Void
	{
		var st = Lib.current.stage, m = @:privateAccess st.__displayMatrix;
		@:privateAccess st.__onMouse(type, @:privateAccess m.__transformX(x, y), @:privateAccess m.__transformY(x, y), 0);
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
			var pitch:Float = LANE_PITCH * flixel.FlxG.scaleMode.scale.x; // in screen pixels
			for (i in 0...4)
			{
				var left:Float = i == 0 ? 0 : w / 2 + (i - 2) * pitch, right:Float = i == 3 ? w : w / 2 + (i - 1) * pitch; // the outer lanes reach the screen's sides
				buttons.push({x: left, y: 0, w: right - left, h: h, key: noteKey(i), color: LANE_COLORS[i], lane: true});
			}
		}
		else
		{
			var s = h * 0.11, m = h * 0.05;
			buttons.push({x: w - m - s, y: h - m - s, w: s, h: s, key: FlxKey.ESCAPE, color: 0xF9393F, arrow: 0}); // BACK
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
				if (!held) continue; // unseen at rest, like the official mobile game; a faint tint while pressed
				graphics.beginFill(b.color, 0.1);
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
		if (!gameplay && (e.touchPointID == finger || (finger == null && e.type == TouchEvent.TOUCH_BEGIN && hit(e.stageX, e.stageY) == null)))
		{
			menuTouch(e);
			return;
		}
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
		if (e.touchPointID == finger)
		{
			menuTouchEnd(e);
			return;
		}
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
		finger = null;
		queue = [];
		target = null;
		if (held == TAP) mouse(MouseEvent.MOUSE_UP, tapX, tapY);
		else if (held != null) send(KeyboardEvent.KEY_UP, held);
		held = null;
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
