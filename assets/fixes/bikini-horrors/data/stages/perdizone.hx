import backend.Lan;
import Math;
import flixel.text.FlxTextBorderStyle;
import lime.system.System;

var timer:Float = 0;
var dayLayers = [];
var nightLayers = [];
var motoLayers = [];
var daySpeed:Float = -3000;
var glitchShader:CustomShader;
var glitchShader2:CustomShader;
var shaderTime:Float = 3;

var goombaMoving:Bool = false;
var goombaTimer:Float = 0;
var initialGoombaY:Float = 0;

var dadFloating:Bool = false;
var dadTimer:Float = 0;
var initialDadY:Float = 0;

var mzoneText:FlxText;
var szoneText:FlxText;
var motoText:FlxText;

function postCreate() {
    blackOverlay = new FlxSprite();
    blackOverlay.makeGraphic(1280, 720, FlxColor.BLACK);
    blackOverlay.scrollFactor.set(0, 0);
    blackOverlay.alpha = 1;
    blackOverlay.cameras = [camHUD];
    add(blackOverlay);

    mzoneText = new FlxText(-80, 50, 600, "MARIOZONE LOADED", 32);
    mzoneText.setFormat(null, 32, FlxColor.RED, "center", FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    mzoneText.scrollFactor.set(0, 0);
    mzoneText.cameras = [camHUD];
    mzoneText.alpha = 0;
    add(mzoneText);

    szoneText = new FlxText(-40, 50, 600, "STARBOTZONE LOADED", 32);
    szoneText.setFormat(null, 32, FlxColor.RED, "center", FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    szoneText.scrollFactor.set(0, 0);
    szoneText.cameras = [camHUD];
    szoneText.alpha = 0;
    add(szoneText);

    motoText = new FlxText(-80, 50, 600, "MARIO MOTO LOADED", 32);
    motoText.setFormat(null, 32, FlxColor.RED, "center", FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    motoText.scrollFactor.set(0, 0);
    motoText.cameras = [camHUD];
    motoText.alpha = 0;
    add(motoText);

    if (goomba != null) {
        initialGoombaY = goomba.y;
    }

    var xstart = starbot_sky.x + 200;
    var motoStart = moto_ground_0.x;

    glitchShader = new CustomShader("livinglavidaloca4");
    glitchShader.AMT = 0.1;
    glitchShader.SPEED = 0.1;
    glitchShader.u_time = 0;

    glitchShader2 = new CustomShader("livinglavidaloca3");
    glitchShader2.AMT = 0.3;
    glitchShader2.SPEED = 0.2;
    glitchShader2.u_time = 0;

    dayLayers = [
        { sprites: [starbot_clouds1_0, starbot_clouds1_1], width: 0, speedFactor: 0.03, startX: xstart },
        { sprites: [starbot_clouds2_0, starbot_clouds2_1], width: 0, speedFactor: 0.05, startX: xstart },
        { sprites: [starbot_clouds3_0, starbot_clouds3_1], width: 0, speedFactor: 0.1, startX: xstart },
        { sprites: [starbot_background0, starbot_background1], width: 0, speedFactor: 0.3, startX: xstart },
        { sprites: [starbot_frontground0, starbot_frontground1], width: 0, speedFactor: 0.4, startX: xstart }
    ];

    nightLayers = [
        { sprites: [blue_starbot_clouds1_0, blue_starbot_clouds1_1], width: 0, speedFactor: 0.03, startX: xstart },
        { sprites: [blue_starbot_clouds2_0, blue_starbot_clouds2_1], width: 0, speedFactor: 0.05, startX: xstart },
        { sprites: [blue_starbot_clouds3_0, blue_starbot_clouds3_1], width: 0, speedFactor: 0.1, startX: xstart },
        { sprites: [blue_starbot_background0, blue_starbot_background1], width: 0, speedFactor: 0.3, startX: xstart },
        { sprites: [blue_starbot_frontground0, blue_starbot_frontground1], width: 0, speedFactor: 0.4, startX: xstart }
    ];

    motoLayers = [
        { sprites: [moto_ground_0, moto_ground_1], width: 0, speedFactor: 0.4, startX: motoStart, isSign: false },
        { sprites: [moto_sign_0, moto_sign_1], width: 0, speedFactor: 0.4, startX: motoStart, isSign: true, loopCount: 0 }
    ];

    moto_bg.shader = glitchShader;
    bg_star.shader = glitchShader2;

    for (layer in dayLayers) {
        layer.width = getWidth(layer.sprites[0]);
        layer.startX = layer.sprites[0].x;

        for (i in 0...layer.sprites.length) {
            layer.sprites[i].x = layer.startX + layer.width * i;
        }
    }

    for (layer in nightLayers) {
        layer.width = getWidth(layer.sprites[0]);
        layer.startX = layer.sprites[0].x;

        for (i in 0...layer.sprites.length) {
            layer.sprites[i].x = layer.startX + layer.width * i;
        }
    }

    for (layer in motoLayers) {
        layer.width = getWidth(layer.sprites[0]);
        layer.startX = layer.sprites[0].x;

        for (i in 0...layer.sprites.length) {
            layer.sprites[i].x = layer.startX + layer.width * i;
        }
    }
}

function stepHit(curStep:Int) {
    switch (curStep) {
        case 1:
            FlxTween.tween(blackOverlay, { alpha: 0 }, 0.5, {
                onComplete: function(twn:FlxTween) {
                    remove(blackOverlay);
                    blackOverlay.destroy();
                }
            });
        
        case 20:
            mzoneText.alpha = 1;
            FlxTween.tween(mzoneText, { alpha: 0 }, 2);

        case 300:
            zonefondo.alpha = 0;
            sky1.alpha = 1;
            r_spikeball.alpha = 1;
            l_spikeball.alpha = 1;
            platforms.alpha = 1;
            rightblock.alpha = 1;
            leftblock.alpha = 1;
            leftspike.alpha = 1;
            rightspike.alpha = 1;
            ground.alpha = 1;
            dad.x -= 1300;
            dad.y -= 130;
            bf.x -= 200;
            bf.y += 255;

        case 560:
            goombaMoving = true;
            goombaTimer = 0;
            if (goomba != null) initialGoombaY = goomba.y;

            FlxTween.tween(
                goomba,
                { x: -3200 }, 
                20,                 
                {
                    ease: FlxEase.sineInOut,
                    onComplete: function(twn:FlxTween) {
                        goombaMoving = false;
                        goomba.alpha = 0;
                    }
                }
            );

            
        
        case 832:
            sky1.alpha = 0;
            r_spikeball.alpha = 0;
            l_spikeball.alpha = 0;
            platforms.alpha = 0;
            rightblock.alpha = 0;
            leftblock.alpha = 0;
            leftspike.alpha = 0;
            rightspike.alpha = 0;
            ground.alpha = 0;

            starbot_sky.alpha = 1;
            starbot_clouds1_0.alpha = 1;
            starbot_clouds1_1.alpha = 1;
            starbot_clouds2_0.alpha = 1;
            starbot_clouds2_1.alpha = 1;
            starbot_sun.alpha = 1;
            starbot_clouds3_0.alpha = 1;
            starbot_clouds3_1.alpha = 1;
            starbot_sunlight.alpha = 1;
            starbot_background0.alpha = 1;
            starbot_background1.alpha = 1;
            starbot_backglow.alpha = 1;
            starbot_legs.alpha = 1;
            starbot_frontground0.alpha = 1;
            starbot_frontground1.alpha = 1;
            starbot_vignette.alpha = 1;

            bf.y -= 210;
            bf.x += 505;
            dad.y -= 250;

            szoneText.alpha = 1;
            FlxTween.tween(szoneText, { alpha: 0 }, 2);

            dadFloating = true;
            dadTimer = 0;
            if (dad != null) initialDadY = dad.y;
        
        case 1344:
            miguel_1.alpha = 1;
            miguel_2.alpha = 1;
            miguel_3.alpha = 1;

            var offset:Float = 4200.0;

            var familiaFeliz = [
                { sprite: miguel_1 },
                { sprite: miguel_2 },
                { sprite: miguel_3 }
            ];

            for (ent in familiaFeliz) {
                if (ent.sprite != null) {
                    var destination = ent.sprite.x + offset;

                    FlxTween.tween(
                        ent.sprite,
                        { x: destination }, 
                        15,                 
                        {
                            onComplete: function(twn:FlxTween) {
                                ent.sprite.alpha = 0;
                            }
                        }
                    );
                }
            }
        
        case 1632:
            starbot_sky.alpha = 0;
            starbot_clouds1_0.alpha = 0;
            starbot_clouds1_1.alpha = 0;
            starbot_clouds2_0.alpha = 0;
            starbot_clouds2_1.alpha = 0;
            starbot_sun.alpha = 0;
            starbot_clouds3_0.alpha = 0;
            starbot_clouds3_1.alpha = 0;
            starbot_sunlight.alpha = 0;
            starbot_background0.alpha = 0;
            starbot_background1.alpha = 0;
            starbot_backglow.alpha = 0;
            starbot_legs.alpha = 0;
            starbot_frontground0.alpha = 0;
            starbot_frontground1.alpha = 0;

            blue_starbot_sky.alpha = 1;
            blue_starbot_clouds1_0.alpha = 1;
            blue_starbot_clouds1_1.alpha = 1;
            blue_starbot_clouds2_0.alpha = 1;
            blue_starbot_clouds2_1.alpha = 1;
            blue_starbot_sun.alpha = 1;
            blue_starbot_clouds3_0.alpha = 1;
            blue_starbot_clouds3_1.alpha = 1;
            blue_starbot_sunlight.alpha = 1;
            blue_starbot_background0.alpha = 1;
            blue_starbot_background1.alpha = 1;
            blue_starbot_backglow.alpha = 1;
            blue_starbot_legs.alpha = 1;
            blue_starbot_frontground0.alpha = 1;
            blue_starbot_frontground1.alpha = 1;

        case 2176:
            dadFloating = false;
            dad.y = initialDadY;

        case 2282:
            blue_starbot_sky.alpha = 0;
            blue_starbot_clouds1_0.alpha = 0;
            blue_starbot_clouds1_1.alpha = 0;
            blue_starbot_clouds2_0.alpha = 0;
            blue_starbot_clouds2_1.alpha = 0;
            blue_starbot_sun.alpha = 0;
            blue_starbot_clouds3_0.alpha = 0;
            blue_starbot_clouds3_1.alpha = 0;
            blue_starbot_sunlight.alpha = 0;
            blue_starbot_background0.alpha = 0;
            blue_starbot_background1.alpha = 0;
            blue_starbot_backglow.alpha = 0;
            blue_starbot_legs.alpha = 0;
            blue_starbot_frontground0.alpha = 0;
            blue_starbot_frontground1.alpha = 0;

            finalsky.alpha = 1;
            finalplatform1.alpha = 1;
            finalplatform2.alpha = 1;
            finalplatform3.alpha = 1;
            finalplatform4.alpha = 1;
            finalfloor.alpha = 1;

            gf.x += 100;
            bf.x -= 390;
            bf.y -= 210;
            dad.y -= 570;
            dad.x += 300;
        
        case 3184:
            finalsky.alpha = 0;
            finalplatform1.alpha = 0;
            finalplatform2.alpha = 0;
            finalplatform3.alpha = 0;
            finalplatform4.alpha = 0;
            finalfloor.alpha = 0;

            bf.x += 10000;
            gf.x -= 10000;
        
        case 3440:
            bf.x -= 10000;
            gf.x += 10000;
            dad.x = 12000;

        case 3472:
            bf.x -= 103;
            bf.y -= 40;
            moto_sign_0.x = moto_ground_0.x;
            moto_sign_1.x = moto_ground_1.x;
            moto_bg.alpha = 1;
            bg_star.alpha = 0.6;
            moto_sign_0.alpha = 0;
            moto_sign_1.alpha = 0;
            moto_ground_0.alpha = 1;
            moto_ground_1.alpha = 1;
            moto.alpha = 1;
            glitch.alpha = 1;
            healthBar.alpha = 0;
            healthBarBG.alpha = 0;
            iconP1.alpha = 0;
            iconP2.alpha = 0;
            scoreTxt.alpha = 0;
            accuracyTxt.alpha = 0;
            missesTxt.alpha = 0;
            missesTxt.alpha = 0;
            motoText.alpha = 1;
            FlxTween.tween(motoText, { alpha: 0 }, 2);

        case 3805:
            saveSongScore();
        case 3812:
            if (!Lan.connected) System.openURL("https://yosoyaika.itch.io/starbot-zone"); // MegaMix: not in a multiplayer match
            
    }
}

function update(elapsed:Float) {
    if (curStep >= 300 && curStep <= 832) {
        timer += elapsed * 2.0;

        r_targetY = r_spikeball.y + (Math.sin(timer + 20) * 30);
        l_targetY = l_spikeball.y - (Math.sin(timer) * 30);

        if (r_spikeball != null) {
            r_spikeball.y = FlxMath.lerp(r_spikeball.y, r_targetY, elapsed * 6);
        }
        if (l_spikeball != null) {
            l_spikeball.y = FlxMath.lerp(l_spikeball.y, l_targetY, elapsed * 6);
        }
    }

    if (dadFloating && dad != null) {
        dadTimer += elapsed;
        dad.y = initialDadY + Math.sin(dadTimer * 2) * 40;
    }

    if (goombaMoving && goomba != null) {
        goombaTimer += elapsed;
        goomba.y = initialGoombaY + Math.sin(goombaTimer * 2) * 35;
    }

    if (curStep >= 3472) {
        for (layer in motoLayers) {
            moveLayerHorizontal(layer, elapsed, daySpeed);
        }
    }

    if (curStep >= 832 && curStep < 1632) {
        for (layer in dayLayers) {
            moveLayerHorizontal(layer, elapsed, daySpeed);
        }
    }

    if (curStep >= 1632 && curStep < 2282) {
        for (layer in nightLayers) {
            moveLayerHorizontal(layer, elapsed, daySpeed);
        }
    }

    if (glitchShader != null) {
        glitchShader.u_time = glitchShader.u_time + elapsed;
    }

    if (glitchShader2 != null) {
        glitchShader2.u_time = glitchShader2.u_time + elapsed;
    }
}

function getWidth(spr) {
    return spr.frameWidth * spr.scale.x;
}

function moveLayerHorizontal(layer, elapsed, speed) {
    var w = layer.width;
    var n = layer.sprites.length;
    var totalSpeed = speed * layer.speedFactor;

    for (spr in layer.sprites) {
        spr.x += totalSpeed * elapsed;
    }

    for (spr in layer.sprites) {
        if (totalSpeed < 0) {
            if (spr.x + w < layer.startX) {

                spr.x += w * n;

                if (layer.isSign == true) {
                    layer.loopCount++;

                    if (layer.loopCount % 3 == 0) {
                        spr.alpha = 1;
                    } else {
                        spr.alpha = 0;
                    }
                }
            }
        } else {
            if (spr.x >= layer.startX + (w * n)) {

                spr.x -= w * n;

                if (layer.isSign == true) {
                    layer.loopCount++;

                    if (layer.loopCount % 3 == 0) {
                        spr.alpha = 1;
                    } else {
                        spr.alpha = 0;
                    }
                }
            }
        }
    }
}