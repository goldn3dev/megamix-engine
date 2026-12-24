package backend;

import lime.app.Application;
import lime.system.Display;
import lime.system.System;

import flixel.util.FlxColor;

#if (cpp && windows)
@:buildXml('
<target id="haxe">
	<lib name="dwmapi.lib" if="windows"/>
	<lib name="gdi32.lib" if="windows"/>
</target>
')
@:cppFileCode('
#include <windows.h>
#include <dwmapi.h>
#include <winuser.h>
#include <wingdi.h>

#define attributeDarkMode 20
#define attributeDarkModeFallback 19

#define attributeCaptionColor 34
#define attributeTextColor 35
#define attributeBorderColor 36

struct HandleData {
	DWORD pid = 0;
	HWND handle = 0;
};

LRESULT ownIcon = 0; // what resetIcon set, or none
BOOL CALLBACK findByPID(HWND handle, LPARAM lParam) {
	DWORD targetPID = ((HandleData*)lParam)->pid;
	DWORD curPID = 0;

	GetWindowThreadProcessId(handle, &curPID);
	if (targetPID != curPID || GetWindow(handle, GW_OWNER) != (HWND)0 || !IsWindowVisible(handle)
		|| (GetWindowLongPtrW(handle, GWL_STYLE) & WS_CAPTION) != WS_CAPTION) { // other things make windows too, but the game has the one with a title bar
		return TRUE;
	}

	((HandleData*)lParam)->handle = handle;
	return FALSE;
}

HWND curHandle = 0;
void getHandle() {
	if (curHandle == (HWND)0) {
		HandleData data;
		data.pid = GetCurrentProcessId();
		EnumWindows(findByPID, (LPARAM)&data);
		curHandle = data.handle;
	}
}

WNDPROC windowProc = 0;
bool sizeLocked = false;
LRESULT CALLBACK stayLayered(HWND handle, UINT message, WPARAM wParam, LPARAM lParam) {
	LRESULT result = CallWindowProcW(windowProc, handle, message, wParam, lParam);
	if (message == WM_STYLECHANGING && (int)wParam == GWL_EXSTYLE && !(((STYLESTRUCT*)lParam)->styleNew & WS_EX_LAYERED)) {
		((STYLESTRUCT*)lParam)->styleNew |= WS_EX_LAYERED;
		SetLayeredWindowAttributes(handle, 0, 255, LWA_ALPHA);
	}
	if (message == WM_STYLECHANGING && (int)wParam == GWL_STYLE && sizeLocked) ((STYLESTRUCT*)lParam)->styleNew &= ~WS_MAXIMIZEBOX;
	return result;
}
')
#end
#if (cpp && mac)
@:buildXml('
<target id="haxe">
	<lib name="-lobjc"/>
</target>
')
@:cppFileCode('
#include <objc/runtime.h>
#include <objc/message.h>

// Fullscreen of the whole screen, beside the notch too: macOS\'s own kind (a Space) always stays below it. SDL reads this when it starts,
// before any of the game\'s code
#include <stdlib.h>
__attribute__((constructor)) static void macWholeScreen() { setenv("SDL_VIDEO_MAC_FULLSCREEN_SPACES", "0", 1); }

// Lets the desktop show through where the game draws nothing: the windows, the view layers and the OpenGL surface stop being opaque.
// SDL paints its view layer black again (updateLayer) after moves and resizes when the window was not made transparent, so while
// see-through this runs every frame (full = false skips the window settings, which stay)
#include <CoreGraphics/CoreGraphics.h>
typedef void* (*SendObject)(void*, SEL);
typedef unsigned long (*SendLong)(void*, SEL);
typedef void* (*SendIndex)(void*, SEL, unsigned long);
typedef void (*SendBool)(void*, SEL, signed char);
typedef signed char (*GetBool)(void*, SEL);
typedef void (*SendPointer)(void*, SEL, void*);
typedef void (*SendValues)(void*, SEL, const int*, long);
typedef void (*GetValues)(void*, SEL, int*, long);
static void* macSend(void* to, const char* name) { return to ? ((SendObject)objc_msgSend)(to, sel_registerName(name)) : 0; }
static void macSeeThrough(bool on, bool full) {
	void* app = macSend((void*)objc_getClass("NSApplication"), "sharedApplication");
	if (!app) return;
	void* nsColor = macSend((void*)objc_getClass("NSColor"), on ? "clearColor" : "blackColor");
	CGColorRef layerColor = CGColorGetConstantColor(on ? kCGColorClear : kCGColorBlack);
	void* windows = macSend(app, "windows");
	unsigned long count = windows ? ((SendLong)objc_msgSend)(windows, sel_registerName("count")) : 0;
	for (unsigned long i = 0; i < count; i++) {
		void* window = ((SendIndex)objc_msgSend)(windows, sel_registerName("objectAtIndex:"), i);
		if (!window) continue;
		if (full) {
			((SendBool)objc_msgSend)(window, sel_registerName("setOpaque:"), on ? 0 : 1);
			((SendPointer)objc_msgSend)(window, sel_registerName("setBackgroundColor:"), nsColor);
			((SendBool)objc_msgSend)(window, sel_registerName("setHasShadow:"), on ? 0 : 1);
		}
		void* layer = macSend(macSend(window, "contentView"), "layer");
		if (layer) {
			((SendPointer)objc_msgSend)(layer, sel_registerName("setBackgroundColor:"), (void*)layerColor);
			((SendBool)objc_msgSend)(layer, sel_registerName("setOpaque:"), on ? 0 : 1);
		}
	}
	void* context = macSend((void*)objc_getClass("NSOpenGLContext"), "currentContext");
	int opaque = on ? 0 : 1;
	if (context) ((SendValues)objc_msgSend)(context, sel_registerName("setValues:forParameter:"), &opaque, 236); // NSOpenGLContextParameterSurfaceOpacity
}
// Without Spaces the green button only makes the window bigger: it reports to the game instead. Whether it was pressed since the last call
static bool macGreen = false;
static void macGreenPress(void*, SEL, void*) { macGreen = true; }
static bool macGreenPressed() {
	static void* target = 0;
	if (!target) {
		Class type = objc_allocateClassPair((Class)objc_getClass("NSObject"), "MegaMixGreenButton", 0);
		class_addMethod(type, sel_registerName("press:"), (IMP)macGreenPress, "v@:@");
		objc_registerClassPair(type);
		target = macSend((void*)type, "new");
	}
	void* windows = macSend(macSend((void*)objc_getClass("NSApplication"), "sharedApplication"), "windows");
	unsigned long count = windows ? ((SendLong)objc_msgSend)(windows, sel_registerName("count")) : 0;
	for (unsigned long i = 0; i < count; i++) {
		void* window = ((SendIndex)objc_msgSend)(windows, sel_registerName("objectAtIndex:"), i);
		void* button = window ? ((SendIndex)objc_msgSend)(window, sel_registerName("standardWindowButton:"), 2) : 0; // NSWindowZoomButton
		if (!button || macSend(button, "target") == target) continue; // a new button after each fullscreen
		((SendPointer)objc_msgSend)(button, sel_registerName("setTarget:"), target);
		((SendPointer)objc_msgSend)(button, sel_registerName("setAction:"), (void*)sel_registerName("press:"));
	}
	bool pressed = macGreen;
	macGreen = false;
	return pressed;
}
// For the test log: what macOS is told about the first window
static const char* macSeeThroughState() {
	static char text[128];
	void* windows = macSend(macSend((void*)objc_getClass("NSApplication"), "sharedApplication"), "windows");
	void* window = windows && ((SendLong)objc_msgSend)(windows, sel_registerName("count")) ? ((SendIndex)objc_msgSend)(windows, sel_registerName("objectAtIndex:"), 0) : 0;
	void* layer = macSend(macSend(window, "contentView"), "layer");
	void* context = macSend((void*)objc_getClass("NSOpenGLContext"), "currentContext");
	int surface = -1;
	if (context) ((GetValues)objc_msgSend)(context, sel_registerName("getValues:forParameter:"), &surface, 236);
	CGColorRef color = layer ? (CGColorRef)macSend(layer, "backgroundColor") : 0;
	snprintf(text, sizeof(text), "window-opaque %d layer %s layer-alpha %.2f surface-opaque %d",
		window ? (int)((GetBool)objc_msgSend)(window, sel_registerName("isOpaque")) : -1, layer ? "yes" : "no",
		color ? CGColorGetAlpha(color) : -1.0, surface);
	return text;
}
')
#end
class Native
{
	public static function __init__():Void
	{
		registerDPIAware();
	}

	public static function registerDPIAware():Void
	{
		#if (cpp && windows)
		// DPI Scaling fix for windows 
		// this shouldn't be needed for other systems
		// Credit to YoshiCrafter29 for finding this function
		untyped __cpp__('
			SetProcessDPIAware();	
			#ifdef DPI_AWARENESS_CONTEXT
			SetProcessDpiAwarenessContext(
				#ifdef DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2
				DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2
				#else
				DPI_AWARENESS_CONTEXT_SYSTEM_AWARE
				#endif
			);
			#endif
		');
		#end
	}

	/**
		Newer NVIDIA drivers decide at the first frame whether a window can ever be see-through, long before a mod's script makes it so
		(SetLayeredWindowAttributes). The window then has to stay a layered one, as without that it freezes once it's resized.
	**/
	public static function allowSeeThrough():Void
	{
		#if (cpp && windows)
		untyped __cpp__('
			getHandle();
			if (curHandle != (HWND)0) {
				SetWindowLongPtrW(curHandle, GWL_EXSTYLE, GetWindowLongPtrW(curHandle, GWL_EXSTYLE) | WS_EX_LAYERED);
				SetLayeredWindowAttributes(curHandle, 0, 255, LWA_ALPHA);
				windowProc = (WNDPROC)SetWindowLongPtrW(curHandle, GWLP_WNDPROC, (LONG_PTR)stayLayered);
			}
		');
		#end
	}

	public static var sizeLocked(default, null):Bool = false;
	/** Whether the player can't maximise the window, or make it fullscreen with Alt+Enter (Main). The game and scripts still can. **/
	#if SMOKE_TEST static final SMOKE_FILL:Bool = Sys.getEnv('SMOKE_FILL') != null; #end // a hidden run can't be fullscreen
	/**
		Screen pixels above (and as many below) the 16:9 game that the cameras draw into too, as MacBook screens are taller than that:
		more of the stage instead of black bars. The game itself keeps its size and place, so scripts notice nothing.
		At most a tenth of the game's height: stages aren't made for more. The cameras' part is Macros.buildCamera.
	**/
	public static function barHeight():Float
	{
		#if mac
		if (ClientPrefs.data.macAspectRatio == 'Full (Fill)' && (FlxG.fullscreen #if SMOKE_TEST || SMOKE_FILL #end)) return Math.max(0, Math.min(FlxG.scaleMode.offset.y, FlxG.scaleMode.gameSize.y * 0.1));
		#end
		return 0;
	}

	/**
		A Windows colour key on Mac (SetLayeredWindowAttributes with LWA_COLORKEY, as Vs Rewrite's Trinity uses): pixels of this colour show
		the desktop. null ends it. Applied once a frame by macUpdate, as scripts may turn it on and off again within one frame.
	**/
	public static var colorKey(default, null):Null<Int> = null;
	public static function setColorKey(color:Null<Int>):Void
		colorKey = color;

	#if (cpp && mac)
	static var keyShown:Null<Int> = null;
	static var keyFilter:openfl.filters.ShaderFilter = null;
	static var stageColor:Null<Int> = null;
	#end
	/** Every frame on Mac: the green button, and the colour key **/
	public static function macUpdate():Void
	{
		#if (cpp && mac)
		if (untyped __cpp__('macGreenPressed()') && !sizeLocked) FlxG.fullscreen = true;
		if (FlxG.state != null && !(FlxG.state is states.PlayState) #if CODENAME_ALLOWED && !(FlxG.state is funkin.game.PlayState) #end) colorKey = null; // a song's, never the menus'
		if (colorKey != null && colorKey == keyShown) untyped __cpp__('macSeeThrough(true, false)');
		if (colorKey == keyShown) return;
		var filters:Array<openfl.filters.BitmapFilter> = FlxG.game.filters != null ? FlxG.game.filters : [];
		if (keyFilter != null) filters.remove(keyFilter);
		if (colorKey == null)
		{
			FlxG.stage.color = stageColor;
			keyFilter = null;
		}
		else
		{
			if (keyShown == null) stageColor = FlxG.stage.color;
			FlxG.stage.color = null; // cleared to nothing, so what the key removes shows through
			var shader = new ColorKeyShader();
			shader.key.value = [((colorKey >> 16) & 0xFF) / 255, ((colorKey >> 8) & 0xFF) / 255, (colorKey & 0xFF) / 255];
			filters.push(keyFilter = new openfl.filters.ShaderFilter(shader));
		}
		FlxG.game.filters = filters;
		if ((colorKey == null) != (keyShown == null)) untyped __cpp__('macSeeThrough({0}, true)', colorKey != null);
		keyShown = colorKey;
		#end
	}

	public static function lockSize(lock:Bool):Void
	{
		if (sizeLocked == lock) return;
		sizeLocked = lock;

		#if (cpp && windows)
		untyped __cpp__('
			::sizeLocked = {0};
			getHandle();
			if (curHandle != (HWND)0) {
				LONG_PTR style = GetWindowLongPtrW(curHandle, GWL_STYLE);
				if ({0}) style &= ~WS_MAXIMIZEBOX;
				else if (style & WS_THICKFRAME) style |= WS_MAXIMIZEBOX;
				SetWindowLongPtrW(curHandle, GWL_STYLE, style);
			}
		', lock);
		#end
	}

	/** Back to the program's own icon, if a mod's script changed it **/
	public static function resetIcon():Void
	{
		#if (cpp && windows)
		untyped __cpp__('getHandle()');
		var changed:Bool = untyped __cpp__('(SendMessageW(curHandle, WM_GETICON, ICON_BIG, 0) != ownIcon || SendMessageW(curHandle, WM_GETICON, ICON_SMALL, 0) != ownIcon)');
		if(!changed) return;
		Application.current.window.setIcon(new WindowIcon()); // having no icon again isn't enough: the taskbar keeps the last one, and SDL brings it back after fullscreen
		untyped __cpp__('ownIcon = SendMessageW(curHandle, WM_GETICON, ICON_BIG, 0)');
		#elseif (linux || mac)
		if(ownImage == null) ownImage = lime.graphics.Image.fromFile('icon.png'); // what Main set at the start: there's no asking the Dock what it shows now
		if(ownImage != null) Application.current.window.setIcon(ownImage);
		#end
	}
	#if (linux || mac) static var ownImage:lime.graphics.Image; #end

	#if SMOKE_TEST
	public static function describeWindow():String
	{
		#if (cpp && mac) return (colorKey != null ? ' color-key ' + StringTools.hex(colorKey, 6) + ' ' + (untyped __cpp__('::String(macSeeThroughState())') : String) : '') + (FlxG.fullscreen ? ' fullscreen' : ''); #end
		#if !(cpp && windows) return ''; #else
		untyped __cpp__('getHandle()');
		var maximize:Bool = untyped __cpp__('(GetWindowLongPtrW(curHandle, GWL_STYLE) & WS_MAXIMIZEBOX) != 0');
		var icon:Bool = untyped __cpp__('SendMessageW(curHandle, WM_GETICON, ICON_BIG, 0) != ownIcon');
		var own:Bool = untyped __cpp__('GetClassLongPtrW(curHandle, GCLP_HICON) != 0');
		return (maximize ? '' : ' no-maximize') + (icon ? ' mod-icon' : '') + (own ? '' : ' NO OWN ICON');
		#end
	}
	#end

	private static var fixedScaling:Bool = false;
	public static function fixScaling():Void
	{
		if (fixedScaling) return;
		fixedScaling = true;

		#if (cpp && windows)
		final display:Null<Display> = System.getDisplay(0);
		if (display != null)
		{
			final dpiScale:Float = display.dpi / 96;
			@:privateAccess Application.current.window.width = Std.int(Main.game.width * dpiScale);
			@:privateAccess Application.current.window.height = Std.int(Main.game.height * dpiScale);

			Application.current.window.x = Std.int((Application.current.window.display.bounds.width - Application.current.window.width) / 2);
			Application.current.window.y = Std.int((Application.current.window.display.bounds.height - Application.current.window.height) / 2);
		}

		untyped __cpp__('
			getHandle();
			if (curHandle != (HWND)0) {
				HDC curHDC = GetDC(curHandle);
				RECT curRect;
				GetClientRect(curHandle, &curRect);
				FillRect(curHDC, &curRect, (HBRUSH)GetStockObject(BLACK_BRUSH));
				ReleaseDC(curHandle, curHDC);
			}
		');
		#end
	}
}

#if (cpp && windows)
@:image('art/icons/icon64.png') private class WindowIcon extends lime.graphics.Image {}
#end

#if (cpp && mac)
class ColorKeyShader extends flixel.system.FlxAssets.FlxShader
{
	@:glFragmentSource('
		#pragma header
		uniform vec3 key;
		void main()
		{
			vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
			vec3 straight = color.a > 0.0 ? color.rgb / color.a : color.rgb;
			gl_FragColor = all(lessThan(abs(straight - key), vec3(1.5 / 255.0))) ? vec4(0.0) : color;
		}
	')
	public function new()
	{
		super();
	}
}
#end
