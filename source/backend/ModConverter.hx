package backend;

import haxe.Json;
import haxe.io.Path;
import backend.ModInstaller.readJson;
import backend.ModInstaller.isDir;
import backend.ModInstaller.list;
import backend.ModInstaller.subfolders;
import backend.ModInstaller.addItem;

typedef PortNote = {time:Float, lane:Int, length:Float, type:String};
typedef PortBpm = {time:Float, bpm:Float};
typedef PortFocus = {time:Float, char:String};
typedef PortSize = {w:Float, h:Float};

typedef PortChart = {
	song:String, bpm:Float, speed:Float, player:String, opponent:String, gf:String, stage:String,
	notes:Array<PortNote>, bpms:Array<PortBpm>, focus:Array<PortFocus>, events:Array<Dynamic>, voices:Bool
};

/**
 * Rewrites the charts, characters and stages of other engines' mods as Psych Engine files.
 * Scripted effects (HScript, modcharts) are engine specific and don't carry over.
 * Runs on the installer's background thread: nothing in here may touch Flixel.
**/
class ModConverter
{
	// ---- Codename Engine ----

	public static function codename(src:String, out:String, log:String->Void)
	{
		for (folder in ['images', 'fonts', 'sounds', 'music', 'shaders', 'videos'])
			if(isDir('$src/$folder')) addItem('$src/$folder', '$out/$folder');
		for (icon in subfolders('$src/images/icons')) // newer versions keep icons as icons/name/icon.png
			tryAdd('$src/images/icons/$icon/icon.png', '$out/images/icons/$icon.png');

		var players:Array<String> = [];
		var gfStages:Array<String> = [];
		var weekSongs:Array<Dynamic> = [];
		var diffNames:Array<String> = [];
		for (song in subfolders('$src/songs'))
		{
			var id:String = Paths.formatToSongPath(song);
			var audio:String = '$src/songs/$song/song';
			var meta:Dynamic = or(readJson('$src/songs/$song/meta.json'), {});
			var extra:Dynamic = or(readJson('$src/songs/$song/events.json'), {});
			var opponent:String = null;
			for (file in list('$src/songs/$song/charts'))
			{
				if(!file.endsWith('.json')) continue;
				var diff:String = Path.withoutExtension(file).toLowerCase();
				var json:Dynamic = readJson('$src/songs/$song/charts/$file');
				var lines:Array<Dynamic> = (json != null) ? json.strumLines : null;
				if(lines == null)
				{
					if(json != null && (json.song != null || json.notes != null)) // an old-format chart, which Psych reads as it is
					{
						save('$out/data/$id/$id${diffSuffix(diff)}.json', json);
						if(!diffNames.contains(diff)) diffNames.push(diff);
						if(opponent == null) opponent = 'face';
					}
					continue;
				}

				var chart:PortChart = {song: song, bpm: or(meta.bpm, 100), speed: or(json.scrollSpeed, 2), player: null, opponent: null, gf: null, stage: or(json.stage, 'stage'),
					notes: [], bpms: [], focus: [], events: [], voices: meta.needsVoices != false};
				var slots:Array<String> = [];
				var voices:Map<String, String> = [];
				var types:Array<String> = or(json.noteTypes, []);
				for (i => line in lines)
				{
					var slot:String = line.type == 1 ? 'bf' : (line.type == 0 && line.position != 'girlfriend') ? 'dad' : 'gf';
					slots.push(slot);

					var char:String = (line.characters != null) ? line.characters[0] : null;
					switch(slot)
					{
						case 'bf': if(chart.player == null) chart.player = char;
						case 'dad': if(chart.opponent == null) chart.opponent = char;
						default: if(chart.gf == null) chart.gf = char;
					}
					if(line.vocalsSuffix != null && line.vocalsSuffix != '' && !voices.exists(slot)) voices.set(slot, line.vocalsSuffix);

					var lineNotes:Array<Dynamic> = or(line.notes, []);
					for (note in lineNotes)
					{
						var lane:Int = note.id;
						var typeNum:Int = or(note.type, 0);
						if(lane > 3) continue; // extra keys
						var type:String = (typeNum > 0) ? noteType(types[typeNum - 1]) : '';
						if(type == '' && slots.indexOf(slot) != i) type = 'cnLine$i'; // a later line for the same slot sings with its own characters
						if(slot == 'gf' && type == '') type = 'GF Sing';
						chart.notes.push({time: note.time, lane: lane + (slot == 'bf' ? 0 : 4), length: or(note.sLen, 0), type: type});
					}
				}
				if(chart.gf != null) gfStages.push(chart.stage);
				if(chart.player != null) players.push(chart.player);
				opponent = chart.opponent != null ? chart.opponent : 'face';

				var events:Array<Dynamic> = (or(json.events, []):Array<Dynamic>).concat(or(extra.events, []));
				events.sort((a, b) -> Reflect.compare((a.time:Float), (b.time:Float)));
				for (event in events)
				{
					var p:Array<Dynamic> = or(event.params, []);
					var time:Float = event.time;
					var slot:String = Std.isOfType(p[0], Int) ? slots[(p[0]:Int)] : null;
					switch('' + event.name)
					{
						case 'Camera Movement': if(slot != null) chart.focus.push({time: time, char: slot});
						case 'BPM Change': chart.bpms.push({time: time, bpm: p[0]});
						case 'Change Character':
							if(slot != null && Std.isOfType(p[1], String)) addEvent(chart, time, 'Change Character', slot, p[1]);
							if(slot == 'bf' && !players.contains(p[1])) players.push(p[1]); // swapped-in players need the flipped camx too
						case 'Play Animation': if(slot != null) addEvent(chart, time, 'Play Animation', p[1], slot);
						case 'Add Camera Zoom':
							var hud:Bool = (p[1] == 'camHUD');
							addEvent(chart, time, 'Add Camera Zoom', hud ? 0 : p[0], hud ? p[0] : 0);
						case 'Scroll Speed Change':
							if(!Std.isOfType(p[1], Float)) continue;
							var speed:Float = p[1];
							var steps:Float = or(p[2], 4);
							addEvent(chart, time, 'Change Scroll Speed', p[5] == true ? speed : speed / chart.speed, p[0] == true ? steps * 15 / bpmAt(chart, time) : 0);
					}
				}

				for (slot => target in ['bf' => 'Player', 'dad' => 'Opponent'])
					if(voices.exists(slot)) tryAdd('$audio/Voices${voices.get(slot)}.ogg', '$out/songs/$id/Voices-$target.ogg');

				saveChart('$out/data/$id/$id${diffSuffix(diff)}.json', chart);
				save('$out/codename/songs/$id/events${diffSuffix(diff)}.json', {name: song, events: events, lines: [for (i => line in lines) {slot: slots[i], characters: line.characters, type: line.type, position: line.position, strumPos: line.strumPos, strumLinePos: line.strumLinePos, strumScale: line.strumScale, visible: line.visible}]});
				if(!diffNames.contains(diff)) diffNames.push(diff);
			}
			if(opponent == null) continue;
			copyScripts('$src/songs/$song/scripts', '$out/codename/songs/$id');

			tryAdd('$audio/Voices.ogg', '$out/songs/$id/Voices.ogg');
			if(!tryAdd('$audio/Inst.ogg', '$out/songs/$id/Inst.ogg')) // some songs only have one Inst per difficulty
				for (file in list(audio))
					if(file.startsWith('Inst') && file.endsWith('.ogg')) addItem('$audio/$file', '$out/songs/$id/Inst.ogg');
			weekSongs.push([song, or(meta.icon, opponent), parseColor(meta.color)]);
		}
		if(weekSongs.length < 1) throw new haxe.Exception('no readable Codename charts');

		eachFile('$src/data/characters', '.xml', log, 'character', name -> codenameCharacter('$src/data/characters/$name.xml', name, players.contains(name), out));
		eachFile('$src/data/stages', '.xml', log, 'stage', name -> codenameStage('$src/data/stages/$name.xml', name, !gfStages.contains(name), out));
		copyScripts('$src/songs', '$out/codename/songs');
		copyScripts('$src/data', '$out/codename/data');
		for (folder in ['stages', 'events', 'notes', 'scripts']) copyScripts('$src/data/$folder', '$out/codename/data/$folder');
		saveWeek(out, weekSongs, diffNames);
	}

