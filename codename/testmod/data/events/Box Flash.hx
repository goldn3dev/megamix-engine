function onEvent(e) {
	if (e.event.name != "Box Flash") return;
	trace((e.event.params[1] == 3 ? "PASS" : "FAIL") + " own event");
	camGame.flash(FlxColor.fromString(e.event.params[0]), 0.4);
}
