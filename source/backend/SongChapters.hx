package backend;

import flixel.util.FlxStringUtil;

typedef SongChapter = {time:Float, name:String};
typedef SongChapterEvent = {time:Float, name:String, value1:String, value2:String};

/**
	Where a song's parts begin, going by its chart: new characters and stages, tempo changes, breaks, and events that only happen a few times.
	Songs whose charts don't tell have none, unless data/songChapters.json has them.
**/
class SongChapters
{
	public static inline var CREDIT:String = 'These chapters in Psych and Codename mods were not made by me,\nthey are from the mod developers';
	static inline var LEAD:Float = 1500; // it's skipped to a bit before they begin

	static final BIG = ~/stage|background|\bbg\b|scene|phase|\bact\b|transform|summon|video|transition/i;
	static final SMALL = ~/zoom|shake|bop|hey|subtitle|lyric|speed|fade|property|anim|icon|target|cam|hud|flash|note|strum|title|intro|idle|chain|credit|song$|bars?$|vignette|alpha|scroll|effect|cover|tween|bpm|signature|riser|set |show/i;

	public static function label(chapter:SongChapter):String
		return FlxStringUtil.formatTime(Math.max(0, chapter.time) / 1000) + ' ' + chapter.name;

	/** For the Psych song that's playing **/
	public static function psych():Array<SongChapter>
		return try readPsych() catch(e) []; // charts can have anything in them

	static function readPsych():Array<SongChapter>
	{
		var song = states.PlayState.SONG;
		var known:Dynamic = haxe.Json.parse(Paths.getTextFromFile('data/songChapters.json', true));
		var mod:Dynamic = Reflect.field(known, Mods.currentModDirectory);
		var list:Array<Array<Dynamic>> = mod == null ? null : Reflect.field(mod, Paths.formatToSongPath(song.song));
		if(list != null) return [for (entry in list) {time: entry[0] * 1000, name: entry[1]}];

		var notes:Array<Array<Float>> = [];
		for (section in song.notes)
			for (note in section.sectionNotes)
				notes.push([note[0], note[0] + (note[2] is Float ? note[2] : 0)]);
		return find(notes, [for (event in states.PlayState.instance.allEvents) {time: event.strumTime, name: event.event, value1: Std.string(event.value1), value2: Std.string(event.value2)}],
			song.bpm, [for (change in Conductor.bpmChangeMap) {time: change.songTime, bpm: change.bpm}]);
	}

	#if CODENAME_ALLOWED
	/** For the Codename song that's playing **/
	public static function codename():Array<SongChapter>
		return try readCodename() catch(e) [];

	static function readCodename():Array<SongChapter>
	{
		var song = funkin.game.PlayState.SONG;
		if(song.bookmarks != null && song.bookmarks.length > 1)
			return [for (mark in song.bookmarks) {time: mark.time, name: mark.name}];

		var notes:Array<Array<Float>> = [];
		for (line in song.strumLines)
			for (note in line.notes)
				notes.push([note.time, note.time + note.sLen]);
		var events:Array<SongChapterEvent> = [];
		for (event in song.events)
		{
			var values:Array<String> = event.params == null ? [] : [for (param in event.params) Std.string(param)];
			if(event.name == 'HScript Call') events.push({time: event.time, name: values[0], value1: '', value2: ''});
			else events.push({time: event.time, name: event.name, value1: values[0], value2: values[1]});
		}
		return find(notes, events, song.meta.bpm, [for (change in funkin.backend.system.Conductor.bpmChangeMap) {time: change.songTime, bpm: change.bpm}]);
	}
	#end

	// The notes are [when it starts, when it ends]. What happens around one time counts together
	static function find(notes:Array<Array<Float>>, events:Array<SongChapterEvent>, bpm:Float, changes:Array<{time:Float, bpm:Float}>):Array<SongChapter>
	{
		var found:Array<{time:Float, weight:Float, name:String}> = [];
		function add(time:Float, weight:Float, name:String) found.push({time: time, weight: weight, name: name});

		notes.sort((a, b) -> Reflect.compare(a[0], b[0]));
		var end:Float = 0;
		for (note in notes)
		{
			if(end > 0 && note[0] - end >= 4000) add(note[0], 3, 'After the Break');
			end = Math.max(end, note[1]);
		}
		for (change in changes)
		{
			var ratio:Float = change.bpm / bpm;
			if(ratio != 1) add(change.time, Math.abs(ratio - 1) > 0.08 ? 3 : 1, ratio > 1 ? 'Faster' : 'Slower');
			bpm = change.bpm;
		}

		function key(event:SongChapterEvent):String return event.name.startsWith('Triggers') ? event.name + event.value1 : event.name;
		var times:Map<String, Int> = [];
		for (event in events) times.set(key(event), (times.exists(key(event)) ? times.get(key(event)) : 0) + 1);
		for (event in events)
		{
			var often:Int = times.get(key(event));
			if(event.name == 'Change Character') add(event.time, 3, characterName(event.value2));
			else if(event.name.startsWith('Triggers')) { if(often < 3) add(event.time, 3, null); }
			else if(often <= 12 && BIG.match(event.name)) add(event.time, 3, event.name.length > 12 ? null : pretty(event.name));
			else if(often <= 12 && event.name.trim().length > 0 && !SMALL.match(event.name)) add(event.time, 1.5, null);
		}

		found.sort((a, b) -> Reflect.compare(a.time, b.time));
		var parts:Array<{time:Float, weight:Float, names:Array<String>}> = [];
		for (thing in found)
		{
			if(thing.time < 10000 || thing.time > end - 3000) continue;
			var part = parts[parts.length - 1];
			if(part == null || thing.time - part.time >= 4000) parts.push(part = {time: thing.time, weight: 0, names: []});
			part.weight += thing.weight;
			if(thing.name != null) part.names.push(thing.name);
		}

		// the ones with the most going on, not too close to each other
		parts = parts.filter(part -> part.weight >= 3);
		parts.sort((a, b) -> Reflect.compare(b.weight, a.weight));
		var kept:Array<{time:Float, weight:Float, names:Array<String>}> = [];
		for (part in parts)
			if(!Lambda.exists(kept, other -> Math.abs(other.time - part.time) < Math.max(12000, end / 14))) kept.push(part);
		kept.sort((a, b) -> Reflect.compare(a.time, b.time));

		return [for (i => part in kept)
		{
			// a character's name says more than the rest
			var name:String = Lambda.find(part.names, name -> !['After the Break', 'Faster', 'Slower'].contains(name));
			if(name == null) name = part.names.length > 0 ? part.names[0] : 'Part ${i + 2}';
			{time: Math.max(0, part.time - LEAD), name: name};
		}];
	}

	static function characterName(id:String):String // BF's are named after what he's wearing, which says little
		return id == null || ~/^(bf|gf|boyfriend|girlfriend)/i.match(id) || id.length > 16 ? null : pretty(id);

	static function pretty(id:String):String
	{
		var words:String = ~/([a-z])([A-Z0-9])/g.replace(~/[-_. ]+/g.replace(id, ' '), '$1 $2').trim();
		return [for (word in words.split(' ')) word.charAt(0).toUpperCase() + word.substr(1)].join(' ');
	}
}
