import flixel.ui.FlxBar;
import flixel.ui.FlxBar.FlxBarFillDirection;
import openfl.text.TextFormat;
import flixel.text.FlxTextBorderStyle;

introLength = 0;
function onCountdown(event) event.cancel();

var tennaBar:FlxBar;
var hpText:FlxText;
var doohickeyShader:CustomShader = null;
var eeeevilGradient:FlxSprite = new FlxSprite();

function postCreate() {
    healthBar.visible = false;
    healthBarBG.visible = false;

    eeeevilGradient = new FlxSprite(-1762.45, -7);
    eeeevilGradient.loadGraphic(Paths.image("tennaStageEpicStyle/evil ass gradient"));
    eeeevilGradient.scale.set(2, 2);
    insert(members.indexOf(stage.getSprite('wooowoooFountain')) + 1, eeeevilGradient);

    blackbox = new FlxSprite().makeGraphic(509, 634, 0xFF000000);
    blackbox.x = 387.05;
    blackbox.y = 43.75;
	blackbox.updateHitbox();
	blackbox.alpha = 1;
    blackbox.cameras = [camHUD];
    members.insert(members.indexOf(strumLines)+1, blackbox);
    add(blackbox);

    blackbox1 = new FlxSprite().makeGraphic(1280, 720, 0xFF000000);
	blackbox1.updateHitbox();
    blackbox1.screenCenter();
	blackbox1.alpha = 0;
    blackbox1.cameras = [camHUD];
    insert(0, blackbox1);

    blackbox2 = new FlxSprite().makeGraphic(850.95, 108.3, 0xFF000000);
    blackbox2.x = 214.05;
    blackbox2.y = 570.65;
	blackbox2.updateHitbox();
	blackbox2.alpha = 0;
    blackbox2.cameras = [camHUD];
    members.insert(members.indexOf(iconP1), blackbox2);
    add(blackbox2);

    blackboxStage = new FlxSprite().makeGraphic(1920, 1920, 0xFF000000);
	blackboxStage.updateHitbox();
	blackboxStage.alpha = 1;
    blackboxStage.y = -300;
    insert(members.indexOf(dad), blackboxStage);

    border = new FlxSprite();
    border.loadGraphic(Paths.image("borders/dark_tenna"));
    border.screenCenter();
    border.cameras = [camHUD];
	insert(3, border);

    scoreTxt.font = accuracyTxt.font = missesTxt.font = Paths.font("Pixel_NES.ttf");
    scoreTxt.borderSize = accuracyTxt.borderSize = missesTxt.borderSize = 2;
    scoreTxt.size = accuracyTxt.size = missesTxt.size = 12;
    scoreTxt.x += 20;
    accuracyTxt.x -= 20;
    missesTxt.x += 40;
    accuracyTxt.y = 650;
    scoreTxt.y = 650;
    missesTxt.y = 650;

    tennaBar = new FlxBar(0, 0, FlxBarFillDirection.RIGHT_TO_LEFT, 859, 100, null, '', 0, 100);
	tennaBar.cameras = [camHUD];
	tennaBar.createImageBar(Paths.image('game/tpBarEpicStyle_empty'), Paths.image('game/tpBarEpicStyle_filled'));
	tennaBar.x = -140;
    tennaBar.y = 310;
    tennaBar.angle = 90;
    tennaBar.scale.set(0.45, 0.45);
    tennaBar.antialiasing = false;
    tennaBar.numDivisions = 500;
	insert(2, tennaBar);
    
	dumbassText = new FlxText(0, 0, 700, 'H\nP');
	dumbassText.setFormat(Paths.font("PixelOperator-Bold.ttf"), 32, FlxColor.WHITE, "center", FlxTextBorderStyle.OUTLINE, 0xFF000000);
	dumbassText.borderSize = 3;
	dumbassText.borderQuality = 1;
	dumbassText.fieldWidth = 555;
	dumbassText.fieldHeight = 400;
	dumbassText.x = -33;
	dumbassText.y = 250;
	dumbassText.color = 0xFFFFFFFF;
    dumbassText.cameras = [camHUD];
	add(dumbassText);

    hpText = new FlxText(0, 0, 700, '');
	hpText.setFormat(Paths.font("PixelOperator-Bold.ttf"), 35, FlxColor.WHITE, "center", FlxTextBorderStyle.OUTLINE, 0xFF000000);
	hpText.borderSize = 3;
	hpText.borderQuality = 1;
	hpText.fieldWidth = 555;
	hpText.fieldHeight = 400;
	hpText.x = -35;
	hpText.y = 330;
	hpText.color = 0xFFFFFFFF;
    hpText.cameras = [camHUD];
	add(hpText);

    hp1Text = new FlxText(0, 0, 700, 'HOW THE FUCK IS THIS MAKING THE HP TEXT SHOW UP, FUCK YOU');
	hp1Text.setFormat(Paths.font("PixelOperator-Bold.ttf"), 35, FlxColor.WHITE, "center", FlxTextBorderStyle.OUTLINE, 0xFF000000);
	hp1Text.borderSize = 3;
	hp1Text.borderQuality = 1;
	hp1Text.fieldWidth = 555;
	hp1Text.fieldHeight = 400;
	hp1Text.x = -35;
	hp1Text.y = 330;
	hp1Text.color = 0xFFFFFFFF;
    hp1Text.cameras = [camHUD];
    hp1Text.alpha = 0;
	add(hp1Text);
    
    if (downscroll) {
        dumbassText.y -= 200;
        hpText.y -= 360;
        blackbox2.y = 41;
    }

    tennaBar.alpha = 0;
    dumbassText.alpha = 0;
    hpText.alpha = 0;
    iconP1.visible = false;
    iconP2.visible = false;
    scoreTxt.alpha = 0;
    missesTxt.alpha = 0;
    accuracyTxt.alpha = 0;
    camGame.alpha = 0;
    gf.colorTransform.color = 0xFFF883D8; //SUSIE COLOR
    boyfriend.colorTransform.color = 0xFF77FAEF; //KRIS COLOR
    dad.colorTransform.color = 0xFFFFFFFF; //KNIGHT COLOR
    strumLines.members[3].characters[0].colorTransform.color = 0xFF4DCC8F; //RALSEI COLOR
}

