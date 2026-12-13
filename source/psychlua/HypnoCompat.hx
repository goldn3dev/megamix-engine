package psychlua;

#if HSCRIPT_ALLOWED
import flixel.FlxBasic;
import flixel.group.FlxGroup;
import flixel.math.FlxPoint;
import flixel.sound.FlxSound;
import openfl.filters.ShaderFilter;
import objects.Character;
import objects.HealthIcon;
import objects.StrumNote;
import objects.Note;

/**
 * What the scripts of mods/Hypnos Lullaby (made by ports/hypno.py) expect of their own engine.
 */
@:access(states.PlayState)
@:access(backend.MusicBeatState)
class HypnoCompat extends FlxBasic
{
	public static inline final FOLDER:String = 'Hypnos Lullaby';

	/** The song that's being played, if it's one of that mod's. **/
	public static var current:HypnoCompat;
	public static function made(file:String):Bool
		return file != null && file.contains('mods/$FOLDER/');

	/** Before PlayState makes the characters. **/
	public static function start(game:PlayState)
	{
		current = Mods.currentModDirectory == FOLDER ? new HypnoCompat(game) : null;
		if(current != null) substates.PauseSubState.songName = 'LullabyPause'; // the mod's pause music, in MegaMix's pause menu
	}

	/** The scripts' PlayState, whether they want the class or its instance. **/
	public var state:Dynamic;
	public var game:PlayState;
	var stageBuild:FlxTypedGroup<FlxBasic> = new FlxTypedGroup<FlxBasic>();
	var behind:FlxTypedGroup<FlxBasic> = new FlxTypedGroup<FlxBasic>();
	var synced:Dynamic = {};
	var song:String;

	function new(game:PlayState)
	{
		super();
		this.game = game;
		song = Paths.formatToSongPath(PlayState.SONG.song);
		makeState();
	}

	// ---- characters ----

	public static function dad():Character
		return current == null ? new Character(0, 0, PlayState.SONG.player2) : new HypnoCharacter(50, 850, PlayState.SONG.player2);

	public static function boyfriend():Character
		return current == null ? new Character(0, 0, PlayState.SONG.player1, true) : new HypnoCharacter(750, 850, PlayState.SONG.player1, true);

	/** Once there are characters, but before there's a stage. **/
	public function addGroups()
	{
		state.boyfriend = game.boyfriend;
		state.dadOpponent = state.dad = game.dad;
		state.dadStrums.character = [game.dad];
		state.dadStrums.singingCharacters = [game.dad];
		state.boyfriendStrums.character = [game.boyfriend];
		state.boyfriendStrums.singingCharacters = [game.boyfriend];
		var at:Int = game.members.indexOf(game.gfGroup);
		game.insert(at, stageBuild);
		game.insert(at + 1, behind);
		game.camZoomingMult = 0;
	}

	/** Right before the scripts' onCreatePost. **/
	public function ready()
	{
		// Events come before what the stage does on them
		game.hscriptArray.sort(function(a, b) return (isStage(a) ? 1 : 0) - (isStage(b) ? 1 : 0));

		state.iconP1 = game.iconP1;
		state.iconP2 = game.iconP2;
		state.unspawnNotes = game.unspawnNotes;
		state.uiHUD.healthBar.y = game.healthBar.y;
		state.vocals = {stop: function() game.vocals.volume = 0};
		state.songMusic = {stop: function() FlxG.sound.music.volume = 0};
		if(song == 'pasta-night') pastaNight();
		makeTrance();
		makeLyrics();
		game.add(this);
		game.isCameraOnForcedPos = true;
		game.updateIconsPosition = iconPositions;
		FlxG.camera.zoom = state.defaultCamZoom;
		sync();
	}

	function isStage(script:HScript):Bool
		return script.origin != null && script.origin.contains('/stages/');

	// ---- the state ----

	function strumLine(index:Int):Dynamic
	{
		var strums:FlxTypedGroup<StrumNote> = index == 1 ? game.playerStrums : game.opponentStrums;
		return {visible: true, downscroll: ClientPrefs.data.downScroll, autoplay: index != 1 || game.cpuControlled, character: [], singingCharacters: [], cameraFocus: null, keyAmount: 4, noteWidth: 112,
			receptors: strums, allNotes: {forEachAlive: function(func:Dynamic) game.notes.forEachAlive(function(note:Note) if(note.mustPress == (index == 1)) func(note))}};
	}

	// Stands in for one of the cameras the mod has its notes on
	function strumCamera():Dynamic
		return {alpha: 1.0, visible: true, zoom: 1.0, angle: 0.0, x: 0.0, y: 0.0, width: FlxG.width, height: FlxG.height, filters: [], shake: function(?a:Dynamic, ?b:Dynamic) {}, flash: function(?a:Dynamic, ?b:Dynamic) {}};

	function list(all:Array<Dynamic>):Dynamic
		return {members: all, length: all.length, iterator: function() return all.iterator()};

