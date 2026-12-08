--[[
	ok ill be real for a second

	i know that i can use source for all of this but im just way too used to lua lmfao
	i'll use source if i cant change something properly in here, but as it stands, at least 99% of the song is made in lua lol!!!
	this mod mostly has it's own exe for the screen resolution and the custom menus, that's abt it

	i know websites dont give a fuck, but hey, fnf community:
	please don't "port" this.
	it's already in psych, there's no need to "port" it at all, unless you're making it available to another platform like mac (somehow)
	cheers

	mobile ports, u can do ur thing, but just warning you it's not gonna really work cuz the game demands a lower screen res for the hud to function properly
	plus shaders are a thing used in this song
	be warned that it may look broken :)

	ok if you bothered to read this and listen to it ur a real one, cheers.

	-- snow
--]]


-- chara's attacks (i could've really done this in an event but oh well)
local attack = false
local attackbig = false
local attacksmall = false
local attackfast = false
local attackbigfast = false
local attacksmallfast = false

local ending = false

local canPause = true


-- just lets me know which attack anims to play
local battle = false

-- for the save/load part, gives the effect of the health resetting, very awesome
local savehealth = 1

--grabs origin point of window
windowOriginX = 0
windowOriginY = 0

--window shaking
windowShake = false
windowShakeReset = true

