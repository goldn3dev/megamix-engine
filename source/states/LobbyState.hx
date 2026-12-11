package states;

import backend.Lan;
import backend.LanProto;
import objects.HealthIcon;

// A LAN lobby: its two players with their names, icons and sides, the rules (the host's to set), and picking the next song
class LobbyState extends MusicBeatState
{
	static final SPEEDS:Array<Float> = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2];
	static final ROWS:Array<String> = ['icon', 'song', 'wheel', 'pass', 'swap', 'speed', 'winBy', 'leave'];
	static inline var FIRST_RULE:Int = 5;

	static var icons:Array<String> = null; // every icon in the game and its mods, as mod|icon

	var title:FlxText;
	var playerIcons:Array<HealthIcon> = [];
	var playerNames:Array<FlxText> = [];
	var playerInfo:Array<FlxText> = [];
	var rows:Array<FlxText> = [];
	var rulesHeader:FlxText;
	var info:FlxText;
	var curSelected:Int = 1;
	var shownIcons:Array<String> = [null, null];
	var held:Float = 0;
	var asked:Array<Bool> = [Lan.swapAsked, Lan.pickAsked];

	override function create()
	{
		Mods.currentModDirectory = '';
		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xFF3D5BA6;
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.screenCenter();
		add(bg);

		title = label(0, 40, FlxG.width, 44, FlxColor.WHITE, CENTER);
		for (slot in 0...2)
		{
			var y:Float = 160 + slot * 190;
			add(new FlxSprite(50, y - 10).makeGraphic(560, 170, 0x80000000));
			var icon:HealthIcon = new HealthIcon('face');
			icon.setPosition(60, y);
			playerIcons.push(icon);
			add(icon);
			playerNames.push(label(220, y + 25, 380, 34, FlxColor.WHITE, LEFT));
			playerInfo.push(label(220, y + 75, 380, 20, 0xFFBBBBBB, LEFT));
		}
		add(new FlxSprite(660, 150).makeGraphic(570, 450, 0x80000000));
		for (i => row in ROWS) rows.push(label(680, 160 + i * 46 + (i >= FIRST_RULE ? 30 : 0), 530, 26, FlxColor.WHITE, LEFT));
		rulesHeader = label(680, 160 + FIRST_RULE * 46 - 4, 530, 22, 0xFFFFD84A, LEFT);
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

	static function iconChoices():Array<String>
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

	function showIcon(slot:Int, spec:String)
	{
		if(shownIcons[slot] == spec) return;
		shownIcons[slot] = spec;
		if(!iconChoices().contains(spec)) spec = '|face'; // the other player's: only an icon this game has
		var parts:Array<String> = spec.split('|');
		Mods.currentModDirectory = parts[0]; // the icon comes from its mod
		@:privateAccess playerIcons[slot].char = '';
		playerIcons[slot].changeIcon(parts[1]);
		Mods.currentModDirectory = '';
		playerIcons[slot].setGraphicSize(0, 140);
		playerIcons[slot].updateHitbox();
	}

	function enabled(row:String):Bool
	{
		return switch(row)
		{
			case 'song' | 'wheel': Lan.canPick(); // the host's, or the guest's when handed the pick
			case 'pass': Lan.connected && !Lan.guestPicks;
			case 'swap': Lan.connected;
			case 'speed' | 'winBy': Lan.hosting;
			default: true;
		}
	}

	function select(change:Int)
	{
		do curSelected = FlxMath.wrap(curSelected + change, 0, ROWS.length - 1)
		while(!enabled(ROWS[curSelected]) && change != 0);
		if(change != 0) FlxG.sound.play(Paths.sound('scrollMenu'));
	}

	function change(dir:Int)
	{
		var rules = Lan.settings;
		switch(ROWS[curSelected])
		{
			case 'icon':
				var list:Array<String> = iconChoices();
				var at:Int = list.indexOf(Lan.myIcon());
				Lan.setIcon(list[FlxMath.wrap(at + dir, 0, list.length - 1)]);
			case 'speed':
				var at:Int = SPEEDS.indexOf(rules.speed);
				Lan.setSettings({speed: SPEEDS[Std.int(FlxMath.bound((at < 0 ? 2 : at) + dir, 0, SPEEDS.length - 1))], winBy: rules.winBy});
			case 'winBy':
				Lan.setSettings({speed: rules.speed, winBy: LanProto.WIN_BY[FlxMath.wrap(LanProto.WIN_BY.indexOf(rules.winBy) + dir, 0, LanProto.WIN_BY.length - 1)]});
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

		// players
		var owner:String = Lan.hosting ? Lan.myName() : Lan.rivalName;
		title.text = '${owner.toUpperCase()}\'S LOBBY';
		var people:Array<{name:String, icon:String, opponent:Bool, host:Bool}> = [{name: Lan.myName() + ' (you)', icon: Lan.myIcon(), opponent: Lan.opponent, host: Lan.hosting}];
		if(Lan.connected) people.push({name: Lan.rivalName, icon: Lan.rivalIcon, opponent: !Lan.opponent, host: !Lan.hosting});
		for (slot in 0...2)
		{
			var person = people[slot];
			playerIcons[slot].visible = person != null;
			if(person == null)
			{
				playerNames[slot].text = 'Waiting for a player...';
				playerInfo[slot].text = 'Others on your network find this lobby\nin Multiplayer > Join Lobby';
				continue;
			}
			showIcon(slot, person.icon);
			playerNames[slot].text = person.name;
			playerInfo[slot].text = (Lan.connected ? 'Plays ' + (person.opponent ? 'the opponent' : 'BF') : '') + (person.host ? '   HOST' : '');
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
				case 'pass': Lan.hosting ? (Lan.guestPicks ? '${Lan.rivalName} picks the next song' : 'Let ${Lan.connected ? Lan.rivalName : "them"} pick the next song') : Lan.guestPicks ? 'Your pick! (the next song)' : Lan.pickAsked ? 'Asked to pick the next song' : 'Ask to pick the next song';
				case 'swap': Lan.hosting ? (Lan.swapAsked ? 'Swap sides (${Lan.rivalName} asks)' : 'Swap sides') : Lan.swapAsked ? 'Asked to swap sides' : 'Ask to swap sides';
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
			case 'swap' if(Lan.swapAsked): Lan.hosting ? 'ENTER: swap sides, as ${Lan.rivalName} asks' : 'ENTER: don\'t ask anymore';
			case 'pass' if(Lan.pickAsked): Lan.hosting ? 'ENTER: let ${Lan.rivalName} pick, as they ask' : 'ENTER: don\'t ask anymore';
			default: 'ENTER: select';
		}
		var result:String = Lan.lastResult();
		info.text = Lan.pickText() + '   ' + Lan.status + (result != null ? '\n' + result : '') + '\n' + hint + '   UP/DOWN: move';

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
				case 'leave':
					leave();
				default:
					change(clicked < 0 ? -1 : 1);
			}
		}
	}

	override function destroy()
	{
		FlxG.mouse.visible = false;
		super.destroy();
	}

	function leave()
	{
		FlxG.sound.play(Paths.sound('cancelMenu'));
		Lan.leave();
		MusicBeatState.switchState(new MultiplayerState());
	}
}
