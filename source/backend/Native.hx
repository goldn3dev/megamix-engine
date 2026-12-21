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
