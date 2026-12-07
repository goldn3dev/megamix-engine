import flixel.sound.FlxSoundData;
import funkin.backend.system.Flags;
import lime.tools.imgui.ImGui;
import lime.tools.imgui.ImGuiHandler;
import testlib.Spinner;
import flixel.util.*;

var once:Map<String, Bool> = [];
function pass(name, ?ok) {
	if (once.exists(name)) return;
	once.set(name, true);
	trace((ok == null || ok ? "PASS " : "FAIL ") + "1.1 " + name);
}

var spinner:Spinner;
var cube;
var shader;

function create() {
	pass("version " + Flags.VERSION, Flags.VERSION.substr(0, 3) == "1.1");
	pass("API version", Flags.MOD_API_VERSION == 3 && Flags.SUSTAINS_AS_ONE_NOTE && !Flags.USE_LEGACY_TIMING);
	pass("import of a whole package", FlxStringUtil != null && FlxStringUtil.formatTime(61) == "1:01");
	pass("switch with a guard", switch (5) { case 5 if (!true): false; case 5 if (once != null): true; default: false; });
	pass("sound data", FlxSoundData != null);
	pass("flixel-animate", FlxAnimate != null && new FunkinSprite().animateAtlas == null);
}

function drawImGui() {
	ImGui.begin("test");
	ImGui.text("PASS");
	ImGui.end();
	pass("ImGui");
}

function postCreate() {
	spinner = new Spinner(200, 300);
	spinner.cameras = [camHUD];
	add(spinner);

	shader = FunkinShader.fromFile("flip");
	spinner.shader = shader;

	// 3D
	FoxRenderer.initLibs();
	var scene = new FoxScene(FlxG.width, FlxG.height);
	scene.cameras = [camHUD];
	add(scene);
	var camera = new FoxCamera(0, 0, 5);
	scene.add(camera);
	scene.foxCameras.push(camera);
	cube = new FoxModel();
	var material = new FoxMaterial(FoxShader.fromAsset("foxlite/basic", ["SOLID"]));
	material.setColor(0xFFFF00FF);
	cube.addMesh(new FoxCubeMesh(1, 1, 1, material));
	scene.add(cube);

	ImGuiHandler.instance.addCallback(drawImGui);
}

function update(elapsed:Float) {
	cube.rotation.x += elapsed;
	cube.rotation.y += elapsed;
	pass("update");
}
function onBopZoom(e) pass("onBopZoom");
function onRatingsShown(e) pass("onRatingsShown");
function onPostEvent(e) pass("onPostEvent");
function onSongStart() new FlxTimer().start(3, function(_) {
	pass("class that extends FlxSprite", spinner.updates > 10 && spinner.angle > 0);
	pass("music", FlxG.sound.music.time > 2000 && Math.abs(Conductor.songPosition - FlxG.sound.music.time) < 100);
});

function destroy() {
	ImGuiHandler.instance.removeCallback(drawImGui);
	pass("destroy");
}