	function makeState()
	{
		var strumHUD:Array<Dynamic> = [strumCamera(), strumCamera(), strumCamera()];
		var lines:Array<Dynamic> = [strumLine(0), strumLine(1), strumLine(2)];
		var vignette:FlxCamera = new FlxCamera();
		vignette.bgColor.alpha = 0;
		ModCompat.insertCamera(FlxG.cameras.list.indexOf(game.camHUD), vignette, false);

		var speed:Float = PlayState.SONG.speed;
		var uis:Array<Dynamic> = [game.camHUD, strumHUD[0], strumHUD[1]];
		var filters:Array<openfl.filters.BitmapFilter> = [];
		state = {
			gameplayMode: 'NORMAL', old: false, assetModifier: 'base', daPixelZoom: PlayState.daPixelZoom, SONG: PlayState.SONG, curSong: PlayState.SONG.song, songDisplayName: PlayState.SONG.song,
			defaultCamZoom: .9, cameraSpeed: 1.0, songSpeed: 1.0, health: 1.0, misses: 0, canPause: true, inCutscene: false, ingameCutscene: false, camZooming: true, controls: Controls.instance,
			staticCamera: false, firstPerson: false, cameraCentered: false, newgfcam: false, manualCameraPosition: new PointClass(), camPos: new PointClass(), ratingPosition: new PointClass(),
			camGame: game.camGame, camera: game.camGame, camHUD: game.camHUD, dialogueHUD: game.camOther, vignetteCam: vignette, strumHUD: strumHUD, allUIs: uis,
			dadStrums: lines[0], boyfriendStrums: lines[1], strumLines: list(lines), playerLane: 1, laneSpeed: [speed, speed, speed, speed], defaultDownscroll: ClientPrefs.data.downScroll,
			staticValues: new Map<String, Dynamic>(), shaderCatalog: filters, bopIntensity: 1.0, bopFrequency: 1.0, beatInterval: 2.0,
			tranceActive: song == 'safety-lullaby' || song == 'left-unchecked', tranceNotActiveYet: false, tranceInterval: 0, psyshockCooldown: 80, trance: 0.0, pendulum: new FlxSprite(),
			coldness: 0.0, coldnessDisplay: 0.0, coldnessRate: 0.0, typhlosionUses: 10, useFrostbiteMechanic: false, typhlosion: null, snowAmount: 100.0, snowIntensity: .2, frostbiteTheromometer: new FlxSprite(),
			brimstoneDistortion: 0.0, riserTween: null, canRise: false, missingnoZoomIntensity: 0.0, cameraValueMissingno: 0.0, desaturateAmount: 0.0, desaturateAmplitude: 0.0, blurAmount: 0.0, gengarNoteInvis: 0.0,
			buriedIntroInterval: 0, brimstoneShaking: false, shakeProgress: [], myShake: [], pausePortraitPrefix: ['', ''], pausePortraitRevealed: [true, true], minHealth: 0.0, barFlipped: false, accuracyMod: false,
			gfStand: null, mx: null, mxHand: null, lordX: null, hypno: null, feraligatr: null, iconBfhypno: null, vignette: null, botplaySubtext: null, members: game.members, stageBuild: stageBuild, behindGroup: behind, backgroundGroup: null,
			uiHUD: {alpha: 1.0, visible: true, healthBar: {alpha: 1.0, y: 0.0, x: 0.0, min: 0.0, width: 601, barWidth: 593, percent: 50, createColoredEmptyBar: function(color:Int) barColors(color, null)},
				healthBarBG: {alpha: 1.0, width: 601}, iconGroup: {add: function(icon:FlxSprite) return game.uiGroup.add(icon), iterator: function() return [game.iconP1, game.iconP2].iterator()}},

			add: addToGame, remove: function(obj:FlxBasic, ?splice:Bool) return obj == game.dad || obj == game.boyfriend ? obj : game.remove(obj, true),
			insert: function(at:Int, obj:FlxBasic) return game.insert(Std.int(Math.max(at, game.members.indexOf(stageBuild) + 1)), obj),
			flipCharacters: flipCharacters, flipStrums: function() strumFlips++, flipHealthbar: flipHealthbar, fpSong: firstPersonSong, die: die,
			lcBar1: function() barColors(0xFF31B0D1, 0xFFA5004D), lcBar2: function() barColors(0xFFA5004D, 0xFFF9DF44), hbBar: function() barColors(0xFF31B0D1, 0xFF7E5D91),
			doMoneyBag: function() game.endSong(), hbEnding: function() for (cam in [game.camGame, game.camHUD]) FlxTween.tween(cam, {alpha: 0}, 1.5),
			setupGlitchShader: glitchShader, setupBrimstoneShaders: brimstoneShaders, setupFrostbite: frostbite, startBrimstone: startBrimstone, brimstoneIntro: brimstoneIntro,
			startUnown: function(seconds:Float, word:String) game.add(new Unown(this, seconds, word)),
			setLaneSpeed: laneSpeed, psyshock: function() {}, strumlineCameraRoll: function(a:Dynamic, ?b:Dynamic) {}, displayRating: function(a:Dynamic, ?b:Dynamic, ?c:Dynamic) {}, popUpCombo: function(?a:Dynamic) {}, purinActivate: function() {}
		};
		state.instance = state;
	}

	public function die()
	{
		game.health = 0;
		game.doDeathCheck();
	}

	function addToGame(obj:FlxBasic):FlxBasic
	{
		// Puts them in front of everything that was added so far
		var group:FlxBasic = obj == game.dad ? game.dadGroup : obj == game.boyfriend ? game.boyfriendGroup : null;
		if(group != null)
		{
			game.remove(group, true);
			game.add(group);
		}
		else if(!game.members.contains(obj)) game.add(obj);
		return obj;
	}

	function addToStage(obj:FlxBasic):FlxBasic
	{
		if(obj == game.dad || obj == game.boyfriend) return addToGame(obj);
		if(!stageBuild.members.contains(obj)) stageBuild.add(obj);
		return obj;
	}

