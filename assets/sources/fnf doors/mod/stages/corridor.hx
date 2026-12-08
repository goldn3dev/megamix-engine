// Made by FNF Mega Pack: Seek's hallway, rebuilt from the mod's own exe
import flixel.addons.display.FlxBackdrop;

// Beats each chase starts and ends on, and whether it's the faster, burning one
var RUNS = [
	'delve' => [[80, 497, false]],
	'encounter' => [[96, 293, false]],
	'found-you' => [[256, 384, false], [480, 705, true]],
	'found-you-hell' => [[128, 576, false], [640, 861, true]],
	'ready-or-not' => [[96, 224, false], [352, 479, false], [480, 549, true]]
];
var TILE = 2048;

var hall, fog, arm, seekLegs, bfLegs;
var runs = [];
var run = null;
var speed = 0;
var tiles = 0;
var furnitureTime = 0;
var doorPassed = false;
var scenery = [];
var seekMoved = [];
var dadX = 0;

function legs(image, anim, fps, x, y) {
	var spr = new FlxSprite(x, y);
	spr.frames = Paths.getSparrowAtlas(image);
	spr.animation.addByPrefix('idle', anim, fps, true);
	spr.animation.play('idle');
	spr.antialiasing = ClientPrefs.data.antialiasing;
	spr.visible = false;
	game.addBehindGF(spr);
	return spr;
}

function onCreate() {
	var song = Paths.formatToSongPath(PlayState.SONG.song);
	if(RUNS.exists(song)) runs = RUNS.get(song);

	hall = new FlxBackdrop(Paths.image('seekBG/seekBG'), 0x01);
	hall.antialiasing = ClientPrefs.data.antialiasing;
	game.addBehindGF(hall);
	arm = legs('characters/bf_run/back_arm', 'back arm', 24, 1420, 800);
	seekLegs = legs('characters/seek_run/seek_legs', 'legs anim', 24, -130, 650);
	bfLegs = legs('characters/bf_run/leggos', 'LEGGOS', 36, 1330, 830);

	if(!ClientPrefs.data.lowQuality) {
		fog = new FlxBackdrop(Paths.image('seek_fog'));
		fog.alpha = 0.4;
		fog.visible = false;
		fog.cameras = [game.camHUD];
		game.insert(0, fog);
	}
	// The second half of the song needs these, and loading them mid-chase would stutter
	for(image in ['seekBGFinal', 'seekBGEnd', 'seekBGEndFront', 'seekBGFinalEnd', 'seekBGFinalEndFront', 'fire']) Paths.image('seekBG/' + image);
}

function onCreatePost() {
	dadX = game.dadGroup.x;
	game.dad.alpha = 0.0001;
}

function place(image, x, y, front, sheet) {
	var spr = new FlxSprite(x, y);
	if(sheet) {
		spr.frames = Paths.getSparrowAtlas(image);
		spr.animation.addByPrefix('idle', 'fire', 8, true);
		spr.animation.play('idle');
	}
	else spr.loadGraphic(Paths.image(image));
	spr.antialiasing = ClientPrefs.data.antialiasing;
	spr.velocity.x = -speed;
	if(front) game.add(spr);
	else game.insert(game.members.indexOf(arm), spr);
	scenery.push(spr);
	return spr;
}

function clearScenery() {
	for(spr in scenery) {
		game.remove(spr, true);
		spr.destroy();
	}
	scenery = [];
}

function setRun(next) {
	run = next;
	clearScenery();
	speed = run == null ? 0 : (run[2] ? 3520 : 2816);
	hall.loadGraphic(Paths.image(run != null && run[2] ? 'seekBG/seekBGFinal' : 'seekBG/seekBG'));
	hall.x = 0;
	hall.velocity.x = -speed;
	tiles = 0;
	doorPassed = false;
	if(fog != null) {
		fog.visible = run != null;
		fog.velocity.x = -speed;
	}
	bfLegs.animation.curAnim.frameRate = run != null && run[2] ? 40 : 36;
	game.boyfriendGroup.setPosition(run != null ? 1295 : 1200, run != null ? 415 : 340);
}

