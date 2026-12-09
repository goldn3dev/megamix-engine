-- Light It Up, from the original's Leather modchart (data/modcharts/liu.lua): the screen fades in from black,
-- then "ready", "set" and "go" pop on the beat (scripts/flashImage.lua draws them). Its countdown is off in megaNoCountdown.txt.
local pops = {[168]='2', [172]='2', [173]='2', [174]='2', [176]='1', [180]='1'}
for _, step in ipairs({184, 186, 188, 190, 191, 192, 220, 222, 224, 248, 252}) do pops[step] = 'go' end

function onCreatePost()
	makeLuaSprite('liuBlack', '', 0, 0)
	makeGraphic('liuBlack', 4000, 2000, '000000')
	setObjectCamera('liuBlack', 'hud')
	screenCenter('liuBlack')
	addLuaSprite('liuBlack', true)
	doTweenAlpha('liuBlackFade', 'liuBlack', 0, 1.5, 'quadIn')
end

function onStepHit()
	if pops[curStep] then triggerEvent(pops[curStep], '', '') end
end
