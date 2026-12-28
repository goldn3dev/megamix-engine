package backend;

import haxe.Json;
import sys.FileSystem;
import sys.io.File;
import sys.thread.Deque;
import sys.thread.Thread;

/**
	How hard a chart is, 0 to 1, for Freeplay's meter. Mostly how fast the player's notes come in their busiest 2 seconds,
	then on average, then the scroll speed and the song's length. `assets/shared/data/megaDifficulty.txt` adds to a song's
	for what its notes don't show (mechanics). Charts are read on a thread, once: difficulty-cache.json keeps the results.
**/
class ChartRating
{
	static inline var CACHE:String = 'difficulty-cache.json';
	static var cache:Map<String, Float> = null; // path|size|modified => rating
	static var queued:Map<String, Bool> = [];
	static var jobs:Deque<Array<Dynamic>> = new Deque();
	static var results:Deque<Array<Dynamic>> = new Deque();
	static var started:Bool = false;
	static var unsaved:Bool = false;
	static var bumps:Map<String, Float> = null; // song id or mod/song => added rating

	/** The chart's rating, or null while it's still being read **/
	public static function get(path:String, codename:Bool):Null<Float>
	{
		load();
		var r:Array<Dynamic>;
		while((r = results.pop(false)) != null)
		{
			cache.set(r[0], r[1]);
			queued.remove(r[0]);
			unsaved = true;
		}
		var key:String = keyOf(path);
		if(key == null) return null;
		if(cache.exists(key)) return cache.get(key);
		if(!queued.exists(key))
		{
			queued.set(key, true);
			jobs.add([key, path, codename]);
			if(!started)
			{
				started = true;
				Thread.create(work);
			}
		}
		return null;
	}

	/** What megaDifficulty.txt adds for a song **/
	public static function bump(mod:String, song:String):Float
	{
		if(bumps == null)
		{
			bumps = [];
			var file:String = Paths.getSharedPath('data/megaDifficulty.txt');
			if(FileSystem.exists(file))
				for (line in File.getContent(file).split('\n'))
				{
					var parts:Array<String> = line.split('#')[0].split('=');
					if(parts.length == 2) bumps.set(parts[0].trim().toLowerCase(), Std.parseFloat(parts[1].trim()));
				}
		}
		song = Paths.formatToSongPath(song);
		var exact:Null<Float> = bumps.get('${mod.toLowerCase()}/$song');
		var any:Null<Float> = bumps.get(song);
		return exact != null ? exact : any != null ? any : 0;
	}

	public static function save()
	{
		keys.clear();
		if(!unsaved || cache == null || BotPlayer.on) return;
		unsaved = false;
		try File.saveContent(CACHE, Json.stringify([for (key => value in cache) {k: key, r: value}]))
		catch(e:Dynamic) trace('$CACHE: $e');
	}

	static function load()
	{
		if(cache != null) return;
		cache = [];
		try if(FileSystem.exists(CACHE)) for (entry in (Json.parse(File.getContent(CACHE)):Array<Dynamic>)) cache.set(entry.k, entry.r)
		catch(e:Dynamic) trace('$CACHE: $e');
	}

	static var keys:Map<String, String> = []; // path => key, until Freeplay closes: asking Windows for every chart every frame is slow

	static function keyOf(path:String):String
	{
		if(keys.exists(path)) return keys.get(path);
		try
		{
			var stat = FileSystem.stat(path);
			return keys[path] = '2|$path|${stat.size}|${stat.mtime.getTime()}'; // 2: the scale's version, so a changed scale rates again
		}
		catch(e:Dynamic) return null;
	}

	static function work()
	{
		while(true)
		{
			var job:Array<Dynamic> = jobs.pop(true);
			var rating:Float = 0;
			try rating = rate(job[1], job[2]) catch(e:Dynamic) trace('No difficulty rating for ${job[1]}: $e');
			results.add([job[0], rating]);
		}
	}

	static final HARMFUL:EReg = ~/hurt|mine|death|kill|poison|bomb|static|avoid|warning/i; // notes not to hit

	public static function rate(path:String, codename:Bool):Float
	{
		var times:Array<Float> = [];
		var speed:Float = 1;
		if(codename)
		{
			var chart:Dynamic = Json.parse(File.getContent(path));
			if(chart.scrollSpeed != null) speed = chart.scrollSpeed;
			var types:Array<String> = chart.noteTypes != null ? chart.noteTypes : [];
			for (line in (chart.strumLines:Array<Dynamic>))
				if(line.type == 1)
					for (note in (line.notes:Array<Dynamic>))
					{
						var type:Int = note.type != null ? note.type : 0;
						if(type == 0 || type > types.length || !HARMFUL.match(types[type - 1])) times.push(note.time);
					}
		}
		else
		{
			var song = Song.parseJSON(File.getContent(path), path);
			speed = song.speed;
			for (section in song.notes)
				for (note in section.sectionNotes)
					if(note[1] >= 0 && note[1] < 4 && !(note[3] is String && HARMFUL.match(note[3])))
						times.push(note[0]);
		}
		return score(times, speed);
	}

	static function score(times:Array<Float>, speed:Float):Float
	{
		if(times.length < 2) return 0;
		times.sort(Reflect.compare);
		var seconds:Float = Math.max(1, (times[times.length - 1] - times[0]) / 1000);
		var peak:Int = 0;
		var first:Int = 0;
		for (i in 0...times.length)
		{
			while(times[i] - times[first] > 2000) first++;
			if(i - first + 1 > peak) peak = i - first + 1;
		}
		function part(value:Float, easy:Float, hard:Float):Float return Math.max(0, Math.min(1, (value - easy) / (hard - easy)));
		// the ends, from every chart in the pack: base game songs near 0, Erect's Nightmare about the middle, the hardest Voiid and Matt songs at 1
		return 0.6 * part(peak / 2, 3, 22) + 0.3 * part(times.length / seconds, 1.5, 11) + 0.05 * part(speed, 1.5, 4) + 0.05 * part(seconds, 60, 360);
	}
}
