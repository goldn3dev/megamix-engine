// the mod's scripts/songs/overhead-erect.hxc: the arrows appear two at a time on beats 12-15, Whitty's idle changes
// with his mood, and in the fast parts both idles restart on every beat.
function postCreate() {
	for (line in [strumLines.members[0], strumLines.members[1]]) for (s in line.members) s.visible = false;
}

function rebop(c) {
	if (c != null && c.getAnimName() == "idle" + c.idleSuffix) c.playAnim("idle" + c.idleSuffix, true, "DANCE");
}

function beatHit(beat:Int) {
	if ((beat > 239 && beat < 304) || (beat > 463 && beat < 592)) { rebop(dad); rebop(boyfriend); }
	switch (beat) {
		case 12: strumLines.members[0].members[0].visible = strumLines.members[0].members[1].visible = true;
		case 13: strumLines.members[0].members[2].visible = strumLines.members[0].members[3].visible = true;
		case 14: strumLines.members[1].members[0].visible = strumLines.members[1].members[1].visible = true;
		case 15: strumLines.members[1].members[2].visible = strumLines.members[1].members[3].visible = true;
		case 212, 436: dad.idleSuffix = "-alt";
		case 237, 460: dad.idleSuffix = "";
		case 548: dad.idleSuffix = "-embarrassed";
	}
}
