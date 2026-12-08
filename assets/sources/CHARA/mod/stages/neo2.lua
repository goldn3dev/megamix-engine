local timer = true
local battle = false

function onCreate()

	makeLuaSprite('hud2', 'hud2', 0, 300);
	setObjectCamera('hud2', 'hud')
	setProperty('hud2.antialiasing', false)
	setProperty('hud2.visible', true)
	addLuaSprite('hud2', false);

	makeLuaSprite('hudBox', 'hudBox', 0, 250);
	setObjectCamera('hudBox', 'hud')
	setProperty('hudBox.antialiasing', false)
	setProperty('hudBox.visible', false)
	addLuaSprite('hudBox', false);

	makeLuaSprite('hud1', 'hud1', 0, 200);
	setObjectCamera('hud1', 'hud')
	setProperty('hud1.antialiasing', false)
	setProperty('hud1.visible', true)
	addLuaSprite('hud1', false);

	makeLuaSprite('hudKrisAct', 'hudKrisAct', 0, 0);
	setObjectCamera('hudKrisAct', 'hud')
	setProperty('hudKrisAct.antialiasing', false)
	setProperty('hudKrisAct.visible', false)
	addLuaSprite('hudKrisAct', false);

	makeLuaSprite('hudKrisDefend', 'hudKrisDefend', 0, 0);
	setObjectCamera('hudKrisDefend', 'hud')
	setProperty('hudKrisDefend.antialiasing', false)
	setProperty('hudKrisDefend.visible', false)
	addLuaSprite('hudKrisDefend', false);

	makeLuaSprite('hudKrisIdle', 'hudKrisIdle', 0, 250);
	setObjectCamera('hudKrisIdle', 'hud')
	setProperty('hudKrisIdle.antialiasing', false)
	setProperty('hudKrisIdle.visible', true)
	addLuaSprite('hudKrisIdle', false);

	makeLuaSprite('healthBarDR', 'healthBarDR', 512, 520+300);
	setObjectCamera('healthBarDR', 'hud')
	setProperty('healthBarDR.antialiasing', false)
	setProperty('healthBarDR.visible', true)
	addLuaSprite('healthBarDR', true);

	makeLuaText('healthTxt', '100', 0, 460, 499+300)
	setTextSize('healthTxt', 15, 15)
	setScrollFactor('healthTxt', 0, 0)
	setTextFont('healthTxt', 'DRHP.ttf')
	setTextColor('healthTxt' , 'FFFFFF')
	setTextWidth('healthTxt','100')
	setTextAlignment('healthTxt','right')
	setProperty('healthTxt.antialiasing', false)
	addLuaText('healthTxt', false)
	setObjectCamera('healthTxt', 'hud')

	makeLuaSprite('krisUp', 'krisUp', 670, 2050);
	scaleObject('krisUp', 3, 3)
	setProperty('krisUp.antialiasing', false)
	setProperty('krisUp.visible', true)
	addLuaSprite('krisUp', true);
	doTweenColor('lightingmoment', 'krisUp', '0x00000000', 0.01, 'quadInOut')

	makeLuaSprite('krisOof', 'krisOof', 670, 2050);
	scaleObject('krisOof', 3, 3)
	setProperty('krisOof.antialiasing', false)
	setProperty('krisOof.visible', false)
	addLuaSprite('krisOof', true);

	makeAnimatedLuaSprite('krisIntro', 'krisIntro', 350, 1795);
	addAnimationByPrefix('krisIntro', 'krisIntro', 'krisIntro', 24, false)
	scaleObject('krisIntro', 3, 3)
	setProperty('krisIntro.antialiasing', false)
	setProperty('krisIntro.visible', false)
	addLuaSprite('krisIntro', true);

	if not downscroll then
		makeLuaText('scoreText', 'Score: Fucking None - Misses: Too Many', 960, 0, 750)
	else
		makeLuaText('scoreText', 'Score: Fucking None - Misses: Too Many', 960, 0, -80)
	end
	setTextSize('scoreText', 40)
	setTextBorder('scoreText', 3, '000000')
	setScrollFactor('scoreText', 0, 0)
	setTextFont('scoreText', 'DTM-Sans.ttf')
	setTextColor('scoreText' , '808080')
	setTextAlignment('scoreText','Center')
	setProperty('scoreText.antialiasing', false)
	addLuaText('scoreText', true)
	setObjectCamera('scoreText', 'hud')

	makeLuaSprite('strings', 'strings', 230, 700);
	setProperty('strings.antialiasing', false)
	setProperty('strings.visible', true)
	addLuaSprite('strings', true);

	makeLuaSprite('strings2', 'strings', 230, 700);
	setProperty('strings.antialiasing', false)
	setProperty('strings.visible', true)

	makeLuaSprite('Spamtong', 'Spamtong', 630, 1000);
	scaleObject('Spamtong', 3, 3)
	setProperty('Spamtong.antialiasing', false)
	setProperty('Spamtong.visible', true)
	doTweenColor('lightingmoment2', 'Spamtong', '0x00000000', 0.01, 'quadInOut')
	addLuaSprite('Spamtong', true);

	makeLuaSprite('BLACK', 'CharaBG4', 0, 0);
	scaleObject('BLACK', 1, 1);
	setObjectCamera('BLACK', 'other')
	setProperty('BLACK.alpha', 0)
	addLuaSprite('BLACK', true);

	runTimer('startCutscene', 1.6)
	runTimer('ohnoSpamtong', 1)
