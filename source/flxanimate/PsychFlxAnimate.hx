package flxanimate;

import flixel.util.FlxDestroyUtil;
import flixel.system.FlxAssets.FlxGraphicAsset;
import flxanimate.frames.FlxAnimateFrames;
import flxanimate.data.AnimationData;
import flxanimate.FlxAnimate as OriginalFlxAnimate;

class PsychFlxAnimate extends OriginalFlxAnimate
{
	public function loadAtlasEx(img:FlxGraphicAsset, pathOrStr:String = null, myJson:Dynamic = null)
	{
		var animJson:AnimAtlas = null;
		if(myJson is String)
		{
			var trimmed:String = pathOrStr.trim();
			trimmed = trimmed.substr(trimmed.length - 5).toLowerCase();

			if(trimmed == '.json') myJson = File.getContent(myJson); //is a path
			// Atlases exported by Better Texture Atlas have shorter matrices
			if((myJson:String).contains('"MX"')) myJson = ~/"MX"\s*:\s*\[([^\],]+),([^\],]+),([^\],]+),([^\],]+),([^\],]+),([^\],]+)\]/g.replace(myJson, '"M3D":[$$1,$$2,0,0,$$3,$$4,0,0,0,0,1,0,$$5,$$6,0,1]');
			animJson = cast haxe.Json.parse(_removeBOM(myJson));
			if((myJson:String).contains('"LF"')) keepLastFrames(animJson);
		}
		else animJson = cast myJson;

		var isXml:Null<Bool> = null;
		var myData:Dynamic = pathOrStr;

		var trimmed:String = pathOrStr.trim();
		trimmed = trimmed.substr(trimmed.length - 5).toLowerCase();

		if(trimmed == '.json') //Path is json
		{
			myData = File.getContent(pathOrStr);
			isXml = false;
		}
		else if (trimmed.substr(1) == '.xml') //Path is xml
		{
			myData = File.getContent(pathOrStr);
			isXml = true;
		}
		myData = _removeBOM(myData);

		// Automatic if everything else fails
		switch(isXml)
		{
			case true:
				myData = Xml.parse(myData);
			case false:
				myData = haxe.Json.parse(myData);
			case null:
				try
				{
					myData = haxe.Json.parse(myData);
					isXml = false;
					//trace('JSON parsed successfully!');
				}
				catch(e)
				{
					myData = Xml.parse(myData);
					isXml = true;
					//trace('XML parsed successfully!');
				}
		}

		anim._loadAtlas(animJson);
		if(!isXml) frames = FlxAnimateFrames.fromSpriteMap(cast myData, img);
		else frames = FlxAnimateFrames.fromSparrow(cast myData, img);
		origin = anim.curInstance.symbol.transformationPoint;
	}

	// Those by Better Texture Atlas may end or loop a symbol before its last frame, which FlxAnimate doesn't know, so that's made into keyframes
	static function keepLastFrames(atlas:Dynamic)
	{
		var timelines:Array<Dynamic> = [atlas.AN.TL];
		if(atlas.SD != null) for (symbol in (atlas.SD.S:Array<Dynamic>)) timelines.push(symbol.TL);
		for (timeline in timelines) for (layer in (timeline.L:Array<Dynamic>))
		{
			var frames:Array<Dynamic> = [];
			for (frame in (layer.FR:Array<Dynamic>))
			{
				frames.push(frame);
				var symbol:Dynamic = frame.E != null && frame.E.length == 1 ? frame.E[0].SI : null;
				if(symbol == null || symbol.LF == null || symbol.LP == 'SF') continue;

				var first:Int = symbol.FF == null ? 0 : symbol.FF;
				var last:Int = symbol.LF, duration:Int = frame.DU, start:Int = frame.I;
				var length:Int = last - first + 1;
				var left:Int = duration - length;
				if(length < 1 || left < 1) continue;
				frame.DU = length;
				var at:Int = start + length;
				while(left > 0)
				{
					var next:Dynamic = Reflect.copy(frame);
					Reflect.deleteField(next, 'N');
					var copy:Dynamic = Reflect.copy(symbol);
					var taken:Int = symbol.LP == 'PO' || left < length ? left : length;
					next.I = at;
					next.DU = taken;
					if(symbol.LP == 'PO') // stays on its last frame
					{
						copy.LP = 'SF';
						copy.FF = last;
					}
					next.E = [{SI: copy}];
					frames.push(next);
					at += taken;
					left -= taken;
				}
			}
			layer.FR = frames;
		}
	}

	/** Measured by ports/atlas_bounds.py, for mods whose engine puts the corner of those at the sprite's position. '#' is the whole atlas. **/
	public var bounds(default, set):Dynamic = null;
	var symbolOf:Map<String, String> = [];

	function set_bounds(value:Dynamic):Dynamic
	{
		bounds = value;
		var all:Array<Float> = Reflect.field(value, '#');
		if(all == null) return bounds = null;
		frameWidth = Math.round(all[2]);
		frameHeight = Math.round(all[3]);
		origin = FlxPoint.get();
		updateHitbox();
		return value;
	}

	function boundsNow():Array<Float>
	{
		var name:String = anim.curInstance.symbol.name;
		if(symbolOf.exists(name)) name = symbolOf.get(name);
		var now:Array<Float> = Reflect.field(bounds, name);
		return now != null ? now : Reflect.field(bounds, '#');
	}

	/** Adds an animation from a frame label or a symbol. Returns whether there is one by that name. **/
	public function addAnimation(name:String, source:String, indices:Array<Int>, fps:Float, loop:Bool):Bool
	{
		if(anim.symbolDictionary == null || anim.curSymbol == null) return false;
		var picked:Bool = indices != null && indices.length > 0;

		if(source == '') // frames of the whole atlas
		{
			anim.addBySymbolIndices('#$name', anim.stageInstance.symbol.name, indices, fps, loop);
			@:privateAccess anim.animsMap.set(name, anim.animsMap.get('#$name'));
			return true;
		}

		var exact:Bool = bounds != null && anim.symbolDictionary.exists(source);
		var label = exact ? null : anim.symbolDictionary.get(anim.stageInstance.symbol.name).getFrameLabel(source);
		if(label != null)
		{
			var all:Array<Int> = label.getFrameIndices();
			// Not under its own name, which could be that of a symbol inside the animation
			anim.addBySymbolIndices('#$name', anim.stageInstance.symbol.name, picked ? [for (i in indices) all[Std.int(Math.min(i, all.length - 1))]] : all, fps, loop);
			@:privateAccess anim.animsMap.set(name, anim.animsMap.get('#$name'));
		}
		else if(picked)
		{
			// Under another name than the symbol's own, which this would otherwise replace
			var id:String = bounds != null ? '#$name' : name;
			symbolOf.set(id, source);
			anim.addBySymbolIndices(id, source, indices, fps, loop);
			@:privateAccess if(id != name && anim.animsMap.exists(id)) anim.animsMap.set(name, anim.animsMap.get(id));
		}
		else anim.addBySymbol(name, exact ? source + String.fromCharCode(92) : source, fps, loop);
		@:privateAccess return anim.animsMap.exists(name);
	}

	override function draw()
	{
		if(anim.curInstance == null || anim.curSymbol == null) return;
		if(bounds == null)
		{
			super.draw();
			return;
		}

		var now:Array<Float> = boundsNow();
		var size:Array<Float> = [width, height];
		_matrix.identity();
		_matrix.translate(-now[0], -now[1]);
		if(flipX)
		{
			_matrix.scale(-1, 1);
			_matrix.translate(now[2], 0);
		}
		if(flipY)
		{
			_matrix.scale(1, -1);
			_matrix.translate(0, now[3]);
		}
		_flashRect.setEmpty();
		parseElement(anim.curInstance, _matrix, colorTransform, cameras, scrollFactor);

		width = size[0];
		height = size[1];
		frameWidth = Math.round(now[2]);
		frameHeight = Math.round(now[3]);
	}

	/** For scripts that change what's inside of symbols. **/
	public var library(get, never):Dynamic;
	@:access(flxanimate.animate)
	function get_library():Dynamic
		return {getSymbol: function(name:String):Dynamic {
			var symbol = anim.symbolDictionary.get(name);
			return symbol == null ? null : {timeline: {layers: [for (layer in symbol.timeline._layers)
				{forEachFrame: function(func:Dynamic->Void) for (frame in layer._keyframes) func({elements: frame._elements, add: frame.add})}]}};
		}};

	var drawnBy:PsychFlxAnimate = null;

	override function parseElement(instance:flxanimate.animate.FlxElement, m:flixel.math.FlxMatrix, colorFilter:openfl.geom.ColorTransform, ?filterInstance:{?instance:flxanimate.animate.FlxElement}, ?cameras:Array<FlxCamera>, ?scrollFactor:FlxPoint)
		if(Std.isOfType(instance, animate.internal.elements.FlxSpriteElement)) cast(instance, animate.internal.elements.FlxSpriteElement).drawIn(this, m, colorFilter, cameras);
		else super.parseElement(instance, m, colorFilter, filterInstance, cameras, scrollFactor);

	override function drawLimb(limb:flixel.graphics.frames.FlxFrame, _matrix:flixel.math.FlxMatrix, ?colorTransform:openfl.geom.ColorTransform, filterin:Bool = false, ?blendMode:openfl.display.BlendMode, ?scrollFactor:FlxPoint, cameras:Array<FlxCamera> = null)
		if(drawnBy != null) drawnBy.drawLimb(limb, _matrix, colorTransform, filterin, blendMode, scrollFactor, cameras);
		else super.drawLimb(limb, _matrix, colorTransform, filterin, blendMode == null && !filterin ? blend : blendMode, scrollFactor, cameras);

	// Some atlases have filters on nothing, which crashes. Those are drawn without their filters.
	@:access(openfl.display3D.Context3D)
	override function renderFilter(filterInstance:flxanimate.interfaces.IFilterable, filters:Array<openfl.filters.BitmapFilter>, renderer:flxanimate.display.FlxAnimateFilterRenderer, ?mask:FlxCamera)
	{
		try
		{
			super.renderFilter(filterInstance, filters, renderer, mask);
		}
		catch(e:haxe.Exception)
		{
			trace('Animate filter skipped: ' + e.message);
			anim.metadata.skipFilters = true;
			filterInstance._filterFrame = null;
			FlxG.stage.context3D.setRenderToBackBuffer();
		}
	}

	override function destroy()
	{
		try
		{
			super.destroy();
		}
		catch(e:haxe.Exception)
		{
			anim.curInstance = FlxDestroyUtil.destroy(anim.curInstance);
			anim.stageInstance = FlxDestroyUtil.destroy(anim.stageInstance);
			//anim.metadata = FlxDestroyUtil.destroy(anim.metadata);
			anim.metadata.destroy();
			anim.symbolDictionary = null;
		}
	}

	function _removeBOM(str:String) //Removes BOM byte order indicator
	{
		if (str.charCodeAt(0) == 0xFEFF) str = str.substr(1); //myData = myData.substr(2);
		return str;
	}

	public function pauseAnimation()
	{
		if(anim.curInstance == null || anim.curSymbol == null) return;
		anim.pause();
	}
	public function resumeAnimation()
	{
		if(anim.curInstance == null || anim.curSymbol == null) return;
		anim.play();
	}
}