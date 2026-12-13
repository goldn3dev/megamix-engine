local ringKeybind = 'SPACE' --change this if you want to have a custom keybind
local botplayRingIgnore = false --if true and botplay is enabled it will ignore each ring


--dont really touch from here


local rings = 0 setVar('rings', rings)

--Whoever plays collects rings, in their own lane: Boyfriend's, or the opponent's in Play as Opponent. In multiplayer, both do
local lan, mine, theirs = false, 'bf', 'dad'
local lanes = {
	bf = {ring = 'strumLineRing', counter = 'ringCounter', txt = 'ringTxt', strums = 'playerStrums', default = 'Player'},
	dad = {ring = 'strumLineRingDad', counter = 'ringCounterDad', txt = 'ringTxtDad', strums = 'opponentStrums', default = 'Opponent'}
}

local hasBeenPressed = false --why is keyboardReleased so evil...
local swapped = false
local notPressedAny = true
local isMobileLayout = false
--a retry skips the cutscene, so the countdown starts before onCreatePost: the rings wait for it
local createdPost, ringsWaiting = false, false
function onCreatePost()
	isMobileLayout = getPropertyFromClass('flixel.FlxG', 'onMobile')
	lan = getPropertyFromClass('backend.Lan', 'connected') == true
	if getProperty('opponentPlay') then mine, theirs = 'dad', 'bf' end
	lanes[mine].on = true
	lanes[theirs].on = lan and not middlescroll --no room for it there

	makeCounter(mine)
	if lan then
		makeCounter(theirs)
		--the chart's rings are all the opponent's notes: Boyfriend's lane gets its own
		runHaxeCode([[
			import objects.Note;
			import states.PlayState;
			for (ring in game.unspawnNotes.copy()) {
				if (ring.noteType != 'Ring Note') continue;
				var copy = new Note(ring.strumTime, ring.noteData, null);
				copy.mustPress = true;
				copy.noteType = 'Ring Note';
				copy.texture = 'noteSkins/ring';
				copy.ignoreNote = copy.blockHit = true;
				copy.copyX = copy.copyAlpha = false;
				copy.scrollFactor.set();
				game.unspawnNotes.push(copy);
			}
			game.unspawnNotes.sort(PlayState.sortByTime);
		]])
	end

	createdPost = true
	if ringsWaiting then onCountdownStarted() end

	callMethod('comboGroup.setPosition', {-((screenWidth - 275) / 2), ((downscroll or isMobileLayout) and (-(screenHeight - 200)) or (screenHeight - 200))})
end

--Boyfriend's on the right, the opponent's on the left
function makeCounter(side)
	local counter, txt = lanes[side].counter, lanes[side].txt
	makeLuaSprite(counter, 'tt/Counter')
	setObjectCamera(counter, 'hud')
	addLuaSprite(counter, true)
	scaleObject(counter, 0.67, 0.67)

	local targetY = 10
	if isMobileLayout or not downscroll then
		targetY = screenHeight - getProperty(counter .. '.height') - 10
	end
	callMethod(counter .. '.setPosition', {side == 'bf' and (screenWidth - getProperty(counter .. '.width') - 40) or 40, targetY})

	makeLuaText(txt, '0')
	setTextSize(txt, 60)
	setTextColor(txt, 'FDC93A')
	setTextBorder(txt, 3, '862800')
	setTextFont(txt, 'EurostileTBla.ttf')
	setProperty(txt .. '.antialiasing', getPropertyFromClass('backend.ClientPrefs', 'data.antialiasing'))
	setObjectCamera(txt, 'hud')
	addLuaText(txt)

	callMethod(txt .. '.setPosition', {getProperty(counter .. '.x') + 76, getProperty(counter .. '.y') - 6})
end

function usesMobileLayout()
	return getPropertyFromClass('backend.ClientPrefs', 'data.middleScroll') and getPropertyFromClass('backend.ClientPrefs', 'data.middlescrollType') == 'mobile'
