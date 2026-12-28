package backend;

import backend.ui.PsychUIInputText;
import flixel.input.keyboard.FlxKey;
import haxe.Timer;
import openfl.display.Sprite;
import openfl.events.KeyboardEvent;
import openfl.text.TextField;
import openfl.text.TextFormat;

/**
	Multiplayer's text chat, over whatever is on the screen: menus and both engines' songs.
	What is typed into it doesn't reach the game, only the arrow keys do: who plays with those can go on playing.
**/
class LanChat extends Sprite
{
	public static inline var MAX:Int = 120; // letters
	static inline var LINES:Int = 8;
	static inline var STAYS:Float = 10; // seconds a line is shown for
	static inline var WIDTH:Int = 440;

	static var chat:LanChat;
	public static var typing(default, null):Bool = false;

	var lines:Array<{text:String, at:Float}> = [];
	var typed:String = '';
	var justOpened:Bool = false; // the chat key's own letter comes right after it
	var field:TextField = new TextField();

	public static function start()
		if(chat == null) chat = new LanChat();

	public static function add(name:String, text:String)
	{
		if(chat == null || text.trim().length < 1) return;
		chat.lines.push({text: '$name: $text', at: Timer.stamp()});
		if(chat.lines.length > LINES) chat.lines.shift();
	}

	public static function clear()
		if(chat != null) chat.lines = [];

	/** The key that opens it, as the player set it **/
	public static function key():String
		return InputFormatter.getKeyName(ClientPrefs.keyBinds.get('chat')[0]);

	function new()
	{
		super();
		mouseEnabled = mouseChildren = false;
		field.defaultTextFormat = new TextFormat('_sans', 18, 0xFFFFFF);
		field.selectable = false;
		field.multiline = field.wordWrap = true;
		field.width = WIDTH - 10;
		field.x = 5;
		field.autoSize = LEFT;
		addChild(field);
		FlxG.game.parent.addChild(this);
		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, down, false, 1000); // before the game's
		FlxG.stage.window.onTextInput.add(input);
	}

	function input(text:String)
	{
		if(!typing || justOpened) return;
		for (i in 0...text.length)
		{
			var code:Int = text.charCodeAt(i);
			if(code >= 32 && code < 0xD800 && typed.length < MAX) typed += text.charAt(i); // no emoji: they're two halves, which BACKSPACE would part
		}
	}

	function open(on:Bool)
	{
		typing = justOpened = on;
		typed = '';
		FlxG.stage.window.textInputEnabled = on;
	}

	function down(e:KeyboardEvent)
	{
		if(!typing)
		{
			if(!Lan.connected || PsychUIInputText.focusOn != null || e.ctrlKey || e.altKey || !ClientPrefs.keyBinds.get('chat').contains(e.keyCode)) return;
			if(LanSong.stats() != null) for (note in ['left', 'down', 'up', 'right']) if(ClientPrefs.keyBinds.get('note_$note').contains(e.keyCode)) return; // it plays notes for this player
			open(true);
		}
		else switch((e.keyCode:FlxKey))
		{
			case LEFT | DOWN | UP | RIGHT: return;
			case ENTER:
				if(typed.trim().length > 0) Lan.say(typed.trim());
				open(false);
			case ESCAPE: open(false);
			case BACKSPACE: typed = typed.substr(0, typed.length - 1);
			default:
		}
		e.stopImmediatePropagation();
	}

	public static function update()
	{
		if(chat != null) chat.show();
	}

	function show()
	{
		justOpened = false;
		if(typing && !Lan.connected) open(false);
		var now:Float = Timer.stamp();
		var all:Array<String> = [for (line in lines) if(typing || now - line.at < STAYS) line.text];
		if(typing) all.push('> $typed' + (now % 1 < 0.5 ? '_' : ''));
		visible = Lan.connected && all.length > 0;
		if(!visible) return;

		var text:String = all.join('\n');
		if(field.text != text)
		{
			field.text = text;
			graphics.clear();
			graphics.beginFill(0, 0.65);
			graphics.drawRect(0, 0, WIDTH, field.height);
			graphics.endFill();
		}
		var song:Bool = LanSong.stats() != null; // there, between the scores and the arrows of downscroll; in the lobby, on its last card
		var scale = FlxG.scaleMode.scale;
		scaleX = scale.x;
		scaleY = scale.y;
		x = FlxG.game.x + (song ? 10 : 50) * scale.x;
		y = FlxG.game.y + ((song ? 555 : 588) / 720 * FlxG.height - field.height) * scale.y;
	}
}
