import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.display.FlxBackdrop;
import openfl.filters.ShaderFilter;
import psychlua.LuaUtils;
import substates.PauseSubState;

var leaves = [];
var bloom = null;

function onCreatePost()
{
	PauseSubState.songName = 'breakfast-phonecall/breakfast-phonecall';
	game.dad.scrollFactor.set(0.9, 0.95);

	var sky = new FlxBackdrop(Paths.image('stages/phoneCallStreet/sky'), 0x01);
	sky.setPosition(-1885.85, -831.5);
	sky.scrollFactor.set(0.1, 0.1);
	sky.velocity.x = 20;
	sky.scale.set(1.2, 1.2);
	sky.antialiasing = ClientPrefs.data.antialiasing;
	game.insert(0, sky);

	var light = getVar('lightShade');
	light.scrollFactor.set(0, 1);
	light.blend = LuaUtils.blendModeFromString('add');
	light.alpha = 0.1;
	light.scale.set(5647.8, light.scale.y * 2);
	light.updateHitbox();

	for (name in ['housesFAR', 'houseBACK', 'houseBushesBACK', 'back', 'lamp', 'bushesR'])
		if(getVar('stand-' + name) != null) getVar('stand-' + name).visible = false;

	if(!ClientPrefs.data.lowQuality)
		for (i in 0...3) addLeaf();

	if(!ClientPrefs.data.shaders) return;
	var shader = game.createRuntimeShader('bloom');
	shader.setFloatArray('blurSize', [50, 50]);
	shader.setFloat('quality', 2);
	bloom = new ShaderFilter(shader);
	game.camGame.filters = (game.camGame.filters == null ? [] : game.camGame.filters).concat([bloom]);
}

function onGameOverStart()
{
	if(bloom != null) game.camGame.filters = [];
}

function addLeaf()
{
	var leaf = new FlxSprite();
	leaf.frames = Paths.getSparrowAtlas('stages/phoneCallStreet/leafs');
	leaf.animation.addByPrefix('leaf', 'leaf', 24, true);
	leaf.animation.play('leaf');
	leaf.antialiasing = ClientPrefs.data.antialiasing;
	game.insert(game.members.indexOf(getVar('lightShade')), leaf);
	leaves.push(leaf);
	dropLeaf(leaf);
}

function dropLeaf(leaf)
{
	leaf.setPosition(FlxG.random.float(-1500, 1500), FlxG.random.float(-150, 50));
	leaf.velocity.set(FlxG.random.float(-225, 275), FlxG.random.float(225, 450));
	leaf.angularVelocity = FlxG.random.float(-25, 65);
	var scale = FlxG.random.float(1.1, 1.35);
	leaf.scale.set(scale, scale);
	leaf.scrollFactor.x = FlxG.random.float(0.9, 1.1);
	leaf.animation.curAnim.frameRate = FlxG.random.int(4, 24);
	leaf.animation.curAnim.curFrame = FlxG.random.int(0, leaf.animation.curAnim.numFrames - 1);
}

function onUpdate(elapsed)
{
	for (leaf in leaves)
		if(leaf.y > 1550) dropLeaf(leaf);
}

function onBeatHit()
{
	if(leaves.length > 0 && leaves.length <= 9 && FlxG.random.bool(10)) addLeaf();
}
