local playCutscene = true
local playedCutscene = false
function onCreate()
    addLuaScript('extra_scripts/createShader')

    callScript('extra_scripts/createShader',{'bfFill','ColorFillShader',true})
    makeLuaSprite('blackScreen',nil,-500,-400)
    makeGraphic('blackScreen',screenWidth*2,screenHeight*2,'000000')
    --setObjectCamera('blackScreen','hud')
    setProperty('blackScreen.alpha',0.01)
    setScrollFactor('blackScreen',0,0)
    addLuaSprite('blackScreen',true)

    makeAnimatedLuaSprite('LuigiDie','mario/IHY/cutscene/OGN_Cutscene',screenWidth/2 - 700,screenHeight - 600)
    addAnimationByPrefix('LuigiDie','anim','LuigiAnim',24,false)
    setProperty('LuigiDie.alpha',0.001)
    setProperty('LuigiDie.offset.x',0)
    setProperty('LuigiDie.offset.y',0)
    setScrollFactor('LuigiDie',0,0)
    scaleObject('LuigiDie',1.7,1.7)
    --updateHitBox('LuigiDie')
    --setObjectCamera('LuigiDie','hud')
    addLuaSprite('LuigiDie',true)


    if playCutscene then
        setProperty('skipCountdown',true)
        
        makeAnimatedLuaSprite('introbg','mario/IHY/cutscene/ihy_intro_bg',0,0)
        addAnimationByPrefix('introbg','anim','ihy intro bg stage no way',10,true)
        setObjectCamera('introbg','other')
        setProperty('introbg.antialiasing',false)
        scaleObject('introbg',3.7,3.7)
        screenCenter('introbg')
        setProperty('introbg.y',-100)
        addLuaSprite('introbg',false)

        makeAnimatedLuaSprite('introLText','mario/IHY/cutscene/ihy_intro_text',getProperty('introbg.x') + (getProperty('introbg.width')/2) - 100,getProperty('introbg.y') + getProperty('introbg.height')/2)
        addAnimationByPrefix('introLText','0','ihy intro text you',0,false)
        
        addAnimationByPrefix('introLText','1','ihy intro text thought',0,false)
        addAnimationByPrefix('introLText','2','ihy intro text koopa',0,false)
        addAnimationByPrefix('introLText','3','ihy intro text worked',0,false)
        addAnimationByPrefix('introLText','4','ihy intro text alone',0,false)

        
        setProperty('introLText.antialiasing',false)
        setObjectCamera('introLText','other')
        scaleObject('introLText',3.7,3.7)
        setProperty('introLText.alpha',0.001)
        addLuaSprite('introLText',false)

        makeAnimatedLuaSprite('introM','mario/IHY/cutscene/mario_intro_ihy',getProperty('introbg.x') - 80,getProperty('introbg.y') + 535)
        addAnimationByPrefix('introM','walking','mario intro ihy walk',10,true)
        addAnimationByPrefix('introM','looking','mario intro ihy looking up',10,false)
        addAnimationByPrefix('introM','huh','mario intro ihy huh',0,false)
        addAnimationByPrefix('introM','shocked','mario intro ihy shocked',10,false)
        addAnimationByPrefix('introM','scared','mario intro ihy scared',10,false)
        addAnimationByPrefix('introM','transition','mario intro ihy transition',10,false)
        addAnimationByIndices('introM','idle','mario intro ihy walk','2',10)

        playAnim('introM','idle')
        setObjectCamera('introM','other')
        scaleObject('introM',3.7,3.7)
        setProperty('introM.antialiasing',false)
        addLuaSprite('introM',false)

        makeAnimatedLuaSprite('introL','mario/IHY/cutscene/ihy_luigi_intro',getProperty('introbg.x') + getProperty('introbg.width') - 15,getProperty('introbg.y') + 530)
        addAnimationByPrefix('introL','walking','ihy luigi intro walk',10,true)
        addAnimationByPrefix('introL','idle','ihy luigi intro stand',10,true)
        addAnimationByPrefix('introL','transition','ihy luigi intro transition',10,true)
        addAnimationByPrefix('introL','alone','ihy luigi intro alone',10,true)
        addAnimationByPrefix('introL','worked','ihy luigi intro worked',10,true)

        setObjectCamera('introL','other')
        scaleObject('introL',3.7,3.7)
        setProperty('introL.antialiasing',false)
        addLuaSprite('introL',false)

        makeLuaSprite('bbar1',nil)
        makeGraphic('bbar1',getProperty('introbg.x') + 3,screenHeight,'000000')
        setObjectCamera('bbar1','other')
        addLuaSprite('bbar1',false)

        makeLuaSprite('bbar2',nil,getProperty('introbg.x') + getProperty('introbg.width') - 3)
        makeGraphic('bbar2',screenWidth - getProperty('bbar2.x') + 3,screenHeight,'000000')
        setObjectCamera('bbar2','other')
        addLuaSprite('bbar2',false)

        runTimer('marioStartRun',stepCrochet*0.019)
    end
