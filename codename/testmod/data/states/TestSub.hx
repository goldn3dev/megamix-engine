function create() {
	add(new FlxSprite(200, 200).makeGraphic(880, 320, 0xAA000000));
	trace("PASS own substate");
}
function update(elapsed:Float) if (controls.BACK) close();
