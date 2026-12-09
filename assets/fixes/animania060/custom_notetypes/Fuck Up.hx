// Notes that a character fumbles: the strum is pressed by itself, the note stays, and they play an animation
// (the animations are the notes' own, which Psych Engine's charts have no place for)

var todo = [];

function onCreate()
{
	var surprise = game.songName == 'bopeebo';
	var anims = surprise ? ['bope'] : ['fresh fuck', 'fresh fuck2'];
	for (note in game.unspawnNotes) if (note.noteType == 'Fuck Up')
	{
		note.ignoreNote = note.blockHit = true;
		note.noAnimation = note.noMissAnimation = true;
		todo.push({note: note, at: note.strumTime - (surprise ? 0 : FlxG.random.float(150, 250)), anim: anims[todo.length], press: surprise ? 'pressed' : 'confirm'});
	}
}

function onUpdate(elapsed)
{
	if (todo.length < 1 || Conductor.songPosition < todo[0].at) return;
	var now = todo.shift();
	var player = now.note.mustPress;
	var strum = (player ? game.playerStrums : game.opponentStrums).members[now.note.noteData];
	strum.playAnim(now.press, true);
	strum.resetAnim = 0.15;
	now.note.multAlpha = 0.5;

	var char = player ? game.boyfriend : game.dad;
	if (now.anim == null || !char.hasAnimation(now.anim)) return;
	char.playAnim(now.anim, true);
	char.specialAnim = true;
}
