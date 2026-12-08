function onTweenCompleted(tag)
    if tag == 'bfUp' then
        doTweenY('bfFall','boyfriend',getProperty('boyfriend.y')+50,0.2,'quadIn')
    elseif tag == 'bfAttackX' then
        playAnim('boyfriend','attack')
        setProperty('boyfriend.specialAnim',true)
        cameraShake('game',0.007,0.15)
        cameraShake('hud',0.007,0.15)
        playAnim('dad','fall',true)
        setProperty('dad.specialAnim',true)
        doTweenY('dadJumpY','dad',getProperty('dad.y')-400,0.6,'quadOut')
        doTweenX('dadX','dad',getProperty('dad.x')-1360,1.5)
        doTweenAngle('dadAngle','dad',-70,1.5,'quadOut')
    elseif tag == 'dadJumpY' then
        doTweenY('dadFallY','dad',getProperty('dad.y')+1500,0.9,'quadIn')
    elseif tag == 'dadFallY' then
        runTimer('lgHand',0.5)
    end
end
function onTimerCompleted(tag)
    if tag == 'lgHand' then
        cancelTween('dadAngle')
        playAnim('dad','hand')
        cancelTween('dadX')
        setProperty('dad.angle',0)
        setProperty('dad.x',getProperty('dad.x')+300)
        setProperty('dad.y',getProperty('dad.y')-500)
        setProperty('dad.specialAnim',true)
    end
end

function onEvent(name,v1,v2)
    if name == 'Triggers I Hate You' then
        if v1 == '5' then
            playAnim('boyfriend','prejump',true)
            setProperty('boyfriend.specialAnim',true)
        elseif v1 == '6' then
            playAnim('boyfriend','spin',true)
            setProperty('boyfriend.specialAnim',true)
            doTweenY('bfUp','boyfriend',getProperty('boyfriend.y')-50,0.2,'quadOut')
            doTweenX('bfAttackX','boyfriend',getProperty('boyfriend.x')-820,0.4)
        elseif v1 == '9' then
            setProperty('isCameraOnForcedPos',true)
            callScript('scripts/cameraMoviment','doCamTween',{'dadX','bfY',2.5,'cubeInOut'})
        elseif v1 == '10' then
            doTweenZoom('gameZoom','camGame',1,10,'cubeInOut')
            setProperty('camZooming',false)
        elseif v1 == '11' then
            setProperty('camGame.visible',false)
            setProperty('camHUD.visible',false)
        end
    end
end
function onBeatHit()
    if curBeat >= 48 and curBeat <= 96 then
        triggerEvent('Add Camera Zoom','0.008','')
    end

    if curBeat >= 100 and curBeat <= 226 then
        triggerEvent('Add Camera Zoom','0.008','')
    end

    if curBeat >= 228 and curBeat <= 356 then
        triggerEvent('Add Camera Zoom','0.008','')
    end
end