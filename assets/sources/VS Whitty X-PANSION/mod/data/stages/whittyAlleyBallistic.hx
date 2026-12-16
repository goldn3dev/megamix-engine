// WhittyAlleyBallisticStage: the dark overlay sits on the HUD camera, the size of the screen
function postCreate() {
	remove(thefunnyeffect);
	thefunnyeffect.cameras = [camHUD];
	thefunnyeffect.setGraphicSize(FlxG.width, FlxG.height);
	thefunnyeffect.updateHitbox();
	thefunnyeffect.setPosition(0, 0);
	insert(0, thefunnyeffect);
}
