// The same for HScript: classes and settings by the names from before Psych Engine 0.7's packages
import ClientPrefs;
import Conductor;
import flixel.FlxG;

function onCreatePost()
{
	debugPrint((PlayState.instance == game && ClientPrefs.middleScroll == ClientPrefs.data.middleScroll ? 'PASS' : 'FAIL') + ' HScript classes of 0.6');
	debugPrint((Conductor.bpm == 120 ? 'PASS' : 'FAIL') + ' HScript Conductor');
	ClientPrefs.comboOffset = [1, 2, 3, 4];
}