	function flipCharacters()
	{
		var dad:HypnoCharacter = cast game.dad;
		var bf:HypnoCharacter = cast game.boyfriend;
		var x:Float = bf.x;
		bf.x = dad.x;
		dad.x = x;
		for (char in [dad, bf])
		{
			char.flipLeftRight();
			if(char.atlasCharacter != null) char.atlasCharacter.setPosition(char.x, char.y);
		}
		strumFlips++;
		if(song != 'brimstone') flipHealthbar();
	}

	function flipHealthbar()
	{
		state.barFlipped = !state.barFlipped;
		game.healthBar.leftToRight = state.barFlipped;
		for (icon in [game.iconP1, game.iconP2]) icon.flipX = !icon.flipX;
		barColors(null, null);
	}

	var empty:Null<Int>;
	var filled:Null<Int>;
	function barColors(newEmpty:Null<Int>, newFilled:Null<Int>)
	{
		if(newEmpty != null) empty = newEmpty;
		if(newFilled != null) filled = newFilled;
		function of(char:Character):FlxColor return FlxColor.fromRGB(char.healthColorArray[0], char.healthColorArray[1], char.healthColorArray[2]);
		var left:FlxColor = empty == null ? of(game.dad) : FlxColor.fromInt(empty);
		var right:FlxColor = filled == null ? of(game.boyfriend) : FlxColor.fromInt(filled);
		if(state.barFlipped) game.healthBar.setColors(right, left);
		else game.healthBar.setColors(left, right);
	}

	function iconPositions()
	{
		var left:HealthIcon = state.barFlipped ? game.iconP1 : game.iconP2;
		var right:HealthIcon = state.barFlipped ? game.iconP2 : game.iconP1;
		right.x = game.healthBar.barCenter + (150 * right.scale.x - 150) / 2 - 26;
		left.x = game.healthBar.barCenter - (150 * left.scale.x) / 2 - 52;
		var other:HealthIcon = state.iconBfhypno;
		if(other != null)
		{
			other.setPosition(game.iconP2.x, game.iconP2.y);
			other.flipX = game.iconP2.flipX;
		}
	}

	function firstPersonSong()
	{
		state.firstPerson = true;
		var middle:FlxPoint = game.dad.getMidpoint();
		var data:Dynamic = cast(game.dad, HypnoCharacter).characterData;
		state.manualCameraPosition.set(middle.x + 100 + data.camOffsetX, middle.y - 100 + data.camOffsetY);
		game.boyfriend.alpha = 0;
		state.dadStrums.visible = false;
	}

	function laneSpeed(lane:Int)
	{
		var speed:Float = state.laneSpeed[lane] / PlayState.SONG.speed;
		for (all in [game.unspawnNotes, game.notes.members])
			for (note in all)
				if(note != null && note.mustPress && note.noteData == lane) note.multSpeed = speed;
	}

	// ---- shaders ----

	function catalog(name:String):ShaderFilter
	{
		var filter:ShaderFilter = new ShaderFilter(new HypnoShader('', shader(name)));
		state.shaderCatalog.push(filter);
		game.camGame.filters = state.shaderCatalog;
		return filter;
	}

	var glitch:ShaderFilter;
	function glitchShader()
	{
		if(glitch != null) return;
		glitch = catalog('glitch');
		setUniform(glitch.shader, 'prob', 0);
	}

	var brimstone:ShaderFilter;
	function brimstoneShaders()
		if(brimstone == null) brimstone = catalog('camEffects');

	var snow:ShaderFilter;
	var uses:FlxText;
	function frostbite()
	{
		snow = new ShaderFilter(new HypnoShader('', shader('snowfall')));
		state.vignetteCam.filters = [snow];

		var bar:FlxSprite = state.frostbiteTheromometer;
		bar.frames = Paths.getSparrowAtlas('UI/base/Thermometer');
		for (i in 1...4) bar.animation.addByPrefix('stage$i', 'Therm$i', 24, true);
		bar.animation.play('stage1');
		bar.scale.set(.6, .6);
		bar.updateHitbox();
		bar.setPosition(20, (FlxG.height - bar.height) / 2);
		game.uiGroup.add(bar);
		uses = new FlxText(bar.x, bar.y + bar.height, bar.width, '', 24);
		uses.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		game.uiGroup.add(uses);
	}

	var firing:Float = 0;
	function updateFrostbite(elapsed:Float)
	{
		state.coldnessDisplay = FlxMath.lerp(state.coldnessDisplay, state.coldness, Math.min(1, elapsed * 4));
		uses.text = 'x' + Std.int(Math.max(0, state.typhlosionUses));
		if(firing > 0)
		{
			firing -= elapsed;
			if(firing <= 0) state.typhlosion.playAnim('idle');
		}
		else if(state.typhlosionUses > 0 && (game.cpuControlled ? state.coldness > .6 : FlxG.keys.justPressed.SPACE))
		{
			FlxG.sound.play(Paths.sound('TyphlosionUse'));
			state.typhlosion.playAnim('fire', true);
			firing = 1.2;
			state.coldness = Math.max(0, state.coldness - (state.typhlosionUses / 10 * .2625 + .2));
			state.typhlosionUses--;
		}
	}

	static function setUniform(shader:openfl.display.Shader, name:String, value:Float)
	{
		var param:Dynamic = Reflect.field(shader.data, name);
		if(param != null) param.value = [value];
	}

