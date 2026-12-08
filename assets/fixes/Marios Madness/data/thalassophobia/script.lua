function onCreate()
    setProperty('skipArrowStartTween',true)
end
function onCreatePost()
    setProperty('camGame.alpha',0.001)
    callScript('scripts/global_functions','hudVisible',{false})
    for strums = 0,3 do
        setPropertyFromGroup('playerStrums',strums,'alpha',0)
        setPropertyFromGroup('opponentStrums',strums,'alpha',0)
    end
end
function onEvent(name,v1,v2)
    if name == 'Triggers Thalassophobia' then
        if v1 == '3' then
            cameraFlash('game','000000',1)
            setProperty('camGame.alpha',1)
            setProperty('isCameraOnForcedPos',true)
            doTweenX('camTweenX','camFollow',1020,3,'quadInOut')
            doTweenY('camTweenY','camFollow',750,3,'quadInOut')
            doTweenZoom('gameZoom','camGame',0.7,3,'quadInOut')
        elseif v1 == '4' then
            setProperty('isCameraOnForcedPos',false)
        elseif v1 == '5' then
            callScript('scripts/global_functions','hudAlpha',{1,1,'quadInOut'})
        end
    end
end
function onSectionHit()
    if curSection == 7 then
        callScript('scripts/global_functions','hudVisible',{true})
        callScript('scripts/global_functions','hudAlpha',{0,0})
        for strums = 0,7 do
            if middlescroll and strums < 3 then
                noteTweenAlpha('noteUniAlpha'..strums,strums,0.35,1,'quadInOut')
            else
                noteTweenAlpha('noteUniAlpha'..strums,strums,1,1,'quadInOut')
            end
        end
    elseif curSection == 162 then
        setProperty('camGame.visible',false)
        setProperty('camHUD.visible',false)
    end
end