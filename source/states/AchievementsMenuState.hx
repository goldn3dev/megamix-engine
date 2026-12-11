package states;

import flixel.graphics.FlxGraphic;
import flixel.group.FlxSpriteGroup;
import flixel.util.FlxSort;
import flixel.util.FlxStringUtil;

#if ACHIEVEMENTS_ALLOWED
typedef AchievementEntry = {
	id:String,
	data:Achievement,
	unlocked:Bool
}

// Categories on the left, their achievements as cards, and everything about the selected one below those
class AchievementsMenuState extends MusicBeatState
{
	static inline var COLS:Int = 3;
	static inline var CARDS_X:Int = 290; // the cards
	static inline var TOP:Int = 116;
	static inline var BOTTOM:Int = 546;
	static inline var ROW:Int = 104;
	static inline var TAB_X:Int = 24;
	static inline var TAB_W:Int = 246;
	static inline var TAB_H:Int = 31;
	static inline var BAR:FlxColor = 0xFF15102A;

	static final RARITIES:Map<Int, {name:String, color:FlxColor}> = [
		5 => {name: 'Common', color: 0xFFD0D0D0},
		10 => {name: 'Uncommon', color: 0xFF6BE36B},
		20 => {name: 'Rare', color: 0xFF5FB4FF},
		35 => {name: 'Epic', color: 0xFFC77DFF},
		50 => {name: 'Legendary', color: 0xFFFFC53D}
	];

	var all:Array<AchievementEntry> = [];
	var entries:Array<AchievementEntry> = []; // of the picked category
	var categories:Array<String> = ['All'];
	var tab:Int = 0;
	var cur:Int = 0;
	var inTabs:Bool = false; // what the arrow keys move
	var scroll:Float = 0;
	var scrollTarget:Float = 0;
	var leaving:Bool = false;

	var tabs:Array<FlxSprite> = [];
	var tabCounts:Array<FlxText> = [];
	var cards:Array<AchievementCard> = []; // a few cards reused as the list scrolls
	var icons:Map<String, {graphic:FlxGraphic, smooth:Bool}> = [];

	var countText:FlxText;
	var scoreText:FlxText;
	var totalBar:FlxSprite;
	var icon:FlxSprite;
	var nameText:FlxText;
	var rarityText:FlxText;
	var descText:FlxText;
	var goalText:FlxText;
	var glitchTime:Float = 0;

	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Achievements Menu", null);
		#end

		for (id => data in Achievements.achievements) all.push({id: id, data: data, unlocked: Achievements.isUnlocked(id)});
		all.sort((a, b) -> FlxSort.byValues(FlxSort.ASCENDING, a.data.ID, b.data.ID));
		for (entry in all) if(!categories.contains(category(entry))) categories.push(category(entry));
		for (last in ['Psych Engine', 'Mods']) if(categories.remove(last)) categories.push(last);

		FlxG.mouse.visible = true;
		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.setGraphicSize(FlxG.width, FlxG.height);
		bg.updateHitbox();
		bg.color = 0xFF9271FD;
		bg.antialiasing = ClientPrefs.data.antialiasing;
		add(bg);

		for (i in 0...(Math.ceil((BOTTOM - TOP) / ROW) + 1) * COLS)
		{
			var card:AchievementCard = new AchievementCard();
			cards.push(card);
			add(card);
		}

		// these sit over the cards, which scroll under them
		add(new FlxSprite().makeGraphic(FlxG.width, TOP - 10, BAR));
		add(new FlxSprite(0, 688).makeGraphic(FlxG.width, FlxG.height - 688, BAR));
		add(new FlxSprite(CARDS_X - 12, BOTTOM).makeGraphic(FlxG.width - CARDS_X + 12, FlxG.height - BOTTOM, BAR));