	function updateShaders()
	{
		if(brimstone != null) setUniform(brimstone.shader, 'distort', state.brimstoneDistortion);
		if(glitch != null) setUniform(glitch.shader, 'intensityChromatic', state.missingnoZoomIntensity);
		if(snow != null)
		{
			setUniform(snow.shader, 'time', Conductor.songPosition / 1000);
			setUniform(snow.shader, 'intensity', state.snowIntensity);
			Reflect.field(snow.shader.data, 'amount').value = [Std.int(state.snowAmount)];
		}
		if(state.vignette != null) setUniform(state.vignette.shader, 'time', Conductor.songPosition / 1000);
		for (obj in stageBuild.members)
		{
			var sprite:FlxSprite = Std.isOfType(obj, FlxSprite) ? cast obj : null;
			if(sprite == null || sprite.shader == null || Reflect.field(sprite.shader.data, 'desaturationAmount') == null) continue;
			setUniform(sprite.shader, 'desaturationAmount', state.desaturateAmount);
			setUniform(sprite.shader, 'distortionTime', Conductor.songPosition / 1000);
			setUniform(sprite.shader, 'amplitude', state.desaturateAmplitude);
			setUniform(sprite.shader, 'frequency', 8);
		}
	}

	function startBrimstone()
		cast(game.dad, HypnoCharacter).canAnimate = false;

	function brimstoneIntro()
	{
		game.camGame.shake(state.buriedIntroInterval < 4 ? .008 : .02, .3);
		state.buriedIntroInterval++;
		if(state.buriedIntroInterval != 3) return;
		var dad:HypnoCharacter = cast game.dad;
		dad.canAnimate = true;
		dad.playAnim('scream', true);
		dad.specialAnim = true;
	}

	// ---- pasta night ----

	function pastaNight()
	{
		game.dad.alpha = game.boyfriend.alpha = 0;
		var mx = new HypnoCharacter(0, 0, 'mx'), hand = new HypnoCharacter(0, 0, 'mx-front');
		for (char in [mx, hand])
		{
			char.screenCenter();
			char.x -= 480;
			char.y += 280;
		}
		var block:FlxSprite = new FlxSprite(mx.x - 185, mx.y + 460);
		block.frames = Paths.getSparrowAtlas('characters/mx/mxblock');
		block.animation.addByPrefix('idle', 'blockIdle', 24, true);
		block.animation.play('idle');
		var lordX = new HypnoPlayer(0, 0, 'lord-x');
		lordX.setPosition(game.boyfriend.x, game.boyfriend.y - 400);
		var hypno = new HypnoCharacter(0, 0, 'hypno-cards'), front = new HypnoCharacter(0, 0, 'hypno-cards-front');
		for (char in [hypno, front]) char.setPosition(lordX.x + 350, lordX.y);
		var table:FlxSprite = new FlxSprite(Paths.image('stages/bar/TABLE'));
		table.scale.set(.75, .75);
		table.screenCenter();
		table.x -= 50;
		table.y += 750;
		var all:Array<FlxBasic> = [mx, hypno, table, lordX, hand, front, block];
		for (obj in all) game.add(obj);
		state.mx = mx;
		state.mxHand = hand;
		state.lordX = lordX;
		state.hypno = hypno;
		state.dadStrums.character = state.dadStrums.singingCharacters = [mx, hand];
		state.boyfriendStrums.character = state.boyfriendStrums.singingCharacters = [lordX];
		var third:Dynamic = state.strumLines.members[2];
		third.character = third.singingCharacters = [hypno, front];
		state.staticCamera = true;
	}

	// ---- the trance ----

	var tranceOverlay:FlxSprite;
	var tranceSound:FlxSound;
	var swing:Int = 0;
	var swingDone:Bool = false;
	var mark:FlxSprite;

	function makeTrance()
	{
		state.backgroundGroup = game.uiGroup;
		if(!state.tranceActive && song != 'lost-cause') return;
		var pendulum:FlxSprite = state.pendulum;
		var onHypno:Bool = game.dad.curCharacter == 'hypno';
		pendulum.frames = Paths.getSparrowAtlas(onHypno ? 'UI/base/hypno/Pendelum' : 'UI/base/hypno/Pendelum_Phase2');
		pendulum.animation.addByPrefix('idle', onHypno ? 'Pendelum instance 1' : 'Pendelum Phase 2', 24, true);
		pendulum.animation.play('idle');
		pendulum.antialiasing = ClientPrefs.data.antialiasing;
		if(onHypno)
		{
			pendulum.scale.set(1.3, 1.3);
			pendulum.updateHitbox();
			pendulum.origin.set(65, 0);
			game.insert(game.members.indexOf(game.dadGroup) + 1, pendulum);
		}
		else
		{
			pendulum.screenCenter(X);
			pendulum.origin.y = 0;
			game.uiGroup.insert(0, pendulum);
		}
		if(song == 'lost-cause') pendulum.alpha = .0001;

		tranceOverlay = new FlxSprite();
		tranceOverlay.frames = Paths.getSparrowAtlas('UI/base/hypno/StaticHypno');
		tranceOverlay.animation.addByPrefix('idle', 'StaticHypno', 24, true);
		tranceOverlay.animation.play('idle');
		tranceOverlay.setGraphicSize(FlxG.width, FlxG.height);
		tranceOverlay.updateHitbox();
		tranceOverlay.alpha = 0;
		game.uiGroup.insert(0, tranceOverlay);
		tranceSound = FlxG.sound.play(Paths.sound('TranceStatic'), 0, true);

		mark = new FlxSprite();
		mark.frames = Paths.getSparrowAtlas('UI/base/hypno/Extras');
		mark.animation.addByPrefix('won', 'Checkmark', 24, false);
		mark.animation.addByPrefix('lost', 'X finished', 24, false);
		mark.animation.finishCallback = function(_) mark.visible = false;
		mark.visible = false;
		game.uiGroup.add(mark);
	}

