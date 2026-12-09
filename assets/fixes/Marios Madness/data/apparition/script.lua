function onCreate()
    makeAnimatedLuaSprite('warioOverlay','modstuff/Wario_Apparition_Overlay_v1',0,0)
    addAnimationByPrefix('warioOverlay','anim','WarioOverlay',24,true)
    setProperty('warioOverlay.alpha',0.001)
    setObjectCamera('warioOverlay','other')
    addLuaSprite('warioOverlay',false)
    
    makeLuaSprite('warioRedOverlay',nil,-500,-500)
    setScrollFactor('warioRedOverlay',0,0)
    setProperty('warioRedOverlay.alpha',0.01)
    makeGraphic('warioRedOverlay',screenWidth,screenHeight,'FF0000')
    setBlendMode('warioRedOverlay','multiply')
    scaleObject('warioRedOverlay',3,3)
    addLuaSprite('warioRedOverlay',true)
end
function onCreatePost()
    setProperty('dad.scale.x',0.1)
    setProperty('dad.scale.y',0.1)
    setProperty('dad.alpha',0.001)
end
function onEvent(name,v1,v2)
    if name == 'Triggers Apparition' then
        if v1 == '1' then
            doTweenZoom('gameZoom','camGame',1.6,11.6,'linear')
            doTweenAlpha('overRed','warioRedOverlay',0.6,10,'quadInOut')
            doTweenAlpha('overlayAlpha','warioOverlay',0.6,10,'quadInOut')
        elseif v1 == '2' then
            cancelTween('gameZoom')
            cancelTween('overRed')
            cancelTween('overlayAlpha')
            doTweenAlpha('overRedExit','warioRedOverlay',0,1,'quadIn')
            doTweenAlpha('overlayAlphaExit','warioOverlay',0,1,'quadIn')
        elseif v1 == '4' then
            doTweenX('dadScaleX','dad.scale',0.2,5,'quadIn')
            doTweenY('dadScaleY','dad.scale',0.2,5,'quadIn')
            doTweenAlpha('dadAlpha','dad',0,5,'quadIn')
        elseif v1 == '5' then
            setProperty('camGame.visible',false)
            setProperty('camHUD.visible',false)
            --setProperty('camOther.visible',false)
        end
    end
    
end
function onTweenCompleted(tag)
    if tag == 'overRedExit' then
        removeLuaSprite('warioRedOverlay',true)
    elseif tag == 'overlayAlphaExit' then
        removeLuaSprite('warioOverlay',true)
    end
end
function onSongStart()
    doTweenX('dadScaleX','dad.scale',1,2,'cubeOut')
    doTweenY('dadScaleY','dad.scale',1,2,'cubeOut')
    doTweenAlpha('dadAlpha','dad',1,2,'cubeOut')
end