		var title:Alphabet = new Alphabet(TAB_X - 6, 12, 'Achievements', true);
		title.setScale(0.7);
		add(title);
		countText = label(FlxG.width - 624, 16, 600, 22, RIGHT);
		scoreText = label(FlxG.width - 624, 46, 600, 18, RIGHT, 0xFFFFC53D);
		add(new FlxSprite(TAB_X, 80).makeGraphic(FlxG.width - TAB_X * 2, 12, FlxColor.BLACK));
		totalBar = new FlxSprite(TAB_X, 80).makeGraphic(FlxG.width - TAB_X * 2, 12, 0xFF9271FD);
		totalBar.origin.set();
		add(totalBar);

		for (i => name in categories)
		{
			var row:FlxSprite = ModDownloaderState.box(TAB_W, TAB_H - 3, 8, 0xD0000000, FlxColor.WHITE);
			row.setPosition(TAB_X, TOP + i * TAB_H);
			add(row);
			tabs.push(row);
			label(TAB_X + 10, row.y + 7, TAB_W - 20, 15).text = Language.getPhrase('achievements_$name', name);
			tabCounts.push(label(TAB_X + 10, row.y + 7, TAB_W - 20, 15, RIGHT));
		}

		icon = new FlxSprite();
		add(icon);
		nameText = label(424, BOTTOM + 14, 560, 24);
		rarityText = label(FlxG.width - 284, BOTTOM + 18, 260, 16, RIGHT);
		descText = label(424, BOTTOM + 48, 832, 16);
		goalText = label(424, 0, 832, 16, LEFT, 0xFFC9B8FF);
		descText.wordWrap = goalText.wordWrap = true;
		label(TAB_X, 696, FlxG.width - TAB_X * 2, 14, CENTER, 0xFFBBBBBB).text = 'ARROWS / WHEEL / MOUSE: move   LEFT: categories   RESET: lock it again   ESCAPE: back';

