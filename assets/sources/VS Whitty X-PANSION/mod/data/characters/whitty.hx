// WhittyCharacter: his miss animations come with a groan
function onPlayAnim(e) {
	if (StringTools.endsWith(e.animName, "miss")) FlxG.sound.play(Paths.soundRandom("whitty/Badnoise", 1, 3));
}
