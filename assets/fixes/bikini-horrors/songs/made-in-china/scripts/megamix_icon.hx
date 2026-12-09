// Added by MegaMix Engine: when the player's Discord picture shows up (data/stages/honk_kong.hx), it's their icon too
import funkin.backend.utils.DiscordUtil;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.geom.Matrix;

var picture:FlxSprite;
var icon:FlxSprite;

function stepHit(curStep:Int) {
    if (picture != null || curStep < 3336 || DiscordUtil.user == null || FlxG.save.data.priv != false) return;

    // a circle in the middle of where the song's icons are in their 150x150
    var avatar = DiscordUtil.user.getAvatar();
    var place = new Matrix();
    place.scale(110 / avatar.width, 110 / avatar.height);
    place.translate(17, 22);
    var circle = new Sprite();
    circle.graphics.beginBitmapFill(avatar, place, false, true);
    circle.graphics.drawCircle(72, 77, 55);
    circle.graphics.endFill();
    var bitmap = new BitmapData(150, 150, true, 0);
    bitmap.draw(circle);

    icon = PlayState.instance.scripts.get("iconP1Static");
    picture = new FlxSprite().loadGraphic(bitmap);
    picture.antialiasing = true;
    picture.cameras = [camHUD];
    add(picture);
    icon.visible = false;
}

function postUpdate(elapsed:Float) {
    if (picture == null) return;
    picture.setPosition(icon.x, icon.y);
    picture.scale.set(icon.scale.x, icon.scale.y);
    picture.alpha = icon.alpha;
}
