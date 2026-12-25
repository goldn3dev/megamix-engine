package funkin.backend.system.macros;

#if macro
import haxe.macro.*;
import haxe.macro.Expr;

/**
 * Macros containing additional help functions to expand HScript capabilities.
 */
class Macros {
	public static function addAdditionalClasses() {
		for(inc in [
			// FLIXEL
			"flixel.util", "flixel.ui", "flixel.tweens", "flixel.tile", "flixel.text",
			"flixel.system", "flixel.sound", "flixel.path", "flixel.math", "flixel.input",
			"flixel.group", "flixel.graphics", "flixel.effects", "flixel.animation",
			// FLIXEL ADDONS
			"flixel.addons.api", "flixel.addons.display", "flixel.addons.effects", "flixel.addons.ui",
			"flixel.addons.plugin", "flixel.addons.text", "flixel.addons.tile", "flixel.addons.transition",
			"flixel.addons.util",
			// OTHER LIBRARIES & STUFF
			"openfl.utils",
			#if THREE_D_SUPPORT
			/*
				supposed to be deprecated but
				were keeping them in the source for now
				commenting them out here will make them
				not show up during compiling....
			*/
			// "away3d", "flx3d",
			#if foxlite
			"foxlite",
			"foxlite.animation", "foxlite.color", "foxlite.culling",
			"foxlite.extra", "foxlite.flixel", "foxlite.funkin",
			"foxlite.groups", "foxlite.instancing", "foxlite.lights",
			"foxlite.loaders", "foxlite.materials", "foxlite.math",
			"foxlite.mesh", "foxlite.polyfill", "foxlite.post",
			"foxlite.renderer", "foxlite.skin", "foxlite.sky",
			"foxlite.stencil", "foxlite.system", "foxlite.texture",
			#end
			#end
			#if VIDEO_CUTSCENES "hxvlc.flixel", "hxvlc.openfl", #end
			#if NAPE_ENABLED "nape", "flixel.addons.nape", #end
			#if IMGUI_ENABLED "lime.tools.imgui", #end
			// BASE HAXE
			"DateTools", "EReg", "Lambda", "StringBuf", "haxe.crypto", "haxe.display", "haxe.exceptions", "haxe.extern", "scripting", "animate"
		])
			Compiler.include(inc, ["flixel.system.macros", "flixel.system.debug"]);

		var isHl = Context.defined("hl");

		var compathx4 = [
			"sys.db.Sqlite",
			"sys.db.Mysql",
			"sys.db.Connection",
			"sys.db.ResultSet",
			"haxe.remoting.Proxy",
		];

		if(Context.defined("sys")) {
			for(inc in ["sys", "openfl.net", "funkin.backend.system.net"]) {
				if(!isHl) Compiler.include(inc, compathx4);
				else {

					// TODO: Hashlink
					//Compiler.include(inc, compathx4.concat(["sys.net.UdpSocket", "openfl.net.DatagramSocket"]); // fixes FATAL ERROR : Failed to load function std@socket_set_broadcast
				}
			}
		}

		Compiler.include("funkin", [#if !UPDATE_CHECKING 'funkin.backend.system.updating' #end]);
	}

	public static function initMacros() {
		if (Context.defined("hl")) {
			for (c in ["lime", "std", "Math", ""]) Compiler.addGlobalMetadata(c, "@:build(funkin.backend.system.macros.HashLinkFixer.build())");
		}

		final macroPath = 'funkin.backend.system.macros.Macros';
		Compiler.addMetadata('@:build($macroPath.buildLimeAssetLibrary())', 'lime.utils.AssetLibrary');
		Compiler.addMetadata('@:build($macroPath.buildLimeWindow())', 'lime.ui.Window');
		Compiler.addMetadata('@:build($macroPath.buildOpenflAssets())', 'openfl.utils.Assets');
		Compiler.addMetadata('@:build($macroPath.buildInput())', 'flixel.input.FlxInput');
		#if (mac && VIDEOS_ALLOWED) Compiler.addMetadata('@:build($macroPath.buildVideoTexture())', 'hxvlc.openfl.Texture'); #end
		#if mac // megamix: cameras draw into fullscreen's bars
		Compiler.addMetadata('@:build($macroPath.buildCamera())', 'flixel.FlxCamera');
		for (c in ['animate.internal.elements.AtlasInstance', 'modchart.backend.graphics.CtxRenderer']) Compiler.addMetadata('@:build($macroPath.buildCameraCulling())', c);
		#end

		//Adds Compat for #if hscript blocks when you have hscript improved
		if (Context.defined("hscript_improved") && !Context.defined("hscript")) {
			Compiler.define('hscript');
		}
	}

	public static function buildLimeAssetLibrary():Array<Field> {
		final fields:Array<Field> = Context.getBuildFields(), pos:Position = Context.currentPos();

		fields.push({name: 'tag', access: [APublic], pos: pos, kind: FVar(macro :funkin.backend.assets.AssetSource)});
		fields.push({name: 'isCompressed', access: [APublic], pos: pos, kind: FVar(macro :Bool, macro false)});

		return fields;
	}

	public static function buildLimeWindow():Array<Field> {
		final fields:Array<Field> = Context.getBuildFields(), pos:Position = Context.currentPos();
		if (!Context.defined("DARK_MODE_WINDOW")) return fields;

		for (f in fields) switch (f.kind) {
			case FFun(func): switch (f.name) {
				case "new": switch (func.expr.expr) {
					case EBlock(exprs): exprs.push(macro funkin.backend.utils.NativeAPI.setDarkMode(title, true));
					default:
				}
			}
			default:
		}

		return fields;
	}

	public static function buildOpenflAssets():Array<Field> {
		final fields:Array<Field> = Context.getBuildFields(), pos:Position = Context.currentPos();
		for (f in fields) switch (f.name) {
			case "allowHardwareTextures": fields.remove(f);
			default:
		}

		fields.push({name: 'allowHardwareTextures', access: [APublic, AStatic], pos: pos, kind: FProp("get", "set", macro :Bool)});
		fields.push({name: '__allowHardwareTextures', access: [APrivate, AStatic], pos: pos, kind: FVar(macro :Null<Bool>)});

		fields.push({name: "get_allowHardwareTextures", access: [APublic, AStatic, AInline], pos: pos, kind: FFun({ret: macro :Bool, args: [], expr: macro {
			return __allowHardwareTextures != null ? __allowHardwareTextures : flixel.FlxG.codename && !funkin.backend.system.Main.forceGPUOnlyBitmapsOff && (funkin.options.Options.gpuOnlyBitmaps #if mac || #if SMOKE_TEST Sys.getEnv('SMOKE_GPU') != '0' #else true #end #end); // MegaMix: on Mac too, whatever the saved option (its default there was off, which kept every image in memory twice)
		}})});
		fields.push({name: "set_allowHardwareTextures", access: [APublic, AStatic, AInline], pos: pos, kind: FFun({ret: macro :Bool, args: [{name: "value", type: macro :Bool}], expr: macro {
			__allowHardwareTextures = value;
			return get_allowHardwareTextures();
		}})});

		return fields;
	}

	/**
	 * MegaMix, Mac only: video frames go to the graphics card through a pixel buffer. Apple's OpenGL rearranges the pixels of a direct
	 * upload on the main thread, up to 8 ms for a 1080p frame; from a buffer the GPU does it.
	 */
	// megamix: what a camera counts as in view reaches into the bars (Native.barHeight)
	static function tallerView(e:Expr):Expr {
		return switch (e.expr) {
			case EConst(CIdent('viewMarginTop')): macro (viewMarginTop - __barView());
			case EConst(CIdent('viewMarginBottom')): macro (viewMarginBottom + __barView());
			case EConst(CIdent('viewHeight')): macro (viewHeight + 2 * __barView());
			case EField(cam, 'viewMarginTop'): macro ($cam.viewMarginTop - $cam.__barView());
			case EField(cam, 'viewMarginBottom'): macro ($cam.viewMarginBottom + $cam.__barView());
			case EField(cam, 'viewHeight'): macro ($cam.viewHeight + 2 * $cam.__barView());
			case EBinop(OpMult, {expr: EConst(CIdent('height'))}, {expr: EConst(CIdent('initialZoom'))}): // how tall the picture is cut, and the size filters' shaders get
				macro (height * initialZoom + 2 * __bar() / flixel.FlxG.scaleMode.scale.y);
			default: ExprTools.map(e, tallerView);
		}
	}

	public static function buildCameraCulling():Array<Field> {
		final fields:Array<Field> = Context.getBuildFields();
		for (f in fields) switch (f.kind) {
			case FFun(func) if (func.expr != null): func.expr = tallerView(func.expr);
			default:
		}
		return fields;
	}

	public static function buildCamera():Array<Field> {
		final fields:Array<Field> = Context.getBuildFields();
		final taller:Array<String> = ['render', 'update', 'updateScrollRect', 'fill', 'drawTriangles', 'containsPoint', 'containsRect', 'getViewMarginRect'];
		for (f in fields) switch (f.kind) {
			case FFun(func):
				final body:Expr = func.expr;
				if (taller.contains(f.name)) func.expr = tallerView(body);
				else if (f.name == 'updateInternalSpritePositions') func.expr = macro { $body; if (canvas != null) canvas.y += __bar(); };
				else if (f.name == 'drawPixels') func.expr = macro { if (frame != null) __coverBars(frame.frame.width, frame.frame.height, matrix); $body; };
			default:
		}

		return fields.concat((macro class {
			// Screen pixels; none for a camera that is only a part of the screen
			@:noCompletion public function __bar():Float
				return width * initialZoom < flixel.FlxG.width - 1 || height * initialZoom < flixel.FlxG.height - 1 ? 0 : backend.Native.barHeight();
			// The same in what the camera shows, zoom included
			@:noCompletion public function __barView():Float {
				final bar:Float = __bar();
				return bar > 0 ? bar / totalScaleY : 0;
			}
			// Pictures as wide as the screen that end at the game's edge (menu backgrounds, fades, cinematic bars) go on to the screen's
			@:noCompletion function __coverBars(w:Float, h:Float, matrix:flixel.math.FlxMatrix):Void {
				final bar:Float = __barView();
				if (bar <= 0 || matrix.b != 0 || matrix.c != 0) return;
				final fullW:Float = Math.abs(matrix.a) * w, fullH:Float = Math.abs(matrix.d) * h;
				if (fullH < viewHeight / 30) return; // a line, like a time bar; menus' text bars are 26 of 720
				final left:Float = matrix.tx + (matrix.a < 0 ? -fullW : 0), top:Float = matrix.ty + (matrix.d < 0 ? -fullH : 0), bottom:Float = top + fullH;
				if (left > viewMarginLeft + 1 || left + fullW < viewMarginRight - 1 || bottom <= viewMarginTop || top >= viewMarginBottom) return;
				final newTop:Float = top <= viewMarginTop + 1 ? Math.min(top, viewMarginTop - bar) : top;
				final newBottom:Float = bottom >= viewMarginBottom - 1 ? Math.max(bottom, viewMarginBottom + bar) : bottom;
				final scale:Float = (newBottom - newTop) / fullH;
				if (scale == 1) return;
				matrix.ty = newTop + (matrix.ty - top) * scale;
				matrix.d *= scale;
			}
		}).fields);
	}

	// megamix: a key let go before the game saw it pressed (a tap during one long frame) lost the press: the release waits a frame
	public static function buildInput():Array<Field> {
		final fields:Array<Field> = Context.getBuildFields();
		for (f in fields) switch (f.kind) {
			case FFun(func):
				final body:Expr = func.expr;
				switch (f.name) {
					case "press": func.expr = macro {
						if (__released) { // tapped again already
							__released = false;
							last = JUST_RELEASED;
							current = JUST_PRESSED;
							return;
						}
						$body;
					};
					case "release": func.expr = macro {
						if (current == JUST_PRESSED && last != JUST_PRESSED) {
							__released = true;
							return;
						}
						$body;
					};
					case "update": func.expr = macro {
						$body;
						if (__released && current == PRESSED) {
							__released = false;
							last = current = JUST_RELEASED;
						}
					};
					case "reset": func.expr = macro {
						__released = false;
						$body;
					};
					default:
				}
			default:
		}
		fields.push({name: "__released", access: [APrivate], pos: Context.currentPos(), kind: FVar(macro :Bool, macro false)});
		return fields;
	}

	public static function buildVideoTexture():Array<Field> {
		final fields:Array<Field> = Context.getBuildFields(), pos:Position = Context.currentPos();
		for (f in fields) if (f.name == "uploadFromTypedArray") switch (f.kind) {
			case FFun(func):
				final direct:Expr = func.expr;
				func.expr = macro {
					if (#if SMOKE_TEST Sys.getEnv('SMOKE_PBO') == '0' || #end data.length != __frameSize) {
						$direct;
						return;
					}
					if (__pixelBuffer == null) __pixelBuffer = lime.graphics.opengl.GL.createBuffer();
					__context.__bindGLTexture2D(__textureID);
					lime.graphics.opengl.GL.bindBuffer(lime.graphics.opengl.GL.PIXEL_UNPACK_BUFFER, __pixelBuffer);
					lime.graphics.opengl.GL.bufferData(lime.graphics.opengl.GL.PIXEL_UNPACK_BUFFER, __frameSize, data, lime.graphics.opengl.GL.STREAM_DRAW);
					@:nullSafety(Off) {
						lime.graphics.opengl.GL.texSubImage2D(__textureTarget, 0, 0, 0, __width, __height, __format, lime.graphics.opengl.GL.UNSIGNED_BYTE, null); // null: from the start of the buffer
						lime.graphics.opengl.GL.bindBuffer(lime.graphics.opengl.GL.PIXEL_UNPACK_BUFFER, null);
						__context.__bindGLTexture2D(null);
					}
				};
			default:
		}

		fields.push({name: "__pixelBuffer", access: [APrivate], pos: pos, kind: FVar(macro :Null<lime.graphics.opengl.GLBuffer>)});
		fields.push({name: "dispose", access: [APublic, AOverride], pos: pos, kind: FFun({ret: macro :Void, args: [], expr: macro {
			if (__pixelBuffer != null) lime.graphics.opengl.GL.deleteBuffer(__pixelBuffer);
			__pixelBuffer = null;
			super.dispose();
		}})});

		return fields;
	}
}
#end