	// For psychlua.CodenameScripts
	static function copyScripts(from:String, to:String)
		for (file in list(from))
			if(file.endsWith('.hx') || file.endsWith('.xml')) saveText('$to/$file', File.getContent('$from/$file'));

	static function codenameCharacter(path:String, name:String, isPlayer:Bool, out:String)
	{
		var xml:Xml = Xml.parse(File.getContent(path)).firstElement();
		var image:String = 'characters/' + or(xml.get('sprite'), name);
		// A character split over several sheets is a folder of them
		if(!FileSystem.exists('$out/images/$image.png'))
		{
			var sheets:Array<String> = [for (file in list('$out/images/$image')) if(file.endsWith('.png') && FileSystem.exists('$out/images/$image/' + Path.withExtension(file, 'xml'))) '$image/' + Path.withoutExtension(file)];
			if(sheets.length > 0) image = sheets.join(',');
		}
		var scale:Float = num(xml.get('scale'), 1);
		var size:PortSize = frameSize('$out/images/' + image.split(',')[0]);

		var anims:Array<Dynamic> = [];
		for (anim in xml.elementsNamed('anim'))
			anims.push(makeAnim(anim.get('name'), anim.get('anim'), num(anim.get('fps'), 24), anim.get('loop') == 'true', indices(anim.get('indices')),
				num(anim.get('x'), 0) * scale, num(anim.get('y'), 0) * scale, scale, size));

		var camX:Float = num(xml.get('camx'), 0);
		saveCharacter(out, name, image, anims, scale, num(xml.get('holdTime'), 4), or(xml.get('icon'), name), [num(xml.get('x'), 0), num(xml.get('y'), 0)],
			[isPlayer ? -camX : camX, num(xml.get('camy'), 0)], xml.get('flipX') == 'true', xml.get('antialiasing') == 'false', parseColor(xml.get('color')));
	}

