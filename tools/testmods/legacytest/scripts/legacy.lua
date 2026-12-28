-- What Psych Engine 0.4 to 1.0 scripts use, by the names of the version each comes from. Runs in every song of this mod; a line that says FAIL fails the run
local function test(ok, name) debugPrint((ok and 'PASS ' or 'FAIL ')..name) end
local downscroll, called = nil, {}

function onCreate()
	-- 0.4 to 0.6: settings are fields of ClientPrefs; what a song changes of them is not to last (SmokeTest compares them after it)
	downscroll = getPropertyFromClass('ClientPrefs', 'downScroll')
	setPropertyFromClass('ClientPrefs', 'downScroll', not downscroll)
	test(getPropertyFromClass('ClientPrefs', 'downScroll') == not downscroll, 'ClientPrefs of 0.6')
	test(getPropertyFromClass('backend.ClientPrefs', 'data.downScroll') == not downscroll, 'ClientPrefs of 0.7')
	setPropertyFromClass('backend.ClientPrefs', 'data.ghostTapping', not getPropertyFromClass('backend.ClientPrefs', 'data.ghostTapping'))

	makeLuaSprite('box', nil, 10, 20)
	makeGraphic('box', 50, 40, 'FF0000')
	setObjectCamera('box', 'hud')
	addLuaSprite('box', true)
	test(luaSpriteExists('box') and getProperty('box.width') == 50, 'sprites')
	makeLuaText('words', 'one', 200, 0, 0)
	addLuaText('words')
	setTextString('words', 'two')
	test(getTextString('words') == 'two' and luaTextExists('words'), 'texts')
	test(getColorFromHex('FF0000') == getColorFromHex('0xFFFF0000'), 'getColorFromHex')

	if shadersEnabled then
		initLuaShader('legacy')
		setSpriteShader('box', 'legacy')
		setShaderFloat('box', 'amount', 0.5)
		test(getShaderFloat('box', 'amount') == 0.5, 'shader')
		removeSpriteShader('box')
	end

	-- the window, by its 0.6 way in
	setPropertyFromClass('openfl.Lib', 'application.window.x', getPropertyFromClass('openfl.Lib', 'application.window.x') + 30)
end

function onCreatePost()
	called.post = true
	test(getMisses() == 0 and getScore() == 0 and getHits() == 0, 'getMisses, getScore, getHits')
	addHits(2) setMisses(3) addScore(100)
	test(getMisses() == 3 and getScore() == 100 and getHits() == 2, 'addHits, setMisses, addScore')
	setHits(0) setMisses(0) setScore(0)

	-- the chart: 5 of mine (one is held), 3 of the opponent's; which side each is on
	local mine, held, theirs, hurt, alt = 0, 0, 0, 0, 0
	for i = 0, getProperty('unspawnNotes.length') - 1 do
		local kind = getPropertyFromGroup('unspawnNotes', i, 'noteType')
		if getPropertyFromGroup('unspawnNotes', i, 'isSustainNote') then held = held + 1
		elseif getPropertyFromGroup('unspawnNotes', i, 'mustPress') then mine = mine + 1
		else theirs = theirs + 1 end
		if kind == 'Hurt Note' then hurt = hurt + 1 end
		if kind == 'Alt Animation' then alt = alt + 1 end
	end
	test(mine == 5 and theirs == 3 and held > 0, 'chart: '..mine..' mine, '..theirs..' theirs, '..held..' held')
	test(hurt == 1 and alt >= 1 and getVar('ownNotes') == 1, 'note types: '..hurt..' hurt, '..alt..' alt, '..tostring(getVar('ownNotes'))..' own')

	doTweenX('boxX', 'box', 100, 0.2, 'linear')
	runTimer('later', 0.3)
	runHaxeCode([[ setVar('fromHaxe', game.boyfriend.curCharacter); ]])
	test(getVar('fromHaxe') == 'bf', 'runHaxeCode')
	addHaxeLibrary('FlxMath', 'flixel.math')
	test(runHaxeCode('return FlxMath.bound(5, 0, 2);') == 2, 'addHaxeLibrary')
	characterPlayAnim('boyfriend', 'hey', true)
	test(getProperty('boyfriend.animation.curAnim.name') == 'hey', 'characterPlayAnim')
	test(getRandomInt(3, 3) == 3 and stringStartsWith('legacy', 'leg') and #stringSplit('a,b', ',') == 2, 'extras')
end

function onSongStart() called.start = true end
function onStepHit() called.step = true end
function onBeatHit() called.beat = true end
function onSectionHit() called.section = true end
function onUpdatePost() called.update = true end
function onSpawnNote() called.spawn = true end
function opponentNoteHit(id, direction, noteType, isSustain) called.opponent = type(direction) == 'number' end
function goodNoteHit(id, direction, noteType, isSustain) called.good = noteType ~= nil and isSustain ~= nil end -- the test plays by itself
function onTweenCompleted(tag) if tag == 'boxX' then test(getProperty('box.x') == 100, 'onTweenCompleted') called.tween = true end end
function onTimerCompleted(tag) if tag == 'later' then called.timer = true end end

local checked = false
function onUpdate()
	if checked or getSongPosition() < 3200 then return end
	checked = true
	for _, name in ipairs({'post', 'start', 'step', 'beat', 'section', 'update', 'spawn', 'opponent', 'good', 'tween', 'timer'}) do
		if not called[name] then test(false, 'callback '..name) end
	end
	test(getVar('events') == (songName == 'Legacy Test' and 'one+two;old+way;' or 'one+two;'), 'events: '..tostring(getVar('events')))
	test(bpm == 120 and curBpm == 150, 'tempo '..tostring(bpm)..' then '..tostring(curBpm))
	debugPrint('PASS all of legacy.lua ran')
end