	function updateTrance()
	{
		if(tranceOverlay == null || !state.tranceActive) return;
		var pendulum:FlxSprite = state.pendulum;
		var length:Float = state.beatInterval * Conductor.crochet;
		var phase:Float = Conductor.songPosition / length;
		pendulum.angle = Math.sin(phase * Math.PI) * 32;
		if(game.dad.curCharacter == 'hypno') pendulum.setPosition(game.dad.x + 813, game.dad.y + 26);
		tranceOverlay.alpha = state.trance / 2;
		tranceSound.volume = state.trance / 2;

		// The player presses space whenever the pendulum is at one of its ends, which is halfway between two whole numbers
		var now:Int = Math.floor(phase);
		if(Conductor.songPosition < 0 || state.tranceNotActiveYet || game.endingSong)
		{
			swing = now;
			swingDone = true;
			return;
		}
		if(now != swing)
		{
			if(!swingDone) tranceResult(false);
			swing = now;
			swingDone = false;
		}
		if(swingDone) return;
		var off:Float = Math.abs(phase - now - .5) * length;
		if(game.cpuControlled ? off < 50 || phase - now > .5 : FlxG.keys.justPressed.SPACE)
		{
			swingDone = true;
			tranceResult(game.cpuControlled || off < 200);
		}
	}

	function tranceResult(won:Bool)
	{
		state.trance = Math.max(0, state.trance + (won ? -.075 : .115));
		mark.visible = true;
		mark.setPosition(won ? 530 : 500, won ? 370 : 350);
		mark.animation.play(won ? 'won' : 'lost', true);
		var suffix:String = state.trance > 1.3 ? '-alt2' : state.trance > .65 ? '-alt1' : '';
		if(game.boyfriend.hasAnimation('idle' + suffix)) game.boyfriend.idleSuffix = suffix;
		if(state.trance >= 2) die();
	}

	// ---- lyrics ----

	var lyrics:Array<Dynamic> = [];
	var lyricText:FlxText;
	function makeLyrics()
	{
		var file:String = Paths.mods('$FOLDER/data/$song/lyrics.json');
		if(!FileSystem.exists(file)) return;
		try lyrics = haxe.Json.parse(File.getContent(file)).lyrics catch(e:Dynamic) trace('$file: $e');
		lyricText = new FlxText(0, FlxG.height * (ClientPrefs.data.downScroll ? .3 : .72), FlxG.width, '', 32);
		lyricText.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		lyricText.borderSize = 2;
		lyricText.cameras = [game.camOther];
		game.add(lyricText);
	}

	var lyricEnd:Float = -1;
	function updateLyrics()
	{
		var step:Float = Conductor.songPosition / Conductor.stepCrochet;
		if(lyricEnd > 0 && step > lyricEnd)
		{
			lyricText.text = '';
			lyricEnd = -1;
		}
		while(lyrics.length > 0 && step >= lyrics[0].steps[0])
		{
			var line:Dynamic = lyrics.shift();
			var steps:Array<Int> = line.steps;
			lyricText.text = (line.curString:String).replace('/', '').trim();
			lyricEnd = steps[steps.length - 1] + 8;
		}
	}

	// ---- every frame ----

	// The state's copy of something of the game's: whoever changed it wins
	function copy(field:String)
	{
		var theirs:Dynamic = Reflect.field(state, field);
		var before:Dynamic = Reflect.field(synced, field);
		if(before != null && theirs != before) Reflect.setProperty(game, field, theirs);
		var ours:Dynamic = Reflect.getProperty(game, field);
		Reflect.setField(state, field, ours);
		Reflect.setField(synced, field, ours);
	}

	function sync()
	{
		// Both sides may have changed it in this frame
		var health:Float = state.health;
		var before:Null<Float> = synced.health;
		if(before != null && health != before) game.health = Math.max(0, game.health + health - before);
		state.health = synced.health = game.health;

		copy('songSpeed');
		copy('cameraSpeed');
		copy('canPause');
		state.misses = game.songMisses;
		game.camZooming = state.camZooming;
	}

	var strumFlips:Int = 0;
	var lastStrumAlpha:Array<Float> = [1, 1];
	var lastUIAlpha:Float = 1;
	function updateStrums()
	{
		if(game.playerStrums.length < 4) return;
		if(strumFlips % 2 == 1 && !ClientPrefs.data.middleScroll)
			for (i in 0...4)
			{
				var x:Float = game.playerStrums.members[i].x;
				game.playerStrums.members[i].x = game.opponentStrums.members[i].x;
				game.opponentStrums.members[i].x = x;
			}
		strumFlips = 0;

		for (i in 0...2)
		{
			var cam:Dynamic = state.strumHUD[i];
			var alpha:Float = cam.visible && state.strumLines.members[i].visible ? cam.alpha : 0;
			if(alpha == lastStrumAlpha[i] && alpha == 1) continue;
			lastStrumAlpha[i] = alpha;
			if(i == 0 && ClientPrefs.data.middleScroll) alpha *= .35;
			for (strum in (i == 0 ? game.opponentStrums : game.playerStrums).members)
			{
				if(Conductor.songPosition < 0) FlxTween.cancelTweensOf(strum, ['alpha']);
				strum.alpha = alpha;
			}
		}

		var ui:Float = state.uiHUD.visible ? state.uiHUD.alpha : 0;
		if(ui != lastUIAlpha)
		{
			game.healthBar.alpha = game.iconP1.alpha = game.iconP2.alpha = game.scoreTxt.alpha = ui;
			lastUIAlpha = ui;
		}
	}

