
var scrollLayers:Array<Dynamic> = [];

var scrollSpeed:Float = -350;
var bounceAmt:Float = 20;

var bfBaseY:Float = 0;

function stepHit(curStep:Int) {
    switch (curStep) {
        case 0:
            canPause = false;
            black.alpha = 1;
        case 10:
            fade(0);
        case 360:
            FlxTween.tween(black, {alpha:0}, 1);
            camGame.scroll.set(1200, 500);
            FlxTween.tween(camGame.scroll, {y: 800}, 2, {ease:FlxEase.quartOut});
            canPause = true;
        case 384:
            if (FlxG.random.bool(5))
                routeText("The Slender Forest");
            else
                routeText("Lostlorn Forest");
        case 540:
            FlxTween.num(bounceAmt, 0, 1, {}, function(value:Float) {
                bounceAmt = value;
            });

            FlxTween.num(scrollSpeed, 0, 2, {}, function(value:Float) {
                scrollSpeed = value;
            });

            FlxTween.tween(boyfriend, {
                x: boyfriend.x + 50
            }, 2, {
                ease: FlxEase.quartInOut
            });

        case 564:
            centerStrum();
            FlxTween.tween(black, {alpha: 1}, Conductor.crochet / 1000 * 2);
            comboGroup.x = FlxG.width - 150;
            comboGroup.y = 80;
    }
}

function onSongEnd(){
    handleEnd();
}

function handleEnd(){
    // MegaMix Engine: the song just ends; the mod's own ABUELA.exe isn't installed or started, and the window stays
}

function postCreate() {
    PauseSubState.script = "data/states/AbuelaPause.hx";

    appOrder = 1;

    bfBaseY = boyfriend.y;

    healthBar.alpha = 0;
    healthBarBG.alpha = 0;
    iconP1.alpha = 0;
    iconP2.alpha = 0;

    camZooming = true;
    camGame.target = null;

    camGame.scroll.set(1200, 800);

    // Scrolling layers
    scrollLayers = [
        {sprites: [grass1, grass2, grass3, grass4, grass5, grass6], width: 0, speedFactor: 1.5, offset: 0},
        {sprites: [treeFront1, treeFront2, treeFront3, treeFront4, treeFront5, treeFront6], width: 0, speedFactor: 0.75, offset: 0},
        {sprites: [treeMid1, treeMid2, treeMid3, treeMid4, treeMid5, treeMid6], width: 0, speedFactor: 0.5, offset: 0},
        {sprites: [treeBack1, treeBack2, treeBack3, treeBack4, treeBack5, treeBack6], width: 0, speedFactor: 0.25, offset: 0},
    ];

    for (layer in scrollLayers) {
        for (spr in layer.sprites) {
            if (spr != null)
                spr.updateHitbox();
        }

        layer.width = getWidth(layer.sprites[0]);

        if (layer.width == 0 && layer.sprites[0].graphic != null) {
            layer.width = layer.sprites[0].graphic.width * layer.sprites[0].scale.x;
        }

        var startX = layer.offset;

        for (i in 0...layer.sprites.length) {
            layer.sprites[i].x = startX + (layer.width * i);
        }
    }
}

var totalTimer:Float = 0;

function update(elapsed:Float) {
    health = 2;

    accuracyTxt.x = 20;
    accuracyTxt.y = 20;

    missesTxt.x = 20;
    missesTxt.y = 45;

    scoreTxt.x = 20;
    scoreTxt.y = 70;

    var txtSize:Int=120;
    missesTxt.setFormat(Paths.font("pokemon-b-w.otf"), txtSize, missesTxt.color, missesTxt.alignment);
    accuracyTxt.setFormat(Paths.font("pokemon-b-w.otf"), txtSize, accuracyTxt.color, accuracyTxt.alignment);
    scoreTxt.setFormat(Paths.font("pokemon-b-w.otf"), txtSize, scoreTxt.color, scoreTxt.alignment);

    for (layer in scrollLayers) {
        moveLayer(layer, elapsed);
    }

    var beatLength:Float = Conductor.crochet;
    var beatProgress:Float = (Conductor.songPosition % (beatLength * 3)) / (beatLength * 3);

    boyfriend.y = bfBaseY - Math.abs(
        Math.sin(beatProgress * Math.PI)
    ) * bounceAmt;
}

