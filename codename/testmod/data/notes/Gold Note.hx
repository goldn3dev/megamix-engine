var made = false, hit = false;
function onNoteCreation(e) {
	if (e.noteType != "Gold Note") return;
	if (!made) trace("PASS own note type created");
	made = true;
	e.note.color = 0xFFFFD700;
}
function onPlayerHit(e) {
	if (e.noteType != "Gold Note") return;
	e.score += 1000;
	if (!hit) trace("PASS own note type hit");
	hit = true;
}
