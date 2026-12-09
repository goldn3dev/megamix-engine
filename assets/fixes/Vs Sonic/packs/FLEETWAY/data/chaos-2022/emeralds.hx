typedef EmeraldData = {         // Had to make a typedef since there arent custom scripted classes :(
    var sprite:FlxSprite;
    var moving:Bool;
    var movingRadius:Float;
    var target:FlxObject;
    var targetRef:FlxObject;    // The reference object for the zIndexing cuz boyfriend's index doesnt work but boyfriendGroup's does.
    var xOffset:Float;
}

var colors = [  // Colors in order
    "green",
    "yellow",
    "blue",
    "purple",
    "gray",
    "cyan",
    "red"
];

var colorsHex = [  // Colors in order
    0xFF00FF44,
    0xFFFFFF00,
    0xFF2736FF,
    0xFFFF35E4,
    0xFFCECECE,
    0xFF32FFFF,
    0xFFFF0000
];

var masterEmerald:FlxSprite;
var missedEmeralds:Int = 0;
var collectedEmeralds:Int = 0;
var emeraldsAmount:Int = 7;
var emeralds:Array = [];
var emeraldsMoving:Array = [];
var muteOpponentVocals:Bool = false;
var finalKill:Bool = false;

// Properties
var scaleMult:Float = 1;
var velocityMult:Float = 0.5;
var radiusMult:Float = 1;
var LERP_VELOCITY:Float = 15;
var INITIAL_SCALE:Float = 0.3;

var emeraldsData:Array<EmeraldData> = [];

function onCreatePost()
{
    var guh = FlxG.random.bool(1);
    masterEmerald = new FlxSprite();
    masterEmerald.setPosition(1925, 1050);
    masterEmerald.scale.set(0.5, 0.5);
    masterEmerald.frames = Paths.getSparrowAtlas('bg/emerals/master');
    masterEmerald.animation.addByPrefix('anim', 'Símbolo', 24, true);
    masterEmerald.animation.play('anim');
    insert(5, masterEmerald);   // In front of the beam and behind the beam blend

    for(i in 0...7)
    {
        var emerald = new FlxSprite(0, boyfriend.y + boyfriend.height / 6);
        emerald.frames = Paths.getSparrowAtlas('bg/emerals/${colors[i]}');
        emerald.animation.addByPrefix('anim', 'Símbolo', 24, true);
        emerald.animation.play('anim');
        //emerald.setPosition(positions[i].x, positions[i].y);
        emerald.scale.set(INITIAL_SCALE, INITIAL_SCALE);
        emerald.updateHitbox();
        insert(members.indexOf(boyfriendGroup) - 1, emerald);
        emeralds.push(emerald);
        emeraldsData.push({
            sprite: emerald,
            moving: true,
            movingRadius: 190,
            target: boyfriend,
            targetRef: boyfriendGroup,
            xOffset: 100
        });

        // FlxTween.tween(emerald.offset, {y: 45}, 2, {ease: FlxEase.sineInOut, type: 4, startDelay: 0.2 * i});
    }

    setVar('canTransform', true);

    gradient = new FlxSprite().loadGraphic(Paths.image('grad'));
    gradient.cameras = [camHUD];
    gradient.alpha = 0;
    gradient.y = ClientPrefs.data.downScroll ? -gradient.height/2 : FlxG.height - gradient.height/2;
    game.insert(0, gradient);


}

var _time:Float = 0;
var _masterTime:Float = 0;
var waveAmplitude:Float = 30;
var waveFrequency:Float = 3;
var wavePhaseShift:Float = 0.6;

function onUpdate(e:Float) 
{
    _time += e * velocityMult;
    _masterTime += e * velocityMult * 0.4;

    masterEmerald.offset.y = -FlxMath.fastSin(Math.PI * _masterTime) * 80;

    for(idx => emerald in emeraldsData)
    {
        if(!emerald.moving) continue;

        var sine = FlxMath.fastSin(Math.PI * (_time - (idx + 1)/emeralds.length) * 2); // WE LOVE TRYGONOMETRICAL FUNCTIONS :] -rema
        var circularMovement = sine * emerald.movingRadius * radiusMult;
        
        var isBehind = members.indexOf(emerald.sprite) < members.indexOf(emerald.targetRef);
        var scaleFactor = INITIAL_SCALE + (isBehind ? -(1 - Math.abs(sine)) : 1 - Math.abs(sine)) * 0.175;
        emerald.sprite.scale.set(scaleFactor * scaleMult, scaleFactor * scaleMult); // Modify the scale depending of its position to make a 3d illusion
        
        if(isBehind && sine >= 0.95) // Place this emerald in front of bf if its approximately in the right limit
        {
            remove(emerald.sprite);
            insert(members.indexOf(emerald.targetRef) + 1, emerald.sprite);
        }
        else if(!isBehind && sine <= -0.95) // Place this emerald behind bf if its approximately the left limit
        {
            remove(emerald.sprite);
            insert(members.indexOf(emerald.targetRef), emerald.sprite);
        }
        emerald.sprite.x = emerald.xOffset + emerald.target.x + circularMovement;

        var waveSine = FlxMath.fastSin((_time * waveFrequency) + (idx * wavePhaseShift));
        emerald.sprite.offset.y = (waveSine * waveAmplitude)+50;
    }

    if(!finalKill && curStep >= 1935 && !getVar('canTransform'))
    {
        finalKill = true;
        game.health = -10;
    }
}