function moveLayer(layer, elapsed) {
    var w = layer.width;
    var sprites = layer.sprites;
    var n = sprites.length;
    var totalWidth = w * n;
    var speed = scrollSpeed * layer.speedFactor;
    var offset = layer.offset;

    for (spr in sprites) {
        spr.x += speed * elapsed;
    }

    if (speed > 0) {
        var rightBoundary = FlxG.width + offset;

        for (spr in sprites) {
            if (spr.x >= rightBoundary) {
                spr.x -= totalWidth;
            }
        }
    } else if (speed < 0) {
        var leftBoundary = offset - w;

        for (spr in sprites) {
            if (spr.x <= leftBoundary) {
                spr.x += totalWidth;
            }
        }
    }
}

function getWidth(spr) {
    if (spr == null) return 0;
    return spr.width;
}

function centerStrum() {
    for (i in 0...4) {
        var strum = PlayState.instance.playerStrums.members[i];

        FlxTween.tween(strum, {
            x: strum.x - (FlxG.width / 4)
        }, Conductor.crochet / 1000 * 2, {
            ease: FlxEase.quadInOut
        });
    }
}

var appOrder:Int = 1;

var targetX:Float = FlxG.width / 2;
var targetY:Float = FlxG.height / 2;
var scale:Float = 0.75;

var photoIndex:Int = 0;
var photoSpacing:Float = 800;


var photos:Array<Dynamic> = [];

function makePhoto(string:String) {
    var photo = new FlxSprite();
    photo.loadGraphic(Paths.image("stages/slender-forest/polaroids/" + string));

    photo.scale.set(scale, scale);
    photo.updateHitbox();

    photo.angle = FlxG.random.float(-20, 20);

    var centerX:Float = FlxG.camera.scroll.x + FlxG.width / 2;
    var centerY:Float = FlxG.camera.scroll.y + FlxG.height / 2;

    var isDownscroll:Bool = camHUD.downscroll;

    if (isDownscroll)
        centerY -= 50;
    else
        centerY += 50;

    var positionIndex:Int = photoIndex % 3;

    if (appOrder == -1)
        positionIndex = 2 - positionIndex;

    photoIndex++;

    var targetPhotoX:Float = centerX + (positionIndex - 1) * photoSpacing;

    var targetPhotoY:Float = centerY;

    var h:Float = Math.sqrt(
        Math.pow(FlxG.width / 2, 2) +
        Math.pow(FlxG.height / 2, 2)
    ) * 1.5;

    var angle:Float = FlxG.random.float(0, Math.PI * 2);

    var radius:Float = h + Math.sqrt(
        Math.pow(photo.width / 2, 2) +
        Math.pow(photo.height / 2, 2)
    );

    photo.x = centerX + Math.cos(angle) * radius - photo.width / 2;
    photo.y = centerY + Math.sin(angle) * radius - photo.height / 2;

    add(photo);

    photos.push({
        sprite: photo
    });

    FlxTween.tween(photo, {
        x: targetPhotoX - photo.width / 2,
        y: targetPhotoY - photo.height / 2
            + FlxG.random.float(-20, 20),
        angle: FlxG.random.float(-10, 10)
    }, 1, {
        ease: FlxEase.quartOut
    });
}

// Wipe the oldest registered photo.
function photoWipe() {
    if (photos.length == 0)
        return;

    var entry = photos.shift();

    FlxTween.tween(entry.sprite, {alpha: 0}, 0.25, {ease:FlxEase.exportOut});
}

function invertOrder(){
    appOrder = -appOrder;
}

function onCountdown(event) {
    event.cancel();
}


var routeTextSprites:Array<Dynamic> = [];
var routeTextTargetY:Float = 0.9;
var routeTextAlignRight:Bool = false;

