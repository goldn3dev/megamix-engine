import flixel.addons.effects.FlxTrail;

var __timer:Float = 0;
var trail:FlxTrail;
var trailPos = [];

function update(elapsed:Float) {
	__timer += elapsed;
	dad.x = (700 + (50 * Math.sin(__timer)));
	dad.y = (-200 + (50 * Math.cos(__timer)));
}

function postUpdate(elapsed) {
	final positions = Reflect.field(trail, "_recentPositions");
	for (pos in positions) {
		pos.x += 320 * elapsed;
	}
}

function postCreate() {
	trail = new FlxTrail(dad, null, 52, 4, 0.3, 0.015);
	insert(members.indexOf(dad), trail);
	trail.visible = false;

	coolassimage = new FlxSprite();
    coolassimage.loadGraphic(Paths.image("game/cool shit bitch OUUUHH"));
    coolassimage.screenCenter();
    coolassimage.cameras = [camHUD];
	coolassimage.alpha = 0;
	insert(1, coolassimage);
}

//ORIGINAL STAGE ZOOM: 0.5

function beatHit(beat:Int){
        switch(beat){
			case 35:
				iconP1.alpha = 0;
				iconP2.alpha = 0;
			case 48 | 64:
				defaultCamZoom = 1.05;
			case 56 | 72 | 208 | 416 | 504:
				defaultCamZoom = 0.75;
            case 80:
				defaultCamZoom = 0.5;
                trail.visible = true;
			case 144:
				defaultCamZoom = 0.6;
			case 272:
				defaultCamZoom = 0.85;
			case 304:
				defaultCamZoom = 0.85;
			case 336:
				FlxTween.tween(coolassimage, {alpha: 1}, 3.5, {ease: FlxEase.linear});
			case 400:
				FlxTween.tween(coolassimage, {alpha: 0}, 3.5, {ease: FlxEase.linear});
				defaultCamZoom = 1.05;
            case 440:
				defaultCamZoom = 0.5;
    }
}