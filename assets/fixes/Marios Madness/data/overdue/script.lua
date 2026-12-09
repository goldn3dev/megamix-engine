local bullets = 3
local allowAmmo = true
local songPos = 0

function onCreate()

    precacheSound('FAILGUN')
    makeAnimatedLuaSprite('gunAmmo','mario/TooLateBG/street/Bullet Ammo',0,screenHeight)
    scaleObject('gunAmmo',0.65,0.65)
    for ammos = 0,3 do
        addAnimationByPrefix('gunAmmo','Bullet'..ammos,'Bullet Ammo '..ammos,0,false)
    end
    playAnim('gunAmmo','Bullet'..bullets)
    setProperty('gunAmmo.alpha',0.7)
    setObjectCamera('gunAmmo','hud')
    addLuaSprite('gunAmmo',false)
    
    addCharacterToList('pico_run','bf')

    makeLuaSprite('blackThing',nil,-300,-300)
    makeGraphic('blackThing',screenWidth+300,screenWidth+300,'000000')
    setObjectCamera('blackThing','hud')
    setProperty('blackThing.alpha',0.001)
    addLuaSprite('blackThing',false)

end
function onCreatePost()
    if not hideHud then
        addLuaScript('extra_scripts/extraIcon')
        callScript('extra_scripts/extraIcon','addExtraIcon',{'gfIcon','latemario',true,true})
        setProperty('gfIcon.offset.x',80)
        setProperty('gfIcon.offset.y',20)
        callScript('extra_scripts/extraIcon','setIconProperty',{'gfIcon','followAlpha',false})
        setProperty('gfIcon.alpha',0.001)
    end
    setCamPos(-200,nil,'dad')
    setCamPos(900,nil,'bf')
end
function noteMiss(id,data,type,sus)
    if type == 'Bullet' and allowAmmo then
        if bullets <= 0 then
            setHealth(-1)
        end
        bullets = bullets -1
        runTimer('gunAmmoAlpha',5)
        playAnim('gunAmmo','Bullet'..bullets)
        doTweenAlpha('gunAmmoAlpha','gunAmmo',0.7,0.5,'quadOut')
    end
end
function onTimerCompleted(tag)
    if tag == 'gunAmmoAlpha' then
        doTweenAlpha('gunAmmoAlpha','gunAmmo',0.2,3,'quadInOut')
    end
end
function onUpdate()
    songPos = getSongPosition()
    if songPos >= 134500 and songPos <= 141000 then
        setProperty('camZooming',false)
    end

end
function opponentNoteHit(id,data,type,sus)
    if getHealth() > 0.05 then
        if songPos >= 171000 then
            setHealth(getHealth()-0.012)
        else
            setHealth(getHealth()-0.005)
        end
        
    end
end
function onEvent(name,v1,v2)
    if name == 'Triggers Overdue' then
        if v1 == '0' then
            local alpha = tonumber(v2)
            if alpha == nil then
                alpha = 0.8
            end
            doTweenAlpha('blackOverAlpha','blackThing',alpha,1)

        elseif v1 == '5' then
            doTweenX('gfX','gf',getProperty('gf.x')+40,6,'quadInOut')
            doTweenY('gfY','gf',getProperty('gf.y')-30,6,'quadInOut')
            callScript('scripts/cameraMoviment','doCamTween',{'bfX','bfY',5,'sineInOut'})
            
            if not hideHud then
                doTweenAlpha('gfAlpha','gf',0.7,5,'sineInOut')
                doTweenAlpha('gfIconAlpha','gfIcon',0.5,6,'cubeIn')
            end
            doTweenZoom('gameZoom','camGame',0.45,6,'sineInOut')
            setZoom(0.45,'bf')
        elseif v1 == '7' then
            triggerEvent('Change Character','bf','pico_run')
            setCamPos(1000,500,'bf')
            setCamPos(1000,250,'dad')
            if not hideHud then
                cancelTween('gfIcon')
                callScript('extra_scripts/extraIcon','removeExtraIcon',{'gfIcon',true})
                removeLuaScript('extra_scripts/extraIcon')
            end
            callScript('scripts/global_functions','deleteGF',{true})
            setZoom(0.35,'dad')
            setZoom(0.5,'bf')

        elseif v1== '9' then
            setProperty('camGame.visible',false)
            setProperty('camHUD.visible',false)
        elseif v1 == '10' then
            doTweenY('gunAmmoY','gunAmmo',screenHeight - 270,3,'expoOut')
            runTimer('gunAmmoAlpha',5)
        elseif v1 == '13' then
            allowAmmo = false
            cancelTimer('gunAmmoAlpha')
            doTweenAlpha('gfIconAlpha','gfIcon',0,0.5,'cubeIn')
            doTweenAlpha('ammo','gunAmmo',0,0.5,'quadOut')
        elseif v1 == '15' then
            setZoom(0.25,'dad')
            setZoom(0.25,'bf')
            setCamPos(1000,350,'bf')
            setCamPos(500,150,'dad')
        elseif v1 == '16' then
            setZoom(0.35)
            setCamPos(900,500,'bf')
            setCamPos(300,300,'dad')
        end
    end
end
function onStepHit()
    if curStep == 255 then
        setProperty('isCameraOnForcedPos',true)
    end
end
function onSectionHit()
    if curSection == 16 then
        callScript('scripts/cameraMoviment','doCamTween',{'dadX+20','dadY',1.6,'expoInOut'})
        setProperty('cameraSpeed',10)
    elseif curSection == 17 then
        setProperty('cameraSpeed',1)
        setProperty('isCameraOnForcedPos',false)
    end
end
function setZoom(zoom,target)
    callScript('custom_events/Set Cam Zoom','setZoom',{zoom,target})
end
function setCamPos(x,y,target)
    callScript('scripts/cameraMoviment','setCamPos',{x,y,target})
end