end

function onCreatePost()
	-- start at "full hp"
	setProperty('health', 2)

	triggerEvent('Camera Follow Pos' , '700', '1900')
	setProperty('cameraSpeed', 999)

	setProperty('boyfriend.x', 375)
	setProperty('boyfriend.y', 1850)
	setProperty('boyfriend.alpha', 0)

	setProperty('dad.x', 1030)
	setProperty('dad.y', 1000)
	setProperty('dad.alpha', 0)

	-- JUST IN CASE THE CHART FAILS TO UPDATE THESE IDK I BROKE A LOT OF THE SOURCE LOL!!!
	setPropertyFromClass('substates.GameOverSubstate', 'characterName', 'nobody');
	setPropertyFromClass('substates.GameOverSubstate', 'deathSoundName', 'silence');
	setPropertyFromClass('substates.GameOverSubstate', 'loopSoundName', 'silence');
	setPropertyFromClass('substates.GameOverSubstate', 'endSoundName', 'silence');
end

function onUpdate(elapsed)

	if battle == true then -- controls spamtong's strings
		--sorry for this yanderedev type beat coding :(
		if getProperty('dad.animation.curAnim.name') == 'danceLeft' then
			setProperty('strings2.x', 490)
			setProperty('strings2.y', 1300)
		end

		if getProperty('dad.animation.curAnim.name') == 'danceRight' then
			setProperty('strings2.x', 490)
			setProperty('strings2.y', 1300)
		end

		if getProperty('dad.animation.curAnim.name') == 'singLEFT' then
			setProperty('strings2.x', 430)
			setProperty('strings2.y', 1230)
		end

		if getProperty('dad.animation.curAnim.name') == 'singLEFT-alt' then
			setProperty('strings2.x', 430)
			setProperty('strings2.y', 1230)
		end

		if getProperty('dad.animation.curAnim.name') == 'singRIGHT' then
			setProperty('strings2.x', 550)
			setProperty('strings2.y', 1230)
		end

		if getProperty('dad.animation.curAnim.name') == 'singRIGHT-alt' then
			setProperty('strings2.x', 550)
			setProperty('strings2.y', 1230)
		end

		if getProperty('dad.animation.curAnim.name') == 'singDOWN' then
			setProperty('strings2.x', 490)
			setProperty('strings2.y', 1350)
		end

		if getProperty('dad.animation.curAnim.name') == 'singDOWN-alt' then
			setProperty('strings2.x', 490)
			setProperty('strings2.y', 1350)
		end

		if getProperty('dad.animation.curAnim.name') == 'singUP' then
			setProperty('strings2.x', 490)
			setProperty('strings2.y', 1250)
		end

		if getProperty('dad.animation.curAnim.name') == 'singUP-alt' then
			setProperty('strings2.x', 490)
			setProperty('strings2.y', 1250)
		end
	end

	setTextString('scoreText', 'Score: '..score..' - Misses: '..misses)
	setObjectOrder('scoreText', getObjectOrder('notes')+99)

	if getProperty('boyfriend.animation.curAnim.name') == 'idle' then
		if curStep >= 130 then
			setProperty('hudKrisIdle.visible', true)
			setProperty('hudKrisAct.visible', false)
			setProperty('hudKrisDefend.visible', false)
			doTweenY('hudBoxwow', 'hudBox', 0, 0.3, 'quadOut')
			doTweenY('krisIdlewow', 'hudKrisIdle', 0, 0.3, 'quadOut')
			doTweenY('krisActwow', 'hudKrisAct', 0, 0.3, 'quadOut')
			doTweenY('krisDefendwow', 'hudKrisDefend', 0, 0.3, 'quadOut')
			doTweenY('healthBarwow', 'healthBarDR', 520, 0.3, 'quadOut')
			doTweenY('healthTxtwow', 'healthTxt', 499, 0.3, 'quadOut')
			if timer == true then
				runTimer('hudBoxClose', 0.3)
				timer = false
			end
		end
	else
		if curStep >= 130 then
			timer = true
			cancelTimer('hudBoxClose')
			setProperty('hudKrisIdle.visible', false)
			if getProperty('boyfriend.animation.curAnim.name') == 'singDEFEND' then
				setProperty('hudKrisDefend.visible', true)
				setProperty('hudKrisAct.visible', false)
			else
				setProperty('hudKrisAct.visible', true)	
				setProperty('hudKrisDefend.visible', false)		
			end
			setProperty('hudBox.visible', true)
			doTweenY('hudBoxwow', 'hudBox', -53, 0.3, 'quadOut')
			doTweenY('krisIdlewow', 'hudKrisIdle', -53, 0.3, 'quadOut')
			doTweenY('krisActwow', 'hudKrisAct', -53, 0.3, 'quadOut')
			doTweenY('krisDefendwow', 'hudKrisDefend', -53, 0.3, 'quadOut')
			doTweenY('healthBarwow', 'healthBarDR', 520-53, 0.3, 'quadOut')
			doTweenY('healthTxtwow', 'healthTxt', 499-53, 0.3, 'quadOut')
		end
	end
	
	scaleObject('healthBarDR', math.floor(getProperty('healthBar.percent'))/100, 1)
	setTextString('healthTxt', math.floor(getProperty('healthBar.percent')*1.6));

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
	setProperty('healthBar.alpha', 0)
	setProperty('healthBar.flipX', true)
	setProperty('healthBarBG.alpha', 0)
	setProperty('scoreTxt.alpha', 0)	
	setProperty('showRating', false)
	setProperty('showComboNum', false)
	setProperty('timeBar.alpha', 0)
	setProperty('timeBarBG.alpha', 0)
	setProperty('timeTxt.alpha', 0)
	setTextString("botplayTxt", "")
end


function onStepHit()
	if curStep == 6 then
		setProperty('dad.alpha', 1)
		doTweenY('woaoaaa', 'dad', 1700, 1, 'quadOut')
		setProperty('strings2.x', 490)
		doTweenY('woaoaaaAAAAAAa', 'strings2', 1500, 1, 'quadOut')
		characterPlayAnim('boyfriend', 'defend', true);
		removeLuaSprite('strings')
		addLuaSprite('strings2', false);
	end

	if curStep == 126 then
		doTweenY('woaoaaa', 'dad', 1480, 0.2, 'linear')
		doTweenY('fighttime', 'krisOof', 1810, 0.2, 'linear')
		doTweenX('fighttimee', 'krisOof', 355, 0.2, 'linear')
		doTweenY('woaoaaaAAAAAAa', 'strings2', 1300, 0.2, 'linear')
	end

	if curStep == 128 then
		battle = true
		doTweenY('hudGoUp1', 'hud1', 0, 0.3, 'quadOut')
		doTweenY('hudGoUp2', 'hud2', 0, 0.3, 'quadOut')
		doTweenY('hudGoUp3', 'hudKrisIdle', 0, 0.3, 'quadOut')
		doTweenY('hudGoUp4', 'hudBox', 0, 0.3, 'quadOut')
		doTweenY('hudGoUp5', 'healthTxt', 499, 0.3, 'quadOut')
		doTweenY('hudGoUp6', 'healthBarDR', 520, 0.3, 'quadOut')
		if not downscroll then
			doTweenY('hudGoUp7', 'scoreText', 650, 0.3, 'quadOut')
		else
			doTweenY('hudGoUp7', 'scoreText', 20, 0.3, 'quadOut')
		end
		playSound('DRBattleStart', 1)
		setProperty('dad.y', 1480)
		setProperty('krisOof.visible', false)
		setProperty('krisIntro.visible', true)
		objectPlayAnimation('krisIntro', 'krisIntro')
	end

	if curStep == 136 then
		setProperty('boyfriend.alpha', 1)
		setProperty('krisIntro.visible', false)
	end

	if curStep == 1600 then
		setProperty('BLACK.alpha', 1)
		playSound('click', 1)
	end

	if curStep == 1612 then
		playSound('snd_icespell', 1)
	end

	if curStep == 1616 then
		playSound('SliceHit', 1)
		runTimer('spamtongDies', 0.11, 2)
	end
end

function onTimerCompleted(tag, loops, loopsLeft)

	if tag == 'spamtongDies' then
		playSound('SliceHit', 1)
	end

	if tag == 'hudBoxClose' then
		setProperty('hudBox.visible', false)
	end

	if tag == 'ohnoSpamtong' then
		doTweenY('woaoaaa', 'Spamtong', 1900, 0.6, 'quadIn')
		doTweenY('woaoaaaAAAAAa', 'strings', 1500, 0.6, 'quadIn')
	end

	if tag == 'startCutscene' then
		playSound('SliceHit', 1)
		setProperty('krisOof.visible', true)
		setProperty('krisUp.visible', false)
		doTweenX('weeeee', 'krisOof', 400, 0.7, 'quadOut')
		runTimer('byespammy', 0.3)
	end

	if tag == 'byespammy' then
		doTweenY('woaoaaa', 'Spamtong', 1000, 0.6, 'quadIn')
		doTweenY('woaoaaaAAAAAa', 'strings', 700, 0.6, 'quadIn')
	end
end