end

function onCreatePost()
    setProperty('gf.alpha',0.001)
    
    setupShaders()
    setRGBFill()
    makeLuaSprite('hateYou','mario/IHY/Luigi_IHY_Background_Assets_ete_sech_v2',screenWidth/2 - 250,screenHeight/2 - 50)
    setObjectCamera('hateYou','other')
    scaleObject('hateYou',1.8,1.8)
    updateHitbox('hateYou')
    setProperty('hateYou.offset.x',0)
    setProperty('hateYou.offset.y',0)
    setProperty('hateYou.alpha',0.010)
    addLuaSprite('hateYou',true)

end
function setRGBFill()
    for i, characters in pairs({'boyfriend','dad'})--[[pairs({'boyfriend','dad','gf})]] do
        setShaderFloat(characters..'Shader','red',getProperty(characters..'.healthColorArray[0]'))
        setShaderFloat(characters..'Shader','green',getProperty(characters..'.healthColorArray[1]'))
        setShaderFloat(characters..'Shader','blue',getProperty(characters..'.healthColorArray[2]'))
    end
end

function onEvent(name,v1,v2)
    if name == 'Triggers Oh God No' then
        if v1 == '0' then
            callScript('scripts/cameraMoviment','setCamPos',{'middledadbfX','dadY','all'})
            callScript('scripts/cameraMoviment','setOffs',{0})
            doTweenZoom('gameOGNZoom','camGame',getProperty('defaultCamZoom')-0.15,stepCrochet*0.006,'sineOut')
            shaderFunction('doShaderTween',{{'boyfriendShader','dadShader'},'fade',0,1})
        elseif v1 == '2' then
            shaderFunction('doShaderTween',{{'boyfriendShader','dadShader'},'fade',1,1})
            cancelTween('gameOGNZoom')
            callScript('scripts/cameraMoviment','setCamPos',{nil,nil,'all'})
            callScript('scripts/cameraMoviment','setOffs',{50})
            doTweenZoom('gameZoom','camGame',getProperty('defaultCamZoom'),2,'cubeInOut')
        end
    elseif name == 'Change Character' then
        setRGBFill()
    end
end

function onStartCountdown()
    if playCutscene then
        if (curStep <= 0 or curStep == nil) then
            return Function_Stop;
        else
            removeCutscene()
        end
    end
end

function onBeatHit()
    if curBeat == 23 then
        doTweenZoom("test4", "camEst", 1, 3, 'cubeInOut')
        doTweenY("test5", "camEst.scroll", 0, 3, 'cubeInOut')
    end
end

function shaderFunction(func,vars)
    callScript('extra_scripts/createShader',func,vars)
end

function setupShaders()
    for i, characters in pairs({'boyfriend','dad'}) do
        shaderFunction('createShader',{characters..'Shader','ColorFillShader'})
        shaderFunction('runShaderOnSprite',{characters,characters..'Shader'})
    end
    setRGBFill()
end

function opponentStrums()
    for strums = 0,7 do
        if strums < 4 then
            if downscroll then
                noteTweenY('noteY'..strums,strums,getPropertyFromGroup('strumLineNotes',strums,'y') + screenHeight,0.5,'bounceOut')
            else
                noteTweenY('noteY'..strums,strums,getPropertyFromGroup('strumLineNotes',strums,'y') - screenHeight,0.5,'bounceOut')
            end
        else
            if not middlescroll then
                noteTweenX('noteX'..strums,strums,92 + (112 * (strums-4)),0.5,'cubeOut')
            end
        end
    end
end
function onSongStart()
    for strums = 0,7 do
        if strums < 4 then
            if not middlescroll then
                
                setPropertyFromGroup('strumLineNotes',strums,'x',732 + (112 * strums))
            end
            if downscroll then
                setPropertyFromGroup('strumLineNotes',strums,'y',getPropertyFromGroup('strumLineNotes',strums,'y') - screenHeight)
            else
                setPropertyFromGroup('strumLineNotes',strums,'y',getPropertyFromGroup('strumLineNotes',strums,'y') + screenHeight)
            end
        else
            if not middlescroll then

                setPropertyFromGroup('strumLineNotes',strums,'x',412 + (112 * (strums-4)))
            end
        end
    end
    if curStep > 1 then
        removeCutscene()
        startCountdown()
    end
    if curStep > 88 then
        opponentStrums()
    end
end
function onTimerCompleted(tag)
    if tag == 'marioStartRun' then
        doTweenX('marioCutX','introM',getProperty('introbg.x') + 210,1.5,'linear')
        playAnim('introM','walking')
    elseif tag == 'marioLookUp' then
        playAnim('introM','looking')
        playAnim('introL','walking')
        doTweenX('luigiCutX','introL',getProperty('introbg.x') + getProperty('introbg.width') - 380,2,'linear')
    end
end
function onTweenCompleted(tag)
    if tag == 'marioCutX' then
        runTimer('marioLookUp',1)
        playAnim('introM','idle')
    elseif tag == 'luigiCutX' then
        playAnim('introL','idle')
        playAnim('introM','huh')
        playCutscene = false
        playedCutscene = true
        startCountdown()
    elseif tag == "tag0" then
        removeCutscene()
    elseif tag == 'gameOGNZoom' then
        doTweenZoom('gameZoom','camGame',getProperty('defaultCamZoom')+0.1,stepCrochet*0.138,'sineIn')
    end
end
function removeCutscene()
    cancelTween('test0')
    cancelTween('test2')
    cancelTween('test3')
    setProperty('camOther.zoom',1)
    setProperty('camOther.scroll.y',0)
    removeLuaSprite('introM',true)
    removeLuaSprite('introL',true)
    removeLuaSprite('introbg',true)
    removeLuaSprite('introLText',true)
    removeLuaSprite('bbar1',true)
    removeLuaSprite('bbar2',true)
end
function onStepHit()
    if playedCutscene then
        if curStep == 6 then -- YOU
            setProperty("introLText.alpha", 1)
            playAnim("introLText", '0', true)
            doTweenZoom("test0", "camOther", 1.2, 2, 'cubeOut')
            doTweenY("test1", "camOther.scroll", 40, 2, 'cubeOut')
        elseif curStep == 10 then -- THOUGHT
            playAnim("introLText", '1', true)
        elseif curStep == 15 then -- KOOPA
            playAnim("introLText", '2', true)
            playAnim("introL", 'worked', true)
            playAnim("introM", 'shock', true)
        elseif curStep == 21 then -- WORKED
            playAnim("introLText", '3', true)
            playAnim("introL", 'alone', true)
            playAnim("introM", 'scared', true)
        elseif curStep == 24 then -- music
            playAnim("introM", 'transition', true)
            playAnim("introL", 'transition', true)
        elseif curStep == 25 then -- ALONE
            playAnim("introLText", '4', true)
            doTweenZoom("test2", "camOther", 1.4, 1, 'cubeIn')
            doTweenY("test3", "camOther.scroll", 80, 1, 'cubeIn')

            doTweenAlpha("tag0", "introM", 0, 0.5, 'linear')
            doTweenAlpha("tag1", "introL", 0, 0.5, 'linear')
            doTweenAlpha("tag2", "introLText", 0, 0.5, 'linear')
            doTweenAlpha("tag3", "introbg", 0, 0.5, 'linear')
            doTweenAlpha("tag4", "bbar1", 0, 0.5, 'linear')
            doTweenAlpha("tag5", "bbar2", 0, 0.5, 'linear')
        end
    end

    if curStep == 88 then
        opponentStrums()
    elseif curStep == 1188 then
        doTweenAlpha('blackAlpha','blackScreen',1,2,'cubeOut')
    elseif curStep == 1221 then
        
        doTweenY('Luigi','LuigiDie',-300,1,'sineOut')
        doTweenAlpha('LuigiAlpha','LuigiDie',1,1,'cubeOut')
        playAnim('LuigiDie','anim',true)
        setProperty('vocals.volume',1)
    elseif curStep == 1235 then
        cameraShake('game',0.01,0.5)
    elseif curStep == 1248 then
        removeLuaSprite('LuigiDie',true)
        removeLuaSprite('blackScreen',true)
        cameraFlash('game','FFFFFF',1)
    elseif curStep == 1380 then
        setProperty('camOther.zoom',1)
        cameraShake('other',0.015,stepCrochet*0.001*4)
        setProperty('hateYou.alpha',1)

        doTweenX('hateYouX','hateYou.scale',0,4,'expoIn')
        doTweenY('hateYouY','hateYou.scale',0,4,'expoIn')
        doTweenAlpha('hateYouAlpha','hateYou',0,3,'expoIn')

        setProperty('camGame.visible',false)
        setProperty('camHUD.visible',false)


        --doTween('hateYouS','hateYou',{scale.x = 0, scale.y = 0, alpha = 0},4,{easing = 'expoOut'})
    elseif curStep == 1384 then
        cameraShake('other',0.005,4)
    end

end