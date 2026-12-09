function onCreate()
    addLuaScript('extra_scripts/blackThink')
    addLuaScript('extra_scripts/createShader')
    setProperty('blackThink.alpha',0.5)

    addCharacterToList('luigi_fountain3d','dad')
    addCharacterToList('bf-back3d','boyfriend')
    makeAnimatedLuaSprite('lgLaugh','mario/abandoned/Fountain_Luigi_2D_Laugh',0,0)
    addAnimationByPrefix('lgLaugh','anim','laugh',24,false)
    setObjectCamera('lgLaugh','hud')
    setProperty('lgLaugh.alpha',0.001)

    screenCenter('lgLaugh')
    setProperty('lgLaugh.y',getProperty('lgLaugh.y')+100)
    addLuaSprite('lgLaugh',false)


    makeAnimatedLuaSprite('lgTv','mario/abandoned/Abandoned_Intro_Assets2',0,0)
    addAnimationByPrefix('lgTv','anim','TV',24,true)
    setObjectCamera('lgTv','hud')
    scaleObject('lgTv',0.8,0.8)
    updateHitbox('lgTv')
    screenCenter('lgTv')
    addLuaSprite('lgTv',true)

    makeAnimatedLuaSprite('lgIntro','mario/abandoned/Abandoned_Intro_Assets2',0,0)
    addAnimationByPrefix('lgIntro','anim','StaticFinal',24,true)
    setObjectCamera('lgIntro','hud')
    scaleObject('lgIntro',0.8,0.8)
    screenCenter('lgIntro')
    addLuaSprite('lgIntro',false)
    
    
    makeAnimatedLuaSprite('lgStatic','mario/abandoned/redstatic',0,0)
    addAnimationByPrefix('lgStatic','static','red static',24,true)
    setObjectCamera('lgStatic','hud')
    setProperty('lgStatic.alpha',0.001)
    addLuaSprite('lgStatic',true)

    setProperty('camHUD.alpha',0.001)
    setProperty('camGame.alpha',0.001)

    makeLuaSprite('lgOverlay','mario/abandoned/fog')
    setObjectCamera('lgOverlay','hud')
    setProperty('lgOverlay.alpha',0.001)
    addLuaSprite('lgOverlay',true)

    makeLuaSprite('hitWater','mario/abandoned/popup',0,0)
    setObjectCamera('hitWater','hud')
    scaleObject('hitWater',0.7,0.7)
    screenCenter('hitWater')
    setProperty('hitWater.alpha',0.001)
    addLuaSprite('hitWater',true)
  
end
function onBeatHit()
    if curBeat >= 64 and (curBeat < 80 and curBeat % 4 ~= 1 or (curBeat >= 80 and curBeat < 128 or 
    curBeat >= 132 and curBeat < 192 or
    curBeat > 276 and curBeat < 311 or
    curBeat > 316 and curBeat < 384 or
    curBeat > 389 and curBeat < 451)
    ) then
        triggerEvent('Add Camera Zoom','','')
    end
end
function onCreatePost()
    callScript('extra_scripts/createShader','createShader',{'tvGame','TvEffect'})
    callScript('extra_scripts/createShader','runShader',{'camGame','tvGame'})

    setShaderFloat('tvGame','vignetteIntensity',0)
    setShaderBool('tvGame','lineTv',true)
    setShaderFloat('tvGame','contrast',0.2)
    callScript('scripts/global_functions','hudVisible',{false,true})

end
function onSongStart()
    if curStep == 0 then
        doTweenAlpha('hudAlpha','camHUD',1,14,'quadOut')
        doTweenZoom('hudZoom','camHUD',1.2,14,'sineOut')
        playAnim('lgIntro','anim',true)
    end