	static function codenameStage(path:String, name:String, hideGf:Bool, out:String)
	{
		var xml:Xml = Xml.parse(File.getContent(path)).firstElement();
		var stage:Dynamic = newStage(num(xml.get('zoom'), 0.9), hideGf);
		var objects:Array<Dynamic> = stage.objects;
		var lua:Array<String> = [];
		var folder:String = or(xml.get('folder'), '');
		if(folder.length > 0 && !folder.endsWith('/')) folder += '/';

		for (node in stageNodes(xml))
		{
			var type:String = node.nodeName.toLowerCase();
			var x:Float = num(node.get('x'), 0);
			var y:Float = num(node.get('y'), 0);
			var scroll:Float = num(node.get('scroll'), 1);
			var scrolls:Array<Float> = [num(node.get('scrollx'), scroll), num(node.get('scrolly'), scroll)];
			var scale:Float = num(node.get('scale'), 1);

			var slot:String = switch(type)
			{
				case 'player' | 'boyfriend' | 'bf': 'boyfriend';
				case 'opponent' | 'dad': 'dad';
				case 'girlfriend' | 'gf': 'gf';
				default: null;
			}
			if(slot != null)
			{
				var field:String = slot == 'dad' ? 'opponent' : slot == 'gf' ? 'girlfriend' : slot;
				var pos:Array<Float> = Reflect.field(stage, field);
				Reflect.setField(stage, field, [num(node.get('x'), pos[0]), num(node.get('y'), pos[1])]);
				Reflect.setField(stage, 'camera_$field', [num(node.get('camxoffset'), 0), num(node.get('camyoffset'), 0)]);
				objects.push({type: slot});

				if(scale != 1)
					for (axis in ['x', 'y']) lua.push('setProperty("$slot.scale.$axis", getProperty("$slot.scale.$axis") * $scale)');
				if(scrolls[0] != 1 || scrolls[1] != 1) lua.push('setScrollFactor("$slot", ${scrolls[0]}, ${scrolls[1]})');
				continue;
			}

			var spr:Dynamic = null;
			switch(type)
			{
				case 'sprite' | 'spr' | 'sparrow':
					var image:String = folder + node.get('sprite');
					if(!FileSystem.exists('$out/images/$image.png')) continue;

					var scales:Array<Float> = [num(node.get('scalex'), scale), num(node.get('scaley'), scale)];
					var size:PortSize = frameSize('$out/images/$image');
					if(node.get('updateHitbox') != 'true') // scaled around its center there, from its corner here
					{
						x -= (scales[0] - 1) * size.w / 2;
						y -= (scales[1] - 1) * size.h / 2;
					}
					spr = newSprite(node.get('name'), image, x, y, scales, scrolls);
					spr.alpha = num(node.get('alpha'), 1);
					spr.angle = num(node.get('angle'), 0);
					spr.antialiasing = node.get('antialiasing') != 'false';
					spr.flipX = node.get('flipX') == 'true';
					if(isAtlas('$out/images/$image'))
					{
						var loops:Bool = node.get('type') != 'none';
						var anims:Array<Dynamic> = [for (anim in node.elementsNamed('anim')) makeAnim(anim.get('name'), anim.get('anim'), num(anim.get('fps'), 24), loops,
							indices(anim.get('indices')), num(anim.get('x'), 0), num(anim.get('y'), 0))];
						if(anims.length < 1) anims.push(makeAnim('idle', '', 24, true, [], 0, 0));
						animate(spr, anims);
					}
				case 'solid' | 'box':
					spr = newSquare(node.get('name'), x, y, num(node.get('width'), 100), num(node.get('height'), 100), or(node.get('color'), '000000'));
					spr.scroll = scrolls;
					spr.alpha = num(node.get('alpha'), 1);
			}
			if(spr == null) continue;

			objects.push(spr);
			spr.name = uniqueName(spr.name, objects);
			if(node.get('visible') == 'false') lua.push('setProperty("${spr.name}.visible", false)');
			for (prop in node.elementsNamed('property'))
			{
				var key:String = or(prop.get('name'), '');
				var value:String = or(prop.get('value'), '');
				// Only plain names and plain values: this text ends up inside a script
				if(key != 'zoomFactor' && ~/^[A-Za-z.]+$/.match(key) && ~/^(true|false|-?[0-9]*\.?[0-9]+)$/.match(value))
					lua.push('setProperty("${spr.name}.$key", $value)');
			}
		}
		saveStage(out, name, stage);
		if(lua.length > 0) saveText('$out/stages/$name.lua', 'function onCreatePost()\n\t' + lua.join('\n\t') + '\nend\n');
	}

	static function stageNodes(parent:Xml):Array<Xml>
	{
		var nodes:Array<Xml> = [];
		for (node in parent.elements())
		{
			if(node.nodeName == 'high-memory') nodes = nodes.concat(stageNodes(node));
			else nodes.push(node);
		}
		return nodes;
	}

	// ---- Base game (V-Slice) ----

	// How far the base game's stage positions (a character's feet) are from Psych's (its corner), so both games' own characters still line up
	static final FEET_OFFSET:Map<String, Array<Float>> = ['bf' => [219.5, 785], 'dad' => [235, 785], 'gf' => [351.5, 657]];
	static final STAGE_FIELDS:Map<String, String> = ['bf' => 'boyfriend', 'dad' => 'opponent', 'gf' => 'girlfriend'];

	public static function vslice(src:String, out:String, log:String->Void)
	{
		addSharedFolders(src, out, []);

		var slots:Map<String, String> = [];
		var weekSongs:Array<Dynamic> = [];
		var diffNames:Array<String> = [];
		for (song in subfolders('$src/data/songs'))
		{
			for (file in list('$src/data/songs/$song'))
			{
				if(!file.startsWith('$song-metadata') || !file.endsWith('.json')) continue;
				var variation:String = file.substring('$song-metadata'.length, file.length - 5); // "" or "-erect"
				var meta:Dynamic = readJson('$src/data/songs/$song/$file');
				var json:Dynamic = readJson('$src/data/songs/$song/$song-chart$variation.json');
				if(meta == null || json == null || json.notes == null || meta.playData == null) continue;

				var name:String = (song + variation).replace('-', ' ');
				var id:String = Paths.formatToSongPath(name);
				var audio:String = '$src/songs/$song';
				var chars:Dynamic = or(meta.playData.characters, {});
				var player:String = or(chars.player, 'bf');
				var opponent:String = or(chars.opponent, 'dad');
				slots.set(player, 'bf');
				slots.set(opponent, 'dad');
				if(chars.girlfriend != null) slots.set(chars.girlfriend, 'gf');

				var changes:Array<Dynamic> = or(meta.timeChanges, []);
				var bpms:Array<PortBpm> = [for (change in changes) {time: change.t, bpm: change.bpm}];
				if(bpms.length < 1) bpms.push({time: 0, bpm: 100});

				var focus:Array<PortFocus> = [];
				var events:Array<Dynamic> = or(json.events, []);
				for (event in events)
				{
					if(event.e != 'FocusCamera' || event.v == null) continue;
					var char:Null<Int> = Std.parseInt('' + (Std.isOfType(event.v, Int) || Std.isOfType(event.v, String) ? event.v : event.v.char));
					focus.push({time: event.t, char: char == 0 ? 'bf' : char == 2 ? 'gf' : 'dad'});
				}
				focus.sort((a, b) -> Reflect.compare(a.time, b.time));

				var speeds:Dynamic = or(json.scrollSpeed, {});
				for (diff in Reflect.fields(json.notes))
				{
					var chart:PortChart = {song: name, bpm: bpms[0].bpm, speed: or(Reflect.field(speeds, diff), or(Reflect.field(speeds, 'default'), 1)), player: player, opponent: opponent,
						gf: chars.girlfriend, stage: vsliceStageName(meta.playData.stage), notes: [], bpms: bpms.slice(1), focus: focus, events: [], voices: true};

					var notes:Array<Dynamic> = Reflect.field(json.notes, diff);
					for (note in notes)
						if((note.d:Int) < 8) chart.notes.push({time: note.t, lane: note.d, length: or(note.l, 0), type: noteType(note.k)});

					for (event in events)
					{
						if(event.v == null) continue;
						switch('' + event.e)
						{
							case 'PlayAnimation':
								addEvent(chart, event.t, 'Play Animation', event.v.anim, switch('' + event.v.target)
								{
									case 'bf' | 'boyfriend' | 'player': 'bf';
									case 'gf' | 'girlfriend': 'gf';
									default: 'dad';
								});
							case 'ZoomCamera':
								if(event.v.zoom == null) continue;
								var steps:Float = event.v.ease == 'INSTANT' ? 0 : or(event.v.duration, 4);
								addEvent(chart, event.t, 'Mega Pack Zoom', (event.v.mode == 'stage' ? 'x' : '') + event.v.zoom, steps * 15 / bpmAt(chart, event.t));
						}
					}
					saveChart('$out/data/$id/$id${diffSuffix(diff)}.json', chart);
					if(!diffNames.contains(diff.toLowerCase())) diffNames.push(diff.toLowerCase());
				}

				tryAdd('$audio/Inst$variation.ogg', '$out/songs/$id/Inst.ogg');
				if(!tryAdd('$audio/Voices$variation.ogg', '$out/songs/$id/Voices.ogg'))
				{
					vsliceVoices(audio, variation, player, chars.playerVocals, '$out/songs/$id/Voices-Player.ogg');
					vsliceVoices(audio, variation, opponent, chars.opponentVocals, '$out/songs/$id/Voices-Opponent.ogg');
				}
				weekSongs.push([name, opponent, [146, 113, 253]]);
			}
		}
		if(weekSongs.length < 1) throw new haxe.Exception('no readable base game charts');

		eachFile('$src/data/characters', '.json', log, 'character', name -> vsliceCharacter('$src/data/characters/$name.json', name, or(slots.get(name), 'dad'), out));
		eachFile('$src/data/stages', '.json', log, 'stage', name -> vsliceStage('$src/data/stages/$name.json', vsliceStageName(name), out));
		useCharacterIcons(out, weekSongs);
		saveWeek(out, weekSongs, diffNames);
	}

