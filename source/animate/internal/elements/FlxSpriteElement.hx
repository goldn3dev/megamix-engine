package animate.internal.elements;

import flixel.math.FlxMatrix;
import flxanimate.animate.FlxElement;
import objects.Character;

/** A character that's drawn as a part of an Animate atlas (Vs Sonic.exe). **/
class FlxSpriteElement extends FlxElement
{
	public var character:Character;

	public function new(character:Character)
	{
		super();
		this.character = character;
	}

	@:access(flxanimate.PsychFlxAnimate)
	public function drawIn(parent:flxanimate.PsychFlxAnimate, place:FlxMatrix, color:openfl.geom.ColorTransform, cameras:Array<FlxCamera>)
	{
		var atlas = character.atlas;
		if(!character.visible || atlas == null || atlas.anim.curInstance == null) return;

		var now:Array<Float> = atlas.boundsNow();
		var matrix:FlxMatrix = new FlxMatrix();
		matrix.translate(-now[0], -now[1]);
		if(character.flipX)
		{
			matrix.scale(-1, 1);
			matrix.translate(now[2], 0);
		}
		// flixel-animate moves only the character's position by the atlas: it keeps its own size and offsets
		matrix.translate(-character.origin.x, -character.origin.y);
		matrix.scale(character.scale.x, character.scale.y);
		matrix.rotate(character.angle * Math.PI / 180 + Math.atan2(place.b, place.a));
		matrix.translate(character.origin.x - character.offset.x, character.origin.y - character.offset.y);
		matrix.scale(1 / parent.scale.x, 1 / parent.scale.y);
		matrix.translate(place.transformX(character.x, character.y), place.transformY(character.x, character.y));

		var tint:openfl.geom.ColorTransform = new openfl.geom.ColorTransform();
		tint.concat(character.colorTransform);
		tint.concat(color);

		atlas.drawnBy = parent;
		atlas.parseElement(atlas.anim.curInstance, matrix, tint, cameras, character.scrollFactor);
		atlas.drawnBy = null;
	}
}