	var zoomOffset:Float = 0;
	var snapped:Bool = false;
	function updateCamera(elapsed:Float)
	{
		var section = PlayState.SONG.notes[Std.int(Math.max(0, game.curSection))];
		var mine:Bool = section != null && section.mustHitSection;
		var strums:Dynamic = mine ? state.boyfriendStrums : state.dadStrums;
		var char:HypnoCharacter = cast(strums.cameraFocus != null ? strums.cameraFocus : mine ? (state.newgfcam && state.gfStand != null ? state.gfStand : game.boyfriend) : game.dad);
		zoomOffset = FlxMath.lerp(zoomOffset, char.characterData.zoomOffset, Math.min(1, elapsed * 3));
		game.defaultCamZoom = state.defaultCamZoom + (state.firstPerson || state.staticCamera || state.cameraCentered ? 0 : zoomOffset);

		var to:FlxPoint;
		if(state.staticCamera || state.firstPerson) to = FlxPoint.get(state.manualCameraPosition.x, state.manualCameraPosition.y);
		else if(state.cameraCentered)
		{
			var a:FlxPoint = look(cast game.dad, false), b:FlxPoint = look(cast game.boyfriend, true);
			to = FlxPoint.get((a.x + b.x) / 2, (a.y + b.y) / 2);
		}
		else to = look(char, mine);
		game.camFollow.setPosition(to.x, to.y);
		if(!snapped) FlxG.camera.snapToTarget();
		snapped = true;
	}

	function look(char:HypnoCharacter, mine:Bool):FlxPoint
	{
		var to:FlxPoint = char.getMidpoint();
		var data:Dynamic = char.characterData;
		return FlxPoint.get(to.x + (mine ? -100 - data.camOffsetX : 150 + data.camOffsetX), to.y - 100 + data.camOffsetY);
	}

	var lastBeat:Int = -9999;
	function updateBeat()
	{
		if(game.curBeat == lastBeat) return;
		lastBeat = game.curBeat;
		var every:Int = state.bopFrequency > 0 ? Std.int(Math.max(1, 4 / state.bopFrequency)) : 0;
		if(every > 0 && lastBeat >= 0 && lastBeat % every == 0 && state.camZooming && FlxG.camera.zoom < 1.35 && ClientPrefs.data.camZooms)
		{
			FlxG.camera.zoom += .015 * state.bopIntensity;
			game.camHUD.zoom += .05 * state.bopIntensity;
		}
		for (char in others())
			if(!singing(char) && lastBeat % char.danceEveryNumBeats == 0) char.dance();
	}

	// Those besides the two of the game's own
	function others():Array<HypnoCharacter>
		return [for (line in (state.strumLines.members:Array<Dynamic>)) for (char in (line.character:Array<Dynamic>)) if(char != game.boyfriend && char != game.dad) char];

	function singing(char:HypnoCharacter):Bool
		return char.getAnimationName() != null && char.getAnimationName().startsWith('sing');

	override function update(elapsed:Float)
	{
		sync();
		updateBeat();
		updateStrums();
		updateCamera(elapsed);
		updateShaders();
		updateTrance();
		if(uses != null) updateFrostbite(elapsed);
		if(lyricText != null) updateLyrics();
		if(state.gengarNoteInvis > 0) state.gengarNoteInvis = Math.max(0, state.gengarNoteInvis - elapsed * .25);
		if(state.minHealth > 0 && game.health <= state.minHealth) die();
		for (char in others())
			if(char.isPlayer && singing(char) && char.holdTimer > Conductor.stepCrochet * .0011 * char.singDuration) char.dance();
	}

	override function destroy()
	{
		if(current == this) current = null;
		super.destroy();
	}

	// ---- scripts ----

	static function file(image:String):String
	{
		var own:String = 'stages/${PlayState.curStage}/$image';
		return FileSystem.exists(Paths.mods('$FOLDER/images/$own.png')) ? own : image;
	}

	static function shader(name:String):String
	{
		var path:String = Paths.mods('$FOLDER/shaders/$name.frag');
		if(!FileSystem.exists(path)) return '#pragma header\nvoid main() { gl_FragColor = flixel_texture2D(bitmap, openfl_TextureCoordv); }';
		return File.getContent(path);
	}

