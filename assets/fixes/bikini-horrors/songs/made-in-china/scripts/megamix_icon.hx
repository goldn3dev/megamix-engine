// Added by MegaMix Engine: at the end of the song the players' Discord pictures are on who they play, and are their icons.
// The mod shows the player's over Boyfriend itself (data/stages/honk_kong.hx), but its makers turned that off; the opponent's is for multiplayer.
import backend.Lan;
import funkin.backend.utils.DiscordUtil;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.geom.Matrix;

// where each one's face is, from the character's position; Boyfriend's are the mod's
var faces = [
    ["idle" => [500, 530], "singUP" => [520, 470], "singDOWN" => [450, 620], "singLEFT" => [340, 550], "singRIGHT" => [570, 560]],
    ["idle" => [221, -36], "singUP" => [385, -100], "singDOWN" => [274, 444], "singLEFT" => [-75, 261], "singRIGHT" => [801, 265]]
];
var sizes = [128, 220];
var sent:Bool = false;
var shown:Array<Dynamic> = [null, null]; // Boyfriend's, the opponent's: {face, picture, icon}

var myPicture:BitmapData;

function postCreate() { // once, while the song loads: it's a download, and the game waits for it
    if (DiscordUtil.user == null || FlxG.save.data.priv != false) return;
    try { myPicture = DiscordUtil.user.getAvatar(); } catch (e:Dynamic) {} // offline, or they have none
}

function pictureOf(side:Int) {
    if (Lan.connected) return Lan.pictureOf(side);
    return side == (PlayState.opponentMode ? 1 : 0) ? myPicture : null;
}

function stepHit(curStep:Int) {
    if (!sent && Lan.connected && !Lan.spectating && myPicture != null) sent = Lan.sendPicture(myPicture);
    if (curStep >= 3336) for (side in 0...2) if (shown[side] == null && pictureOf(side) != null) show(side, pictureOf(side));
}

// the picture cut to a circle
function circle(avatar:BitmapData, size:Int, x:Float, y:Float, radius:Float):FlxSprite {
    var place = new Matrix();
    place.scale(radius * 2 / avatar.width, radius * 2 / avatar.height);
    place.translate(x - radius, y - radius);
    var shape = new Sprite();
    shape.graphics.beginBitmapFill(avatar, place, false, true);
    shape.graphics.drawCircle(x, y, radius);
    shape.graphics.endFill();
    var bitmap = new BitmapData(size, size, true, 0);
    bitmap.draw(shape);
    var sprite = new FlxSprite().loadGraphic(bitmap);
    sprite.antialiasing = true;
    return sprite;
}

// add() would put it in the first free place, which can be behind the stage
function above(what, sprite) insert(PlayState.instance.members.indexOf(what) + 1, sprite);

function show(side:Int, avatar:BitmapData) {
    var face = circle(avatar, sizes[side], sizes[side] / 2, sizes[side] / 2, sizes[side] / 2);
    face.alpha = 0.9;
    face.shader = new CustomShader("discord");
    face.cameras = [camGame];
    above(side == 0 ? boyfriend : dad, face);
    FlxTween.tween(face, {alpha: 0.6}, 1.5, {type: FlxTween.PINGPONG, ease: FlxEase.sineInOut});

    // where the song's icons are in their 150x150
    var picture = circle(avatar, 150, 72, 77, 55);
    picture.cameras = [camHUD];
    var icon = PlayState.instance.scripts.get(side == 0 ? "iconP1Static" : "iconP2Static");
    above(icon, picture);
    icon.visible = false;
    shown[side] = {face: face, picture: picture, icon: icon};
}

function postUpdate(elapsed:Float) {
    for (side in 0...2) {
        var on = shown[side];
        if (on == null) continue;
        on.picture.setPosition(on.icon.x, on.icon.y);
        on.picture.scale.set(on.icon.scale.x, on.icon.scale.y);
        on.picture.alpha = on.icon.alpha;

        var who = side == 0 ? boyfriend : dad;
        var at = faces[side].get(who.getAnimName().split("miss")[0]); // a miss is the same pose
        if (at == null) at = faces[side].get("idle");
        on.face.setPosition(who.x + at[0], who.y + at[1]);
    }
}
