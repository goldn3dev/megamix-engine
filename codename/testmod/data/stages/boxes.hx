var tint:CustomShader;

function create() {
	trace((far != null && sky != null ? "PASS" : "FAIL") + " stage sprites in its script");
	tint = new CustomShader("tint");
	tint.strength = 0.0;
	far.shader = tint;
}

function postCreate() {
	trace((stage.getSprite("near") != null ? "PASS" : "FAIL") + " high memory sprites");
	trace((tint.data != null && tint.data.strength != null ? "PASS" : "FAIL") + " shader");
}

function update(elapsed:Float) {
	tint.strength = Math.abs(Math.sin(Conductor.songPosition / 1000));
}
