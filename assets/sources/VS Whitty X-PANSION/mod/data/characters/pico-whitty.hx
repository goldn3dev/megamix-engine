// the base game's Pico atlas isn't in the download: Codename's Pico sheet stands in. It faces the other way
// from the mod's own atlases (Pico's cutscene and alt animations), which V-Slice mirrors, so only those are mirrored.
var SHEET = ["idle", "singUP", "singDOWN", "singDOWNmiss", "singUPmiss", "singRIGHT", "singLEFT", "singRIGHTmiss", "singLEFTmiss"];
// Overhead's own poses (its alt idle and sings, cheese, eepy...) the dialogue's plain talk and idle, and his cocking and swag poses are drawn facing the other way from the cutscene atlases
var OVERHEAD = ["lookAtThisCHUD", "yapping", "SUPERFUCKYOU", "dodge", "cheese", "eepy", "trans", "train", "picoTalk", "picoIdleRef",
	"picoCocking", "picoTalk-cock", "picoCockToTalk", "picoTalk-swag", "picoSwagToIdle"]; // the overhead cutscene's second half
function onPlayAnim(e) {
	var atlas = SHEET.indexOf(e.animName) < 0 && OVERHEAD.indexOf(e.animName) < 0 && e.animName.indexOf("-alt") < 0;
	flipX = atlas;
	__baseFlipped = atlas;
}
