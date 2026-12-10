package backend;

/**
	Taps on the phone like Funkin's mobile version: note hits, and with "All" misses and menu buttons too.
	iOS's built-in taps (1519 light, 1520 stronger) need no extra framework: AudioToolbox is already linked for sound.
**/
#if ios
@:cppFileCode('#include <AudioToolbox/AudioToolbox.h>')
#end
class Haptics
{

	public static function noteHit()
		if (ClientPrefs.data.haptics != 'None') tap(1519);

	public static function miss()
		if (ClientPrefs.data.haptics == 'All') tap(1520);

	public static function menu()
		if (ClientPrefs.data.haptics == 'All') tap(1519);

	static function tap(id:Int)
	{
		#if ios
		untyped __cpp__('AudioServicesPlaySystemSound((SystemSoundID){0})', id);
		#end
	}
}
