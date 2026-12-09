function onCreate()
    addCharacterToList('devilmariotalk','dad')
    setProperty('camGame.alpha',0.001)
    setProperty('camHUD.alpha',0.001)
end
function onSongStart()
    setProperty('camGame.alpha',1)
    cameraFlash('game','000000',5)
end
function opponentNoteHit(id,data,type,sus)
    if getProperty('dad.idleSuffix') == '-alt' then
        playAnim('dad',getProperty('singAnimations['..data..']')..'-alt',true)
        setProperty('dad.holdTimer',0)
    end
end
function onEvent(name,v1,v2)
    if name == 'Triggers No Hope' then
        if v1 == '0' then
            callScript('scripts/cameraMoviment','doCamTween',{'dadX','dadY',3,'quadInOut'})
            triggerEvent('Change Character','dad','devilmariotalk')
            playAnim('dad','talk',true)
            setProperty('dad.specialAnim',true)
        elseif v1 == '1' then
            setProperty('dad.idleSuffix','-alt')
        elseif v1 == '2' then
            setProperty('dad.idleSuffix','')
        end
    end
end
function onBeatHit()

    -- if curBeat == 124 or curBeat == 405  then
    --     triggerEvent('Power Attack','','')
    -- end

    if curBeat % 2 == 0 then

        if curBeat >= 128 and curBeat <= 208 then
            triggerEvent('Add Camera Zoom','0.02','')
        end

        if curBeat >= 144 and curBeat <= 208 then
            triggerEvent('Add Camera Zoom','0.02','')
            triggerEvent('Screen Shake','0.27, 0.003','0.27, 0.0015')
        end

        if curBeat >= 400 and curBeat <= 455 then
            triggerEvent('Add Camera Zoom','0.02','')
        end

    end

    if curBeat % 4 == 0 then

        if curBeat >= 216 and curBeat <= 276 then
            triggerEvent('Add Camera Zoom','0.04','0.01')
        end

        if curBeat >= 456 and curBeat <= 552 then
            triggerEvent('Add Camera Zoom','0.04','0.01')
        end

    end

    if curBeat >= 280 and curBeat <= 344 then
        triggerEvent('Add Camera Zoom','0.02','')
        triggerEvent('Screen Shake','0.27, 0.004','0.27, 0.002')
    end

end