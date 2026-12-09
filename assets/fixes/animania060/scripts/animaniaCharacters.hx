// What Animania's characters did in their own scripts
import substates.GameOverSubstate;

var EVERY_BEAT = ['bf', 'bf-christmas', 'dad-beast', 'komi', 'komi-stand', 'tadano', 'tadano-stand'];
var LOOP_HOLDS = ['komi', 'komi-stand', 'tadano', 'tadano-stand', 'gf'];
var ANIM_NOTES = ['cheer' => ['hey', 'laugh'], 'cheer-alt' => ['cheer-alt'], 'erect-up' => ['erect up']];
var combo:Int = 0;

function onCreatePost()
{
	for (char in [game.boyfriend, game.dad]) setUp(char);

	var char = game.playerChar();
	for (note in game.unspawnNotes)
		if(note.mustPress && note.noteType == 'fresh' && char.hasAnimation('singLEFTmiss-fresh')) note.animSuffix = '-fresh'; // for misses

	if(GameOverSubstate.characterName != 'bf-dead') return;
	var suffix:String = switch(game.boyfriend.curCharacter)
	{
		case 'bf-christmas': '-xmas';
		case 'tadano', 'tadano-stand': '-tadano';
		default: '';
	}
	if(game.boyfriend.hasAnimation('firstDeath')) GameOverSubstate.characterName = game.boyfriend.curCharacter;
	GameOverSubstate.deathSoundName = 'gameplay/gameover/fnf_loss_sfx' + suffix;
	GameOverSubstate.loopSoundName = 'gameplay/gameover/gameOver' + suffix;
	GameOverSubstate.endSoundName = 'gameplay/gameover/gameOverEnd' + suffix;
}

function setUp(char)
{
	if(char == null) return;
	if(EVERY_BEAT.contains(char.curCharacter)) char.danceEveryNumBeats = 1;
	else if(char.curCharacter == 'parents-christmas') char.danceEveryNumBeats = 2;
	else if(char.curCharacter == 'monster-plant') // dances once it has transformed
	{
		char.danceIdle = false;
		char.danceEveryNumBeats = 2;
		char.dance();
	}
}

function special(char, anim:String)
{
	char.playAnim(anim, true);
	char.specialAnim = true;
}

function goodNoteHitPre(note) sing(game.playerChar(), note);
function opponentNoteHitPre(note) sing(game.opponentChar(), note);

function sing(char, note)
{
	if(char == null || note.noAnimation || note.gfNote) return;
	if(note.noteType == 'solotime' || note.noteType == 'Fuck Up') return;
	if(note.noteType == 'parents-miss')
	{
		note.noAnimation = true;
		char.idleSuffix = '-angry';
		char.recalculateDanceIdle();
		char.danceEveryNumBeats = 2;
		return;
	}
	if(char == game.dad && char.skipDance && char.curCharacter == 'parents-christmas') char.skipDance = false;

	var anims = ANIM_NOTES.get(note.noteType);
	if(anims != null) for (anim in anims) if(char.hasAnimation(anim))
	{
		note.noAnimation = true;
		if(!note.isSustainNote) special(char, anim);
		return;
	}

	var suffix:String = switch(note.noteType)
	{
		case 'Alt Animation': '-alt';
		case 'beatbox', 'blush', 'fresh', 'both': '-' + note.noteType;
		default: '';
	}
	var anim:String = game.singAnimations[note.noteData];
	for (tried in [suffix + char.idleSuffix, suffix, ''])
	{
		note.animSuffix = tried;
		if(char.hasAnimation(anim + tried)) break;
	}

	if(note.isSustainNote && !LOOP_HOLDS.contains(char.curCharacter)) // holds the pose
	{
		note.noAnimation = true;
		char.holdTimer = 0;
	}
}

function goodNoteHit(note)
{
	if(note.isSustainNote) return;
	combo = game.combo;
	cheer('combo' + combo);
}

function noteMiss(note)
{
	drop();
	var char = game.playerChar();
	var anim:String = game.singAnimations[note.noteData] + 'miss' + char.idleSuffix;
	if(char.idleSuffix != '' && note.animSuffix == '' && !note.noMissAnimation && !note.gfNote && char.hasAnimation(anim)) char.playAnim(anim, true);
}

function noteMissPress(direction) drop();

function drop()
{
	if(combo >= 80) cheer('drop80');
	if(combo >= 50) cheer('drop50');
	combo = 0;
}

function cheer(anim:String)
	if(game.gf != null && game.gf.curCharacter.indexOf('gf') == 0 && game.gf.hasAnimation(anim) && game.gf.getAnimationName() != 'fresh solo') special(game.gf, anim);

function onCountdownTick(tick, counter:Int)
{
	if(counter > 3) return;
	for (char in [game.gf, game.dad]) if(char != null && char.curCharacter.indexOf('gf') == 0)
		for (anim in [['count three', 'count two', 'count one', 'cheer'][counter], 'count' + (3 - counter)])
			if(char.hasAnimation(anim)) special(char, anim);
}

function onEvent(name:String, value1:String, value2:String, time:Float)
{
	if(name == 'Change Character')
	{
		for (char in [game.boyfriend, game.dad]) setUp(char);
		return;
	}
	if(name != 'Play Animation') return;

	switch(value1)
	{
		case 'angy': idle(game.dad, '-angry');
		case 'imok': idle(game.dad, '');
		case 'skibidi':
			idle(game.dad, '');
			game.dad.danceEveryNumBeats = 1;
		case 'switch':
			game.dad.danceIdle = !game.dad.danceIdle;
			game.dad.danceEveryNumBeats = 2;
			game.dad.specialAnim = false;
			game.dad.dance();
		case 'stop drop dance': idle(game.gf, '');
		// These dance so once the animation is over
		case 'pre-dance': after(game.gf, '-dance');
		case 'fresh solo': after(game.gf, '-drop');
		case 'end-dance': after(game.gf, '');
		// The last thing they do
		case 'cheer-alt', 'endAnimation': game.boyfriend.skipDance = true;
		case 'endConv': game.dad.skipDance = true;
		case 'cocoaSolo', 'cocoaSoloLookLeft', 'cocoaSoloLookRight': // until they sing
			game.dad.specialAnim = false;
			game.dad.skipDance = true;
	}
}

function after(char, suffix:String)
{
	char.idleSuffix = suffix;
	char.recalculateDanceIdle();
	char.danced = false;
}

function idle(char, suffix:String)
{
	after(char, suffix);
	char.specialAnim = false;
	char.dance();
}

// The death animations are drawn where the living ones are, which an atlas' size doesn't tell
function onGameOverStart()
{
	var bf = game.boyfriend;
	if(GameOverSubstate.characterName != bf.curCharacter) return;
	var follow = GameOverSubstate.instance.camFollow;
	if(bf.curCharacter == 'bf-christmas') follow.setPosition(bf.x + 80, bf.y + 280);
	else follow.setPosition(bf.getMidpoint().x - 100 - bf.cameraPosition[0] + game.boyfriendCameraOffset[0], bf.getMidpoint().y - 100 + bf.cameraPosition[1] + game.boyfriendCameraOffset[1]);
}