function emeraldIndex(note:Note):Int
{
    var idx = note.extraData.get('emeraldIndex');
    return idx != null ? idx : collectedEmeralds + missedEmeralds;
}

function goodNoteHit(note:Note)
{
    if(note.noteType == 'emerald')
    {
        var curEmeraldIndex:Int = emeraldIndex(note);
        var curEmerald = emeraldsData[curEmeraldIndex];
        if(curEmerald == null || !curEmerald.moving || curEmerald.targetRef != masterEmerald) return;

        FlxG.sound.play(Paths.sound('emerald'));
        curEmerald.moving = false;

        FlxTween.tween(curEmerald.sprite, {x: boyfriend.x, y: boyfriend.y + boyfriend.height/6}, 2, {ease: FlxEase.cubeInOut, onComplete: () -> {
            curEmerald.target = boyfriend;
            curEmerald.targetRef = boyfriendGroup;
            curEmerald.moving = true;
            curEmerald.movingRadius = 190;
            curEmerald.xOffset = 100;
        }});
        collectedEmeralds++;
        getHUDEmerald(curEmeraldIndex);

        FlxTween.cancelTweensOf(gradient);
        gradient.alpha = 1;
        FlxTween.tween(gradient, {alpha: 0}, 0.4);
    }

    if(collectedEmeralds >= 7) setVar('canTransform', true);
}

var opponentVocalsMuted:Bool = false;
function onUpdatePost()
{
    if(muteOpponentVocals) opponentVocals.volume = 0;
    else if(opponentVocalsMuted) opponentVocals.volume = 1; // MegaMix: Psych 1.0 never turns the opponent back up by itself, so Fleetway stayed silent
    opponentVocalsMuted = muteOpponentVocals;
}

// useless?
function noteMiss(note:Note)
{
    if(note.noteType == 'emerald') {
        missedEmeralds++;

        FlxTween.cancelTweensOf(gradient);
        FlxTween.tween(gradient, {alpha: 0}, 0.25);
    }
}

function onNoteLeave(note:Note, strum:StrumNote, killTime:Float) { // unofficial exclusive scriptfunction babe
    if (note?.noteType == "emerald"){
        missedEmeralds++;

        FlxTween.cancelTweensOf(gradient);
        FlxTween.tween(gradient, {alpha: 0}, 0.25);
    }
}

function onCountdownStarted()
{
    FlxTween.num(4, 0.55, 1.5, null, v -> velocityMult = v);
}

/**
 * Transform and events change stuff, here i change the events if the user is superbf or not along with the chaosEvent.lua script
 */

function onSpawnNote(note:Note)
{
    if(!note.mustPress) return;

    if(note.noteType == 'emerald') 
    {
        gradient.color = colorsHex[emeraldIndex(note)];
        gradient.scale.set(1, 1);
        gradient.x = note.x - 25;
        FlxTween.tween(gradient, {alpha: 0.6, "scale.y": 8}, 1.75);
    }
    if(!getVar('canTransform')) note.animSuffix = '';
}

function noteMissPress(direction)
{
    if(curBeat >= 252 && getVar('canTransform')) 
        boyfriend.playAnim(game.singAnimations[direction] + 'miss-alt', true);
} 

var cuts:Array<Int> = [1560, 1568, 1576, 1584, 1592, 1600, 1616, 1624, 1632, 1640, 1648, 1656];