function onCreate()

	addHaxeLibrary('Lib', 'openfl')

	windowOriginX = getPropertyFromClass('openfl.Lib','application.window.x')
	windowOriginY = getPropertyFromClass('openfl.Lib','application.window.y')

	-- force shaders on, sorry guys, the mirror mechanic is tied to shaders, i can't flip the camera in lua (and idk how to do it in source lol)
	-- dont worry these settings dont carry to other psych versions, hence im forcing em on. :)
	setPropertyFromClass('backend.ClientPrefs', 'data.shaders', true)

	-- gonna precache any textboxes i add cuz they're done very poorly and may lag low-ends lol
	precacheImage('textbox/textbox1')
	precacheImage('textbox/textbox2')
	precacheImage('textbox/textbox3')
	precacheImage('textbox/textbox4')
	precacheImage('textbox/textbox5')
	precacheImage('textbox/textbox6')

	--init all shaders
	initLuaShader('glitch')
	makeLuaSprite('tempSprite')
	setSpriteShader('tempSprite', 'glitch')

	runHaxeCode([[
	game.initLuaShader('mirrorMode');
	]])

	-- LOAD THE SHADERS, THEN IMMEDIATELY TURN THEM OFF TO PREVENT LAG MID-SONG
	runHaxeCode([[
		var shader0 = game.createRuntimeShader('mirrorMode');
		game.camGame.setFilters([new ShaderFilter(shader0), new ShaderFilter(game.getLuaObject('tempSprite').shader)]);
		game.camHUD.setFilters([new ShaderFilter(shader0), new ShaderFilter(game.getLuaObject('tempSprite').shader)]);
		game.camOther.setFilters([new ShaderFilter(shader0), new ShaderFilter(game.getLuaObject('tempSprite').shader)]);
	]])

	-- are you on easy? this checks it.
	if not downscroll then
		if not easyMode then
			makeLuaSprite('hud', 'hud', 0, 0);
		else
			makeLuaSprite('hudEasy', 'hudEasy', 0, 0);
		end
	else
		if not easyMode then
			makeLuaSprite('hud', 'hud', 0, -600);
		else
			makeLuaSprite('hudEasy', 'hudEasy', 0, -600);
		end
	end

	if not easyMode then
		setObjectCamera('hud', 'hud')
		addLuaSprite('hud', false);
		setProperty('hud.antialiasing', false)
	else
		setObjectCamera('hudEasy', 'hud')
		addLuaSprite('hudEasy', false);
		setProperty('hudEasy.antialiasing', false)
	end	

	--shoutouts to sammu for the full combo idea
	if not downscroll then
		makeLuaSprite('fc', 'fc', 0, 0);
	else
		makeLuaSprite('fc', 'fc', 0, -600);
	end
	setObjectCamera('fc', 'hud')
	addLuaSprite('fc', false);
	setProperty('fc.antialiasing', false)

	makeLuaSprite('FILE3LOAD', 'FILE3LOAD', 0, 0);
	setObjectCamera('FILE3LOAD', 'hud')
	addLuaSprite('FILE3LOAD', false);
	setProperty('FILE3LOAD.antialiasing', false)
	setProperty('FILE3LOAD.visible', false)

	-- background shit
	makeLuaSprite('CharaBG', 'CharaBG', -100, 1400);
	setLuaSpriteScrollFactor('CharaBG', 1, 1);
	scaleObject('CharaBG', 0.625, 0.625);
	addLuaSprite('CharaBG', false);
	setProperty('CharaBG.antialiasing', false)

	makeLuaSprite('CharaBG3', 'CharaBG3', -175, 1250);
	setLuaSpriteScrollFactor('CharaBG3', 1, 1);
	scaleObject('CharaBG3', 0.625, 0.625);
	addLuaSprite('CharaBG3', false);
	setProperty('CharaBG3.antialiasing', false)
	setProperty('CharaBG3.alpha', 0)

	makeLuaSprite('BLACKGAME', 'CharaBG4', 0, 0);
	scaleObject('BLACKGAME', 1, 1);
	setObjectOrder('BLACKGAME', getObjectOrder('dadGroup')+5)
	setProperty('BLACKGAME.alpha', 0)
	addLuaSprite('BLACKGAME', false);

	makeLuaSprite('Gradient', 'gradient', -100, 1550);
	setLuaSpriteScrollFactor('Gradient', 1, 1);
	scaleObject('Gradient', 1, 1);
	addLuaSprite('Gradient', false);
	setProperty('Gradient.antialiasing', false)
	doTweenY('gradientA', 'Gradient', 1700, 1, 'quadInOut')
	setProperty('Gradient.visible', false)

	makeLuaSprite('RED', 'red', -100, 1400);
	scaleObject('RED', 1, 1);
	setProperty('RED.alpha', 0)
	addLuaSprite('RED', false);

	--extra shit
	if not downscroll then
		makeLuaText('healthTxt', '99', 0, 635, 637)
	else
		makeLuaText('healthTxt', '99', 0, 635, 36)
	end
	setTextSize('healthTxt', 37, 37)
	setTextBorder('healthTxt', 2.2, "000000")
	setScrollFactor('healthTxt', 0, 0)
	setTextFont('healthTxt', 'UThud.ttf')
	setTextColor('healthTxt' , 'FFFFFF')
	setTextWidth('healthTxt','100')
	setTextAlignment('healthTxt','center')
	setProperty('healthTxt.antialiasing', false)
	addLuaText('healthTxt', false)
	setObjectCamera('healthTxt', 'hud')

	makeLuaSprite('BLACK', 'CharaBG4', 0, 0);
	scaleObject('BLACK', 1, 1);
	setObjectCamera('BLACK', 'other')
	setProperty('BLACK.alpha', 0)
	addLuaSprite('BLACK', true);

	makeLuaSprite('SOUL', 'SOUL', 730, 420);
	scaleObject('SOUL', 2, 2);
	setObjectCamera('SOUL', 'other')
	setProperty('SOUL.alpha', 0)
	addLuaSprite('SOUL', true);
	setProperty('SOUL.antialiasing', false)


	-- textboxes
	if not downscroll then
		makeAnimatedLuaSprite('textbox1', 'textbox/textbox1', 40, 450)
	else
		makeAnimatedLuaSprite('textbox1', 'textbox/textbox1', 40, 30)
	end
	setObjectCamera('textbox1', 'other')
	addAnimationByPrefix('textbox1', 'line1', 'line1', 48, false)
	addAnimationByPrefix('textbox1', 'line2', 'line2', 48, false)
	objectPlayAnimation('textbox1', 'line1')
	scaleObject('textbox1', 1.5, 1.5)
	setProperty('textbox1.antialiasing', false)
	setProperty('textbox1.alpha', 0)
	addLuaSprite('textbox1', true)

	if not downscroll then
		makeAnimatedLuaSprite('textbox2', 'textbox/textbox2', 40, 450)
	else
		makeAnimatedLuaSprite('textbox2', 'textbox/textbox2', 40, 30)
	end
	setObjectCamera('textbox2', 'other')
	addAnimationByPrefix('textbox2', 'line1', 'line1', 36, false)
	addAnimationByPrefix('textbox2', 'line2', 'line2', 36, false)
	addAnimationByPrefix('textbox2', 'line3', 'line3', 36, false)
	objectPlayAnimation('textbox2', 'line1')
	scaleObject('textbox2', 1.5, 1.5)
	setProperty('textbox2.antialiasing', false)
	setProperty('textbox2.alpha', 0)
	addLuaSprite('textbox2', true)

	if not downscroll then
		makeAnimatedLuaSprite('textbox3', 'textbox/textbox3', 40, 450)
	else
		makeAnimatedLuaSprite('textbox3', 'textbox/textbox3', 40, 30)
	end
	setObjectCamera('textbox3', 'other')
	addAnimationByPrefix('textbox3', 'line1', 'line1', 24, false)
	objectPlayAnimation('textbox3', 'line1')
	scaleObject('textbox3', 1.5, 1.5)
	setProperty('textbox3.antialiasing', false)
	setProperty('textbox3.alpha', 0)
	addLuaSprite('textbox3', true)


	if not downscroll then
		makeAnimatedLuaSprite('textbox4', 'textbox/textbox4', 40, 450)
	else
		makeAnimatedLuaSprite('textbox4', 'textbox/textbox4', 40, 30)
	end
	setObjectCamera('textbox4', 'other')
	addAnimationByPrefix('textbox4', 'line1', 'line1', 24, false)
	addAnimationByPrefix('textbox4', 'line2', 'line2', 24, false)
	objectPlayAnimation('textbox4', 'line1')
	scaleObject('textbox4', 1.5, 1.5)
	setProperty('textbox4.antialiasing', false)
	setProperty('textbox4.alpha', 0)
	addLuaSprite('textbox4', true)


	if not downscroll then
		makeAnimatedLuaSprite('textbox5', 'textbox/textbox5', 40, 450)
	else
		makeAnimatedLuaSprite('textbox5', 'textbox/textbox5', 40, 30)
	end
	setObjectCamera('textbox5', 'other')
	addAnimationByPrefix('textbox5', 'line1', 'line1', 24, false)
	addAnimationByPrefix('textbox5', 'line2', 'line2', 24, false)
	objectPlayAnimation('textbox5', 'line1')
	scaleObject('textbox5', 1.5, 1.5)
	setProperty('textbox5.antialiasing', false)
	setProperty('textbox5.alpha', 0)
	addLuaSprite('textbox5', true)


	if not downscroll then
		makeAnimatedLuaSprite('textbox6', 'textbox/textbox6', 40, 450)
	else
		makeAnimatedLuaSprite('textbox6', 'textbox/textbox6', 40, 30)
	end
	setObjectCamera('textbox6', 'other')
	addAnimationByPrefix('textbox6', 'line1', 'line1', 24, false)
	objectPlayAnimation('textbox6', 'line1')
	scaleObject('textbox6', 1.5, 1.5)
	setProperty('textbox6.antialiasing', false)
	setProperty('textbox6.alpha', 0)
	addLuaSprite('textbox6', true)

	-- ending 9's

	makeAnimatedLuaSprite('slice', 'slice', 380, 0);
	addAnimationByPrefix('slice', 'slice', 'slice', 12, false)
	setObjectCamera('slice', 'other')
	setProperty('slice.antialiasing', false)
	scaleObject('slice', 7, 7);
	setProperty('slice.visible', false)
	addLuaSprite('slice', true);

	makeLuaSprite('99999', '99999', 0, 0);
	setObjectCamera('99999', 'hud')
	setProperty('99999.antialiasing', false)
	scaleObject('99999', 1.5, 1.5);
	setProperty('99999.visible', false)
	addLuaSprite('99999', true);
end