function addTile(x) {
	var chance = game.songPercent * 100 / 1.5;
	for(eye in [['eyeFullLeft', 8, 633], ['eyeFullLeftTop', 17, 359], ['eyeLeft', 287, 572], ['eyeLeftTop', 406, 456], ['eyeRight', 1505, 495], ['eyeRightTop', 1644, 579], ['eyeFullRight', 1917, 547]])
		if(FlxG.random.bool(chance)) place('seekBG/eyes/' + eye[0], x + eye[1], eye[2], false, false);
	if(!run[2]) return;

	for(plank in [['plankLeft', 74, 976], ['plankCenter', 657, 926], ['plankRight', 1112, 897], ['plankRightBottom', 1089, 1020], ['plankFullRight', 1683, 913]])
		if(FlxG.random.bool(20)) place('seekBG/planks/' + plank[0], x + plank[1], plank[2], false, false);
	place('seekBG/fire', x, FlxG.random.int(-70, -50), false, true);
	place('seekBG/fire', x, FlxG.random.int(260, 330), true, true).alpha = 0.5;
}

function addFurniture() {
	var x = 2300;
	var spot = (x - hall.x) % TILE;
	if(spot > 580 && spot < 1496) return; // not in front of the windows
	var side = Math.abs(spot - 650) < Math.abs(spot - 1398) ? 'Left' : 'Right';
	switch(FlxG.random.int(0, 3)) {
		case 0: place('seekBG/drawer' + side, x, 708, false, false);
		case 1: place('seekBG/table' + side, x, 708, false, false);
		case 2: place('seekBG/pillar' + side, x, 0, false, false);
		case 3: place('seekBG/columnFront' + side, x, 0, true, false);
	}
}

function onUpdate(elapsed) {
	var beat = Conductor.songPosition * PlayState.SONG.bpm / 60000;
	var now = null;
	for(r in runs) if(beat >= r[0] && beat < r[1]) now = r;
	if(now != run) setRun(now);

	if(run != null) {
		var i = scenery.length;
		while(--i >= 0) if(scenery[i].x < -5000) {
			var spr = scenery[i];
			scenery.splice(i, 1);
			game.remove(spr, true);
			spr.destroy();
		}

		// Keep scenery one tile past the right edge
		while(tiles * TILE + hall.x < 2300) {
			tiles++;
			addTile(tiles * TILE + hall.x);
		}
		furnitureTime -= elapsed;
		if(furnitureTime <= 0) {
			furnitureTime = FlxG.random.float(0.2, 0.6);
			addFurniture();
		}
		// The doorway the chase runs out through
		if(!doorPassed && beat > run[1] - 8) {
			doorPassed = true;
			var x = (run[1] - beat) * 60 / PlayState.SONG.bpm * speed - 4515;
			var name = run[2] ? 'seekBG/seekBGFinalEnd' : 'seekBG/seekBGEnd';
			place(name, x, 0, false, false);
			place(name + 'Front', x, 0, true, false);
		}
	}
}

function syncLegs(char, legSprite) {
	if(char.animation.curAnim == null || char.animation.curAnim.name != 'idle') return false;
	char.animation.curAnim.curFrame = legSprite.animation.curAnim.curFrame % char.animation.curAnim.numFrames;
	return true;
}

