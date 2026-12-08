import testlib.Counter;
import openfl.filters.ShaderFilter;

var once:Map<String, Bool> = [];
function pass(name, ?ok) {
	if (once.exists(name)) return;
	once.set(name, true);
	trace((ok == null || ok ? "PASS " : "FAIL ") + name);
}

importScript("data/scripts/helper");

var glow:CustomShader;
var label:FunkinText;

function create() {
	pass("song script");
	pass("static variables of the global script", testStatic(4) == 8 && launches > 0);
	var c = new Counter();
	c.add(2);
	pass("class of the mod's own", c.add(3) == 5 && Counter.made > 0);
	pass("SONG", SONG.meta.displayName == "Boxes" && SONG.meta.customValues.test == 5);
	pass("preprocessor", #if CODENAME_ENGINE true #else false #end);
}

function postCreate() {
	pass("imported script", helped(1) == 2 && helperVar == "public");
	pass("characters", dad.curCharacter == "boxer" && boyfriend.curCharacter == "bf");
	pass("icon", iconP2 != null && iconP2.curCharacter == "boxer");
	pass("stage", curStage == "boxes" && defaultCamZoom == 0.8);
	label = new FunkinText(0, 200, FlxG.width, "", 24, true);
	label.alignment = "center";
	label.cameras = [camHUD];
	add(label);
	glow = new CustomShader("tint");
	glow.strength = 0.0;
	FlxG.game.addShader(glow);
	var list = [for (i in 0...3) i * i];
	pass("array comprehension", list.length == 3 && list[2] == 4);
	pass("switch", switch (list[1]) { case 1: true; default: false; });
	var caught = false;
	try { throw "no"; } catch (e:Dynamic) caught = true;
	pass("try and catch", caught);
	pass("null safe", null?.field == null && (null ?? 3) == 3);
}

function onStartCountdown(e) pass("onStartCountdown");
function onCountdown(e) pass("onCountdown", e.swagCounter != null);
function onSongStart() {
	pass("onSongStart");
	FlxTween.tween(camHUD, {alpha: 0.5}, 0.3, {ease: FlxEase.quadOut, onComplete: function(t) {
		pass("tween", Math.abs(camHUD.alpha - 0.5) < 0.01);
		camHUD.alpha = 1;
	}});
	FlxTween.num(0, 1, 0.2, {}, function(v) label.alpha = v);
	new FlxTimer().start(0.5, function(t) {
		pass("timer");
		FlxG.game.removeShader(glow);
	});
}

function stepHit(step) pass("stepHit");
function beatHit(beat) {
	pass("beatHit", beat == curBeat);
	if (beat == 8) {
		remove(gf);
		insert(0, gf);
		camGame.shake(0.01, 0.2);
	}
}
function measureHit(m) pass("measureHit");
function update(elapsed) {
	pass("update", elapsed >= 0);
	label.text = "beat " + curBeat + "  score " + songScore;
}
function postUpdate(elapsed) pass("postUpdate");
function draw(e) pass("draw");
function onCameraMove(e) pass("onCameraMove", e.position != null);
function onNoteCreation(e) pass("onNoteCreation");
function onStrumCreation(e) pass("onStrumCreation");
function onInputUpdate(e) pass("onInputUpdate");
function onDadHit(e) pass("onDadHit", e.character == dad);
function onPlayerHit(e) pass("onPlayerHit, rating " + e.rating, e.rating != null && e.score > 0);
function onNoteHit(e) pass("onNoteHit");
function onPostNoteHit(e) pass("onPostNoteHit");
function onPlayerMiss(e) trace("INFO miss " + e.direction);
function onRatingUpdate(e) pass("onRatingUpdate");
function onEvent(e) if (e.event.name == "Camera Movement") pass("event of Codename's");
public function called(a, b) pass("HScript Call event", a == "1" && b == "two");
function onGamePause(e) pass("onGamePause");
function onSubstateOpen(e) pass("onSubstateOpen");
function onGameOver(e) pass("onGameOver");
function onSongEnd(e) {
	pass("onSongEnd");
	trace("INFO score " + songScore + " misses " + misses + " accuracy " + accuracy);
}
function destroy() pass("destroy");