	public static function preset(script:HScript)
	{
		if(current == null) return;
		var here:HypnoCompat = current;
		var state:Dynamic = here.state;
		var values:Map<String, Dynamic> = [
			'PlayState' => state, 'dadOpponent' => here.game.dad, 'boyfriend' => here.game.boyfriend, 'dadStrums' => state.dadStrums, 'boyfriendStrums' => state.boyfriendStrums, 'stage' => {curStage: ''},
			'add' => here.addToStage, 'remove' => function(obj:FlxBasic) return here.stageBuild.remove(obj, true), 'foreground' => here.game.foreground, 'bygonStuff' => new FlxTypedGroup<FlxBasic>(),
			'Character' => HypnoCharacter, 'Boyfriend' => HypnoPlayer, 'FNFSprite' => HypnoSprite, 'CelebiNote' => CelebiNote, 'HealthIcon' => HealthIcon, 'FlxSound' => FlxSound,
			'FlxGraphicsShader' => HypnoShader, 'GraphicsShader' => HypnoShader, 'FlxRect' => flixel.math.FlxRect, 'FlxPoint' => PointClass, 'FlxTypeText' => flixel.addons.text.FlxTypeText,
			'Init' => {trueSettings: {get: setting}}, 'UIStaticArrow' => {getArrowFromNumber: function(n:Int) return ['left', 'down', 'up', 'right'][n]}, 'UnownSubstate' => {init: function(?a:Dynamic) {}},
			'importClass' => function(name:String) {}, 'dispose' => function() {}, 'hypnoValue' => value,
			'Paths' => {image: function(name:String, ?a:Dynamic, ?b:Dynamic) return Paths.image(file(name)), getSparrowAtlas: function(name:String, ?a:Dynamic, ?b:Dynamic) return Paths.getSparrowAtlas(file(name)),
				sound: function(name:String, ?a:Dynamic) return Paths.sound(name), music: function(name:String, ?a:Dynamic) return Paths.music(name), font: function(name:String) return Paths.font(name), shader: shader}
		];
		for (name => value in values) script.set(name, value);

		for (field in ['itemsPurchased', 'cartridgesOwned'])
			if(Reflect.field(FlxG.save.data, field) == null) Reflect.setField(FlxG.save.data, field, []);
	}

	static function setting(name:String):Dynamic
		return switch(name) {
			case 'Centered Notefield': ClientPrefs.data.middleScroll;
			case 'Downscroll': ClientPrefs.data.downScroll;
			case 'Flashing Lights': ClientPrefs.data.flashing;
			default: false;
		}

	static function value(text:String):Dynamic
	{
		if(text == null) return '';
		return ~/^\s*-?[\d.]+\s*$/.match(text) ? Std.parseFloat(text) : text;
	}
}

/** A word to type before the time is up. **/
class Unown extends flixel.group.FlxSpriteGroup
{
	var song:HypnoCompat;
	var word:String;
	var letters:Array<FlxSprite> = [];
	var timer:FlxText;
	var left:Float;
	var at:Int = 0;
	var wait:Float = 1;

	public function new(song:HypnoCompat, seconds:Float, word:String)
	{
		super();
		this.song = song;
		left = seconds;
		if(word == null || word == '') word = FlxG.random.getObject(words());
		this.word = ~/[^A-Z]/g.replace(word.toUpperCase(), '');

		var red:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.RED);
		red.setGraphicSize(FlxG.width, FlxG.height);
		red.updateHitbox();
		red.alpha = .4;
		add(red);
		var size:Float = Math.min(90, (FlxG.width - 80) / this.word.length);
		for (i in 0...this.word.length)
		{
			var letter:FlxSprite = new FlxSprite();
			letter.frames = Paths.getSparrowAtlas('UI/base/Unown_Alphabet');
			letter.animation.addByPrefix('idle', this.word.charAt(i), 24, true);
			letter.animation.play('idle');
			letter.setGraphicSize(0, size);
			letter.updateHitbox();
			letter.x = FlxG.width / 2 + (i - this.word.length / 2 + .5) * size - letter.width / 2;
			letter.screenCenter(Y);
			letter.color = 0xFF444444;
			letters.push(letter);
			add(letter);
		}
		timer = new FlxText(0, FlxG.height * .65, FlxG.width, '', 48);
		timer.setFormat(Paths.font('metro.otf'), 48, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		add(timer);
		cameras = [song.game.camOther];
	}

	function words():Array<String>
	{
		var all:Dynamic = haxe.Json.parse(File.getContent(Paths.mods('${HypnoCompat.FOLDER}/data/unownTexts.json')));
		var mine:Dynamic = Reflect.field(all, Paths.formatToSongPath(PlayState.SONG.song) + 'Texts');
		return (mine != null ? mine : all.insomniaTexts).words;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		left -= elapsed;
		wait -= elapsed;
		timer.text = '' + Math.ceil(Math.max(0, left));

		// Other keys are for the notes, so those aren't wrong
		var key:flixel.input.keyboard.FlxKey = FlxG.keys.firstJustPressed();
		if(song.game.cpuControlled ? wait <= 0 : key != NONE && key.toString() == word.charAt(at))
		{
			letters[at].color = FlxColor.WHITE;
			wait = .15;
			at++;
		}
		if(at < word.length && left > 0) return;
		if(at < word.length) song.die();
		else FlxG.sound.play(Paths.sound('CORRECT'));
		song.game.remove(this, true);
		destroy();
	}
}

/** FlxPoint is an abstract, which scripts can't make. **/
class PointClass extends FlxBasePoint
{
	public function new(x:Float = 0, y:Float = 0) super(x, y);
	public static function weak(x:Float = 0, y:Float = 0):PointClass return new PointClass(x, y);
	public static function get(x:Float = 0, y:Float = 0):PointClass return new PointClass(x, y);
}

class HypnoShader extends shaders.ErrorHandledShader.ErrorHandledRuntimeShader
{
	public function new(?vertex:String, ?fragment:String)
	{
		super('hypno', fragment);
	}
}

class HypnoSprite extends FlxSprite
{
	public function new(?x:Float = 0, ?y:Float = 0) super(x, y);
	public function playAnim(name:String, ?force:Bool = false, ?reversed:Bool = false, ?frame:Int = 0) animation.play(name, force, reversed, frame);
}