		refresh();
		pickTab(0);
		placeCards();
		super.create();
	}

	function label(x:Float, y:Float, width:Float, size:Int, align:FlxTextAlign = LEFT, color:FlxColor = FlxColor.WHITE):FlxText
	{
		var text:FlxText = ModDownloaderState.label(x, y, width, size, color);
		text.alignment = align;
		add(text);
		return text;
	}

	static function category(entry:AchievementEntry):String
		return entry.data.mod != null || entry.data.category == null ? 'Mods' : entry.data.category;

	public static function secret(entry:AchievementEntry):Bool
		return entry.data.hidden == true && !entry.unlocked;

	public static function displayName(entry:AchievementEntry):String
		return secret(entry) ? '???' : Language.getPhrase('achievement_${entry.id}', entry.data.name);

	public static function rarity(entry:AchievementEntry):{name:String, color:FlxColor}
	{
		var rarity = RARITIES.get(entry.data.points);
		return rarity == null ? {name: entry.data.mod == null ? '' : entry.data.mod, color: FlxColor.WHITE} : rarity;
	}

	public function selected():AchievementEntry
		return entries[cur];

	// after an achievement was locked again
	public function refresh()
	{
		var own:Array<AchievementEntry> = all.filter(entry -> category(entry) != 'Mods'); // mods come and go
		var unlocked:Int = 0, score:Int = 0, most:Int = 0;
		for (entry in own)
		{
			most += entry.data.points;
			if(!entry.unlocked) continue;
			unlocked++;
			score += entry.data.points;
		}
		countText.text = '$unlocked / ${own.length} unlocked';
		scoreText.text = 'MegaScore ${FlxStringUtil.formatMoney(score, false)} / ${FlxStringUtil.formatMoney(most, false)}';
		totalBar.scale.x = unlocked / own.length;
		for (i => name in categories)
		{
			var list:Array<AchievementEntry> = inCategory(i);
			tabCounts[i].text = '${Lambda.count(list, entry -> entry.unlocked)}/${list.length}';
		}
		for (card in cards) card.index = -1;
		if(entries.length > 0) select(cur);
	}

	function inCategory(i:Int):Array<AchievementEntry>
		return i == 0 ? all : all.filter(entry -> category(entry) == categories[i]);

	function pickTab(i:Int)
	{
		tab = i;
		entries = inCategory(i);
		scroll = scrollTarget = 0;
		for (j => row in tabs)
		{
			row.color = j == tab ? FlxColor.WHITE : 0xFF555555;
			tabCounts[j].color = j == tab ? 0xFFFFC53D : 0xFFBBBBBB;
		}
		for (card in cards) card.index = -1;
		select(0);
	}

	function select(i:Int)
	{
		cur = Std.int(FlxMath.bound(i, 0, entries.length - 1));
		var entry:AchievementEntry = entries[cur];
		var rarity = rarity(entry);
		setIcon(icon, entry, 112);
		icon.setPosition(CARDS_X + 10, BOTTOM + 14);
		nameText.text = displayName(entry);
		rarityText.text = entry.data.points > 0 ? '${rarity.name}, ${entry.data.points} points' : rarity.name;
		rarityText.color = rarity.color;

		var description:String = secret(entry) ? 'A secret achievement.' : Language.getPhrase('description_${entry.id}', entry.data.description);
		var goal:String = secret(entry) || entry.data.goal == null ? '' : entry.data.goal;
		if(entry.data.description == entry.data.goal && !secret(entry)) description = ''; // the goal says it
		descText.text = description;
		goalText.text = goal;
		goalText.y = description.length > 0 ? descText.y + descText.height + 4 : descText.y;
	}

	function setIcon(sprite:FlxSprite, entry:AchievementEntry, size:Int)
	{
		var id:String = secret(entry) ? '' : entry.id;
		if(!icons.exists(id))
		{
			var picture = secret(entry) ? Achievements.plainIcon('achievements/lockedachievement') : Achievements.icon(id);
			icons.set(id, {graphic: FlxGraphic.fromBitmapData(picture.bitmap, false, null, false), smooth: picture.smooth});
		}
		var picture = icons.get(id);
		sprite.frames = picture.graphic.imageFrame;
		sprite.antialiasing = picture.smooth && ClientPrefs.data.antialiasing;
		sprite.setGraphicSize(size, size);
		sprite.updateHitbox();
		sprite.color = entry.unlocked || secret(entry) ? FlxColor.WHITE : 0xFF454545;
	}

	function maxScroll():Float
		return Math.max(0, Math.ceil(entries.length / COLS) * ROW - (BOTTOM - TOP));

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(leaving) return;

		if(FlxG.mouse.wheel != 0) scrollTarget = FlxMath.bound(scrollTarget - FlxG.mouse.wheel * 90, 0, maxScroll());
		scroll = FlxMath.lerp(scrollTarget, scroll, Math.exp(-elapsed * 14));

		var down:Int = (controls.UI_DOWN_P ? 1 : 0) - (controls.UI_UP_P ? 1 : 0);
		var right:Int = (controls.UI_RIGHT_P ? 1 : 0) - (controls.UI_LEFT_P ? 1 : 0);
		if(down != 0 || right != 0)
		{
			if(inTabs)
			{
				if(down != 0) pickTab(FlxMath.wrap(tab + down, 0, categories.length - 1));
				else if(right > 0) inTabs = false;
			}
			else if(right < 0 && cur % COLS == 0) inTabs = true;
			else if(down == 0 || cur + down * COLS >= 0)
			{
				select(cur + (down != 0 ? down * COLS : right));
				var top:Float = Std.int(cur / COLS) * ROW;
				scrollTarget = FlxMath.bound(FlxMath.bound(scrollTarget, top + ROW - (BOTTOM - TOP), top), 0, maxScroll());
			}
			FlxG.sound.play(Paths.sound('scrollMenu'));
		}

		placeCards();
		if(FlxG.mouse.justMoved && FlxG.mouse.y > TOP - 10 && FlxG.mouse.y < BOTTOM)
			for (card in cards) if(card.visible && card.index != cur && FlxG.mouse.overlaps(card.bg)) { inTabs = false; select(card.index); }
		if(FlxG.mouse.justPressed)
			for (i => row in tabs) if(i != tab && FlxG.mouse.overlaps(row)) { pickTab(i); FlxG.sound.play(Paths.sound('scrollMenu')); }

		var entry:AchievementEntry = selected();
		glitchTime += elapsed;
		if(entry.id == 'mm_hypno_missingno' && glitchTime > 0.07)
		{
			glitchTime = 0;
			descText.text = [for (i in 0...entry.data.description.length) FlxG.random.bool(60) ? '#@%&$$?!/01X<>'.charAt(FlxG.random.int(0, 12)) : entry.data.description.charAt(i)].join('');
		}

		if(controls.RESET && (entry.unlocked || (entry.data.maxScore > 0 && Achievements.getScore(entry.id) > 0)))
			openSubState(new ResetAchievementSubstate());
		else if(controls.ACCEPT && inTabs) inTabs = false;
		else if(controls.BACK)
		{
			leaving = true;
			FlxG.mouse.visible = false;
			FlxG.sound.play(Paths.sound('cancelMenu'));
			MusicBeatState.switchState(new MainMenuState());
		}
	}

	function placeCards()
	{
		var first:Int = Std.int(scroll / ROW) * COLS;
		var loaded:Bool = false;
		for (index in first...first + cards.length)
		{
			var card:AchievementCard = cards[index % cards.length]; // the same one as long as it's on screen
			card.visible = index < entries.length;
			if(!card.visible) continue;

			var entry:AchievementEntry = entries[index];
			card.setPosition(CARDS_X + (index % COLS) * (AchievementCard.W + 12), TOP + Std.int(index / COLS) * ROW - scroll);
			if(card.index != index) card.show(index, entry);
			card.bg.color = index != cur ? (entry.unlocked ? rarity(entry).color : 0xFF555555) : inTabs ? 0xFFAAAAAA : FlxColor.WHITE;
			card.bg.alpha = entry.unlocked || index == cur ? 1 : 0.85;
			if(card.hasIcon || (loaded && !icons.exists(secret(entry) ? '' : entry.id))) continue; // one is read a frame, so that nothing freezes
			loaded = true;
			setIcon(card.icon, entry, 72);
			card.hasIcon = card.icon.visible = true;
		}
	}

	override function destroy()
	{
		super.destroy();
		for (icon in icons) icon.graphic.destroy();
	}
}