end
function onEvent(name,v1,v2)
    if name == 'Triggers Universal' then
        if v1 == '3' then
            playAnim('dad','Hey',true)
            setProperty('dad.specialAnim',true)
            setProperty('defaultCamZoom',getProperty('defaultCamZoom')+0.1)
        elseif v1 == '6' or v1 == '12' then
            doTweenAlpha('redstatic','lgStatic',1,1,'circIn')
        elseif v1== '7' then
            doTweenAlpha('hitAlpha','hitWater',1,0.5,'cubeOut')
        elseif v1 == '8' then
            cancelTween('hitAlpha')
            doTweenAlpha('hitAlphaExit','hitWater',0,0.5,'cubeOut')
        elseif v1 == '9' then
            doTweenAlpha('lgFog','lgOverlay',0,1,'linear')
            callScript('extra_scripts/createShader','doShaderTween',{{'tvShader','tvGame'},'tvIntensity',0.001,1,'cubeInOut'})
            doTweenAlpha('gameAlpha','camGame',0,1,'linear')
            setProperty('lgLaugh.y',getProperty('lgLaugh.y')+500)
            setProperty('lgLaugh.alpha',1)
            doTweenY('lgY','lgLaugh',getProperty('lgLaugh.y')-500,2,'expoOut')
            playAnim('lgLaugh','anim',true)

        elseif v1 == '10' then
  
            setProperty('camGame.alpha',1)
            cameraFlash('game','FFFFFF',1)
            cancelTween('gameAlpha')
            cancelTween('lgY')
            removeLuaSprite('lgLaugh',true)
            triggerEvent('Change Character','dad','luigi_fountain3d')
            triggerEvent('Change Character','bf','bf-back3d')
            cancelTween('redstatic')
            setProperty('lgStatic.alpha',0)
            
        elseif v1 == '11' then
            doTweenAlpha('lgFog','lgOverlay',0.9,1,'cubeOut')
            doTweenAlpha('wetWaterAlpha','wetWater',0,2,'cubeOut')
            callScript('extra_scripts/createShader','doShaderTween',{{'tvShader','tvGame'},'tvIntensity',0.0025,2,'cubeInOut'})
        elseif v1 == '14' then
            doTweenAlpha('hudAlpha','camHUD',0,0.5,'cubeOut')
            doTweenAlpha('gameAlpha','camGame',0,0.5,'cubeOut')
        elseif v1 == '15' then
            cancelTween('redstatic')
            setProperty('lgStatic.alpha',0)
            cameraFlash('game','FFFFFF',1)
            setProperty('camHUD.alpha',1)
        elseif v1 == '16' then
            setProperty('lgStatic.alpha',1)
        end
    elseif name == 'Wet Water' then
        if v1 == '2' then
            doTweenAlpha('wetWaterAlpha','wetWater',1,0.5,'cubeIn')
        else
            cancelTween('wetWaterAlpha')
            setProperty('wetWater.alpha',0.7)
        end
    end
end
function onTweenCompleted(tag)
    if tag == 'hitAlphaExit' then
        removeLuaSprite('hitWater',true)
    end
end
function onSectionHit()
    if curSection == 8 then
        cameraFlash('game','FFFFFF',1)
        cancelTween('redstatic')
        setObjectCamera('lgStatic','hud')
        setProperty('lgStatic.alpha',0)
        cancelTween('hudZoom')
        cancelTween('hudAlpha')
        setProperty('camGame.alpha',1)
        setProperty('camGame.zoom',getProperty('camGame.zoom')+0.2)
        removeLuaSprite('lgIntro',true)
        removeLuaSprite('lgTv',true)
        callScript('scripts/global_functions','hudVisible',{true,true})
        callScript('extra_scripts/createShader','removeShaderCamera',{'tvShader','other'})

        
    elseif curSection == 24 then
        setShaderFloat('tvGame','contrast',0)
        removeLuaSprite('blackThink',true)
        removeLuaScript('extra_scripts/blackThink')
    elseif curSection == 122 then
        callScript('scripts/global_functions','hudAlpha',{0,0.7,'cubeOut',true})
    end
end