	static function vsliceVoices(dir:String, variation:String, char:String, listed:Array<String>, target:String)
	{
		var names:Array<String> = (listed != null) ? listed.copy() : [];
		var parts:Array<String> = char.split('-'); // the base game also tries shorter ids: bf-dark, then bf
		while(parts.length > 0)
		{
			names.push(parts.join('-'));
			parts.pop();
		}
		for (name in names)
			if(tryAdd('$dir/Voices-$name$variation.ogg', target)) return;
	}

	static function vsliceCharacter(path:String, name:String, slot:String, out:String)
	{
		var json:Dynamic = readJson(path);
		if(json == null || json.assetPath == null) throw new haxe.Exception('unreadable file');

		var main:String = stripLibrary(json.assetPath);
		var images:Array<String> = [main];
		var listed:Array<Dynamic> = or(json.animations, []);
		for (anim in listed)
			if(anim.assetPath != null && !images.contains(stripLibrary(anim.assetPath))) images.push(stripLibrary(anim.assetPath));
		// Mods may use the art of the game they are for
		var game:String = Path.normalize(Path.directory(path) + '/../../../../assets');
		for (image in images) for (ext in ['png', 'xml']) for (folder in ['shared/images', 'images'])
			if(FileSystem.exists('$game/$folder/$image.$ext')) ModInstaller.addItem('$game/$folder/$image.$ext', '$out/images/$image.$ext');
		var scale:Float = or(json.scale, json.isPixel == true ? 6 : 1);
		var size:PortSize = frameSize('$out/images/$main');

		var anims:Array<Dynamic> = [];
		var idle:PortSize = null;
		var sourceAnims:Array<Dynamic> = or(json.animations, []);
		for (anim in sourceAnims)
		{
			var offsets:Array<Float> = or(anim.offsets, [0, 0]);
			anims.push(makeAnim(anim.name, anim.prefix, or(anim.frameRate, 24), anim.looped == true, or(anim.frameIndices, []), offsets[0] * scale, offsets[1] * scale, scale, size));
			if(idle == null && (anim.name == 'idle' || anim.name == 'danceLeft')) idle = frameSize('$out/images/$main', anim.prefix);
		}
		if(idle == null) idle = size;

		var offsets:Array<Float> = or(json.offsets, [0, 0]);
		var cam:Array<Float> = or(json.cameraOffsets, [0, 0]);
		var icon:String = (json.healthIcon != null) ? or(json.healthIcon.id, name) : name;
		var pos:Array<Float> = feetPosition(slot, idle, scale);
		saveCharacter(out, name, images.join(','), anims, scale, or(json.singTime, 8) / 2, icon, [pos[0] + offsets[0], pos[1] + offsets[1]],
			[slot == 'bf' ? -cam[0] : cam[0], cam[1]], json.flipX == true, json.isPixel == true, [146, 113, 253]);
	}

	// Where a character's corner goes so its feet land on the stage position. Atlas folders don't say how big they are, so those get Psych's usual spot
	static function feetPosition(slot:String, size:PortSize, scale:Float):Array<Float>
	{
		var shift:Array<Float> = FEET_OFFSET.get(slot);
		return size.w > 0 ? [shift[0] - size.w * scale / 2, shift[1] - size.h * scale] : [0, 350];
	}