class AchievementCard extends FlxSpriteGroup
{
	public static inline var W:Int = 314;
	static inline var H:Int = 92;
	static inline var BAR_W:Int = 204;

	public var index:Int = -1;
	public var hasIcon:Bool = false;
	public var bg:FlxSprite;
	public var icon:FlxSprite;
	var name:FlxText;
	var info:FlxText;
	var count:FlxText;
	var barBack:FlxSprite;
	var bar:FlxSprite;

	public function new()
	{
		super();
		bg = ModDownloaderState.box(W, H, 10, 0xD0000000, FlxColor.WHITE);
		add(bg);
		icon = new FlxSprite(10, 10);
		add(icon);
		name = ModDownloaderState.label(94, 9, W - 100, 16);
		name.wordWrap = true;
		name.fieldHeight = 42; // two lines at most
		add(name);
		info = ModDownloaderState.label(94, 52, BAR_W, 14);
		add(info);
		count = ModDownloaderState.label(94, 52, BAR_W, 14);
		count.alignment = RIGHT;
		add(count);
		barBack = new FlxSprite(94, 74).makeGraphic(BAR_W, 7, 0xFF303030);
		add(barBack);
		bar = new FlxSprite(94, 74).makeGraphic(BAR_W, 7, FlxColor.WHITE);
		bar.origin.set();
		add(bar);
	}

