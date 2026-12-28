package states;

import backend.Lan;
import backend.LanProto;
import objects.HealthIcon;

// A LAN lobby: everyone in it (up to four) with their names, icons and sides, the rules (the host's to set), and picking the next song
class LobbyState extends MusicBeatState
{
	static final SPEEDS:Array<Float> = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2];
	static final ROWS:Array<String> = ['icon', 'song', 'wheel', 'pass', 'swap', 'next', 'mode', 'koth', 'speed', 'winBy', 'leave'];
	static inline var FIRST_RULE:Int = 6;
	static inline var ROW_GAP:Int = 38;

	static var icons:Array<String> = null; // every icon in the game and its mods, as mod|icon

	var title:FlxText;
	var playerIcons:Array<HealthIcon> = [];
	var playerNames:Array<FlxText> = [];
	var playerInfo:Array<FlxText> = [];
	var rows:Array<FlxText> = [];
	var rulesHeader:FlxText;
	var info:FlxText;
	var curSelected:Int = 1;
	var shownIcons:Array<String> = [null, null, null, null];
	var held:Float = 0;
	var asked:Array<Bool> = [Lan.swapAsked, Lan.pickAsked];

	override function create()
	{
		Mods.currentModDirectory = '';
		Lan.refreshSongs(); // a mod installed while away from the lobby shows up without restarting
		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xFF3D5BA6;
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.screenCenter();
		add(bg);

		title = label(0, 40, FlxG.width, 44, FlxColor.WHITE, CENTER);
		for (slot in 0...LanProto.MAX_PEOPLE)
		{
			var y:Float = 150 + slot * 112;
			add(new FlxSprite(50, y - 5).makeGraphic(560, 102, 0x80000000));
			var icon:HealthIcon = new HealthIcon('face');
			icon.autoAdjustOffset = false; // its offsets are for the 150-px health bar size, not this one
			icon.setPosition(60, y);
			playerIcons.push(icon);
			add(icon);
			playerNames.push(label(180, y + 12, 420, 30, FlxColor.WHITE, LEFT));
			playerInfo.push(label(180, y + 55, 420, 20, 0xFFBBBBBB, LEFT));
		}
		add(new FlxSprite(660, 140).makeGraphic(570, 470, 0x80000000));
		for (i => row in ROWS) rows.push(label(680, 150 + i * ROW_GAP + (i >= FIRST_RULE ? 30 : 0), 530, 24, FlxColor.WHITE, LEFT));
		rulesHeader = label(680, 150 + FIRST_RULE * ROW_GAP - 4, 530, 22, 0xFFFFD84A, LEFT);
		info = label(0, FlxG.height - 95, FlxG.width, 20, 0xFFFFD84A, CENTER);
		super.create();
		#if !mobile FlxG.mouse.visible = true; #end
		#if DISCORD_ALLOWED DiscordClient.changePresence('In a Multiplayer Lobby'); #end
		select(0);
	}

	function label(x:Float, y:Float, width:Float, size:Int, color:FlxColor, align:FlxTextAlign):FlxText
	{
		var text:FlxText = new FlxText(x, y, width, '', size);
		text.setFormat(Paths.font('vcr.ttf'), size, color, align, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(text);
		return text;
	}

	public static function iconChoices():Array<String>
	{
		if(icons != null) return icons;
		icons = [];
		function scan(mod:String, dir:String)
		{
			if(!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) return;
			for (file in FileSystem.readDirectory(dir))
				if(file.toLowerCase().endsWith('.png') && !icons.contains('$mod|${file.substr(0, file.length - 4)}'))
					icons.push('$mod|${file.substr(0, file.length - 4)}');
		}
		scan('', 'assets/shared/images/icons');
		for (mod in Mods.getModDirectories()) scan(mod, Paths.mods('$mod/images/icons'));
		return icons;
	}

	static function iconName(spec:String):String
	{
		var name:String = spec.split('|')[1];
		return name.startsWith('icon-') ? name.substr(5) : name;
	}

	function showIcon(slot:Int, id:Int, spec:String)
	{
		var have:Bool = iconChoices().contains(spec);
		var pic:openfl.display.BitmapData = have ? null : Lan.iconPic(id, spec); // one this game hasn't: the picture their game sent
		var key:String = '$id|$spec|${pic != null}';
		if(shownIcons[slot] == key) return;
		shownIcons[slot] = key;
		if(pic != null)
			playerIcons[slot].loadIcon(flixel.graphics.FlxGraphic.fromBitmapData(pic, true), spec.split('|')[1]); // a copy: the sprite's graphic is freed with it
		else
		{
			if(!have) spec = '|face'; // until it comes, or if it can't
			var parts:Array<String> = spec.split('|');
			Mods.currentModDirectory = parts[0]; // the icon comes from its mod
			@:privateAccess playerIcons[slot].char = '';
			playerIcons[slot].changeIcon(parts[1]);
			Mods.currentModDirectory = '';
		}
		playerIcons[slot].setGraphicSize(0, 90);
		playerIcons[slot].updateHitbox();
		playerIcons[slot].setPosition(55 + (110 - playerIcons[slot].width) / 2, 150 + slot * 112 + 1); // centred on its card's left end
	}

	function enabled(row:String):Bool
	{
		return switch(row)
		{
			case 'song' | 'wheel': Lan.canPick(); // the host's, or the guest's when handed the pick
			case 'pass': Lan.connected && !Lan.guestPicks;
			case 'swap': Lan.connected;
			case 'next': Lan.hosting && waiting() > 0;
			case 'mode': Lan.hosting && Lan.people.length > 2;
			case 'koth': Lan.hosting && Lan.people.length > 2 && Lan.settings.mode == '1v1'; // someone waits for a turn
			case 'speed' | 'winBy': Lan.hosting;
			default: true;
		}
	}

	static function waiting():Int
		return Lan.people.filter(p -> p.slot < 0).length;

	function select(change:Int)
	{
		do curSelected = FlxMath.wrap(curSelected + change, 0, ROWS.length - 1)
		while(!enabled(ROWS[curSelected]) && change != 0);
		if(change != 0) FlxG.sound.play(Paths.sound('scrollMenu'));
	}

	function change(dir:Int)
	{
		var rules:LanSettings = Reflect.copy(Lan.settings);
		switch(ROWS[curSelected])
		{
			case 'icon':
				var list:Array<String> = iconChoices();
				var at:Int = list.indexOf(Lan.myIcon());
				Lan.setIcon(list[FlxMath.wrap(at + dir, 0, list.length - 1)]);
			case 'speed':
				var at:Int = SPEEDS.indexOf(rules.speed);
				rules.speed = SPEEDS[Std.int(FlxMath.bound((at < 0 ? 2 : at) + dir, 0, SPEEDS.length - 1))];
				Lan.setSettings(rules);
			case 'winBy':
				rules.winBy = LanProto.WIN_BY[FlxMath.wrap(LanProto.WIN_BY.indexOf(rules.winBy) + dir, 0, LanProto.WIN_BY.length - 1)];
				Lan.setSettings(rules);
			case 'mode': // only the modes the lobby has enough people for
				var modes:Array<String> = LanProto.MODES.filter(m -> LanProto.needs(m) <= Lan.people.length);
				rules.mode = modes[FlxMath.wrap(modes.indexOf(rules.mode) + dir, 0, modes.length - 1)];
				Lan.setSettings(rules);
			case 'koth':
				rules.koth = !rules.koth;
				Lan.setSettings(rules);
			default:
				return;
		}
		FlxG.sound.play(Paths.sound('scrollMenu'));
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(!Lan.connected && !Lan.hosting) // lost them
		{
			MusicBeatState.switchState(new MultiplayerState());
			return;
		}
		if(Lan.pendingSong != null || Lan.pendingWheel != null || (Lan.repick != null && Lan.canPick())) // the other player picked a song or spun the wheel (or got my song's mod): Freeplay starts or shows it
		{
			MusicBeatState.switchState(new FreeplayState());
			return;
		}
		if(Lan.joined)
		{
			Lan.joined = false;
			curSelected = FIRST_RULE;
			FlxG.sound.play(Paths.sound('confirmMenu'));
		}

		if(Lan.hosting && ((Lan.swapAsked && !asked[0]) || (Lan.pickAsked && !asked[1]))) FlxG.sound.play(Paths.sound('confirmMenu'));
		asked = [Lan.swapAsked, Lan.pickAsked];

		// everyone, in the host's order (those waiting take their turns in it)
		var host = Lambda.find(Lan.people, p -> p.id == 0);
		title.text = '${(host == null ? Lan.myName() : host.name).toUpperCase()}\'S LOBBY';
		var turn:Int = 0;
		for (slot in 0...LanProto.MAX_PEOPLE)
		{
			var person = Lan.people[slot];
			playerIcons[slot].visible = person != null;
			if(person == null)
			{
				playerNames[slot].text = slot == Lan.people.length ? 'Waiting for players...' : '';
				playerInfo[slot].text = slot == Lan.people.length ? 'Others on your network find this lobby in Join Lobby' : '';
				continue;
			}
			showIcon(slot, person.id, person.icon);
			playerNames[slot].text = person.name + (person.id == Lan.myId ? ' (you)' : '');
			var role:String = person.slot == 0 ? 'Plays BF' : person.slot == 1 ? 'Plays the opponent' : ++turn == 1 ? 'Watching (next up)' : 'Watching (then them)';
			playerInfo[slot].text = (Lan.people.length > 1 ? role : '') + (person.id == 0 ? '   HOST' : '');
		}

		// options
		var rules = Lan.settings;
		for (i => row in ROWS)
		{
			var value:String->String = v -> enabled(row) ? '< $v >' : v;
			var text:String = switch(row)
			{
				case 'icon': 'Your icon: ' + value(iconName(Lan.myIcon()));
				case 'song': 'Pick a song';
				case 'wheel': 'Spin the song wheel';
				case 'pass': Lan.hosting ? (Lan.guestPicks ? '${pickerName()} picks the next song' : 'Let ${Lan.connected ? nextName() : "them"} pick the next song') : Lan.guestPicks ? 'Your pick! (the next song)' : Lan.pickAsked ? 'Asked to pick the next song' : 'Ask to pick the next song';
				case 'swap': Lan.hosting ? (Lan.swapAsked ? 'Swap sides (someone asks)' : 'Swap sides') : Lan.swapAsked ? 'Asked to swap sides' : 'Ask to swap sides';
				case 'next': 'Next players in';
				case 'mode': 'Mode: ' + value(rules.mode);
				case 'koth': 'King of the Hill: ' + value(rules.koth ? 'On' : 'Off');
				case 'speed': 'Song speed: ' + value('${rules.speed}x');
				case 'winBy': 'Winner by: ' + value(rules.winBy.charAt(0).toUpperCase() + rules.winBy.substr(1));
				default: Lan.hosting ? 'Close the lobby' : 'Leave the lobby';
			}
			rows[i].text = (i == curSelected ? '> ' : '  ') + text;
			rows[i].color = i == curSelected ? 0xFFFFD84A : (row == 'swap' && Lan.swapAsked) || (row == 'pass' && Lan.pickAsked) ? 0xFF7CFF7C : FlxColor.WHITE;
			rows[i].alpha = enabled(row) ? 1 : 0.4;
		}
		rulesHeader.text = Lan.hosting ? 'RULES (yours to set)' : 'RULES (the host sets them)';

		var hint:String = switch(ROWS[curSelected])
		{
			case 'icon': 'LEFT/RIGHT: change your icon (hold to go faster)';
			case 'speed' | 'winBy': (ROWS[curSelected] == 'winBy' && rules.winBy == 'competitive' ? 'Whoever wins 2 of score, accuracy and misses   ' : '') + 'LEFT/RIGHT or ENTER: change';
			case 'mode': '2v2 needs 4, 1v2 needs 3: a team counts its best player   LEFT/RIGHT or ENTER: change';
			case 'koth': 'After each song the loser waits, who waited longest plays BF, the winner stays on as the opponent   ENTER: change';
			case 'next': 'ENTER: who plays now waits, who waited longest plays';
			case 'swap' if(Lan.swapAsked): Lan.hosting ? 'ENTER: swap sides, as asked' : 'ENTER: don\'t ask anymore';
			case 'pass' if(Lan.pickAsked): Lan.hosting ? 'ENTER: let ${nextName()} pick, as they ask' : 'ENTER: don\'t ask anymore';
			default: 'ENTER: select';
		}
		var result:String = Lan.lastResult();
		info.text = Lan.pickText() + '   ' + Lan.status + (result != null ? '\n' + result : '') + '\n' + hint + '   UP/DOWN: move' + (Lan.connected ? '   ${backend.LanChat.key()}: chat' : '');

		// controls
		if(controls.UI_UP_P) select(-1);
		if(controls.UI_DOWN_P) select(1);
		var dir:Int = controls.UI_LEFT_P ? -1 : controls.UI_RIGHT_P ? 1 : 0;
		if(controls.UI_LEFT || controls.UI_RIGHT) held += elapsed else held = 0;
		if(dir == 0 && held > 0.4 && ROWS[curSelected] == 'icon') // held: keeps going
		{
			held -= 0.05;
			dir = controls.UI_LEFT ? -1 : 1;
		}

		// the mouse: rows with a value go back or forward by which of its < > is nearer, or with the wheel (a phone's taps are keys here already)
		var clicked:Int = 0;
		#if !mobile
		for (i => row in rows)
		{
			if(!enabled(ROWS[i]) || !FlxG.mouse.overlaps(row)) continue;
			if((FlxG.mouse.justMoved || FlxG.mouse.justPressed) && i != curSelected) select(i - curSelected);
			if(i != curSelected) continue;
			if(FlxG.mouse.wheel != 0) dir = FlxG.mouse.wheel > 0 ? 1 : -1;
			if(FlxG.mouse.justPressed)
			{
				var middle:Float = (row.text.indexOf('<') + row.text.lastIndexOf('>') + 1) / 2 / row.text.length; // the font's letters are all as wide
				clicked = FlxG.mouse.x < row.x + row.textField.textWidth * middle ? -1 : 1;
			}
		}
		#end
		if(dir != 0 && enabled(ROWS[curSelected])) change(dir);

		if(controls.BACK)
		{
			if(ROWS[curSelected] != 'leave') curSelected = ROWS.indexOf('leave'); // one more to leave
			else leave();
		}
		else if((controls.ACCEPT || clicked != 0) && enabled(ROWS[curSelected]))
		{
			switch(ROWS[curSelected])
			{
				case 'song':
					FlxG.sound.play(Paths.sound('confirmMenu'));
					MusicBeatState.switchState(new FreeplayState());
				case 'wheel':
					FlxG.sound.play(Paths.sound('confirmMenu'));
					Lan.spinOnOpen = true;
					MusicBeatState.switchState(new FreeplayState());
				case 'swap':
					FlxG.sound.play(Paths.sound('confirmMenu'));
					Lan.swapSides();
				case 'pass':
					FlxG.sound.play(Paths.sound('confirmMenu'));
					Lan.passPick();
				case 'next':
					FlxG.sound.play(Paths.sound('confirmMenu'));
					Lan.nextPlayers();
				case 'leave':
					leave();
				default:
					change(clicked < 0 ? -1 : 1);
			}
		}
	}

	static function nameOf(id:Int):String
	{
		var p = Lambda.find(Lan.people, p -> p.id == id);
		return p == null ? 'them' : p.name;
	}

	static function pickerName():String return nameOf(Lan.picker);
	static function nextName():String return nameOf(Lan.nextPicker());

	override function destroy()
	{
		FlxG.mouse.visible = false;
		FlxG.save.flush(); // the icon
		super.destroy();
	}

	function leave()
	{
		FlxG.sound.play(Paths.sound('cancelMenu'));
		Lan.leave();
		MusicBeatState.switchState(new MultiplayerState());
	}
}