function update() {
	tennaBar.percent = healthBar.percent;
}


function postUpdate() {
    iconP1.x = 920;
    iconP1.y = 545;
    iconP1.scale.set(0.8, 0.8);
    iconP2.x = 210;
    iconP2.y = 550;
    iconP2.scale.set(0.8, 0.8);
    doIconBop = false;

    tennaBar.percent = (health / maxHealth) * 100;
    var accuracyDisplay = accuracy < 0 ? "-" : CoolUtil.quantize(accuracy * 100, 100);
    accuracyTxt.text = "ACCURACY: " + accuracyDisplay + " % - " + curRating.rating;
    scoreTxt.text = "POINTs: " + songScore;
    missesTxt.text = "MISSED NOTES: " + misses;
    hpText.text = Math.floor(health*50)+'\n%';
        
    accFormat.format.color = 0xFFFFFFFF;
}

function stepHit() {
        switch(curStep){
            case 3:
                FlxTween.tween(blackbox, {alpha: 0}, 5, {ease: FlxEase.linear});
            case 192:
                blackbox1.alpha = 1;
                FlxTween.tween(blackbox1, {alpha: 0}, 5.2, {ease: FlxEase.linear}); 
                camGame.alpha = 1;
                var targetStrumline = strumLines[0];
                    for (i in 0...4) {
                        var gang = targetStrumline.members[i];
                        FlxTween.tween(gang, {alpha: 0}, 0.8, {ease: FlxEase.linear});
                    }
            case 321:
                gf.colorTransform = 0xFF000000;
                boyfriend.colorTransform = 0xFF000000;
                dad.colorTransform = 0xFF000000;
                strumLines.members[3].characters[0].colorTransform = 0xFF000000;
                tennaBar.alpha = 1;
                hpText.alpha = 1;
                dumbassText.alpha = 1;
                iconP1.visible = true;
                iconP2.visible = true;
                scoreTxt.alpha = 1;
                missesTxt.alpha = 1;
                accuracyTxt.alpha = 1;
                blackboxStage.alpha = 0;
            case 1340:
                FlxTween.tween(blackbox1, {alpha: 1}, 0.5, {ease: FlxEase.linear});
            case 1600:
                FlxTween.tween(blackbox1, {alpha: 0}, 3.5, {ease: FlxEase.linear});
            case 1728:
                FlxTween.tween(blackbox1, {alpha: 1}, 0.5, {ease: FlxEase.linear});
            case 1760:
                blackbox1.alpha = 0;
            case 2296:
                FlxTween.tween(blackbox1, {alpha: 1}, 2, {ease: FlxEase.linear});
            case 2315:
                camGame.alpha = 0;
            case 2320:
                FlxTween.tween(camHUD, {alpha: 0}, 6, {ease: FlxEase.linear});
            case 2412:
                tennaBar.alpha = 0;
                hpText.alpha = 0;
                dumbassText.alpha = 0;
                iconP1.visible = false;
                iconP2.visible = false;
                scoreTxt.alpha = 0;
                missesTxt.alpha = 0;
                accuracyTxt.alpha = 0;
                hpText.alpha = 0;
                border.alpha = 0;
            case 2428:
                playerStrums.forEach(function(a:strums) {a.visible = false;});
            case 2430:
                camHUD.alpha = 1;
    }
}

function beatHit(curBeat:Int) {
    if (curBeat % 4 == 0){
        eeeevilGradient.y = -1738.65;
        FlxTween.tween(eeeevilGradient, {y: -7}, 1.2, {ease: FlxEase.smootherStepOut});
		//-507 default/tween to
		//-1738.65 teleport
    };
}