function onCreatePost()
    setProperty('dadGroup.x',2000)
    addCharacterToList('racet1','dad')
    addCharacterToList('racet2','dad')
    addCharacterToList('racet3','dad')

    makeLuaSprite('kratos','mario/Races/KRAAAATOOOOOS',2460,-90)
    addLuaSprite('kratos',false)

    
end
function onEvent(name,v1,v2)
    if name == 'Triggers Race Traitors' then
        if v1 == '0' then
            setProperty('camZooming',true)
            triggerEvent('Change Character','dad','racet1')
            playAnim('dad','talk')
            doTweenX('dadX','dadGroup',50,1,'expoOut')
        elseif v1 == '1' then
            triggerEvent('Change Character','dad',v2)
            playAnim('dad','talk')
        elseif v1 == '9' then
            doTweenX('kratosX','kratos',460,0.5,'quadIn')
        elseif v1 == '10' then
            setProperty('camGame.alpha',0)
        end
    end
end
function onBeatHit()
    if curBeat >= 196 and curBeat <= 260 then
        triggerEvent('Add Camera Zoom','0.01','')
    end
end