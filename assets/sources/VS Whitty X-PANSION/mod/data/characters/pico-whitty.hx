// the base game's Pico atlas isn't in the download: Codename's Pico sheet stands in. It faces the other way
// from the mod's own atlases (Pico's cutscene and alt animations), which V-Slice mirrors, so only those are mirrored.
var SHEET = ["idle", "singUP", "singDOWN", "singDOWNmiss", "singUPmiss", "singRIGHT", "singLEFT", "singRIGHTmiss", "singLEFTmiss"];
function onPlayAnim(e) {
	var atlas = SHEET.indexOf(e.animName) < 0;
	flipX = atlas;
	__baseFlipped = atlas;
}