class CelebiNote extends FlxSprite
{
	public function new(?x:Float = 0, ?y:Float = 0)
	{
		super(x, y);
		velocity.set(FlxG.random.float(-160, 160), FlxG.random.float(-120, -40));
		acceleration.y = -60;
	}
}

class HypnoPlayer extends HypnoCharacter
{
	public function new(?x:Float = 0, ?y:Float = 0, ?name:String = '') super(x, y, name, true);
}

class HypnoCharacter extends Character
{
	public var characterData:Dynamic;
	public var canAnimate:Bool = true;
	public var adjustPos:Bool = true;
	public var forceNoMiss:Bool = false;
	public var wigglyState:Int = 0;
	public var onAtlasDone:Dynamic = null;
	public var atlasCharacter(get, never):FlxAnimate;
	public var atlasAnimation(get, never):String;
	var swapped:Bool = false;
	var swappedUp:Bool = false;
	var suffix:String = '';

	public function new(?x:Float = 0, ?y:Float = 0, ?name:String = '', ?isPlayer:Bool = false)
	{
		characterData = {offsetX: 0.0, offsetY: 0.0, camOffsetX: 0.0, camOffsetY: 0.0, zoomOffset: 0.0, left: false, hitbox: false, healthbarColors: [161, 161, 161]};
		super(x, y, '', isPlayer);
		if(name != '') setCharacter(x, y, name);
	}

	function get_atlasAnimation():String
		return getAnimationName();
	function get_atlasCharacter():FlxAnimate
		return isAnimateAtlas ? atlas : null;

	override function changeCharacter(name:String)
		if(name != '') super.changeCharacter(name);

	override function loadCharacterFile(json:Dynamic)
	{
		if(json.hypno != null) characterData = Reflect.copy(json.hypno);
		super.loadCharacterFile(json);
		characterData.healthbarColors = healthColorArray;
	}

	public function setCharacter(x:Float, y:Float, name:String):HypnoCharacter
	{
		canAnimate = true;
		swapped = swappedUp = false;
		changeCharacter(name == 'wigglytuff' && wigglyState > 0 ? name + wigglyState : name);
		curCharacter = name;
		flipX = flipY = false;
		if(isPlayer != characterData.left) flipLeftRight();
		if(isAnimateAtlas) width = height = 0;
		else if(!characterData.hitbox)
		{
			width = frameWidth;
			height = frameHeight;
		}
		setPosition(x, y);
		if(adjustPos)
		{
			this.x += characterData.offsetX;
			this.y += characterData.offsetY - (isAnimateAtlas ? 0 : frameHeight * scale.y);
		}
		if(isAnimateAtlas)
		{
			atlas.setPosition(this.x, this.y);
			atlas.active = false; // this is what updates it
			copyAtlasValues();
		}
		return this;
	}

	public function flipLeftRight()
	{
		swapped = !swapped;
		flipX = !flipX;
	}

	public function flipUpDown()
	{
		swappedUp = !swappedUp;
		flipY = !flipY;
	}

	public function resizeOffsets(?to:Float)
		for (name => offset in animOffsets) animOffsets[name] = [offset[0] * (to != null ? to : scale.x), offset[1] * (to != null ? to : scale.y)];

	public function transformDawn()
		suffix = '-transformed';

	/** The animation that looks like what this one is called. **/
	function real(name:String):String
	{
		if(swapped) name = name.startsWith('singLEFT') ? 'singRIGHT' + name.substr(8) : name.startsWith('singRIGHT') ? 'singLEFT' + name.substr(9) : name;
		if(swappedUp) name = name.startsWith('singUP') ? 'singDOWN' + name.substr(6) : name.startsWith('singDOWN') ? 'singUP' + name.substr(8) : name;
		return hasAnimation(name + suffix) ? name + suffix : name;
	}

	override function playAnim(name:String, force:Bool = false, reversed:Bool = false, frame:Int = 0)
	{
		var song:HypnoCompat = HypnoCompat.current;
		if(song != null && name.startsWith('sing') && (song.game.dad == this || song.game.boyfriend == this))
		{
			var singers:Array<Dynamic> = song.game.dad == this ? song.state.dadStrums.singingCharacters : song.state.boyfriendStrums.singingCharacters;
			for (char in singers)
				if(char != this)
				{
					char.playAnim(name, force, reversed, frame);
					char.holdTimer = 0;
				}
			if(singers.length > 0 && !singers.contains(this)) return;
		}
		if(!canAnimate || !hasAnimation(real(name))) return;
		super.playAnim(real(name), force, reversed, frame);
		_lastPlayedAnimation = name;
	}

	var atlasDone:String = null;
	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(!isAnimateAtlas || onAtlasDone == null) return;
		if(!isAnimationFinished()) atlasDone = null;
		else if(atlasDone != getAnimationName())
		{
			atlasDone = getAnimationName();
			onAtlasDone();
		}
	}

	override function copyAtlasValues()
	{
		var x:Float = atlas.x, y:Float = atlas.y, visible:Bool = atlas.visible, alpha:Float = atlas.alpha;
		super.copyAtlasValues();
		atlas.setPosition(x, y);
		atlas.visible = visible;
		atlas.alpha = alpha;
	}

	override function draw()
	{
		if(!isAnimateAtlas) super.draw();
		else if(atlas.visible && alpha > 0 && atlas.anim.curInstance != null)
		{
			copyAtlasValues();
			atlas.draw();
		}
	}
}
#end
