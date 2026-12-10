local voiidPunchs = {}
local voiidSprites = {}
local curPunch = 1
local whiteMatts = {}
local punchEvents = {}
local flipMatt = false

local punchHits = {}
local hitWindow = 160
local feedbackTime = 0
local previousPosition = nil
function onCreate()
    for punchs = 1,3 do--precache punchs
        createPunch(punchs)
        cancelTween('VoiidPunch'..punchs..'Alpha')
        setProperty('VoiidPunch'..punchs..'.alpha',0.001)
    end
    createWhiteMatt()
    setProperty('MattWhiteattack0.alpha',0.001)
    for events = 0,getProperty('eventNotes.length')-1 do
        if getPropertyFromGroup('eventNotes',events,'event') == 'punch' then
            local time = getPropertyFromGroup('eventNotes',events,'strumTime')
            local count = tonumber(getPropertyFromGroup('eventNotes',events,'value1')) or 1
            table.insert(punchHits, time)
            for hit = 1,count-1 do
                table.insert(punchHits, time + stepCrochet * (16 / (hit + 1)))
            end
            table.insert(punchEvents,{
                'punch',
                getPropertyFromGroup('eventNotes',events,'strumTime'),
                getPropertyFromGroup('eventNotes',events,'value1'),
                getPropertyFromGroup('eventNotes',events,'value2')
            })
        end
    end
    table.sort(punchHits)
    makeLuaText('punchTiming', '', 400, (screenWidth - 400) / 2, screenHeight / 2 + 160)
    setTextSize('punchTiming', 32)
    setTextAlignment('punchTiming', 'center')
    setObjectCamera('punchTiming', 'hud')
    addLuaText('punchTiming')
    callScript('scripts/LoadEvents','loadEvent',{'ca burst'})
