function onCreate()
    makeAnimatedLuaSprite('boom','mario/secret/SECRETEXPLOSION',250,-290)
    scaleObject('boom',1.5,1.5)
    addAnimationByPrefix('boom','BOOM','10',35,false)
    setProperty('boom.alpha',0.001)
    

    makeAnimatedLuaSprite('bulletWarning','mario/secret/BulletBill_Warning',0,0)
    addAnimationByPrefix('bulletWarning','static','warning',24,true)
    addAnimationByPrefix('bulletWarning','exit','blow away',24,true)
    addOffset('bulletWarning','exit',260)
    setProperty('bulletWarning.offset.x',-200)
    setProperty('bulletWarning.y',-800)
    playAnim('bulletWarning','static')
    setObjectCamera('bulletWarning','hud')
    screenCenter('bulletWarning','x')
    addLuaSprite('bulletWarning',false)

    addLuaSprite('boom',true)
    setProperty('camGame.alpha',0.001)
    setProperty('camHUD.alpha',0.001)
end
function onCreatePost()
    setProperty('isCameraOnForcedPos',true)
    setProperty('camFollow.y',-500)
end
function onSongStart()
    doTweenAlpha('gameAlpha','camGame',1,1,'linear')
    doTweenZoom('gameZoom','camGame',1.2,12,'sineInOut')
end
function onTimerCompleted(tag)
    if tag == 'boom' then
        playAnim('boom','BOOM',true)
        setProperty('boom.animation.curAnim.curFrame',3)
        setProperty('boom.alpha',1)
    elseif tag == 'destroyBulletWarning' then
        removeLuaSprite('bulletWarning',true)
    end
end
function onEvent(name,v1,v2)
    if name == 'Triggers Dictator' then
        if v1 == '1' then
            doTweenY('camTweenY','camFollow',450,2,'cubeInOut')

        elseif v1 == '2' then
            cancelTween('gameZoom')
            doTweenZoom('gameZoom','camGame',1.4,0.4,'expoIn')

        elseif v1 == '3' then
            doTweenZoom('gameZoom','camGame',getProperty('defaultCamZoom')-0.1,1.5,'cubeInOut')

        elseif v1 == '4' then
            cancelTween('camTweenY')
            cancelTween('gameZoom')
            setProperty('isCameraOnForcedPos',false)

        elseif v1 == '8' then
            setProperty('isCameraOnForcedPos',true)
            doTweenY('camTweenY','camFollow',-500,0.5,'cubeOut')
            doTweenZoom('gameZoom','camGame',getProperty('defaultCamZoom')-0.1,0.5)
            runTimer('boom',0.25)

        elseif v1 == '9' then
            setProperty('camGame.visible',false)
        elseif v1 == '11' then
            cancelTween('bulletWarning')
            playAnim('bulletWarning','exit',true)
            runTimer('destroyBulletWarning',1)
        elseif v1 == '12' then
            doTweenY('bulletWarning','bulletWarning',screenHeight/2 - 200,1.5,'quadOut')
        end
    end
end