	static function vsliceStage(path:String, name:String, out:String)
	{
		var json:Dynamic = readJson(path);
		if(json == null) throw new haxe.Exception('unreadable file');

		var stage:Dynamic = newStage(or(json.cameraZoom, 1), false);
		var layers:Array<{z:Float, obj:Dynamic}> = [];
		var props:Array<Dynamic> = or(json.props, []);
		for (prop in props)
		{
			var pos:Array<Float> = or(prop.position, [0, 0]);
			var scale:Array<Float> = pair(prop.scale);
			var image:String = or(prop.assetPath, '');
			var spr:Dynamic;
			if(image.startsWith('#')) spr = newSquare(prop.name, pos[0], pos[1], scale[0], scale[1], image);
			else
			{
				image = stripLibrary(image);
				if(!FileSystem.exists('$out/images/$image.png')) continue;
				spr = newSprite(prop.name, image, pos[0], pos[1], scale, [1, 1]);

				var anims:Array<Dynamic> = or(prop.animations, []);
				if(anims.length > 0 && isAtlas('$out/images/$image'))
				{
					animate(spr, [for (anim in anims) makeAnim(anim.name, anim.prefix, or(anim.frameRate, 24), true, or(anim.frameIndices, []), pair(anim.offsets, 0)[0], pair(anim.offsets, 0)[1])]);
					if(prop.startingAnimation != null) spr.firstAnimation = prop.startingAnimation;
				}
			}
			spr.scroll = pair(prop.scroll);
			spr.alpha = or(prop.alpha, 1);
			spr.antialiasing = prop.isPixel != true;
			layers.push({z: or(prop.zIndex, 0), obj: spr});
		}

		final defaultCam:Map<String, Array<Float>> = ['bf' => [-100, -100], 'dad' => [150, -100], 'gf' => [0, 0]];
		for (i => slot in ['gf', 'dad', 'bf'])
		{
			var char:Dynamic = or(Reflect.field(or(json.characters, {}), slot), {});
			var shift:Array<Float> = FEET_OFFSET.get(slot);
			var def:Array<Float> = defaultCam.get(slot);
			var pos:Array<Float> = char.position;
			var cam:Array<Float> = char.cameraOffsets;
			if(pos != null) Reflect.setField(stage, STAGE_FIELDS.get(slot), [pos[0] - shift[0], pos[1] - shift[1]]);
			if(cam != null) Reflect.setField(stage, 'camera_' + STAGE_FIELDS.get(slot), [cam[0] - def[0], cam[1] - def[1]]);
			layers.push({z: or(char.zIndex, 100 + i * 100), obj: {type: slot == 'bf' ? 'boyfriend' : slot}});
		}

		for (i => layer in layers) layer.z += i * 0.0001; // Array.sort isn't stable
		layers.sort((a, b) -> Reflect.compare(a.z, b.z));
		stage.objects = [for (layer in layers) layer.obj];
		saveStage(out, name, stage);
	}

	static function vsliceStageName(name:String):String
	{
		return switch(name)
		{
			case null | 'mainStage': 'stage';
			case 'spookyMansion': 'spooky';
			case 'phillyTrain': 'philly';
			case 'limoRide': 'limo';
			case 'mallXmas': 'mall';
			case 'tankmanBattlefield': 'tank';
			default: name;
		}
	}

	static function stripLibrary(path:String):String
		return path.substr(path.indexOf(':') + 1);

	// ---- Leather Engine ----

	public static function leather(src:String, out:String, log:String->Void)
	{
		addSharedFolders(src, out, ['stages']);
		if(isDir('$src/stages/images')) addItem('$src/stages/images', '$out/images/stages');

		var slots:Map<String, String> = [];
		var weekSongs:Array<Dynamic> = [];
		var diffNames:Array<String> = [];
		for (song in subfolders('$src/data/song data'))
		{
			var id:String = Paths.formatToSongPath(song);
			var opponent:String = null;
			for (file in list('$src/data/song data/$song'))
			{
				if(!file.endsWith('.json') || !file.toLowerCase().startsWith(song.toLowerCase())) continue;
				var json:Dynamic = readJson('$src/data/song data/$song/$file');
				if(json != null && json.song != null && !Std.isOfType(json.song, String)) json = json.song;
				if(json == null || json.notes == null || or(json.keyCount, 4) != 4 || or(json.playerKeyCount, 4) != 4) continue;

				json.song = song;
				json.gfVersion = or(json.gf, json.gfVersion);
				json.events = []; // Leather's own events
				if((or(json.bpm, 0):Float) <= 0) json.bpm = 100;
				var sections:Array<Dynamic> = json.notes;
				for (sec in sections)
				{
					var steps:Float = or(sec.lengthInSteps, 16);
					if(sec.sectionBeats == null) sec.sectionBeats = steps / 4;
					if((or(sec.bpm, 0):Float) <= 0) sec.changeBPM = false;
					var notes:Array<Dynamic> = or(sec.sectionNotes, []);
					for (data in notes)
					{
						var note:Array<Dynamic> = data;
						if(note.length > 3) note[3] = Std.isOfType(note[4], String) ? noteType(note[4]) : '';
					}
				}
				if(json.player1 != null) slots.set(json.player1, 'bf');
				if(json.player2 != null) slots.set(json.player2, 'dad');
				if(json.gfVersion != null) slots.set(json.gfVersion, 'gf');
				opponent = or(json.player2, 'face');

				var diff:String = file.substring(song.length, file.length - 5).replace('-', '').toLowerCase();
				if(diff.length < 1) diff = 'normal';
				save('$out/data/$id/$id${diffSuffix(diff)}.json', {song: json});
				if(!diffNames.contains(diff)) diffNames.push(diff);
			}
			if(opponent == null) continue;

			tryAdd('$src/songs/$song/Inst.ogg', '$out/songs/$id/Inst.ogg');
			tryAdd('$src/songs/$song/Voices.ogg', '$out/songs/$id/Voices.ogg');
			weekSongs.push([song, opponent, [146, 113, 253]]);
		}
		if(weekSongs.length < 1) throw new haxe.Exception('no readable Leather charts');

		for (char in subfolders('$src/data/character data'))
		{
			try leatherCharacter('$src/data/character data', char, or(slots.get(char), 'dad'), out)
			catch(e:haxe.Exception) log('  character $char skipped: ${e.message}');
		}
		eachFile('$src/data/stage data', '.json', log, 'stage', name -> leatherStage('$src/data/stage data/$name.json', name, out));
		useCharacterIcons(out, weekSongs);
		saveWeek(out, weekSongs, diffNames);
	}

