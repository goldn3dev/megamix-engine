

local beatStyle = 0
local songPos = 0
function onCreate()
    --setPropertyFromClass('openfl.Lib','application.window.x',0)
    makeAnimatedLuaSprite('gfVirtual','characters/Mr_Virtual_Girlfriend_Assets_jaj',1000,0)
    addAnimationByPrefix('gfVirtual','anim','GF Dies lol',24,false)
    setScrollFactor('gfVirtual',0.8,0.8)
    addLuaSprite('gfVirtual',false)
    if luaSpriteExists('bg') then
        setObjectOrder('gfVirtual',getObjectOrder('bg')+1)
    end
    setProperty('gfVirtual.alpha',0.001)

    setProperty('camGame.alpha',0.001)
    if shadersEnabled then
        addLuaScript('extra_scripts/createShader')
        callScript('extra_scripts/createShader','createShader',{'mirrorShader','MirrorEffect'})
        callScript('extra_scripts/createShader','createShader',{'glitchShader','GlitchEffect'})
        callScript('extra_scripts/createShader','createShader',{'pixelShader','MosaicEffect'})
        callScript('extra_scripts/createShader','runShader',{'game',{'mirrorShader','glitchShader','pixelShader'}})
        callScript('extra_scripts/createShader','runShader',{'hud','glitchShader'})
        setShaderFloat('mirrorShader','zoom',1)
    end 
    setProperty('camHUD.alpha',0.001)
    precacheSound('virtualintro')
end



function onCountdownTick(tick)
    if tick == 0 then
        doTweenAlpha('gameAlpha','camGame',1,stepCrochet*0.004,'circIn')
        playSound('virtualintro')
        setShaderFloat('pixelShader','strength',30)
        callScript('extra_scripts/createShader','doShaderTween',{'pixelShader','strength',0,stepCrochet*0.008,'circOut'})

    end
end
function onSongStart()
    cancelTween('gameAlpha')
    setProperty('camGame.alpha',1)
    callScript('extra_scripts/createShader','removeShaderCamera',{'pixelShader'})
end

function onUpdatePost()
    songPos = getSongPosition()
    if songPos > 107000 and songPos < 134000 then
        local cal = getSongPosition()/bpm
        setProperty('camFollow.x',750 + (200 * math.cos(cal/7)))
        setProperty('camFollow.y',450 + (100 * math.cos(cal/14)))
    end
end

local mirrorCur = 0
function onBeatHit()
    if beatStyle == 1 and curBeat % 4 == 0 or beatStyle == 2 then
        setShaderFloat('glitchShader','intensity',0.03)
        callScript('extra_scripts/createShader','doShaderTween',{'glitchShader','intensity',0,stepCrochet*0.0035,'circOut'})

        local mirrorZooms = {0.5,0.335,0.5,1}
        local mirrorX = {0,0,-2,-1}
        local percentual = 4
        if beatStyle == 2 then
            mirrorX = {0,0,0,0,0,-5,-4,-3,-2,-1}
            mirrorZooms = {0.5,0.335,0.25,0.2,0.167,0.2,0.25,0.335,0.5,1}
            percentual = 10
        end
        setShaderFloat('mirrorShader','zoom',mirrorZooms[mirrorCur])
        setShaderFloat('mirrorShader','x',mirrorX[mirrorCur])
        mirrorCur = mirrorCur%percentual + 1
    end
    if curBeat >= 48 and curBeat <= 112 then
        triggerEvent('Add Camera Zoom','0.005','')
    end

    if curBeat >= 112 and curBeat <= 141 then
        if curBeat % 2 == 0 then
            triggerEvent('Add Camera Zoom','0.015','')
        end
    end
    if curBeat == 142 then
        setProperty("defaultCamZoom", "0.9")
    end

    if curBeat >= 144 and curBeat <= 176 then
        if curBeat % 2 == 0 then
            triggerEvent('Add Camera Zoom','0.015','')
        end
    end
    if curBeat >= 112 and curBeat <= 175 then
        if curBeat % 8 == 0 then
            triggerEvent('Screen Shake','0.35, 0.002','0.35, 0.002')
        end
    end

    if curBeat == 245 then
        setProperty("defaultCamZoom", "0.6")
        doTweenZoom('gameZoom','camGame',1,4.5,'sineOut')
        triggerEvent('Camera Follow Pos', '1300','60')
    end

    if curBeat >= 258 and curBeat <= 324 then
        triggerEvent('Add Camera Zoom','0.00625','')
    end

    if curBeat >= 372 and curBeat <= 434 then
        triggerEvent('Add Camera Zoom','0.005','')
    end

    if curBeat >= 436 and curBeat <= 500 then
        triggerEvent('Add Camera Zoom','0.005','')
    end
end
function setHudVisible(visible)
    if not hideHud then
        setProperty('scoreTxt.visible',visible)
    end
    if timeBarType ~= 'Disabled' then
        setProperty('timeTxt.visible',visible)
        setProperty('timeBar.visible',visible)
        setProperty('timeBarBG.visible',visible)-- For 0.6.3
    end
end
function onEvent(name,v1,v2)
    if name == 'Triggers Paranoia' then
        if v1 == '0.55' then
            setProperty('gfVirtual.alpha',1)
            playAnim('gfVirtual','anim',true)
        elseif v1 == '0.75' then
            cancelTween('gameZoom')
            
            triggerEvent('Camera Follow Pos', '','')
            setProperty('camGame.alpha',0.001)
            setProperty('camHUD.alpha',0.001)
            removeLuaSprite('gfVirtual',true)
            setHudVisible(false)
        elseif v1 == '1' then
            setProperty('camGame.alpha',1)
            callOnHScript('removeCharacterFromMemory',{'vDialog2'})
            setProperty('camGame.scroll.x',-400)
            setProperty('camGame.scroll.y',-400)
            setProperty('camHUD.alpha',1)
        elseif v1 == '2' then
            setHudVisible(true)
        elseif v1 == '3' then
            if v2 == '0' then
                beatStyle = 0
                setShaderFloat('mirrorShader','zoom',1)
                setShaderFloat('mirrorShader','x',0)
            elseif v2 == '1' then
                mirrorCur = 1
                beatStyle = 1

            elseif v2 == '2' then
                mirrorCur = 1
                beatStyle = 2
            end
        end
    end
end
function goodNoteHit(id,data,type,sus)
    if songPos >= 105000 and not getPropertyFromGroup('notes',id,'noAnimation') and getProperty('boyfriend.curCharacter') == 'vBF' then
        playAnim('boyfriend',getProperty('singAnimations['..data..']')..'-alt',true)
        setProperty('boyfriend.holdTimer',0)
    end
end