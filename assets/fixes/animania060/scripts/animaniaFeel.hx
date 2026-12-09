// What all of Animania's songs have: its countdown, camera nudges on notes, the opponent's splashes and its note style.
//
// For song scripts that change a strum's or a note's skin and want it back:
// getVar('animaniaSkinStrum')(strum) and getVar('animaniaSkinNote')(note).
// getVar('animaniaCountdown')(step) shows 3, 2, 1, go and nothing for a step of 0 to 4.

var style = null;
var focus = null;
var nudge = [0.0, 0.0];
var drawn = [0.0, 0.0];
var over = false;
var count = null;
var COUNT_SOUNDS = ['intro3', 'intro2', 'intro1', 'introGo'];

function onCreatePost()
{
	setVar('animaniaCountdown', showCount);
	setVar('animaniaSkinStrum', skinStrum);
	setVar('animaniaSkinNote', skinNote);
	count = makeCount();

	if (['tutorial', 'test'].contains(game.songName) || ClientPrefs.data.noteSkin != ClientPrefs.defaultData.noteSkin) style = null;
	else style = 'ui/notes/' + (['cocoa', 'eggnog', 'winter-horrorland'].contains(game.songName) ? 'amtake_xmas' : 'amtake_base') + '/';

	FlxG.signals.preDraw.add(addNudge);
	FlxG.signals.postDraw.add(removeNudge);
}

function onDestroy()
{
	over = true;
	FlxG.signals.preDraw.remove(addNudge);
	FlxG.signals.postDraw.remove(removeNudge);
}

// COUNTDOWN

function makeCount()
{
	var spr = new FlxSprite();
	spr.frames = Paths.getSparrowAtlas('ui/countdown/COUNTDOWN');
	for (i in 0...4) spr.animation.addByPrefix('a' + i, ['count3', 'count2', 'count1', 'countgo'][i], 24, false);
	spr.cameras = [game.camHUD];
	spr.scrollFactor.set();
	spr.antialiasing = ClientPrefs.data.antialiasing;
	spr.visible = false;
	game.insert(game.members.indexOf(game.uiGroup), spr);
	return spr;
}

function showCount(step)
{
	if (over || count == null) return;
	FlxTween.cancelTweensOf(count);
	FlxTween.cancelTweensOf(count.scale);
	if (step > 3)
	{
		var beat = Conductor.crochet / 1000 / game.playbackRate;
		FlxTween.tween(count, {alpha: 0, angle: FlxG.random.sign() * 30}, beat / 2, {ease: FlxEase.backIn, onComplete: function(_) count.visible = false});
		FlxTween.tween(count.scale, {x: 0, y: 0}, beat / 1.8, {ease: FlxEase.backIn});
		return;
	}
	count.visible = true;
	count.alpha = 1;
	count.angle = 0;
	count.scale.set(1, 1);
	count.animation.play('a' + step, true);
	count.updateHitbox();
	count.screenCenter();
	count.scale.set(0.75, 0.75);
	if (step == 0 || step == 2) count.x += 30;
	if (StringTools.startsWith(PlayState.curStage, 'xMasCityMallAmTake')) count.x -= 280;
}

function countSound(step)
	if (step < 4) FlxG.sound.play(Paths.sound('week5/' + COUNT_SOUNDS[step] + '-eggnog'));

function onCountdownTick(tick, step)
{
	for (spr in [game.countdownReady, game.countdownSet, game.countdownGo]) if (spr != null) spr.visible = false;
	showCount(step);
	if (game.songName != 'eggnog' || step > 3) return;

	var usual = Paths.sound(COUNT_SOUNDS[step]); // the one the engine just played
	for (sound in FlxG.sound.list.members) if (sound != null && sound.playing && Math.abs(sound.length - usual.length) < 1) sound.stop();
	countSound(step);
}

function onBeatHit()
{
	// Its "CountDown" chart events
	if (game.songName != 'eggnog' || curBeat < 228 || curBeat > 232) return;
	showCount(curBeat - 228);
	countSound(curBeat - 228);
}

