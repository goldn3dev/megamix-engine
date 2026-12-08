
function onCreate()
    addCharacterToList('peachtalk1','dad')
    addCharacterToList('peachtalk2','bf')
    addCharacterToList('peachtheG','dad')

end
function onCreatePost()
    setProperty('camHUD.alpha',0.001)
    setProperty('camGame.zoom',1)
    setProperty('defaultCamZoom',1)
end
function onBeatHit()
    if curBeat % 8 == 0 then
        if curBeat >= 136 and curBeat <= 199 then
            triggerEvent('Triggers Dark Forest','4','')
        end
    end

    if curBeat >= 300 then
        triggerEvent('Triggers Dark Forest','6','')
    end
end
function onUpdatePost()
    local cal = getSongPosition()/bpm
    setProperty('dad.x',getProperty('dadGroup.x') + getProperty('dad.positionArray[0]')  + (80 * math.cos(cal/6)))
    setProperty('dad.y',getProperty('dadGroup.y') + getProperty('dad.positionArray[1]') + 100 + (80 * math.sin(cal/3)))
end
function onEvent(name,v1,v2)
    if name == 'Triggers Dark Forest' then
        if v1 == '-1' then
            setProperty('defaultCamZoom',0.5)
        elseif v1 == '0' then
            triggerEvent('Change Character','dad','peachtalk1')
            characterPlayAnim('dad','talk',true)
            setProperty('dad.specialAnim',true)
            callScript('scripts/global_functions','hudAlpha',{0,1,'cubeOut',true})
        elseif v1 == '1' then
            setProperty('dadGroup.y',-4000)
            triggerEvent('Change Character','dad','peachthe')
            setProperty('boyfriendGroup.y',-3750)
            triggerEvent('Change Character','bf','bfihy')
            setProperty('boyfriend.y',getProperty('boyfriend.y')-400)
            doTweenY('bfY','boyfriend',getProperty('boyfriend.y')+400,1.5,'bounceOut')

            callScript('scripts/global_functions','hudAlpha',{1,1,'cubeOut',true})
            setProperty('dad.visible',true)

        elseif v1 == '2' then
            cancelTween('bfY')
            setProperty('dadGroup.y',-200)
            setProperty('boyfriendGroup.y',250)
            triggerEvent('Change Character','dad','peachtheG')
            setCamPos('1200','750','bf')
        elseif v1 == '5' then
            doCamTween(nil,'curY+4300',2,'expoInOut')
        elseif v1 == '8' then
            doCamTween('dadX','dadY',1.5,'cubeInOut')
            doTweenZoom('gameZoom','camGame',0.65,1.5,'sineIn')
        elseif v1 == '11' then
            setCamPos('bfX+100','bfY+50','bf')

        elseif v1 == '12' then
            setProperty('dad.visible',false)
            triggerEvent('Change Character','bf','peachtalk2')
            setProperty('boyfriend.flipX',false)
            setProperty('boyfriend.x',getProperty('boyfriend.x')-500)
            characterPlayAnim('boyfriend','hey',true)
            setProperty('boyfriend.specialAnim',true)
            setProperty('boyfriend.stunned',true)
        elseif v1 == '13' then
            setCamPos(1120,-3400,'bf')
            doCamTween(nil,'curY-6000',1,'cubeInOut')
        elseif v1 == '14' then
            setProperty('camGame.visible',false)
        end
    end
end

function doCamTween(x,y,time,easing)
    callScript('scripts/cameraMoviment','doCamTween',{x,y,time,easing})
end
function setCamPos(x,y,target)
    callScript('scripts/cameraMoviment','setCamPos',{x,y,target})
end
function onStepHit()
    if curStep == 1052 then
        doTweenZoom('zomss', 'camGame', 1, 0.5, 'cubeOut')
        doTweenAlpha('cameasdad', 'camHUD', 0.5, 0.10, 'linear')
    end
    if curStep == 1056 then
        doTweenAlpha('cameasdadss', 'camHUD', 1, 0.10, 'linear')
    end
    if curStep == 1068 then
        doTweenZoom('zom', 'camGame', 1, 0.4, 'cubeOut')
        doTweenAlpha('cameasdadssssss', 'camHUD', 0, 0.10, 'linear')
    end
    if curStep == 1072 then
        doTweenAlpha('cameasdadddsds', 'camHUD', 1, 0.10, 'linear')
    end
    if curStep > 160 and curStep < 1190 then
        triggerEvent('Triggers Dark Forest','7','')
    end
    if curStep > 1200 then
        triggerEvent('Triggers Dark Forest','7','1')
    end
end