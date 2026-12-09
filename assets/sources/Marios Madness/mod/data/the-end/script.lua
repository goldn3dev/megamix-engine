function onCreate()
    setProperty('skipArrowStartTween',true)
    makeLuaSprite('songText','mario/costume/endtext',0,0)
    setObjectCamera('songText','other')
    screenCenter('songText')
    setProperty('songText.alpha',0.001)
    addLuaSprite('songText',false)

    makeAnimatedLuaSprite('costumeLetsGo','mario/costume/Costume_Letsago',0,0)
    addAnimationByPrefix('costumeLetsGo','anim','Lets A Go',24,false)
    setProperty('costumeLetsGo.alpha',0.001)
    setObjectCamera('costumeLetsGo','hud')
    addLuaSprite('costumeLetsGo',false)

    makeLuaSprite('endPicture','mario/costume/end',0,0)
    scaleObject('endPicture',1.2,1.2)
    setProperty('endPicture.alpha',0.001)
    setObjectCamera('endPicture','other')
    screenCenter('endPicture')
    addLuaSprite('endPicture',false)
    
    setProperty('camGame.alpha',0.001)
    setProperty('camHUD.alpha',0.001)

    setProperty('camGame.flashSprite.alpha',0.8)

    addCharacterToList('costumedark','dad')

    for notes = 0,getProperty('unspawnNotes.length')-1 do
        if getPropertyFromGroup('unspawnNotes',notes,'strumTime') >= 112360 and not getPropertyFromGroup('unspawnNotes',notes,'mustPress') then
            setPropertyFromGroup('unspawnNotes',notes,'visible',false)
        end
    end
end
function onCreatePost()
    callScript('extra_scripts/createShader','runShader',{{'other'},'tvShader'})
end
function onEvent(name,v1,v2)
    if name == 'Triggers The End' then
        if v1 == '0' then
            doTweenAlpha('endPicAlpha','endPicture',1,2)
        elseif v1 == '1' then
            cancelTween('endPicAlpha')
            doTweenAlpha('endPicAlphaExit','endPicture',0,4)
        elseif v1 == '2' then
            setProperty('camGame.alpha',1)
            setProperty('camHUD.alpha',1)
            callScript('extra_scripts/createShader','removeShaderCamera',{'tvShader','other'})
        elseif v1 == '3' then
            --callScript('scripts/cameraMoviment','setCamPos',{200,500,'dad'})
            callScript('scripts/cameraMoviment','setCamPos',{getProperty('dadGroup.x')+230,getProperty('dadGroup.y')+380,'dad'})
        elseif v1 == '4' then
            doTweenAlpha('gameAlpha','camGame.flashSprite',0,0.8)
        elseif v1 == '5' then
            playAnim('costumeLetsGo','anim',true)
            setProperty('costumeLetsGo.alpha',1)
        elseif v1 == '6' then
            cancelTween('gameAlpha')
            setProperty('camGame.flashSprite.alpha',1)
            callScript('scripts/cameraMoviment','setCamPos',{getProperty('dadGroup.x')+350,getProperty('dadGroup.y')+230,'dad'})
            removeLuaSprite('costumeLetsGo',true)
        elseif v1 == '7' then
            doTweenAlpha('gameAlpha','camGame.flashSprite',0,0.6)
            doTweenAlpha('hudAlpha','camHUD',0,0.6)
        elseif v1 == '9' then

            triggerEvent('Change Character','dad','costumedark')
            playAnim('dad','wahoo',true)
            setProperty('dad.specialAnim',true)
            setProperty('defaultCamZoom',1)
            callScript('scripts/cameraMoviment','setCamPos',{200,300})
            setProperty('camGame.flashSprite.alpha',1)
            setProperty('boyfriend.visible',false)
            setProperty('boyfriendGroup.visible',false)
            for strums = 0,3 do
                setPropertyFromGroup('opponentStrums',strums,'visible',false)
                setPropertyFromGroup('playerStrums',strums,'x',414 + (130*strums))
            end
        elseif v1 == '10' then
            doTweenAlpha('hudAlpha','camHUD',1,0.6)
            setProperty('defaultCamZoom',1.1)

        elseif v1 == '11' then
            doTweenAlpha('gameAlpha','camGame',0,0.6)
            doTweenAlpha('hudAlpha','camHUD',0,0.6)
        end
    elseif name == 'Show Song' then
        if v1 == '1' then
            removeLuaSprite('songText',true)
        else
            setProperty('songText.alpha',1)
        end
    end
end
function onTimerCompleted(tag)
    if tag == 'dadOpacity' then
        doTweenAlpha('dadAlpha','dad',0,0.5,'quadIn')
        runTimer('dadBackAlpha',1)
    elseif tag == 'dadBackAlpha' then
        doTweenAlpha('dadAlpha','dad',1,1,'quadIn')
    end
end
function opponentNoteHit(id,data,type,sus)
    if getSongPosition() > 112360 then
        cancelTween('dadAlpha')
        cancelTimer('dadOpacity')
        cancelTimer('dadBackAlpha')
        setProperty('dad.alpha',1)
        runTimer('dadOpacity',0.15)
    end
end