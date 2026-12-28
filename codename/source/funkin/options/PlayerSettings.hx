package funkin.options;

import flixel.util.FlxSignal;
import funkin.backend.system.Controls;

// import props.Player;
// import ui.DeviceManager;
class  PlayerSettings
{
	static public var numPlayers(default, null) = 0;
	static public var numAvatars(default, null) = 0;
	static public var solo(default, null):PlayerSettings;
	static public var player1(default, null):PlayerSettings;
	static public var player2(default, null):PlayerSettings;

	#if (haxe >= "4.0.0")
	static public final onAvatarAdd = new FlxTypedSignal<PlayerSettings->Void>();
	static public final onAvatarRemove = new FlxTypedSignal<PlayerSettings->Void>();
	#else
	static public var onAvatarAdd = new FlxTypedSignal<PlayerSettings->Void>();
	static public var onAvatarRemove = new FlxTypedSignal<PlayerSettings->Void>();
	#end

	public var id(default, null):Int;

	#if (haxe >= "4.0.0")
	public final controls:Controls;
	#else
	public var controls:Controls;
	#end

	function new(id, scheme)
	{
		this.id = id;
		this.controls = new Controls('player$id', scheme);
	}

	public function setKeyboardScheme(scheme)
	{
		controls.setKeyboardScheme(scheme);
	}

	static public function init():Void
	{
		if (solo == null)
		{
			solo = new PlayerSettings(0, Solo);
		}
		if (player1 == null)
		{
			player1 = new PlayerSettings(0, Duo(true));
			++numPlayers;
		}
		if (player2 == null)
		{
			player2 = new PlayerSettings(0, Duo(false));
			++numPlayers;
		}

		// megamix: this runs for every mod that is started, and the first controller can be gone while the second is still there
		for (player in [player1, player2])
			for (id in player.controls.gamepadsAdded.copy()) player.controls.removeGamepad(id);

		@:privateAccess var gamepads = [for (gamepad in FlxG.gamepads._gamepads) if (gamepad != null) gamepad.id];
		if (gamepads.length > 0) player1.controls.addDefaultGamepad(gamepads[0]);
		if (gamepads.length > 1) player2.controls.addDefaultGamepad(gamepads[1]);

		// DeviceManager.init();
	}

	static public function reset()
	{
		player1 = null;
		player2 = null;
		numPlayers = 0;
	}
}