end

--a side's arrows, making room for its ring, where a side's usually are
function placeLane(side, where)
	local lane = lanes[side]
	for i = 0,3 do
		setProperty(lane.strums .. '.members['..i..'].x', _G['default'..where..'StrumX'..i] + (lane.on and (56 * round((i > 1 and (i + 1) or i) - 2, -1, 1)) or 0))
	end
	if lane.on then setProperty(lane.ring .. '.x', _G['default'..where..'StrumX1'] + 50) end
end

function onCountdownStarted()
	if not createdPost then ringsWaiting = true return end
	makeRing('bf')
	makeRing('dad')
end

function makeRing(side)
	local ring = lanes[side].ring
	if not lanes[side].on then return end

	makeAnimatedLuaSprite(ring, 'noteSkins/ring', 0, defaultPlayerStrumY2)
	scaleObject(ring, 0.7, 0.7)
	if usesMobileLayout() then
		setProperty(ring .. '.x', (screenWidth - getProperty(ring .. '.width')) / 2)
	else
		placeLane(side, lanes[side].default)
	end
	--drawn with the arrows; the opponent's is last, as songs count on the others' places
	addToGroup('strumLineNotes', ring, side == 'bf' and 6 or -1)

	addAnimationByPrefix(ring, 'pressed', 'note circle', 24, false)
	addAnimationByPrefix(ring, 'confirm', 'ring confirm', 18, false)
	addAnimationByPrefix(ring, 'static', 'arrowRING', 24, false)
	ringAnim('static', 0, side)

	setProperty(ring .. '.alpha', 0)
	if getProperty('skipArrowStartTween') == false then
		startTween('daringstarting' .. side, ring, {alpha = 1}, 1, {ease = 'circOut'})
	else
		setProperty(ring .. '.alpha', 1)
	end
end

--whose ring a note is
function ringSide(i)
	if not lan then return mine end
	return getProperty('notes.members['..i..'].mustPress') and 'bf' or 'dad'
end

function onUpdatePost(e)
	for i = getProperty('notes.length')-1, 0, -1 do --a ring hit is taken out
		if getProperty('notes.members['..i..'].noteType') == 'Ring Note' then
			local side = ringSide(i)
			if lanes[side].on then
				setProperty('notes.members['..i..'].x', getProperty(lanes[side].ring .. '.x'))
			else
				setProperty('notes.members['..i..'].visible', false)
			end

			--RING HIT
			if side == mine and getProperty('notes.members['..i..'].strumTime') - getPropertyFromClass('backend.Conductor', 'safeZoneOffset') * (getProperty('cpuControlled') and 0 or 0.7) <= getSongPosition()
			and getProperty('notes.members['..i..'].active') then
				if keyboardJustPressed(ringKeybind) or (getProperty('cpuControlled') and not botplayRingIgnore) then
					ringAnim('confirm', (getProperty('cpuControlled') == false and 0 or (stepCrochet * 1.25 / 1000 / playbackRate)), mine)
					ringHit(i)
					hasBeenPressed = true
				end
			end
		end
	end

	if not getProperty('cpuControlled') then
		if keyboardJustPressed(ringKeybind) and getProperty(lanes[mine].ring .. '.animation.curAnim.name') ~= 'confirm' then
			ringAnim('pressed', 0, mine)
			hasBeenPressed = true
		end

		--[[if keyboardReleased(ringKeybind) then
			ringAnim('static')
			debugPrint('huh')
		end]]

		if not keyboardPressed(ringKeybind) and hasBeenPressed then
			ringAnim('static', 0, mine)
			hasBeenPressed = false
		end
	end

	for side, lane in pairs(lanes) do
		if (lane.resetAnim or 0) > 0 then
			lane.resetAnim = lane.resetAnim - e
			if lane.resetAnim <= 0 then ringAnim('static', 0, side) end
		end
	end
end

function noteMiss(id,nd,nt,isn)
	if mine == 'bf' then missed(isn) end