	static function leatherCharacter(root:String, name:String, slot:String, out:String)
	{
		var json:Dynamic = readJson('$root/$name/config.json');
		var icon:String = (json != null) ? or(json.healthIcon, name) : name;
		var source:String = name;
		if(json != null && json.characters != null) // several characters drawn as one: only the first fits in Psych
		{
			source = json.characters[0].name;
			json = readJson('$root/$source/config.json');
		}
		if(json == null || json.imagePath == null) throw new haxe.Exception('unreadable file');

		var offsets:Map<String, Array<Float>> = [];
		if(FileSystem.exists('$root/$source/offsets.txt'))
			for (line in File.getContent('$root/$source/offsets.txt').split('\n'))
			{
				var parts:Array<String> = line.trim().split(' ');
				if(parts.length > 2) offsets.set(parts[0], [num(parts[1], 0), num(parts[2], 0)]);
			}

		var image:String = 'characters/' + json.imagePath;
		var scale:Float = or(json.graphicSize, or(json.graphicsSize, 1));
		var size:PortSize = frameSize('$out/images/$image');
		var idle:PortSize = null;
		var anims:Array<Dynamic> = [];
		var sourceAnims:Array<Dynamic> = or(json.animations, []);
		for (anim in sourceAnims)
		{
			var off:Array<Float> = offsets.exists(anim.name) ? offsets.get(anim.name) : [0, 0];
			anims.push(makeAnim(anim.name, anim.animation_name, or(anim.fps, 24), anim.looped == true, or(anim.indices, []), off[0], off[1], scale, size));
			if(idle == null && (anim.name == 'idle' || anim.name == 'danceLeft')) idle = frameSize('$out/images/$image', anim.animation_name);
		}
		if(idle == null) idle = size;

		var offset:Array<Float> = or(json.positionOffset, [0, 0]);
		var cam:Array<Float> = or(json.cameraOffset, [0, 0]);
		var pos:Array<Float> = feetPosition(slot, idle, scale);
		saveCharacter(out, name, image, anims, scale, 4, icon, [pos[0] + offset[0], pos[1] + offset[1]], [slot == 'bf' ? -cam[0] : cam[0], cam[1]],
			json.defaultFlipX == true, false, or(json.barColor, [146, 113, 253]));
	}

	static function leatherStage(path:String, name:String, out:String)
	{
		var json:Dynamic = readJson(path);
		if(json == null) throw new haxe.Exception('unreadable file');

		var stage:Dynamic = newStage(or(json.camera_Zoom, 0.9), false);
		var objects:Array<Dynamic> = stage.objects;
		var layers:Array<Dynamic> = or(json.objects, []);
		for (layer in layers)
		{
			var image:String = 'stages/$name/' + layer.file_Name;
			if(!FileSystem.exists('$out/images/$image.png')) continue;
			var pos:Array<Float> = or(layer.position, [0, 0]);
			var spr:Dynamic = newSprite(layer.object_Name, image, pos[0], pos[1], pair(layer.scale), pair(layer.scroll_Factor));
			spr.alpha = or(layer.alpha, 1);
			spr.antialiasing = layer.antialiased != false;
			var anims:Array<Dynamic> = or(layer.animations, []);
			if(layer.is_Animated == true && isAtlas('$out/images/$image'))
				animate(spr, [for (anim in anims) makeAnim(anim.name, anim.animation_name, or(anim.fps, 24), true, [], 0, 0)]);
			objects.push(spr);
		}

		var positions:Array<Array<Float>> = or(json.character_Positions, []);
		var cams:Array<Array<Float>> = or(json.camera_Offsets, []);
		for (i => slot in ['bf', 'dad', 'gf'])
		{
			var shift:Array<Float> = FEET_OFFSET.get(slot);
			if(positions[i] != null) Reflect.setField(stage, STAGE_FIELDS.get(slot), [positions[i][0] - shift[0], positions[i][1] - shift[1]]);
			if(cams[i] != null) Reflect.setField(stage, 'camera_' + STAGE_FIELDS.get(slot), cams[i]);
		}
		saveStage(out, name, stage);
	}

	// ---- writing Psych files ----

	static function saveChart(path:String, chart:PortChart)
	{
		var bpm:Float = chart.bpm > 0 ? chart.bpm : 100;

		// Charts with several strumlines often repeat the same note on two of them
		var seen:Map<String, Bool> = [];
		var notes:Array<PortNote> = [];
		var last:Float = 0;
		for (note in chart.notes)
		{
			var key:String = Math.round(note.time / 5) + '/' + note.lane;
			if(seen.exists(key)) continue;
			seen.set(key, true);
			notes.push(note);
			last = Math.max(last, note.time + note.length);
		}
		notes.sort((a, b) -> Reflect.compare(a.time, b.time));

		var sections:Array<Dynamic> = [];
		var starts:Array<Float> = [];
		var time:Float = 0;
		var bpms:Array<PortBpm> = chart.bpms.filter(b -> b.bpm > 0);
		bpms.sort((a, b) -> Reflect.compare(a.time, b.time));
		do
		{
			var changed:Bool = false;
			while(bpms.length > 0 && bpms[0].time <= time + 1)
			{
				bpm = bpms.shift().bpm;
				changed = true;
			}

			// A section ends early when the tempo or the camera changes in the middle of it
			var step:Float = 15000 / bpm;
			var steps:Int = 16;
			if(bpms.length > 0) steps = Std.int(Math.max(1, Math.min(steps, Math.round((bpms[0].time - time) / step))));
			var who:String = 'dad';
			for (focus in chart.focus)
			{
				var at:Int = Math.round((focus.time - time) / step);
				if(at > 0)
				{
					steps = Std.int(Math.min(steps, at));
					break;
				}
				who = focus.char;
			}

			var sec:Dynamic = {sectionNotes: [], sectionBeats: steps / 4, mustHitSection: who == 'bf'};
			if(who == 'gf') sec.gfSection = true;
			if(changed)
			{
				sec.changeBPM = true;
				sec.bpm = bpm;
			}
			sections.push(sec);
			starts.push(time);
			time += steps * step;
		}
		while(time <= last);

		var cur:Int = 0;
		for (note in notes)
		{
			while(cur + 1 < starts.length && starts[cur + 1] <= note.time) cur++;
			var data:Array<Dynamic> = [note.time, note.lane, note.length];
			if(note.type != '') data.push(note.type);
			sections[cur].sectionNotes.push(data);
		}

		save(path, {song: chart.song, notes: sections, events: chart.events, bpm: chart.bpm > 0 ? chart.bpm : 100, needsVoices: chart.voices, speed: chart.speed, offset: 0,
			player1: or(chart.player, 'bf'), player2: or(chart.opponent, 'dad'), gfVersion: or(chart.gf, 'gf'), stage: chart.stage, format: 'psych_v1_convert'});
	}

