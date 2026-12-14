// FPS Plus' GameOverSubState for this mod: its own camera at the game's zoom, the death character where the player stood,
// a 3 second pan after the death delay, and the death song once the first animation ends.
import flixel.FlxObject;
import funkin.backend.MusicBeatState;
import openfl.media.Sound;
import sys.FileSystem;

// FPS Plus death characters (BkDead.hxc, BfBkDead.hxc); BfBkDead's sprite is FPS Plus' own, so the base game's dead BF stands in
var DEATH = [
	"BkDead" => {char: "BkDead", labels: ["Explosion", "Loop", "Confirm"], offset: [0, 90], repos: [20, -20],
		sound: "tuesday1/bk-blow-up", song: "assets/weekend1/music/gameOver-pico.ogg", end: "assets/weekend1/music/gameOverEnd-pico.ogg"},
	"BfBkDead" => {char: "bf-dead", labels: null, offset: [0, 25], repos: [0, 0],
		sound: "gameOverSFX", song: null, end: null}
];

var info; var d; var ch; var camGO; var camFollow; var isEnding = false;

function create(e) {
	info = PlayState.instance.scripts.publicVariables.get("fpsDeath");
	if (info == null || !DEATH.exists(info.char)) return; // not one of this mod's deaths: Codename's own
	e.cancel();
	d = DEATH[info.char];

	camGO = new FlxCamera();
	camGO.zoom = info.zoom;
	FlxG.cameras.add(camGO, false);
	camFollow = new FlxObject(info.camX, info.camY, 1, 1);
	add(camFollow);
	camGO.follow(camFollow, null, 1);

	ch = new Character(info.x, info.y, d.char, true);
	ch.danceOnBeat = false;
	ch.cameras = [camGO];
	if (d.labels != null) {
		// FPS Plus atlas death: facesLeft and isPlayer, so drawn as authored; top-left on the player's, then repositionDeath
		ch.animation.destroyAnimations();
		ch.animOffsets.clear();
		ch.anim.addByFrameLabel("firstDeath", d.labels[0], 24, false);
		ch.anim.addByFrameLabel("deathLoop", d.labels[1], 24, true);
		ch.anim.addByFrameLabel("deathConfirm", d.labels[2], 24, false);
		ch.flipX = false;
		ch.playerOffsets = ch.isPlayer;
		ch.__baseFlipped = false;
		ch.useRenderTexture = true;
		ch.applyStageMatrix = false;
		ch.setPosition(info.x + d.repos[0], info.y + d.repos[1]);
		ch.playAnim("firstDeath", true, "LOCK");
	} else {
		// a sheet from another engine: stand it on the player's feet instead
		ch.globalOffset.set(0, 0);
		ch.playAnim("firstDeath", true, "LOCK");
		ch.setPosition(info.feetX - ch.frameWidth * ch.scale.x / 2, info.feetY - ch.frameHeight * ch.scale.y);
	}
	add(ch);

	new FlxTimer().start(0.5, function(_) { // deathDelay
		FlxTween.tween(camFollow, {x: ch.x + ch.frameWidth * ch.scale.x / 2 + d.offset[0], y: ch.y + ch.frameHeight * ch.scale.y / 2 + d.offset[1]}, 3, {ease: FlxEase.expoOut});
	});
	FlxG.sound.play(Paths.sound(d.sound));
}

// the pico game over tracks are the base game's, which MegaMix ships with its own assets
function music(path:String, fallback:String) {
	if (path != null && FileSystem.exists(path)) return Sound.fromFile(path);
	return Paths.music(fallback);
}

function update(elapsed:Float) {
	if (ch == null) return;
	if (controls.ACCEPT && !isEnding) {
		isEnding = true;
		ch.playAnim("deathConfirm", true, "LOCK");
		if (FlxG.sound.music != null) FlxG.sound.music.stop();
		var songEnd = d.end != null && FileSystem.exists(d.end) ? FlxG.sound.play(Sound.fromFile(d.end)) : FlxG.sound.play(Paths.sound("gameOverEnd"));
		new FlxTimer().start(0.6, function(_) {
			camGO.fade(0xFF000000, 1, false, function() {
				if (songEnd != null && songEnd.playing) songEnd.fadeOut(0.5);
				MusicBeatState.skipTransOut = true;
				FlxG.switchState(new PlayState()); // the start cutscene isn't replayed (seenCutscene stays set)
			});
		});
	}
	if (controls.BACK && !isEnding) {
		isEnding = true;
		if (FlxG.sound.music != null) FlxG.sound.music.stop();
		FlxG.sound.play(Paths.sound("menu/cancel"));
		exit();
	}
	if (ch.getAnimName() == "firstDeath" && ch.isAnimFinished() && !isEnding) {
		ch.playAnim("deathLoop", true, "LOCK");
		FlxG.sound.playMusic(music(d.song, "gameOver"));
	}
}

function destroy() {
	if (camGO != null && FlxG.cameras.list.contains(camGO)) FlxG.cameras.remove(camGO, true); // a state switch may have taken it already
}