end

function opponentNoteMiss(id,nd,nt,isn)
	if mine == 'dad' then missed(isn) end
end

function missed(isn)
	if rings > 0 then
		addHealth((mine == 'bf' and 0.1 or -0.1) * healthLossMult) --it's Boyfriend's health here
	end
	if isn then return end
	updateRingCounter(-1)
end

--Ring Functions

function ringHit(id)
	playSound('Ringer', 0.5)
	if notPressedAny then notPressedAny = false end
	updateRingCounter(1, getProperty('notes.members['..id..'].strumTime'))
	takeRing(id)
	callOnScripts('ringHit', {id})
end

function takeRing(id)
	setProperty('notes.members['..id..'].wasGoodHit', true)
	setProperty('notes.members['..id..'].active', false)
	setProperty('notes.members['..id..'].visible', false)
	removeFromGroup('notes', id)
end

function updateRingCounter(add, time)
	rings = math.min(math.max(getVar('rings') + add, 0), 99)
	setVar('rings', rings)
	setTextString(lanes[mine].txt, tostring(rings))
	if lan then callMethodFromClass('backend.Lan', 'sendRing', {rings, time or -1}) end

	callOnScripts('updateRingCounter', {add})
end

--Multiplayer: the other player has this many now, from the ring at this time (-1 if it isn't one they hit)
function onRivalRing(count, time)
	setTextString(lanes[theirs].txt, tostring(count))
	if time < 0 or not lanes[theirs].on then return end
	ringAnim('confirm', 0.2, theirs)
	for i = getProperty('notes.length')-1, 0, -1 do
		if getProperty('notes.members['..i..'].noteType') == 'Ring Note' and ringSide(i) == theirs and math.abs(getProperty('notes.members['..i..'].strumTime') - time) < 2 then
			takeRing(i)
			return
		end
	end
end

function ringAnim(anim, time, side)
	local ring = lanes[side].ring
	playAnim(ring, anim, true)
	lanes[side].resetAnim = time

	--fix offset
	local strumRingOffset = {
		['pressed'] = {x = 2, y = 2},
		['confirm'] = {x = 20, y = 20},
		['static'] = {x = 0, y = 0}
	}

	callMethod(ring .. '.offset.set', {22.5 + strumRingOffset[anim].x, 22.5 + strumRingOffset[anim].y})
end

function onPause()
	if not getProperty('cpuControlled') then
		local ring = lanes[mine].ring
		if getProperty(ring .. '.animation.curAnim') ~= nil and getProperty(ring .. '.animation.curAnim.name') ~= 'static' then
			ringAnim('static', 0, mine)
		end
	end
end

function onEvent(n,v1,v2)
	if n == 'Knux' then
		swapped = not swapped
		triggerEvent("Flip Health Bar", '', '')
		if middlescroll or getProperty('opponentPlay') then return end --playing as Knuckles, your side is already his
		placeLane('bf', swapped and 'Opponent' or 'Player')
		placeLane('dad', swapped and 'Player' or 'Opponent')
		runTimer('danote', 0.15, 10)
	end
end

function onTimerCompleted(t, l, ll)
	if t == 'danote' then
		local i = ((l - ll) - 1) % 5

		cancelTween('notemove'..i)
		noteTweenY('notemove'..i, i + 4, _G['defaultPlayerStrumY'..(i > 1 and (i - 1) or i)] + ((l - ll) < 6 and -30 or 0), 1.1, 'cubeInOut')
	end
end

function round(number, min, max)
	return math.max(min, math.min(max, number))
end

function lerp(a, b, t)
	return a + t * (b - a)
end

function onBeatHit()
	if curBeat >= 1300 and not getProperty('cpuControlled') and not getProperty('practiceMode') and notPressedAny then
		runHaxeCode([[
			import backend.EXEAchievements;
			EXEAchievements.unlock('rings');
			EXEAchievements.save();
		]])
	end
end