function onCreatePost()

	-- remove precache shaders from onCreate
	runHaxeCode([[
		game.camGame.setFilters([]);
		game.camHUD.setFilters([]);
		game.camOther.setFilters([]);
	]])

	-- start at "full hp"
	setProperty('health', 2)

	triggerEvent('Camera Follow Pos' , '700', '1900')
	setProperty('cameraSpeed', 999)

	-- i know i have gf sprites but nahhhh not gonna use them lmfao
	setProperty('gf.visible', false)


	-- JUST IN CASE THE CHART FAILS TO UPDATE THESE IDK I BROKE A LOT OF THE SOURCE LOL!!!
	setPropertyFromClass('substates.GameOverSubstate', 'characterName', 'nobody');
	setPropertyFromClass('substates.GameOverSubstate', 'deathSoundName', 'silence');
	setPropertyFromClass('substates.GameOverSubstate', 'loopSoundName', 'silence');
	setPropertyFromClass('substates.GameOverSubstate', 'endSoundName', 'silence');
end

function onUpdate(elapsed)

	if windowShaking == true then
		if windowShake == true then
			windowShakeReset = false
			setPropertyFromClass('openfl.Lib','application.window.x', windowOriginX + getRandomFloat(-15,15))
			setPropertyFromClass('openfl.Lib','application.window.y', windowOriginY + getRandomFloat(-15,15))
		else
			if windowShakeReset == false then
				setPropertyFromClass('openfl.Lib','application.window.x', windowOriginX)
				setPropertyFromClass('openfl.Lib','application.window.y', windowOriginY)
				windowShakeReset = true
			end
		end
	end

	-- fix the hud behind notes (why is that the default grrrr!!)
	if not easyMode then
		setObjectOrder('hud', getObjectOrder('notes')+99)
	else
		setObjectOrder('hudEasy', getObjectOrder('notes')+99)
	end
	if misses == 0 then
		setObjectOrder('fc', getObjectOrder('notes')+99)
	else
		removeLuaSprite('fc')
	end
	setObjectOrder('FILE3LOAD', getObjectOrder('notes')+99)
	setObjectOrder('healthTxt', getObjectOrder('notes')+99)
	setObjectOrder('99999', getObjectOrder('notes')+9999)

	-- health text stuff, basically stopping it from printing 100 and capping it at 99
	if ending == false then
		if getProperty('healthBar.percent') >= 99 then
			setTextString('healthTxt', 99);
		elseif getProperty('healthBar.percent') >= 10 and getProperty('healthBar.percent') < 99 then
			setTextString('healthTxt', math.floor(getProperty('healthBar.percent')));
		elseif getProperty('healthBar.percent') < 10 then
			setTextString('healthTxt', '0'..math.floor(getProperty('healthBar.percent')));
		end

		if (getProperty('healthBar.percent')) >= 99 and (getProperty('healthBar.percent')) < 100  then
			-- makes sure 99 is the max
			setProperty('health', 2)
		end

		if (getProperty('healthBar.percent')) >= 0 and (getProperty('healthBar.percent')) < 1  then
			-- gets rid of the "fake 0 HP"
			setProperty('health', -999)
		end
	end
	
	-- stops the camera doin it's bouncy thing, looks rlly bad on pixel art so yea no
	setProperty('camZooming', false)

	-- no more fnf hud boooo
	setProperty('iconP1.alpha', 0)
	setProperty('iconP2.alpha', 0)
	setObjectOrder('healthBar', -999)
	setProperty('healthBar.x', 473)
	if not downscroll then
		setProperty('healthBar.y', 634)
	else
		setProperty('healthBar.y', 33)
	end
	setProperty('healthBar.alpha', 1)
	setProperty('healthBar.flipX', true)
	setProperty('healthBarBG.alpha', 0)
	setProperty('scoreTxt.alpha', 0)	
	setProperty('showRating', false)
	setProperty('showComboNum', false)
	setProperty('timeBar.alpha', 0)
	setProperty('timeBarBG.alpha', 0)
	setProperty('timeTxt.alpha', 0)
	setTextString("botplayTxt", "")


	-- detects if an attack is happening (again, could've done events but oh fucking well)
	if attacksmall == true then
		attacksmall = false
		runTimer('CHARASTABBYSMALL', 0.2)
		triggerEvent('Play Animation', 'chara attack','dad')
	end

	if attack == true then
		attack = false
		runTimer('CHARASTABBY', 0.2)
		triggerEvent('Play Animation', 'chara attack','dad')
	end

	if attackbig == true then
		attackbig = false
		runTimer('CHARASTABBYBIG', 0.2)
		triggerEvent('Play Animation', 'chara attack','dad')
	end

	--fast variants (for syncing with 180bpm)

	if attacksmallfast == true then
		attacksmallfast = false
		runTimer('CHARASTABBYSMALLFAST', 0.2)
		triggerEvent('Play Animation', 'chara attack','dad')
	end

	if attackfast == true then
		attackfast = false
		runTimer('CHARASTABBYFAST', 0.2)
		triggerEvent('Play Animation', 'chara attack','dad')
	end

	if attackbigfast == true then
		attackbigfast = false
		runTimer('CHARASTABBYBIGFAST', 0.2)
		triggerEvent('Play Animation', 'chara attack','dad')
	end
end

function onStepHit() -- STEP EVENTS, BASICALLY THE BACKBONE OF THE SONG

	-- cool intro intro battle sprites
	if curStep == 124 then
		playSound('click', 0.8)
		setProperty('BLACK.alpha', 1)
		setProperty('SOUL.alpha', 1)
	end
	if curStep == 125 then
		playSound('click', 0.8)
		setProperty('BLACK.alpha', 0)
		setProperty('SOUL.alpha', 0)
		setProperty('CharaBG.alpha', 0.5)
	end
	if curStep == 126 then
		playSound('click', 0.8)
		setProperty('BLACK.alpha', 1)
		setProperty('SOUL.alpha', 1)
	end
	if curStep == 127 then
		playSound('click', 0.8)
		setProperty('BLACK.alpha', 0)
		setProperty('SOUL.alpha', 0)
		setProperty('CharaBG.alpha', 0)
	end

	if curStep == 128 then
		playSound('battleStart', 1)
		cameraFlash('camOther','ffffff', 0.5)
		triggerEvent('Change Character', 'bf','bfUTbattle')
		triggerEvent('Change Character', 'dad','charabattle')
		battle = true
	end

	if curStep == 254 then
		attack = true
	end


	if curStep == 378 then
		attack = true
	end

	if curStep == 400 then
		objectPlayAnimation('textbox1', 'line1')
		setProperty('textbox1.alpha', 1)
	end

	if curStep == 407 then
		objectPlayAnimation('textbox1', 'line2')
		setProperty('textbox1.alpha', 1)
	end

	if curStep == 416 then
		removeLuaSprite('textbox1')
	end

	--back to overworld (1)
	if curStep == 448 then
		battle = false
		cameraFlash('camGame','ffffff', 0.5)
		triggerEvent('Change Character', 'bf','bfpixelUT')
		triggerEvent('Change Character', 'dad','chara')
		setProperty('CharaBG.alpha', 1)
	end

	if curStep == 498 then
		attack = true
	end
	
	-- cool zoom part woaa
	if curStep == 624 then
		triggerEvent('Camera Follow Pos' , '600', '1900')
		doTweenZoom('ZOOOOM', 'camGame', 1.25, 0.001, 'quadOut')
		triggerEvent('Change Character', 'dad','charaangry')
		triggerEvent('Screen Shake' , '1.55, 0.005', '1.55, 0.003')
	end
	
	if curStep == 632 then
		triggerEvent('Camera Follow Pos' , '500', '1900')
		doTweenZoom('ZOOOOM', 'camGame', 1.5, 0.001, 'quadOut')
	end

	if curStep == 634 then
		attack = true
	end

	if curStep == 640 then
		triggerEvent('Camera Follow Pos' , '700', '1900')
		doTweenZoom('ZOOOOM', 'camGame', 1, 0.001, 'quadOut')
		triggerEvent('Change Character', 'dad','chara')
	end

	if curStep == 698 then
		attack = true
	end

	if curStep == 714 then
		attacksmall = true
	end

	if curStep == 738 then
		attacksmall = true
	end

	if curStep == 828 then
		doTweenZoom('ZOOOOM', 'camGame', 1.5, 0.001, 'quadOut')
		triggerEvent('Camera Follow Pos' , '500', '1900')
		triggerEvent('Play Animation', 'chara menacing','dad')
	end

	if curStep == 832 then
		triggerEvent('Camera Follow Pos' , '700', '1900')
		doTweenZoom('ZOOOOM', 'camGame', 1, 0.01, 'quadOut')
		triggerEvent('Change Character', 'dad','chara')
	end

	if curStep == 834 then
		attacksmall = true
	end

	if curStep == 882 then
		attacksmall = true
	end

	if curStep == 928 then
		--bpm 180 (they angy now)
		triggerEvent('Camera Follow Pos' , '500', '1900')
		doTweenZoom('ZOOOOM', 'camGame', 1.5, 0.01, 'quadOut')
		cameraFlash('camGame','ff0000', 0.5)
		triggerEvent('Change Character', 'dad','charaangry')
		setProperty('CharaBG3.alpha', 1)
		setProperty('CharaBG.alpha', 0)
		triggerEvent('Screen Shake' , '4, 0.005', '4, 0.003')
	end

	if curStep == 960 then
		triggerEvent('Camera Follow Pos' , '900', '1900')
	end

	if curStep == 1022 then
		triggerEvent('Camera Follow Pos' , '500', '1900')
	end

	
	if curStep == 1024 then
		triggerEvent('Camera Follow Pos' , '700', '1900')
		doTweenZoom('ZOOOOM', 'camGame', 1, 0.01, 'quadOut')
		cameraFlash('camGame','ff0000', 0.5)
	end

	if curStep == 1050 then
		attacksmallfast = true
	end

	if curStep == 1066 then
		attacksmallfast = true
	end

	if curStep == 1182 then
		attackbigfast = true
	end

	if curStep == 1224 then
		-- SAVE/LOAD PART, I COULD'VE MADE THIS BETTER BUT OH WELL
		savehealth = getProperty('health')
		setProperty('health', savehealth)
		triggerEvent('Camera Follow Pos' , '500', '1900')
		doTweenZoom('ZOOOOM', 'camGame', 1.5, 0.01, 'quadOut')
	end

	if curStep == 1225 then
		setProperty('cameraSpeed', 1)
	end

	if curStep == 1226 then
		triggerEvent('Camera Follow Pos' , '900', '1900')
	end

	if curStep == 1232 then
		setProperty('health', savehealth)
		runTimer('LOADFILE3', 0.5)
		setProperty('FILE3LOAD.visible', true)
		triggerEvent('Change Character', 'dad','charasave')
		triggerEvent('Play Animation', 'charaload','dad')
		setProperty('cameraSpeed', 999)
		triggerEvent('Camera Follow Pos' , '500', '1900')
	end

	if curStep == 1233 then
		setProperty('cameraSpeed', 1)
	end

	if curStep == 1234 then
		triggerEvent('Camera Follow Pos' , '900', '1900')
	end

	if curStep == 1240 then
		setProperty('health', savehealth)
		runTimer('LOADFILE3', 0.5)
		setProperty('FILE3LOAD.visible', true)
		triggerEvent('Play Animation', 'charaload','dad')
		setProperty('cameraSpeed', 999)
		triggerEvent('Camera Follow Pos' , '500', '1900')
	end

	if curStep == 1241 then
		setProperty('cameraSpeed', 1)
	end

	if curStep == 1242 then
		triggerEvent('Camera Follow Pos' , '900', '1900')
	end

	if curStep == 1248 then
		setProperty('health', savehealth)
		runTimer('LOADFILE3', 0.5)
		setProperty('FILE3LOAD.visible', true)
		triggerEvent('Play Animation', 'charaload','dad')
		setProperty('cameraSpeed', 999)
		triggerEvent('Camera Follow Pos' , '500', '1900')
	end

	if curStep == 1249 then
		setProperty('cameraSpeed', 1)
	end

	if curStep == 1250 then
		triggerEvent('Camera Follow Pos' , '900', '1900')
	end

	if curStep == 1256 then
		setProperty('health', savehealth)
		runTimer('LOADFILE3', 0.5)
		setProperty('FILE3LOAD.visible', true)
		triggerEvent('Play Animation', 'charaload','dad')
		setProperty('cameraSpeed', 999)
		triggerEvent('Camera Follow Pos' , '500', '1900')
	end

	if curStep == 1257 then
		setProperty('cameraSpeed', 1)
	end

	if curStep == 1258 then
		triggerEvent('Camera Follow Pos' , '900', '1900')
	end

	if curStep == 1264 then
		setProperty('health', savehealth)
		runTimer('LOADFILE3', 0.5)
		setProperty('FILE3LOAD.visible', true)
		triggerEvent('Play Animation', 'charaload','dad')
		setProperty('cameraSpeed', 999)
		triggerEvent('Camera Follow Pos' , '500', '1900')
	end

	if curStep == 1265 then
		setProperty('cameraSpeed', 1)
	end

	if curStep == 1266 then
		triggerEvent('Camera Follow Pos' , '900', '1900')
	end

	if curStep == 1272 then
		setProperty('health', savehealth)
		runTimer('LOADFILE3', 0.5)
		setProperty('FILE3LOAD.visible', true)
		triggerEvent('Play Animation', 'charaload','dad')
		setProperty('cameraSpeed', 999)
		triggerEvent('Camera Follow Pos' , '500', '1900')
	end

	if curStep == 1273 then
		setProperty('cameraSpeed', 1)
	end

	if curStep == 1274 then
		triggerEvent('Camera Follow Pos' , '900', '1900')
	end

	if curStep == 1280 then
		setProperty('health', savehealth)
		runTimer('LOADFILE3', 0.5)
		setProperty('FILE3LOAD.visible', true)
		triggerEvent('Play Animation', 'charaload','dad')
		setProperty('cameraSpeed', 999)
		triggerEvent('Camera Follow Pos' , '500', '1900')
	end

	if curStep == 1281 then
		setProperty('cameraSpeed', 1)
	end

	if curStep == 1282 then
		triggerEvent('Camera Follow Pos' , '900', '1900')
	end

	if curStep == 1288 then
		setProperty('health', savehealth)
		runTimer('LOADFILE3', 0.5)
		setProperty('FILE3LOAD.visible', true)
		triggerEvent('Play Animation', 'charaload','dad')
		setProperty('cameraSpeed', 999)
		triggerEvent('Camera Follow Pos' , '500', '1900')
	end

	if curStep == 1289 then
		setProperty('cameraSpeed', 1)
	end

	if curStep == 1290 then
		triggerEvent('Camera Follow Pos' , '900', '1900')
	end

	if curStep == 1296 then
		-- ok save/load ended, very poorly done LOL but it works!!!!
		triggerEvent('Change Character', 'dad','chara')
		triggerEvent('Camera Follow Pos' , '700', '1900')
		doTweenZoom('ZOOOOM', 'camGame', 1, 1, 'quadOut')
	end

	if curStep == 1312 then
		-- if you sucked at the load part enough, chara wont compliment you cuz you'll die 2 seconds later lmfao
		if not easyMode then
			if getProperty('healthBar.percent') >= 20 then
				objectPlayAnimation('textbox2', 'line1')
				setProperty('textbox2.alpha', 1)
			end
		else
			if getProperty('healthBar.percent') >= 15 then
				objectPlayAnimation('textbox2', 'line1')
				setProperty('textbox2.alpha', 1)
			end
		end
	end

	if curStep == 1324 then
		objectPlayAnimation('textbox2', 'line2')
	end

	if curStep == 1340 then
		objectPlayAnimation('textbox2', 'line3')
	end

	if curStep == 1349 then
		attacksmallfast = true
	end

	if curStep == 1356 then
		removeLuaSprite('textbox2')
	end

	--battle scene 2
	if curStep == 1520 then
		triggerEvent('Change Character', 'dad','charaangry')
		objectPlayAnimation('textbox3', 'line1')
		setProperty('textbox3.alpha', 1)
	end

	--battle scene 2
	if curStep == 1548 then
		removeLuaSprite('textbox3')
		playSound('click', 1)
		setProperty('BLACK.alpha', 1)
		setProperty('SOUL.alpha', 1)
	end
	if curStep == 1549 then
		playSound('click', 1)
		setProperty('BLACK.alpha', 0)
		setProperty('SOUL.alpha', 0)
		setProperty('CharaBG3.alpha', 0.5)
	end
	if curStep == 1550 then
		playSound('click', 1)
		setProperty('BLACK.alpha', 1)
		setProperty('SOUL.alpha', 1)
	end
	if curStep == 1551 then
		playSound('click', 1)
		setProperty('BLACK.alpha', 0)
		setProperty('SOUL.alpha', 0)
		setProperty('CharaBG3.alpha', 0)
	end

	if curStep == 1552 then
		playSound('battleStart', 1)
		cameraFlash('camOther','ffffff', 0.5)
		triggerEvent('Change Character', 'bf','bfUTbattle')
		triggerEvent('Change Character', 'dad','charabattleangy')
		battle = true
		setProperty('Gradient.visible', true)
	end

	if curStep == 1574 then
		attackfast = true
	end

	if curStep == 1638 then
		attackfast = true
	end

	if curStep == 1734 then
		attackfast = true
	end

	if curStep == 1822 then
		attackfast = true
	end

	if curStep == 1866 then
		attackbigfast = true
	end

	--overworld 2
	if curStep == 1872 then
		battle = false
		cameraFlash('camGame','ffffff', 0.5)
		triggerEvent('Change Character', 'bf','bfpixelUT')
		triggerEvent('Change Character', 'dad','charaangry')
		setProperty('CharaBG3.alpha', 1)
		objectPlayAnimation('textbox4', 'line1')
		setProperty('textbox4.alpha', 1)
		setProperty('Gradient.visible', false)
	end

	if curStep == 1904 then
		objectPlayAnimation('textbox4', 'line2')
	end

	if curStep == 1936 then
		removeLuaSprite('textbox4')
	end

	if curStep == 2058 then
		attackfast = true
	end

	if curStep == 2064 then
		objectPlayAnimation('textbox5', 'line1')
		setProperty('textbox5.alpha', 1)
	end

	if curStep == 2082 then
		objectPlayAnimation('textbox5', 'line2')
		setProperty('textbox5.alpha', 1)
	end

	if curStep == 2128 then
		removeLuaSprite('textbox5')
	end

	if curStep == 2160 then
		objectPlayAnimation('textbox6', 'line1')
		setProperty('textbox6.alpha', 1)
	end

	--battle scene 3
	if curStep == 2184 then
		removeLuaSprite('textbox6')
		playSound('click', 1)
		setProperty('BLACK.alpha', 1)
		setProperty('SOUL.alpha', 1)
	end
	if curStep == 2186 then
		playSound('click', 1)
		setProperty('BLACK.alpha', 0)
		setProperty('SOUL.alpha', 0)
		setProperty('CharaBG3.alpha', 0.5)
	end

	if curStep == 2187 then
		playSound('click', 1)
		setProperty('BLACK.alpha', 1)
		setProperty('SOUL.alpha', 1)
	end

	if curStep == 2188 then
		playSound('click', 1)
		setProperty('BLACK.alpha', 0)
		setProperty('SOUL.alpha', 0)
		setProperty('CharaBG3.alpha', 0)
	end

	if curStep == 2190 then
		playSound('click', 1)
		setProperty('BLACK.alpha', 1)
		setProperty('SOUL.alpha', 1)
	end

	if curStep == 2192 then
		playSound('battleStart', 1)
		setProperty('BLACK.alpha', 0)
		setProperty('SOUL.alpha', 0)
		setProperty('CharaBG3.alpha', 0)
		setProperty('CharaBG.alpha', 0)

		setProperty('cameraSpeed', 1)
		cameraFlash('camOther','ffffff', 0.5)
		triggerEvent('Change Character', 'bf','bfUTbattle')
		triggerEvent('Change Character', 'dad','charabattle')
		battle = true
	end

	--JUMPSCARE/MIRROR TIME
	if curStep == 2288 then
		canPause = false -- NO MORE PAUSING FOR YOU BUCKO FINISH THE FUCKING SONG
		setProperty('cameraSpeed', 1)
		triggerEvent('Play Animation', 'chara menacing','dad')
		triggerEvent('Camera Follow Pos' , '450', '1850')
		doTweenZoom('ZOOOOM', 'camGame', 1.7, 1, 'quadOut')
		triggerEvent('Screen Shake' , '6, 0.015', '6, 0.008')
		doTweenAlpha('REDOMG', 'RED', 1, 0.2, 'quadOut')
		runTimer('fullred', 0.2)
		windowShake = true
	end

	if curStep == 2320 then
		-- apply the shaders needed
		runHaxeCode([[
			var shader0 = game.createRuntimeShader('mirrorMode');
			game.camGame.setFilters([new ShaderFilter(shader0), new ShaderFilter(game.getLuaObject('tempSprite').shader)]);
			game.camHUD.setFilters([new ShaderFilter(shader0), new ShaderFilter(game.getLuaObject('tempSprite').shader)]);
			game.camOther.setFilters([new ShaderFilter(shader0), new ShaderFilter(game.getLuaObject('tempSprite').shader)]);
		]])
		setPropertyFromClass('openfl.Lib', 'application.window.title', 'ELATREDNU')
		cameraFlash('camOther','ffffff', 0.2)
		triggerEvent('Camera Follow Pos' , '700', '1900')
		doTweenZoom('ZOOOOM', 'camGame', 1, 1, 'quadOut')
		setProperty('BLACK.alpha', 0.2)
	end

	if curStep == 2342 then
		triggerEvent('Change Character', 'dad','charabattleangy')
		attackbig = true
		windowShake = false
	end

	if curStep == 2344 then
		triggerEvent('Change Character', 'dad','charabattleangy')
		cancelTimer('fullred')
		cancelTimer('nored')
		doTweenAlpha('REDOMG', 'RED', 0, 0.2, 'quadOut')
	end


	-- back to normal
	if curStep == 2544 then
		runHaxeCode([[
			game.camGame.setFilters([]);
			game.camHUD.setFilters([]);
			game.camOther.setFilters([]);
		]])
		setPropertyFromClass('openfl.Lib', 'application.window.title', 'UNDERTALE')
		cameraFlash('camOther','ffffff', 0.2)
		triggerEvent('Change Character', 'dad','charabattle')
		setProperty('BLACK.alpha', 0)
	end

	if curStep == 2608 then
		
		-- stop updating health and prep for ending
		ending = true

	    for i = 0,7 do
            noteTweenAlpha(i+16, i, 0, 2, 'quadOut')
        end
		doTweenAlpha('byechara', 'dad', 0, 2, 'quadOut')
	end

	if curStep == 2630 then
		triggerEvent('Camera Follow Pos' , '935', '1900')
	end

	if curStep == 2648 then
		playSound('Slice', 1)
		triggerEvent('Play Animation', 'hurt','bf')
	end

	if curStep == 2652 then
		cameraFlash('camGame','ff0000', 0.5)
		playSound('ending', 1)
		setTextString('healthTxt', '00');
		setProperty('health', 2)
		triggerEvent('Change Character', 'bf','bfpixelUTend')


		-- soul break bs lol, taken from GameOverScript
		randomX = getRandomInt(-700,700)
		randomY = getRandomInt(-200,0)
		randomX2 = getRandomInt(-700,700)
		randomY2 = getRandomInt(-200,0)
		randomX3 = getRandomInt(-700,700)
		randomY3 = getRandomInt(-200,0)
		randomX4 = getRandomInt(-700,700)
		randomY4 = getRandomInt(-200,0)
		randomX5 = getRandomInt(-700,700)
		randomY5 = getRandomInt(-200,0)
	
		randomTimeX = getRandomFloat(3,6)
		randomTimeX2 = getRandomFloat(3,6)
		randomTimeX3 = getRandomFloat(3,6)
		randomTimeX4 = getRandomFloat(3,6)
		randomTimeX5 = getRandomFloat(3,6)
	
		randomTimeY = getRandomFloat(0.6, 1.2)
		randomTimeY2 = getRandomFloat(0.6, 1.2)
		randomTimeY3 = getRandomFloat(0.6, 1.2)
		randomTimeY4 = getRandomFloat(0.6, 1.2)
		randomTimeY5 = getRandomFloat(0.6, 1.2)

		makeAnimatedLuaSprite('bfsoul', 'gameOverAssets', 475, 420)
		addAnimationByPrefix('bfsoul', 'SOUL', 'SAUL', 1, false)
		addAnimationByPrefix('bfsoul', 'SOULBREAK', 'SOULBREAK', 1, false)
		objectPlayAnimation('bfsoul', 'SOUL')
		setObjectCamera('bfsoul', 'hud')
		setProperty('bfsoul.antialiasing', false)
		scaleObject('bfsoul', 1.5, 1.5)
		addLuaSprite('bfsoul', true)
		runTimer('endbreak', 0.45)
	end

	if curStep == 2688 then
		playSound('Slice', 1)
		setProperty('slice.visible', true)
		objectPlayAnimation('slice', 'slice')
		if windowShaking == true then
			setPropertyFromClass('openfl.Lib', 'application.window.fullscreen', false)
		end
	end

	if curStep == 2693 then
		-- bye bye world
		playSound('SliceHit', 1)
		setPropertyFromClass('openfl.Lib', 'application.window.title', ' ')
		setProperty('slice.visible', false)
		setProperty('99999.visible', true)
		triggerEvent('Screen Shake' , '3, 0.013', '3, 0.013')
		if windowShaking == true then
			doTweenWindow('ending','x',windowOriginX-300,0.1,'quadOut',1)
			runTimer('ending', 0.2)
		end

		if not easyMode then
			setProperty('hud.visible', false)
		else
			setProperty('hudEasy.visible', false)	
		end		
		setProperty('healthBar.visible', false)
		setProperty('healthTxt.visible', false)
	end

	if curStep >= 2706 then
		-- sets up the "win" var for GameOverScript
        initSaveData('file0')
        setDataFromSave('file0', 'win', true)
        flushSaveData('file0')

		os.exit()
	end
end

function onUpdatePost(elapsed)
	-- i hate time shaders!!!!!
	setShaderFloat('tempSprite', 'iTime', os.clock())
end

function onTimerCompleted(tag, loops, loopsLeft)

	if tag == 'ending' then
		doTweenWindow('ending2','x',windowOriginX+200,0.1,'quadInOut',1)
		runTimer('ending2', 0.2)
	end

	if tag == 'ending2' then
		doTweenWindow('ending3','x',windowOriginX-100,0.1,'quadInOut',1)
		runTimer('ending3', 0.2)
	end

	if tag == 'ending3' then
		doTweenWindow('ending4','x',windowOriginX+50,0.1,'quadInOut',1)
		runTimer('ending4', 0.2)
	end

	if tag == 'ending4' then
		doTweenWindow('ending5','x',windowOriginX-25,0.1,'quadInOut',1)
		runTimer('ending5', 0.2)
	end

	if tag == 'ending5' then
		doTweenWindow('ending6','x',windowOriginX,0.1,'quadInOut',1)
		runTimer('ending5', 0.2)
	end

        if tag == 'endbreak' then
            playSound('soulSplit', 1)
            runTimer('endshatter', 0.8)
            objectPlayAnimation('bfsoul', 'SOULBREAK')
        end
    
        if tag == 'endshatter' then
            playSound('soulshatter', 1)
            setProperty('bfsoul.visible', false)
    
            makeAnimatedLuaSprite('pellet1', 'gameOverAssets', getProperty('bfsoul.x'), getProperty('bfsoul.y'))
            addAnimationByPrefix('pellet1', 'petal', 'petals', 8, true)
            setProperty('pellet1.antialiasing', false)
            objectPlayAnimation('pellet1', 'petal')
            setObjectCamera('pellet1', 'hud')
            scaleObject('pellet1', 1.5, 1.5)
            addLuaSprite('pellet1', false)
            doTweenX('pellet1XG', 'pellet1', getProperty('bfsoul.x')+randomX, randomTimeX)
            doTweenY('pellet1YG', 'pellet1', getProperty('bfsoul.y')+randomY, randomTimeY, 'quadOut')
    
            makeAnimatedLuaSprite('pellet2', 'gameOverAssets', getProperty('bfsoul.x'), getProperty('bfsoul.y'))
            addAnimationByPrefix('pellet2', 'petal', 'petals', 8, true)
            setProperty('pellet2.antialiasing', false)
            setObjectCamera('pellet2', 'hud')
            objectPlayAnimation('pellet2', 'petal')
            scaleObject('pellet2', 1.5, 1.5)
            addLuaSprite('pellet2', false)
            doTweenX('pellet2XG', 'pellet2', getProperty('bfsoul.x')+randomX2, randomTimeX2)
            doTweenY('pellet2YG', 'pellet2', getProperty('bfsoul.y')+randomY2, randomTimeY2, 'quadOut')
    
            makeAnimatedLuaSprite('pellet3', 'gameOverAssets', getProperty('bfsoul.x'), getProperty('bfsoul.y'))
            addAnimationByPrefix('pellet3', 'petal', 'petals', 8, true)
            setObjectCamera('pellet3', 'hud')
            setProperty('pellet3.antialiasing', false)
            objectPlayAnimation('pellet3', 'petal')
            scaleObject('pellet3', 1.5, 1.5)
            addLuaSprite('pellet3', false)
            doTweenX('pellet3XG', 'pellet3', getProperty('bfsoul.x')+randomX3, randomTimeX3)
            doTweenY('pellet3YG', 'pellet3', getProperty('bfsoul.y')+randomY3, randomTimeY3, 'quadOut')
    
            makeAnimatedLuaSprite('pellet4', 'gameOverAssets', getProperty('bfsoul.x'), getProperty('bfsoul.y'))
            addAnimationByPrefix('pellet4', 'petal', 'petals', 8, true)
            setProperty('pellet4.antialiasing', false)
            setObjectCamera('pellet4', 'hud')
            objectPlayAnimation('pellet4', 'petal')
            scaleObject('pellet4', 1.5, 1.5)
            addLuaSprite('pellet4', false)
            doTweenX('pellet4XG', 'pellet4', getProperty('bfsoul.x')+randomX4, randomTimeX4)
            doTweenY('pellet4YG', 'pellet4', getProperty('bfsoul.y')+randomY4, randomTimeY4, 'quadOut')
    
            makeAnimatedLuaSprite('pellet5', 'gameOverAssets', getProperty('bfsoul.x'), getProperty('bfsoul.y'))
            addAnimationByPrefix('pellet5', 'petal', 'petals', 8, true)
            setProperty('pellet5.antialiasing', false)
            setObjectCamera('pellet5', 'hud')
            objectPlayAnimation('pellet5', 'petal')
            scaleObject('pellet5', 1.5, 1.5)
            addLuaSprite('pellet5', false)
            doTweenX('pellet5XG', 'pellet5', getProperty('bfsoul.x')+randomX5, randomTimeX5)
            doTweenY('pellet5YG', 'pellet5', getProperty('bfsoul.y')+randomY5, randomTimeY5, 'quadOut')
    	 end

	--loading part
	if tag == 'LOADFILE3' then
		setProperty('FILE3LOAD.visible', false)
	end

	-- basically the attacking lol

	-- small dmg
	if tag == 'CHARASTABBYSMALL' then
		runTimer('DAMAGESMALL', 0.4)
		playSound('Slice', 0.8)
		if battle == true then
			triggerEvent('Play Animation', 'hurt','bf')
		end
	end
	if tag == 'CHARASTABBYSMALLFAST' then
		runTimer('DAMAGESMALL', 0.3)
		playSound('Slice', 0.8)
		if battle == true then
			triggerEvent('Play Animation', 'hurt','bf')
		end
	end

	if tag == 'DAMAGESMALL' then
		playSound('SliceHit', 0.85)
		playSound('hurt', 0.85)
		triggerEvent('Screen Shake' , '0.25, 0.008', '0.25, 0.008')
		if easyMode == false then
			setProperty('health', getProperty('health') - 0.4)
		else
			setProperty('health', getProperty('health') - 0.3)
		end
		if battle == false then
			triggerEvent('Play Animation', 'boyfriend hurt','bf')
		end
	end

	-- normal dmg
	if tag == 'CHARASTABBY' then
		runTimer('DAMAGE', 0.4)
		playSound('Slice', 0.8)
		if battle == true then
			triggerEvent('Play Animation', 'hurt','bf')
		end
	end
	if tag == 'CHARASTABBYFAST' then
		runTimer('DAMAGE', 0.3)
		playSound('Slice', 0.8)
		if battle == true then
			triggerEvent('Play Animation', 'hurt','bf')
		end
	end

	if tag == 'DAMAGE' then
		playSound('SliceHit', 0.85)
		playSound('hurt', 0.85)
		triggerEvent('Screen Shake' , '0.25, 0.01', '0.25, 0.01')

		if easyMode == false then
			setProperty('health', getProperty('health') - 0.8)
		else
			setProperty('health', getProperty('health') - 0.6)
		end
		if battle == false then
			triggerEvent('Play Animation', 'boyfriend hurt','bf')
		end
	end

	-- big boi dmg
	if tag == 'CHARASTABBYBIG' then
		runTimer('DAMAGEBIG', 0.4)
		playSound('Slice', 0.8)
		if battle == true then
			triggerEvent('Play Animation', 'hurt','bf')
		end
	end
	if tag == 'CHARASTABBYBIGFAST' then
		runTimer('DAMAGE1HP', 0.3)
		playSound('Slice', 0.85)
		if battle == true then
			triggerEvent('Play Animation', 'hurt','bf')
		end
	end

	if tag == 'DAMAGEBIG' then
		playSound('SliceHit', 0.85)
		playSound('hurt', 0.85)
		triggerEvent('Screen Shake' , '0.4, 0.01', '0.4, 0.014')
		if easyMode == false then
			setProperty('health', getProperty('health') - 1.6)
		else
			setProperty('health', getProperty('health') - 1)
		end
		if battle == false then
			triggerEvent('Play Animation', 'boyfriend hurt','bf')
		end
	end


	-- cuz i'm an asshole
	if tag == 'DAMAGE1HP' then
		playSound('SliceHit', 0.85)
		playSound('hurt', 0.85)
		setProperty('health', 0.02)
		triggerEvent('Screen Shake' , '0.4, 0.01', '0.4, 0.014')
		if battle == false then
			triggerEvent('Play Animation', 'boyfriend hurt','bf')
		end
	end

	-- for some reason the tween didnt wanna work so i just said "fuck it, timers"
	if tag == 'fullred' then
		doTweenAlpha('REDOMG', 'RED', 0, 0.2, 'quadInOut')
		runTimer('nored', 0.2)
	end

	if tag == 'nored' then
		doTweenAlpha('REDOMG', 'RED', 1, 0.2, 'quadInOut')
		runTimer('fullred', 0.2)
	end
end

function onTweenCompleted(tag)

	--bfs soul pieces
	if tag == 'pellet1YG' then
		doTweenY('pellet1Y2', 'pellet1', 1250, 2, 'quadIn')
	end
	if tag == 'pellet2YG' then
		doTweenY('pellet2Y2', 'pellet2', 1250, 2, 'quadIn')
	end
	if tag == 'pellet3YG' then
		doTweenY('pellet3Y2', 'pellet3', 1250, 2, 'quadIn')
	end
	if tag == 'pellet4YG' then
		doTweenY('pellet4Y2', 'pellet4', 1250, 2, 'quadIn')
	end
	if tag == 'pellet5YG' then
		doTweenY('pellet5Y2', 'pellet5', 1250, 2, 'quadIn')
	end

	--the cool red gradient thing
	if tag == 'gradientA' then
		doTweenY('gradientB', 'Gradient', 1550, 1, 'quadInOut')
	end
	if tag == 'gradientB' then
		doTweenY('gradientA', 'Gradient', 1750, 1, 'quadInOut')
	end
end

function noteMiss()
	-- just replaces the default hurt noise with the ut one lol
	playSound('hurt', 0.5)
end

function onPause()
	-- haha no pausing at the end cheapskate
	if canPause == false then
		return Function_Stop
	end
end

function onDestroy()
	-- fixes the title if it's changed during any event, otherwise this does nothing lol
	setPropertyFromClass('openfl.Lib', 'application.window.title', 'UNDERTALE')
end

function onGameOverStart()
	-- stop shaking the fucking window you idiot, you're dead.
	windowShake = false

	-- sets it back to where it started
	setPropertyFromClass('openfl.Lib','application.window.x', windowOriginX)
	setPropertyFromClass('openfl.Lib','application.window.y', windowOriginY)
end


-- funny tweening window for final effect
function doTweenWindow(tag,var,value,duration,ease,types)
    runHaxeCode([[
    game.modchartTweens.set(']]..tag..[[',
        FlxTween.tween(Lib.application.window,
            {]]..var..[[: ]]..value..[[},
            ]]..duration..[[,
            {ease: FlxEase.]]..ease..[[,
            type: ]]..types..[[
        })
    );
    ]])
end