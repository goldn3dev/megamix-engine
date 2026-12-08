import funkin.menus.TitleState;

var redirectStates:Map<FlxState, Void->Dynamic> = [
	TitleState => () -> {
		if (FlxG.save.data.tenna_firstStartup == null) {
			FlxG.save.data.tenna_firstStartup = true;
			FlxG.save.flush();
			return new ModState("tenna/GonerSettings");
		}
		return new ModState("tenna/TitleState");
	},
	MainMenuState => () -> {
		return new ModState("tenna/MainMenuState");
	},
	FreeplayState => () -> {
		return new ModState("tenna/FreeplayState");
	}
];

function preStateSwitch() {
	for (redirectState in redirectStates.keys())
		if (Std.isOfType(FlxG.game._requestedState, redirectState))
			FlxG.game._requestedState = getTargetState(redirectState);
}

function getTargetState(state) {
	var target = redirectStates.get(state);
	return target();
}

// TODO: Remove before release?
function postUpdate() {
	if (FlxG.keys.justPressed.F6) {
		FlxG.resetState();
	}
	if (FlxG.keys.justPressed.F7) {
		FlxG.state.openSubState(new ModSwitchMenu());
	}

	if (FlxG.keys.justPressed.F8) {
		FlxG.save.data.tenna_firstStartup = null;
		FlxG.save.flush();
		FlxG.switchState(new ModState("tenna/GonerSettings"));
	}
}