	// The tempo at a time: an event's length is in steps
	static function bpmAt(chart:PortChart, time:Float):Float
	{
		var bpm:Float = chart.bpm, since:Float = Math.NEGATIVE_INFINITY;
		for (change in chart.bpms)
			if(change.bpm > 0 && change.time <= time + 1 && change.time >= since)
			{
				bpm = change.bpm;
				since = change.time;
			}
		return bpm;
	}

	#if SMOKE_TEST
	public static function selfTest()
	{
		for (name => want in ['normal' => '', 'Hurt Note' => 'Hurt Note', 'FireNote' => 'Hurt Note', 'landmine' => 'Hurt Note', 'weekend-1-firegun' => 'weekend-1-firegun', 'skill' => 'skill',
			'No Anim Note' => 'No Animation', 'alt' => 'Alt Animation', 'mom' => 'Alt Animation', 'Gold Note' => 'Gold Note'])
			if(noteType(name) != want) throw 'ModConverter: the note type "$name" becomes "${noteType(name)}"';
		var chart:PortChart = cast {bpm: 100, bpms: [{time: 2000, bpm: 200}, {time: 1000, bpm: 150}, {time: 3000, bpm: 0}]};
		for (time => want in [0 => 100, 1000 => 150, 1999 => 200, 5000 => 200])
			if(bpmAt(chart, time) != want) throw 'ModConverter: the tempo at $time is ${bpmAt(chart, time)}';
	}
	#end

	static function addEvent(chart:PortChart, time:Float, name:String, value1:Dynamic, value2:Dynamic)
		chart.events.push([time, [[name, value1 == null ? '' : '$value1', value2 == null ? '' : '$value2']]]);

	// Notes that hurt you have no shared name between mods, and must not turn into notes you have to hit
	static function noteType(name:String):String
	{
		if(name == null || name == 'normal') return '';
		var harm:String = ~/firegun|skill|minecraft|halloween|determine/ig.replace(name, ''); // Darnell's "weekend-1-firegun" is to be hit
		if(~/hurt|fire|death|bomb|halo|mine|spike|danger|poison|kill/i.match(harm)) return 'Hurt Note';
		if(~/no ?anim/i.match(name)) return 'No Animation';
		if(~/alt ?anim|^alt$|^mom$/i.match(name)) return 'Alt Animation';
		return name;
	}

	// Psych replaces the sprite's scale correction with the animation offset, so the offset has to include it
	static function makeAnim(name:String, prefix:String, fps:Float, loop:Bool, indices:Array<Int>, x:Float, y:Float, scale:Float = 1, ?size:PortSize):Dynamic
	{
		if(size != null)
		{
			x -= (scale - 1) * size.w / 2;
			y -= (scale - 1) * size.h / 2;
		}
		return {anim: name != null ? name : 'idle', name: prefix != null ? prefix : '', fps: Math.round(fps), loop: loop, indices: indices, offsets: [Math.round(x), Math.round(y)]};
	}

	static function saveCharacter(out:String, name:String, image:String, anims:Array<Dynamic>, scale:Float, hold:Float, icon:String, pos:Array<Float>, cam:Array<Float>, flipX:Bool, pixel:Bool, color:Array<Int>)
	{
		for (img in image.split(','))
			if(!FileSystem.exists('$out/images/$img.png') && !FileSystem.exists('$out/images/$img/Animation.json') && !FileSystem.exists('assets/shared/images/$img.png'))
				throw new haxe.Exception('its image "$img" is missing');
		save('$out/characters/$name.json', {animations: anims, image: image, scale: scale, sing_duration: hold, healthicon: icon, position: pos, camera_position: cam, flip_x: flipX,
			no_antialiasing: pixel, healthbar_colors: color, vocals_file: ''});
	}

	static function newStage(zoom:Float, hideGf:Bool):Dynamic
		return {directory: '', defaultZoom: zoom, stageUI: 'normal', boyfriend: [770, 100], girlfriend: [400, 130], opponent: [100, 100], hide_girlfriend: hideGf,
			camera_boyfriend: [0, 0], camera_opponent: [0, 0], camera_girlfriend: [0, 0], camera_speed: 1, objects: new Array<Dynamic>()};

	static function newSprite(name:String, image:String, x:Float, y:Float, scale:Array<Float>, scroll:Array<Float>):Dynamic
		return {type: 'sprite', name: name, image: image, x: x, y: y, scale: scale, scroll: scroll, color: 'FFFFFF', alpha: 1.0, angle: 0.0, filters: 3, antialiasing: true, flipX: false, flipY: false,
			animations: null, firstAnimation: null};

	static function newSquare(name:String, x:Float, y:Float, width:Float, height:Float, color:String):Dynamic
		return {type: 'square', name: name, x: x, y: y, scale: [width, height], scroll: [1.0, 1.0], color: color.replace('#', '').replace('0x', ''), alpha: 1.0, angle: 0.0, filters: 3};

	static function animate(spr:Dynamic, anims:Array<Dynamic>)
	{
		if(anims.length < 1) return;
		spr.type = 'animatedSprite';
		spr.animations = anims;
		spr.firstAnimation = anims[0].anim;
	}

