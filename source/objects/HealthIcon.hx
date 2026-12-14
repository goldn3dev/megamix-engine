package objects;

class HealthIcon extends FlxSprite
{
	public var sprTracker:FlxSprite;
	private var isPlayer:Bool = false;
	private var char:String = '';

	public function new(char:String = 'face', isPlayer:Bool = false, ?allowGPU:Bool = true)
	{
		super();
		this.isPlayer = isPlayer;
		changeIcon(char, allowGPU);
		scrollFactor.set();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (sprTracker != null)
			setPosition(sprTracker.x + sprTracker.width + 12, sprTracker.y - 30);
	}

	public static function find(char:String):String
		return Lambda.find(['icons/$char', 'icons/icon-$char', 'icons/$char-icons'], name -> Paths.fileExists('images/$name.png', IMAGE)); // the last one is Leather Engine's

	private var iconOffsets:Array<Float> = [0, 0];
	public function changeIcon(char:String, ?allowGPU:Bool = true) {
		if(this.char != char) {
			var name:String = find(char);
			if(name == null) name = 'icons/icon-face'; //Prevents crash from missing icon
			
			if(Paths.fileExists('images/$name.xml', TEXT))
			{
				changeAnimatedIcon(char, name, allowGPU);
				return;
			}

			loadIcon(Paths.image(name, allowGPU), char);
		}
	}

	/** An icon from its picture: one frame per square-ish part, as wide as it is high (also another LAN player's, sent by their game) **/
	public function loadIcon(graphic:flixel.graphics.FlxGraphic, char:String)
	{
		animated = false;
		var iSize:Float = Math.max(1, Math.round(graphic.width / graphic.height));
		loadGraphic(graphic, true, Math.floor(graphic.width / iSize), Math.floor(graphic.height));
		iconOffsets[0] = (width - 150) / iSize;
		iconOffsets[1] = (height - 150) / iSize;
		updateHitbox();

		animation.add(char, [for(i in 0...frames.frames.length) i], 0, false, isPlayer);
		animation.play(char);
		this.char = char;

		if(char.endsWith('-pixel'))
			antialiasing = false;
		else
			antialiasing = ClientPrefs.data.antialiasing;
	}

	var animated:Bool = false;
	function changeAnimatedIcon(char:String, name:String, allowGPU:Bool)
	{
		frames = Paths.getSparrowAtlas(name, null, allowGPU);

		var groups:Map<String, Array<Int>> = [];
		var first:String = null;
		for (i => frame in frames.frames)
		{
			var group:String = ~/[0-9]+$/.replace(frame.name, '').trim().toLowerCase();
			if(first == null) first = group;
			if(!groups.exists(group)) groups.set(group, []);
			groups.get(group).push(i);
		}
		function find(words:Array<String>):Array<Int>
		{
			for (word in words) if(groups.exists(word)) return groups.get(word);
			for (word in words) for (group => indices in groups) if(group.contains(word)) return indices;
			return null;
		}
		var normal:Array<Int> = find(['idle', 'basic', 'neutral', 'normal', 'default', 'healthy']);
		if(normal == null) normal = groups.get(first);
		var losing:Array<Int> = find(['losing', 'lose', 'hurt']);

		animation.add(char, normal, 24, true, isPlayer);
		animation.add('losing', losing == null ? normal : losing, 24, true, isPlayer);
		animation.play(char);
		updateHitbox();
		iconOffsets[0] = (width - 150) / 2;
		iconOffsets[1] = (height - 150) / 2;
		updateHitbox();
		this.char = char;
		animated = true;
		antialiasing = ClientPrefs.data.antialiasing;
	}

	public function showLosing(losing:Bool)
	{
		if(animation.curAnim == null) return;
		if(!animated || !animation.exists(char)) animation.curAnim.curFrame = losing ? 1 : 0;
		else animation.play(losing ? 'losing' : char);
	}

	public var autoAdjustOffset:Bool = true;
	override function updateHitbox()
	{
		super.updateHitbox();
		if(autoAdjustOffset)
		{
			offset.x = iconOffsets[0];
			offset.y = iconOffsets[1];
		}
	}

	public function getCharacter():String {
		return char;
	}
}
