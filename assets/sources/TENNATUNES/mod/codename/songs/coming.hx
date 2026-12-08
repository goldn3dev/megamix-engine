var tennaTween:FlxTween;

function create(){
    tenna = new FlxSprite(950, 50);
    tenna.frames = Paths.getSparrowAtlas('tennaComing');
    tenna.animation.addByPrefix('walk', 'coming', 33, false);
    tenna.animation.play('walk');
    tenna.cameras = [camHUD];
    tenna.alpha = 0;
    insert(5, tenna);
}


function update(elapsed:Float) {
    if (FlxG.keys.justPressed.T) {
        if(tennaTween != null) tennaTween.cancel();
        tenna.alpha = 1;
        tenna.animation.play('walk', true);
        tennaTween = FlxTween.tween(tenna, {alpha: 0}, 1.2, {ease: FlxEase.quintOut, onComplete: function (twn:FlxTween) {kendrickTween = null;}});
        FlxG.sound.play(Paths.sound('tennaComing'), 1);
    }
}