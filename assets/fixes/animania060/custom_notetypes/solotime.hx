// Bonus notes: they show up late, and missing one does nothing

var live = [];
var before = null;

function onCreate()
{
	for (image in ['NOTES', 'SPLASHES']) Paths.image('ui/notes/solotimenotes/solotime_' + image);
	for (note in game.unspawnNotes) if (note.noteType == 'solotime')
	{
		note.noAnimation = note.noMissAnimation = true;
		note.ratingDisabled = true;
		note.hitHealth = note.missHealth = 0;
		note.noteSplashData.texture = 'ui/notes/solotimenotes/solotime_SPLASHES';
	}
}

function onSpawnNote(note)
{
	if (note.noteType != 'solotime') return;
	live.push(note);
	if (note.isSustainNote) return;

	var size = note.scale.x;
	note.rgbShader.enabled = false;
	note.frames = Paths.getSparrowAtlas('ui/notes/solotimenotes/solotime_NOTES');
	note.animation.addByPrefix('y', 'solotime ' + ['left', 'down', 'up', 'right'][note.noteData] + ' note');
	note.animation.play('y', true);
	note.scale.set(size, size);
	note.updateHitbox();
	note.offsetX -= 4;
	note.offsetY += 5;
}

function onUpdate(elapsed)
	for (note in live.copy())
	{
		if (note == null || !note.exists)
		{
			live.remove(note);
			continue;
		}
		var near = 1 - (note.strumTime - Conductor.songPosition) / 500;
		note.multAlpha = Math.max(0, Math.min(1, Math.max(0, Math.min(1, near)) * 3 - 0.25));
		if (note.tooLate) note.ignoreNote = true;
	}

function goodNoteHitPre(note)
	before = note.noteType != 'solotime' ? null : {score: game.songScore, hits: game.totalNotesHit, combo: game.combo};

// Worth 800, and nothing else
function goodNoteHit(note)
{
	if (before == null || note.noteType != 'solotime') return;
	game.totalNotesHit = before.hits;
	if (!note.isSustainNote) game.combo = before.combo;
	if (!game.cpuControlled) game.songScore = before.score + (note.isSustainNote ? 0 : 800);
	game.updateScore(false);
}
