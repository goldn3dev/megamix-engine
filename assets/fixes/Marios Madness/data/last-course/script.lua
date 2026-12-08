function onCreate()
    setProperty('camGame.alpha',0.01)
    setProperty('skipArrowStartTween',true)
    setProperty('skipCountdown',true)
end
function onCreatePost()
    callScript('scripts/global_functions','hudAlpha',{0,0,'linear',true})
end
function onSongStart()
    callScript('scripts/global_functions','hudAlpha',{0,0.6})
    cameraFlash('game','000000',10)
    setProperty('camGame.alpha',1)
end
function onEvent(name,v1,v2)
    if name == 'Triggers Universal' then
        if v1 == '2' then
            setProperty('isCameraOnForcedPos',true)
            callScript('scripts/cameraMoviment','doCamTween',{'dadX','dadY',4,'cubeInOut'})
        elseif v1 == '3' then
            setProperty('isCameraOnForcedPos',false)
            callScript('scripts/global_functions','hudAlpha',{1,0.6,nil,true})
        elseif v1 == '4' then
            callScript('scripts/cameraMoviment','setAllCameraPos',{600,556})
        elseif v1 == '5' then
            callScript('scripts/cameraMoviment','setAllCameraPos',{nil,nil})
        end
    end
end