end
function createWhiteMatt(type)
    local anim = 'attack'
    if type == nil then
        type = 'attack'
    end
    local x = 0
    local bfX = getProperty('boyfriend.x') - getProperty('boyfriend.positionArray[0]')
    if not flipMatt then
		x = bfX - 900
	else
		x = bfX + 150
	end
    --x = x + (math.random(-150,50))
    x = x - (50 * #whiteMatts)
    local name = 'MattWhite'..type..(#whiteMatts)
	table.insert(whiteMatts,name)

	makeAnimatedLuaSprite(name,'characters/WhiteMattStand_Attack',x,getProperty('boyfriend.y') - getProperty('boyfriend.positionArray[1]') + 250 + math.random(-10,10))
	scaleObject(name,1.5,1.5)
	setProperty(name..'.flipX',flipMatt)
	addAnimationByPrefix(name,'anim',anim,24,false)
	playAnim(name,'anim',true)
	setObjectOrder(name,getObjectOrder('boyfriendGroup') + (#whiteMatts + 1))
	addLuaSprite(name,false)
end
function onSongStart()--precache punch's
    for punchs = 1,3 do
        removePunch(punchs)
    end
end
function onUpdate(el)
    local pressedSpace = false
    local now = getSongPosition()
    if previousPosition ~= nil and now - previousPosition > 1000 then
        while #punchHits > 0 and punchHits[1] < now - hitWindow do table.remove(punchHits, 1) end
        while #punchEvents > 0 and punchEvents[1][2] < now - hitWindow do table.remove(punchEvents, 1) end
    end
    previousPosition = now
    if feedbackTime > 0 then
        feedbackTime = feedbackTime - el
        setProperty('punchTiming.alpha', math.min(1, math.max(0, feedbackTime * 4)))
    end
    if #punchHits > 0 then
        local delta = now - punchHits[1]
        if delta > hitWindow then
            setHealth(-0.1)
            setTextString('punchTiming', 'miss')
            setTextColor('punchTiming', 'FF4444')
            setProperty('punchTiming.alpha', 1)
            feedbackTime = 0.8
            table.remove(punchHits, 1)
        elseif delta >= -hitWindow and (botPlay and delta >= 0 or not botPlay and keyboardJustPressed('SPACE')) then
            pressedSpace = true
            callScript('scripts/global_functions','playerDodge',{})
            setTextString('punchTiming', math.floor(delta + 0.5)..'ms')
            setTextColor('punchTiming', 'FFFFFF')
            setProperty('punchTiming.alpha', 1)
            feedbackTime = 0.8
            table.remove(punchHits, 1)
        end
    end
    if #punchEvents > 0 then
        for events = 1,#punchEvents do
            local punchEvent = punchEvents[events]
            if punchEvent == nil then break end
            local strumTime = punchEvent[2] - getSongPosition()
            if strumTime > stepCrochet*32 then
                break
            end
            local event = punchEvent[1]
            if event == 'punch' then
                punchEvents[events][1] = 'voiidPunchSet'
            elseif event == 'voiidPunchSet' then
                local speed = tonumber(punchEvent[4])
                if speed == nil then
                    speed = 2
                end
                if strumTime < stepCrochet*(speed * 6) then
                    local punch = tonumber(punchEvent[3])

                    if punch == nil then
                        punch = 1
                    end
 
                    if punch == '' then
                        punch = 1
                    end
                    createPunch(punch,speed)
                    punchEvents[events][1] = 'punchMatt'
                end
            elseif event == 'punchMatt' then
                if strumTime <= 300 then
                    createWhiteMatt()
                    local punchs = tonumber(punchEvent[3])
                    if tonumber(punchs) ~= nil and tonumber(punchs) > 1 then
                        for punch = 2,punchs do
                            runTimer('createmattattackpunch'..punch,(stepCrochet*0.001 * (16/(punch+1))) + 0.1)
                        end
                    end
                    table.remove(punchEvents,events)
                end
            end
        end
    end

    if #voiidSprites > 0 then
        for punchs = 1,#voiidSprites do
            local name = voiidSprites[punchs]
            local id = string.sub(name,11)
            if pressedSpace and getProperty(name..'.animation.curAnim.curFrame') >= 5 then
                playAnim(name,'punch',true)
            end
            if luaTextExists('VoiidPunchText'..id) then
                setProperty('VoiidPunchText'..id..'.alpha',getProperty(name..'.alpha'))
            end
        end
    end

    if #whiteMatts > 0 then
        for ma = 1,#whiteMatts do
            local name = whiteMatts[ma]
            if name ~= nil then
                if getProperty(name..'.animation.curAnim.finished') == true then
                    if not string.find(name,'sword') then
                        removeLuaSprite(name,true)
                    else
                        doTweenAlpha(name..'mattNoteAlpha',name,0,stepCrochet*0.001*4,'cubeIn')
                    end
                    table.remove(whiteMatts,ma)
                end
            end
        end
    end

end
function onTweenCompleted(tag)
    if string.match(tag,'punchLeave') == 'punchVoiidBye' then
        removePunch(string.sub(tag,9))
    end
end
function createPunch(id,speed)
    local name = 'VoiidPunch'..id
    cancelTween(name..'Bye')
    cancelTimer('punchLeave'..id)
    if not luaSpriteExists(name) then
        if speed == nil then
            speed = 2
        end
        makeAnimatedLuaSprite(name,'mechanics/punch'..id,0,0)
        setObjectCamera(name,'hud')
        addAnimationByPrefix(name,'punch','punch'..id,24,false)
        setProperty(name..'.animation.curAnim.curFrame',9)
        addLuaSprite(name,true)
        setProperty(name..'.alpha',0.001)
        setObjectOrder(name,getObjectOrder('healthBar') + 1)
        screenCenter(name)
    end
    if not luaSpriteExists(name) then return end
    for i = #voiidSprites,1,-1 do
        if voiidSprites[i] == name then table.remove(voiidSprites,i) end
    end
    table.insert(voiidSprites,name)
    doTweenAlpha(name..'Alpha',name,1,stepCrochet*0.0016*speed,'linear')
    local text = 'VoiidPunchText'..id
    if not luaTextExists(text) then
        makeLuaText(text,id,50,getProperty(name..'.x') + 220,getProperty(name..'.y') + 100)
        setObjectCamera(text,'hud')
        setTextSize(text,60)
        setTextBorder(text,0,'000000')
        addLuaText(text,false)
        setObjectOrder(text,getObjectOrder(name) + 1)
    end
    setTextString(text,id)
    setProperty(text..'.visible',true)
    
end
function removePunch(id)
    for i = #voiidSprites,1,-1 do
        if voiidSprites[i] == 'VoiidPunch'..id then table.remove(voiidSprites,i) end
    end
    if luaSpriteExists('VoiidPunch'..id) then
        removeLuaSprite('VoiidPunch'..id,true)
    end
    if luaTextExists('VoiidPunchText'..id) then
        removeLuaText('VoiidPunchText'..id,true)
    end
end
function activePunch(id)
    local text = 'VoiidPunchText'..id
    if luaTextExists(text) then
        if tonumber(getTextString(text)) > 1 then
            setTextString(text,tonumber(getTextString(text))-1)
        else
            setProperty(text..'.visible',false)
        end
    end
    triggerEvent('ca burst', '0.007', '0.01')
end
function onEvent(name,v1,v2)
    if name == 'punch' then
        local punch = tonumber(v1)
        if punch == nil then
            punch = 1
        end
        local speed = tonumber(v2)
        if speed == nil then
            speed = 2
        end
        curPunch = punch
        runTimer('punchLeave'..punch,(stepCrochet*0.0078)*math.min(punch,2))
        activePunch(punch)
        if punch > 1 then
            for punchs = 1,punch-1 do
                local time = stepCrochet*0.001* (16/(punchs+1))
                runTimer('punchDodge'..punch..#voiidPunchs..punchs,time)
                if punchs > 1 then
                    runTimer('createmattattack'..punchs,time - stepCrochet*0.008)
                end
            end
        end
        table.insert(voiidPunchs,punch)
    end
end
function onTimerCompleted(tag)
    if string.match(tag,'punchDodge') then
        activePunch(string.sub(tag,11,string.len(tag) - string.len(#voiidPunchs) - 1))
    elseif string.match(tag,'punchLeave') then
        local id = string.sub(tag,11)
        doTweenAlpha('VoiidPunch'..id..'Bye','VoiidPunch'..id,0,stepCrochet*0.008,'expoOut')
    elseif string.match(tag,'creatematt') then
        local type = string.sub(tag,11,string.len(tag) - 1)
        if type ~= 'attack' and type ~= 'sword' then
            type = 'attack'
        end
        createWhiteMatt(type)
    end
end