	public function show(index:Int, entry:AchievementEntry)
	{
		this.index = index;
		hasIcon = icon.visible = false;

		var rarity = AchievementsMenuState.rarity(entry);
		name.text = AchievementsMenuState.displayName(entry);
		name.color = entry.unlocked ? FlxColor.WHITE : 0xFFAAAAAA;

		var progress = entry.unlocked || AchievementsMenuState.secret(entry) ? null
			: entry.data.maxScore > 0 ? {have: Achievements.getScore(entry.id), need: entry.data.maxScore} : MegaAchievements.progress(entry.id);
		count.visible = barBack.visible = bar.visible = progress != null;
		info.text = entry.data.points > 0 ? '${rarity.name}, ${entry.data.points}' : progress == null ? rarity.name : '';
		info.color = bar.color = rarity.color;
		if(progress == null) return;
		count.text = number(progress.have) + '/' + (progress.need >= 1000000 ? '${progress.need / 1000000}M' : number(progress.need));
		bar.scale.x = FlxMath.bound(progress.have / progress.need, 0, 1);
	}

	static function number(value:Float):String
		return FlxStringUtil.formatMoney(value, false);
}

class ResetAchievementSubstate extends MusicBeatSubstate
{
	var onYes:Bool = false;
	var yesText:Alphabet;
	var noText:Alphabet;

	public function new()
	{
		super();

		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		bg.alpha = 0;
		bg.scrollFactor.set();
		add(bg);
		FlxTween.tween(bg, {alpha: 0.6}, 0.4, {ease: FlxEase.quartInOut});

		var text:Alphabet = new Alphabet(0, 180, Language.getPhrase('reset_achievement', 'Reset Achievement:'), true);
		text.screenCenter(X);
		text.scrollFactor.set();
		add(text);
		
		var state:AchievementsMenuState = cast FlxG.state;
		var text:FlxText = new FlxText(50, text.y + 90, FlxG.width - 100, AchievementsMenuState.displayName(state.selected()), 40);
		text.setFormat(Paths.font("vcr.ttf"), 40, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		text.scrollFactor.set();
		text.borderSize = 2;
		add(text);
		
		yesText = new Alphabet(0, text.y + 120, Language.getPhrase('Yes'), true);
		yesText.screenCenter(X);
		yesText.x -= 200;
		yesText.scrollFactor.set();
		for(letter in yesText.letters) letter.color = FlxColor.RED;
		add(yesText);
		noText = new Alphabet(0, text.y + 120, Language.getPhrase('No'), true);
		noText.screenCenter(X);
		noText.x += 200;
		noText.scrollFactor.set();
		add(noText);
		updateOptions();
	}

	override function update(elapsed:Float)
	{
		if(controls.BACK)
		{
			close();
			FlxG.sound.play(Paths.sound('cancelMenu'));
			return;
		}

		super.update(elapsed);

		if(controls.UI_LEFT_P || controls.UI_RIGHT_P) {
			onYes = !onYes;
			updateOptions();
		}

		if(controls.ACCEPT)
		{
			if(onYes)
			{
				var state:AchievementsMenuState = cast FlxG.state;
				var option:AchievementEntry = state.selected();

				Achievements.variables.remove(option.id);
				Achievements.achievementsUnlocked.remove(option.id);
				option.unlocked = false;
				state.refresh();
				Achievements.save();
				FlxG.save.flush();

				FlxG.sound.play(Paths.sound('cancelMenu'));
			}
			close();
			return;
		}
	}

	function updateOptions() {
		var scales:Array<Float> = [0.75, 1];
		var alphas:Array<Float> = [0.6, 1.25];
		var confirmInt:Int = onYes ? 1 : 0;

		yesText.alpha = alphas[confirmInt];
		yesText.scale.set(scales[confirmInt], scales[confirmInt]);
		noText.alpha = alphas[1 - confirmInt];
		noText.scale.set(scales[1 - confirmInt], scales[1 - confirmInt]);
		FlxG.sound.play(Paths.sound('scrollMenu'));
	}
}
#end