	static function uniqueName(name:String, objects:Array<Dynamic>):String
	{
		var taken:Int = Lambda.count(objects, obj -> obj.name == name);
		if(name == null || taken > 1 || StageData.reservedNames.contains(name) || !~/^[A-Za-z0-9_]+$/.match(name)) return 'object${objects.length}';
		return name;
	}

	static function saveStage(out:String, name:String, stage:Dynamic)
	{
		var objects:Array<Dynamic> = stage.objects;
		var named:Array<Dynamic> = [];
		for (obj in objects)
		{
			named.push(obj);
			if(!StageData.reservedNames.contains(obj.type)) obj.name = uniqueName(obj.name, named);
		}
		for (slot in ['gf', 'dad', 'boyfriend']) // every character has to be somewhere in the list
			if(!Lambda.exists(objects, obj -> obj.type == slot)) objects.push({type: slot});
		save('$out/stages/$name.json', stage);
	}

	static function saveWeek(out:String, songs:Array<Dynamic>, diffs:Array<String>)
	{
		save('$out/weeks/megapack.json', {songs: songs, weekCharacters: ['dad', 'bf', 'gf'], weekBackground: '', weekBefore: '', storyName: '', weekName: '', startUnlocked: true,
			hiddenUntilUnlocked: false, hideStoryMode: true, hideFreeplay: false, difficulties: ModInstaller.difficultyList(diffs)});
	}

	static function useCharacterIcons(out:String, songs:Array<Dynamic>)
	{
		for (song in songs)
		{
			var char:Dynamic = readJson('$out/characters/${song[1]}.json');
			if(char != null) song[1] = char.healthicon;
		}
	}

	static function save(path:String, data:Dynamic)
		saveText(path, Json.stringify(data));

	static function saveText(path:String, text:String)
	{
		FileSystem.createDirectory(Path.directory(path));
		File.saveContent(path, text);
	}

	// ---- reading helpers ----

	static function eachFile(dir:String, ext:String, log:String->Void, what:String, convert:String->Void)
	{
		for (file in list(dir))
		{
			if(!file.endsWith(ext)) continue;
			var name:String = file.substr(0, file.length - ext.length);
			try convert(name)
			catch(e:haxe.Exception) log('  $what $name skipped: ${e.message}');
		}
	}

	// These engines keep files both in the mod's own folders and in a "library" folder such as shared/
	static function addSharedFolders(src:String, out:String, except:Array<String>)
	{
		var roots:Array<String> = [src];
		for (sub in subfolders(src)) if(!except.contains(sub)) roots.push('$src/$sub');
		for (root in roots)
			for (folder in ['images', 'sounds', 'music', 'fonts', 'shaders', 'videos'])
				if(isDir('$root/$folder')) addItem('$root/$folder', '$out/$folder');
	}

	static function tryAdd(from:String, to:String):Bool
	{
		if(!FileSystem.exists(from)) return false;
		addItem(from, to);
		return true;
	}

	static function diffSuffix(diff:String):String
	{
		diff = Paths.formatToSongPath(diff);
		return diff == 'normal' ? '' : '-$diff';
	}

	static function or(value:Dynamic, def:Dynamic):Dynamic
		return value != null ? value : def;

	// A number, or a list of two
	static function pair(value:Dynamic, def:Float = 1):Array<Float>
	{
		if(value == null) return [def, def];
		if(Std.isOfType(value, Array)) return [value[0], value[1]];
		return [value, value];
	}

	static function num(value:String, def:Float):Float
	{
		var parsed:Float = (value != null) ? Std.parseFloat(value) : Math.NaN;
		return Math.isNaN(parsed) ? def : parsed;
	}

	// "0,1,2" or "0..5"
	static function indices(text:String):Array<Int>
	{
		var result:Array<Int> = [];
		if(text == null) return result;
		for (part in text.split(','))
		{
			var range:Array<String> = part.split('..');
			var from:Null<Int> = Std.parseInt(range[0].trim());
			var to:Null<Int> = Std.parseInt(range[range.length - 1].trim());
			if(from != null && to != null)
				for (i in from...to + 1) result.push(i);
		}
		return result;
	}

	static function parseColor(color:Dynamic):Array<Int>
	{
		var value:Null<Int> = null;
		if(Std.isOfType(color, String)) value = Std.parseInt('0x' + (color:String).replace('#', '').replace('0x', ''));
		else if(Std.isOfType(color, Int)) value = color;
		return value == null ? [146, 113, 253] : [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF];
	}

	static function isAtlas(image:String):Bool
		return FileSystem.exists('$image.xml') || FileSystem.exists('$image.txt');

	/** Size of the first frame (of `prefix`, when given) of an image, or of the whole image if it isn't an atlas. **/
	static function frameSize(image:String, ?prefix:String):PortSize
	{
		if(FileSystem.exists('$image.xml'))
		{
			var text:String = File.getContent('$image.xml');
			var tag:EReg = ~/<SubTexture[^>]*>/;
			var pos:Int = 0;
			while(tag.matchSub(text, pos))
			{
				var found:{pos:Int, len:Int} = tag.matchedPos();
				pos = found.pos + found.len;
				var sub:String = tag.matched(0);
				if(prefix != null && !sub.contains('name="$prefix')) continue;

				var w:Float = attr(sub, 'frameWidth');
				var h:Float = attr(sub, 'frameHeight');
				return {w: w > 0 ? w : attr(sub, 'width'), h: h > 0 ? h : attr(sub, 'height')};
			}
			if(prefix != null) return frameSize(image);
		}
		if(!FileSystem.exists('$image.png')) return {w: 0, h: 0};

		var input:sys.io.FileInput = File.read('$image.png');
		input.bigEndian = true;
		input.read(16); // the PNG signature and the header chunk's name
		var w:Int = input.readInt32();
		var h:Int = input.readInt32();
		input.close();
		return {w: w, h: h};
	}

	static function attr(tag:String, name:String):Float
	{
		var reg:EReg = new EReg('\\b$name="([0-9.]+)"', '');
		return reg.match(tag) ? Std.parseFloat(reg.matched(1)) : 0;
	}
}
