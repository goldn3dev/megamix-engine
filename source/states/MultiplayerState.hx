package states;

import backend.Lan;
import backend.ui.PsychUIInputText;
import objects.Alphabet;

// The main menu's Multiplayer: make a LAN lobby, join one found on the network (as Minecraft's Open to LAN), or set the name others see
class MultiplayerState extends MusicBeatState
{
	static final OPTIONS:Array<String> = ['Create Lobby', 'Join Lobby', 'Set Username', 'Back'];

	var items:Array<Alphabet> = [];
	var curSelected:Int = 0;
	var mode:String = 'menu'; // menu, join, name or address (Join by address: over the internet, through a tunnel such as playit.gg)
	var info:FlxText;
	var panel:FlxText; // the lobby list, or the name prompt
	var nameBox:PsychUIInputText;
	var pasteButton:FlxText; // Join by address: the clipboard's in place of what is in the box (a phone has no Ctrl+V)
	var joinSelected:Int = 0;
	var backButton:FlxText; // the mouse's way out of the lobby list and the name prompt

	override function create()
	{
		if(Lan.connected || Lan.hosting) // still in a lobby
		{
			MusicBeatState.switchState(new LobbyState());
			return;
		}

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xFF5B3DA6;
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.screenCenter();
		add(bg);

		for (i => option in OPTIONS)
		{
			var item:Alphabet = new Alphabet(0, 170 + i * 110, option, true);
			item.screenCenter(X);
			items.push(item);
			add(item);
		}

		panel = new FlxText(80, 150, FlxG.width - 160, '', 30);
		panel.setFormat(Paths.font('vcr.ttf'), 30, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(panel);
		nameBox = new PsychUIInputText(FlxG.width / 2 - 250, 330, 500, '', 32);
		nameBox.maxLength = 20;
		add(nameBox);
		pasteButton = new FlxText(0, 275, 0, #if mobile '[ PASTE AND JOIN ]' #else '[ PASTE ]' #end, 26); // on a phone the tap is ENTER too
		pasteButton.setFormat(Paths.font('vcr.ttf'), 26, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		pasteButton.screenCenter(X);
		add(pasteButton);

		info = new FlxText(0, FlxG.height - 60, FlxG.width, '', 20);
		info.setFormat(Paths.font('vcr.ttf'), 20, 0xFFFFD84A, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(info);
		backButton = new FlxText(40, 40, 0, '< BACK', 30);
		backButton.setFormat(Paths.font('vcr.ttf'), 30, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(backButton);

		#if !mobile FlxG.mouse.visible = true; #end
		setMode(FlxG.save.data.lanName == null ? 'name' : 'menu'); // a name first, the first time
		super.create();
		#if DISCORD_ALLOWED DiscordClient.changePresence('In the Multiplayer Menu'); #end
	}

	function setMode(to:String)
	{
		mode = to;
		for (item in items) item.visible = mode == 'menu';
		nameBox.visible = nameBox.active = mode == 'name' || mode == 'address';
		nameBox.maxLength = mode == 'address' ? 80 : 20;
		pasteButton.visible = mode == 'address';
		backButton.visible = #if mobile false #else mode == 'join' || mode == 'address' || (mode == 'name' && FlxG.save.data.lanName != null) #end;
		panel.text = '';
		info.text = mode == 'menu' ? 'You are "${Lan.myName()}"' : '';
		if(mode == 'name')
		{
			nameBox.text = FlxG.save.data.lanName != null ? FlxG.save.data.lanName : '';
			PsychUIInputText.focusOn = nameBox;
			panel.text = 'PICK A USERNAME\nOthers see it in lobbies and songs';
		}
		else if(mode == 'address')
		{
			nameBox.text = FlxG.save.data.lanAddress != null ? FlxG.save.data.lanAddress : '';
			PsychUIInputText.focusOn = nameBox;
			nameBox.selectAll(); // typing or pasting replaces the last one
			panel.text = 'JOIN BY ADDRESS\nThe host\'s address and port, as playit.gg shows it\n(the host points a UDP or TCP tunnel at port ${Lan.PORT})';
		}
		else PsychUIInputText.focusOn = null;
		ClientPrefs.toggleVolumeKeys(mode != 'name' && mode != 'address');
		if(mode == 'join') Lan.find() else if(mode != 'address') Lan.stopFinding();
		select(0);
	}

	function select(change:Int)
	{
		curSelected = FlxMath.wrap(curSelected + change, 0, OPTIONS.length - 1);
		for (i => item in items)
		{
			item.alpha = i == curSelected ? 1 : 0.6;
			item.targetY = i - curSelected; // only read by a phone's taps (mobile.TouchControls)
		}
		if(change != 0) FlxG.sound.play(Paths.sound('scrollMenu'));
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		var moved:Bool = #if mobile false #else FlxG.mouse.justMoved || FlxG.mouse.justPressed #end; // a phone's taps are keys here already (mobile.TouchControls)
		var pressed:Bool = moved && FlxG.mouse.justPressed;
		var clicked:Bool = false;
		var clickedBack:Bool = pressed && backButton.visible && FlxG.mouse.overlaps(backButton);
		backButton.color = backButton.visible && FlxG.mouse.overlaps(backButton) ? 0xFFFFD84A : FlxColor.WHITE;
		switch(mode)
		{
			case 'name':
				PsychUIInputText.focusOn = nameBox; // stays in the box until it's done
				if((FlxG.keys.justPressed.ENTER || (pressed && FlxG.mouse.overlaps(info))) && nameBox.text.trim().length > 0)
				{
					Lan.setName(nameBox.text.trim());
					FlxG.sound.play(Paths.sound('confirmMenu'));
					setMode('menu');
				}
				else if((FlxG.keys.justPressed.ESCAPE || clickedBack) && FlxG.save.data.lanName != null) setMode('menu');
				else info.text = nameBox.text.trim().length > 0 ? #if mobile 'ENTER: save' #else 'ENTER or click here: save' #end : 'Type a name';

			case 'join':
				var lobbies = Lan.lobbies;
				joinSelected = Std.int(Math.max(0, Math.min(joinSelected, lobbies.length))); // the last row: Join by address
				var lines:Array<String> = ['LOBBIES ON YOUR NETWORK', ''];
				for (i => lobby in lobbies)
					lines.push((i == joinSelected ? '> ' : '  ') + lobby.name + (lobby.version != MainMenuState.megaMixVersion ? ' (v${lobby.version})' : '') + (i == joinSelected ? ' <' : '  '));
				lines.push((joinSelected == lobbies.length ? '> ' : '  ') + 'Join by address...' + (joinSelected == lobbies.length ? ' <' : '  '));
				if(lobbies.length < 1) lines.push('\nLooking...\n(the other game needs Create Lobby open)');
				panel.text = lines.join('\n');
				info.text = (Lan.status.length > 0 ? Lan.status + '\n' : '') + 'UP/DOWN: pick   ENTER: join   ESCAPE: back';
				if(controls.UI_UP_P) joinSelected--;
				if(controls.UI_DOWN_P) joinSelected++;
				var line:Int = Math.floor((FlxG.mouse.y - panel.y) / (panel.height / panel.textField.numLines)) - 2; // the row under the mouse
				if(moved && line >= 0 && line <= lobbies.length) // a lobby, or Join by address
				{
					if(line != joinSelected) FlxG.sound.play(Paths.sound('scrollMenu'));
					joinSelected = line;
					clicked = pressed;
				}
				if((controls.ACCEPT || clicked) && joinSelected == lobbies.length)
				{
					FlxG.sound.play(Paths.sound('confirmMenu'));
					setMode('address');
					return;
				}
				if(controls.ACCEPT || clicked) Lan.join(lobbies[joinSelected]);
				if(Lan.connected) MusicBeatState.switchState(new LobbyState());
				else if(controls.BACK || clickedBack) setMode('menu');

			case 'address':
				PsychUIInputText.focusOn = nameBox;
				var overPaste:Bool = FlxG.mouse.overlaps(pasteButton);
				pasteButton.color = overPaste ? 0xFFFFD84A : FlxColor.WHITE;
				if(overPaste && FlxG.mouse.justPressed)
				{
					nameBox.selectAll();
					nameBox.paste();
				}
				var typed:String = nameBox.text.trim();
				if(Lan.connected) MusicBeatState.switchState(new LobbyState());
				else if(FlxG.keys.justPressed.ENTER || (pressed && FlxG.mouse.overlaps(info)))
				{
					if(Lan.joinAddress(typed))
					{
						FlxG.save.data.lanAddress = typed;
						FlxG.save.flush();
						FlxG.sound.play(Paths.sound('confirmMenu'));
					}
					else Lan.status = 'That isn\'t an address: it looks like name.ply.gg:12345';
				}
				else if(FlxG.keys.justPressed.ESCAPE || clickedBack)
				{
					Lan.leave(); // stops a join still trying
					setMode('join');
				}
				else info.text = (Lan.status.length > 0 ? Lan.status + '\n' : '') + (typed.length > 0 ? #if mobile 'ENTER: join' #else 'ENTER or click here: join' #end : 'Type the address');

			default:
				if(controls.UI_UP_P) select(-1);
				if(controls.UI_DOWN_P) select(1);
				for (i => item in items)
					if(moved && FlxG.mouse.overlaps(item))
					{
						if(i != curSelected) select(i - curSelected);
						clicked = pressed;
					}
				if(controls.BACK) back();
				else if(controls.ACCEPT || clicked)
				{
					FlxG.sound.play(Paths.sound('confirmMenu'));
					switch(OPTIONS[curSelected])
					{
						case 'Create Lobby':
							Lan.host();
							if(Lan.hosting) MusicBeatState.switchState(new LobbyState());
							else info.text = Lan.status;
						case 'Join Lobby':
							setMode('join');
						case 'Set Username':
							setMode('name');
						default:
							back();
					}
				}
		}
	}

	function back()
	{
		FlxG.sound.play(Paths.sound('cancelMenu'));
		MusicBeatState.switchState(new MainMenuState());
	}

	override function destroy()
	{
		ClientPrefs.toggleVolumeKeys(true);
		FlxG.mouse.visible = false;
		super.destroy();
	}
}