function onStepHit()
{
    // the engine jumps the camera at the remake's steps, which are 64 later than this song's
    if(curStep > 1040) game.cameraSpeed = cuts.contains(curStep) ? 100000 : 1;

    switch(curStep) {
        case 26:
            FlxTween.num(velocityMult, 2.5, 0.5, null, v -> velocityMult = v);
            FlxTween.num(2.5, 0.55, 1, {startDelay: 2.5}, v -> velocityMult = v);
        case 954:
            if(getVar('canTransform'))
            {
                FlxTween.num(radiusMult, 0.1, 4, {ease: FlxEase.backIn}, v -> radiusMult = v);
                FlxTween.num(velocityMult, 3.5, 4, {
                    onComplete: () -> FlxTween.num(velocityMult, 0.1, 1, null, v -> velocityMult = v)
                }, v -> velocityMult = v);
                FlxTween.num(scaleMult, 0, 0.5, {startDelay: 3.5, onComplete: () -> {
                    for(em in emeraldsMoving) {
                        emeraldsMoving.remove(em);
                        remove(em);
                        em.destroy();
                    }
                }}, v -> scaleMult = v);
                for(em in emeralds) 
                    FlxTween.num(0, 255, 4, null, v -> em.colorTransform.redOffset = em.colorTransform.greenOffset = em.colorTransform.blueOffset = v);
            }
            else
            {
                FlxTween.num(velocityMult, 3.5, 3, {
                    onComplete: () -> FlxTween.num(velocityMult, 0.1, 1, null, v -> velocityMult = v)
                }, v -> velocityMult = v);
            }

        case 1034:
            if(getVar('canTransform')) {
                dad.playAnim('what', true);
                triggerEvent('Normal Lyrics', 'lyrics.chaos.6', '1');
                dad.specialAnim = true;
            }
            else
                muteOpponentVocals = true;

        case 1040:
            if(getVar('canTransform')) {
                dad.playAnim('again', true);
                dad.specialAnim = true;
            }
            else
                dad.playAnim('2again', true);
                dad.specialAnim = true;

        case 1070:
            if(getVar('canTransform')) triggerEvent("Alt Idle Animation", "dad", "-alt");

        case 1152: //lyric 4 steps ahead
            if(getVar('canTransform')) {
                dad.playAnim('grrr', true);
                triggerEvent('Normal Lyrics', 'lyrics.chaos.16', '1');
                triggerEvent('Tween Camera Zoom', '0.8, true', '0.75, sineInOut');
                dad.specialAnim = true;
            }
            else
                muteOpponentVocals = true;

        case 1258: //lyric 2 steps ahead
            if(getVar('canTransform')) {
                dad.playAnim('showyou', true);
                triggerEvent('Normal Lyrics', 'lyrics.chaos.8', '1');
                triggerEvent("Tween Camera Zoom", "1, true", "0.9, smootherStepInOut");
                dad.specialAnim = true;
            }
            else
                muteOpponentVocals = true;
        case 1281: 
            if(getVar('canTransform')) {
                triggerEvent('Normal Lyrics', 'lyrics.chaos.8', '2');
            }
        case 1283: 
            if(getVar('canTransform')) {
                triggerEvent('Normal Lyrics', 'lyrics.chaos.8', '3');
            }
        case 1288: 
            if(getVar('canTransform')) {
                triggerEvent('Normal Lyrics', 'lyrics.chaos.8', '4');
            }
        case 1292: 
            if(getVar('canTransform')) {
                triggerEvent('Normal Lyrics', 'lyrics.chaos.8', '5');
            }
        case 1039, 1166, 1295: muteOpponentVocals = false;
        case 1157: if(!getVar('canTransform')) triggerEvent('Change Health Damage', '0.035');
        case 1264: if(!getVar('canTransform')) triggerEvent('Change Health Damage', '0.045');
    }
}

var hudEmeralds:FlxSpriteGroup;
// HUD Emeralds
function setupHUDEmeralds():Void
{
    hudEmeralds = new FlxSpriteGroup();
    hudEmeralds.camera = camHUD;
    insert(0, hudEmeralds);

	for(i in 0...7)
    {
        var emerald = new FlxSprite(i * 60, 0);
        emerald.loadGraphic(Paths.image('hud/emerald'));
        emerald.active = false;
        emerald.scale.set(0.09, 0.09);
        emerald.updateHitbox();
        emerald.color = 0xFF111111;
        hudEmeralds.add(emerald);

        // FlxTween.tween(emerald.offset, {y: 45}, 2, {ease: FlxEase.sineInOut, type: 4, startDelay: 0.2 * i});
    }

    hudEmeralds.setPosition((FlxG.width - hudEmeralds.width) / 2, ClientPrefs.data.downScroll ? 160 : 590);

    new FlxTimer().start(5, bumpHUDEmeralds, 0);
}

function getHUDEmerald(idx:Int):Void
{
    var emerald:FlxSprite = hudEmeralds.members[idx];
    emerald.color = colorsHex[idx];
    FlxTween.tween(emerald, {"scale.x": 0.22, "scale.y": 0.22}, 0.25, {ease: FlxEase.cubeOut});
    FlxTween.tween(emerald, {"scale.x": 0.18, "scale.y": 0.18}, 0.3, {ease: FlxEase.cubeIn, startDelay: 0.3});

    if(idx == 6 && missedEmeralds == 0) FlxTween.tween(hudEmeralds, {alpha: 0}, 2);
}

function bumpHUDEmeralds():Void
{
    var index:Int = 0;
    new FlxTimer().start(0.3, () -> {
        var emerald:FlxSprite = hudEmeralds.members[index];
        if(emerald.scale.x < 0.15) return;

        FlxTween.tween(emerald, {y: emerald.y - 10}, 0.25);
        FlxTween.tween(emerald, {y: emerald.y}, 0.25, {startDelay: 0.25});
        index++;
    }, 7);
}