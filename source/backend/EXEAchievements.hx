package backend;

/** The achievements of Vs Sonic.exe, which aren't in this game; its scripts only need there to be something they can tell. **/
class EXEAchievements
{
	public static function unlock(id:String) {}
	public static function save() {}
	public static function checkSongCompletion(song:String, misses:Int, rating:Float) {}
	public static function achieveGameOver(song:String) {}
	public static function isUnlocked(id:String):Bool return true;
	public static function get(id:String):Dynamic return null;
}
