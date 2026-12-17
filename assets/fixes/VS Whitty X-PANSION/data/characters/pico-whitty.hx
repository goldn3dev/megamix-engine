// the base game's Pico atlas isn't in the download: Codename's Pico sheet stands in. The mod's own atlases are drawn
// facing the same way as it (checked on screen: Overhead's cutscene, alt poses and dialogue, the Ballistic intro),
// except Lo-Fight's aiming part, which V-Slice mirrors; the haymaker death is left mirrored as before (not checked).
var MIRRORED = ["picoAiming", "picoShootGun", "picoShootGun-hold", "picoBro", "picoTalk-aim", "picoPhoneCall",
	"firstDeath-haymaker", "deathLoop-haymaker", "deathConfirm-haymaker"];
function onPlayAnim(e) {
	var mirrored = MIRRORED.indexOf(e.animName) >= 0;
	flipX = mirrored;
	__baseFlipped = mirrored;
}