function routeText(text:String)
{
    var charSize:Int = 40;
    var charSpacing:Float = 1;
    var duration:Float = 1;
    var stagger:Float = 0.1;
    var margin:Float = 40;

    var centerY:Float = FlxG.height * routeTextTargetY;

    // meassure string
    var measure = new FlxText(0, 0, 0, text, charSize);
    measure.setFormat(Paths.font("pokemon-b-w.otf"), charSize, FlxColor.WHITE, "left");
    measure.updateHitbox();

    var textHeight:Float = measure.height + 12;
    var totalWidth:Float = 0;
    var widths:Array<Float> = [];

    //meassuring chars
    for (i in 0...text.length)
    {
        var character = new FlxText(0, 0, 0, text.charAt(i), charSize);
        character.setFormat(Paths.font("pokemon-b-w.otf"), charSize, FlxColor.WHITE, "left");
        character.updateHitbox();

        widths.push(character.width);
        totalWidth += character.width + charSpacing;
    }

    if (text.length > 0)
        totalWidth -= charSpacing;

    //bg strip
    var bar = new FlxSprite(0, centerY - textHeight / 2);
    bar.makeGraphic(FlxG.width, Std.int(textHeight), FlxColor.fromRGB(10, 10, 10));
    bar.cameras = [camHUD];
    bar.scrollFactor.set(0, 0);
    bar.alpha = 0;
    add(bar);

    FlxTween.tween(bar, {alpha: 0.75}, 0.15);

    var currentX:Float = routeTextAlignRight
        ? FlxG.width - totalWidth - margin
        : margin;

    //Create chars
    for (i in 0...text.length)
    {
        var character:String = text.charAt(i);

        var letter = new FlxText(
            currentX,
            centerY,
            0,
            character,
            charSize
        );

        letter.setFormat(Paths.font("pokemon-b-w.otf"), charSize, FlxColor.WHITE, "left");
        letter.updateHitbox();

        letter.y = centerY - letter.height / 2;
        letter.cameras = [camHUD];
        letter.scrollFactor.set(0, 0);

        var targetLetterX:Float = currentX;

        letter.x = FlxG.width + 50;
        letter.alpha = 0;

        add(letter);
        routeTextSprites.push(letter);

        FlxTween.tween(letter, {
            x: targetLetterX,
            alpha: 1
        }, duration, {
            ease: FlxEase.quartOut,
            startDelay: i * stagger
        });

        currentX += widths[i] + charSpacing;
    }

    new FlxTimer().start(4, function(timer:FlxTimer)
    {
        FlxTween.tween(bar, {alpha: 0}, 0.5);

        for (letter in routeTextSprites)
        {
            FlxTween.tween(letter, {alpha: 0}, 0.5);
        }

        routeTextSprites = [];
    });
}

var latestPanel;
var latestText;

function showIntroPanel(id:Int){
    var panel = new FlxSprite();
    panel.loadGraphic(Paths.image("stages/slender-forest/intro/foto" + id));

    panel.scale.set(0.5,0.5);
    panel.updateHitbox();

    panel.alpha = 0;
    add(panel);

    panel.screenCenter();
    panel.camera = camHUD;
    panel.y -= 20;

    FlxTween.tween(panel, {alpha: 1}, 0.5);

    latestPanel = panel;

    var text:FlxText = new FlxText();
    var targetMessage:String = "DEFAULT";

    switch(Std.int(id)){
        case 1:
            targetMessage = "Ughh, another assignment.";
        case 2:
            targetMessage = "Guess I'll walk the beasts while at it...";
        case 3:
            targetMessage = "Cool forest :D";
    }

    text.text = targetMessage;
    text.setFormat(Paths.font("pokemon-b-w.otf"), 30, FlxColor.WHITE, "center");

    text.alpha = 0;

    add(text);

    text.updateHitbox();
    FlxTween.tween(text, {alpha:1}, 0.5);

    text.camera = camHUD;
    text.screenCenter();
    text.y = panel.y + panel.height + text.height;

    latestText = text;
}

function hideIntroPanel(id:Int){
    FlxTween.tween(latestText, {alpha:0}, 0.5, {onComplete:function(_){
        remove(latestText, true);
        latestText.destroy();
    }});
    FlxTween.tween(latestPanel, {alpha: 0}, 0.5, {onComplete:function(_){
        remove(latestPanel, true);
        latestPanel.destroy();
    }});
}

function fade(val:Int){
    var members:Array<Dynamic> = [scoreTxt, missesTxt, accuracyTxt].concat(playerStrums.members);

    for (member in members){
        if (member == null) continue;

        FlxTween.cancelTweensOf(member.alpha);
        FlxTween.tween(member, {alpha: val}, 1);
    }
}