// NOTES

function silent(note)
	return note.isSustainNote || note.noAnimation || ['No Animation', 'parents-miss', 'solotime'].contains(note.noteType);

function onMoveCamera(who)
{
	if (focus != who) nudge = [0.0, 0.0];
	focus = who;
}

function goodNoteHit(note)
	if (!silent(note) && (focus == (game.opponentPlay ? 'dad' : 'boyfriend') || focus == 'gf')) nudgeCamera(note.noteData);

function opponentNoteHit(note)
{
	if (silent(note)) return;
	if (focus == (game.opponentPlay ? 'boyfriend' : 'dad') || focus == 'gf') nudgeCamera(note.noteData);
	if (!FlxG.random.bool(60)) return;

	if (game.health > 0.4) game.health -= 0.017;
	var strum = game.opponentStrums.members[note.noteData];
	if (strum != null && strum.visible && strum.alpha > 0.5) game.spawnNoteSplash(strum.x, strum.y, note.noteData, note, strum);
}

function nudgeCamera(dir)
{
	var by = 25 / game.camGame.zoom * game.defaultCamZoom;
	nudge = dir == 0 ? [-by, 0.0] : (dir == 1 ? [0.0, by] : (dir == 2 ? [0.0, -by] : [by, 0.0]));
}

function onUpdate(elapsed)
	for (i in 0...2) nudge[i] *= Math.pow(0.01, elapsed);

function onGameOver()
	nudge = [0.0, 0.0];

// Only while drawing, so that what moves the camera doesn't notice
function addNudge()
{
	if (over) return;
	drawn = [nudge[0], nudge[1]];
	game.camGame.scroll.x += drawn[0];
	game.camGame.scroll.y += drawn[1];
}

function removeNudge()
{
	if (over) return;
	game.camGame.scroll.x -= drawn[0];
	game.camGame.scroll.y -= drawn[1];
}

// NOTE STYLE

function skinStrum(strum)
{
	if (style == null || strum == null) return;
	var dir = ['Left', 'Down', 'Up', 'Right'][strum.ID % 4];
	strum.useRGBShader = false;
	strum.rgbShader.enabled = false;
	strum.frames = Paths.getSparrowAtlas(style + 'strums');
	strum.animation.addByPrefix('static', dir + 'Static', 24, true);
	strum.animation.addByPrefix('pressed', dir.toLowerCase() + ' press', 24, false);
	strum.animation.addByPrefix('confirm', dir.toLowerCase() + ' confirm', 24, false);
	strum.animation.play('static', true);
	strum.scale.set(0.675, 0.675);
	strum.updateHitbox();
	strum.playAnim('static', true);
}

function onCountdownStarted()
	for (strum in game.strumLineNotes.members) skinStrum(strum);

function skinNote(note)
{
	if (style == null) return;
	if (ClientPrefs.data.splashSkin == ClientPrefs.defaultData.splashSkin && note.noteSplashData.texture == null) note.noteSplashData.texture = style + 'noteSplashes';
	if (!note.isSustainNote)
	{
		note.texture = style + 'notes';
		return;
	}

	var color = Note.colArray[note.noteData];
	var end = note.animation.curAnim != null && StringTools.endsWith(note.animation.curAnim.name, 'end');
	var height = note.frameHeight * note.scale.y;
	var width = note.width;
	note.rgbShader.enabled = false;
	note.loadGraphic(Paths.image(style + 'note-holds'), true, 66, 86);
	note.animation.add(color + 'hold', [note.noteData * 2]);
	note.animation.add(color + 'holdend', [note.noteData * 2 + 1]);
	note.animation.play(color + (end ? 'holdend' : 'hold'));
	note.scale.set(0.63, end ? 0.63 : height / note.frameHeight);
	note.updateHitbox();
	note.offsetX += (width - note.width) / 2;
}

function onSpawnNote(note)
	if (note.texture == null || note.texture == '') skinNote(note);