function onUpdatePost(elapsed) {
	var bf = game.boyfriend, dad = game.dad;
	bfLegs.visible = bf.curCharacter == 'bf_running';
	arm.visible = bfLegs.visible && syncLegs(bf, bfLegs);
	seekLegs.visible = dad.curCharacter == 'seek_run_body' && dad.alpha > 0.5;
	if(seekLegs.visible) syncLegs(dad, seekLegs);

	var section = PlayState.SONG.notes[game.curSection];
	if(section == null || game.isCameraOnForcedPos) return;
	var d = dad.getMidpoint(), b = bf.getMidpoint();
	if(section.mustHitSection) {
		if(run != null) game.camFollow.setPosition(b.x - 260, b.y - 150);
		else game.camFollow.setPosition(b.x - 360, b.y - 200);
	}
	else if(run == null) game.camFollow.setPosition(d.x + 350, d.y - 100);
	else if(dad.curCharacter == 'madseek') game.camFollow.setPosition(b.x - 560, b.y - 180);
	// Seek can be off to the left, where the camera shouldn't follow
	else game.camFollow.setPosition(d.x + 400 + dadX - game.dadGroup.x, d.y + 70);
	d.put();
	b.put();
}

function moveSeek(away, time, ease) {
	for(tween in seekMoved) tween.cancel();
	var off = away ? -2000 : 0;
	seekMoved = [FlxTween.tween(game.dadGroup, {x: dadX + off}, time, {ease: ease}), FlxTween.tween(seekLegs, {x: off - 130}, time, {ease: ease})];
}

function spawnSeek() {
	var spr = new FlxSprite(game.dad.x - 167, game.dad.y - 175);
	spr.frames = Paths.getSparrowAtlas('spawnAnims/spawnSeek');
	spr.scale.set(0.453, 0.453);
	spr.updateHitbox();
	spr.animation.addByPrefix('spawn', 'spawn', 12, false);
	spr.animation.play('spawn');
	game.addBehindDad(spr);
	spr.animation.finishCallback = function(name) {
		spr.visible = false;
		game.dad.alpha = 1;
	};
}

function hand(beats, kind) {
	var spr = new FlxSprite();
	spr.frames = Paths.getSparrowAtlas('seekBG/seekHand');
	spr.animation.addByPrefix('idle', 'Linha do tempo 1_', 24, true);
	spr.animation.play('idle');
	spr.antialiasing = ClientPrefs.data.antialiasing;
	spr.flipX = true;
	spr.scale.set(0.5, 0.5);
	spr.updateHitbox();
	spr.cameras = [game.camHUD];
	spr.setPosition(FlxG.width, kind == 'DOWN' ? -spr.height : (kind == 'UP' ? FlxG.height : FlxG.random.int(0, 500)));
	game.add(spr);

	var time = Conductor.crochet / 1000 * beats / 2;
	if(kind == 'DOWN' || kind == 'UP') FlxTween.tween(spr, {y: kind == 'DOWN' ? FlxG.height : -spr.height}, time * 2, {ease: FlxEase.sineInOut});
	FlxTween.tween(spr, {x: FlxG.width - spr.width}, time, {ease: FlxEase.quadOut, onComplete: function(t) {
		FlxTween.tween(spr, {x: FlxG.width}, time, {ease: FlxEase.quadIn, onComplete: function(t) {
			game.remove(spr, true);
			spr.destroy();
		}});
	}});
}

// Colors are like 0xFFRRGGBB, which is too big for parseInt
function color(text) return 0xFF000000 | Std.parseInt('0x' + text.substr(text.length - 6));

function onEvent(name, value1, value2, time) {
	switch(name) {
		case 'spawnSeek': spawnSeek();
		case 'spawnSeekHand':
			var beats = Std.parseFloat(value1);
			hand(Math.isNaN(beats) ? 2 : beats, value2);
		case 'seekEndSong':
			moveSeek(value2 != 'True', Std.parseFloat(value1.split(';')[0]), FlxEase.sineInOut);
		case 'Change Character':
			game.dad.alpha = 1;
		case 'cameraFlashGame': game.camGame.flash(color(value1), Std.parseFloat(value2));
		case 'cameraFadeGame': game.camGame.fade(color(value1), Std.parseFloat(value2));
		case 'endFadeGame': game.camGame.fade(color(value1), Std.parseFloat(value2), true);
	}
}
