// the base game's new BF atlas isn't in the download: Codename's BF sheet stands in. It faces the other way
// from the mod's own atlas (bfWhittyAlts), which V-Slice mirrors, so only those animations are mirrored.
var SHEET = ["idle", "singUP", "singLEFT", "singRIGHT", "singDOWN", "singUPmiss", "singLEFTmiss", "singRIGHTmiss", "singDOWNmiss", "hey", "scared"];
function onPlayAnim(e) {
	var atlas = SHEET.indexOf(e.animName) < 0;
	flipX = atlas;
	__baseFlipped = atlas;
}
