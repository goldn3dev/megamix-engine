function onCreate()
    makeLuaSprite('partyCredits','mario/piracy/start',0,0)
    scaleObject('partyCredits',3,3)
    setProperty('partyCredits.alpha',0.001)
    screenCenter('partyCredits')
    setObjectCamera('partyCredits','other')
    setProperty('partyCredits.antialiasing',false)
    --setProperty('partyCredits.x',getProperty('partyCredits.x')+500)
    addLuaSprite('partyCredits',true)

    makeLuaSprite('finish','mario/piracy/finish',0,0)
    --scaleObject('finish',3,3)
    screenCenter('finish')
    setObjectCamera('finish','other')
    setProperty('finish.antialiasing',false)
    addLuaSprite('finish',true)
    scaleObject('finish',7,7)
    updateHitbox('finish')
    screenCenter('finish','x')
    setProperty('finish.alpha',0.001)
    
    if downscroll then
        setProperty('partyCredits.y',screenHeight/2 - 150)
    else
        setProperty('partyCredits.y',screenHeight/2 + 150)
    end

    setProperty('finish.y',getProperty('partyCredits.y'))
    addLuaSprite('partyCredits',true)
    precacheSound('finish')
end
function onSongStart()
    setProperty('partyCredits.alpha',1)
    setProperty('partyCredits.x',getProperty('camOther.width')/2 - 190 + 500)
    doTweenX('partyCreditsX','partyCredits',getProperty('partyCredits.x')-500,1,'backOut')
end
function onSectionHit()
    if curSection == 1 then
        doTweenX('partyCreditsX','partyCredits',-500,1,'backIn')
    end
end
function onTweenCompleted(tag)
    if tag == 'partyCreditsX' and curSection >= 1 then
        removeLuaSprite('partyCredits',true)
    end
end
function onEvent(name,v1,v2)
    if name == 'Triggers No Party' and v1 == '5' then
        playSound('finish')
        setProperty('finish.alpha',1)
        --screenCenter('finish','x')
        setProperty('finish.x',-70)
        doTweenX('finishScaleX','finish.scale',2,0.7,'quartIn')
        doTweenY('finishScaleY','finish.scale',2,0.7,'quartIn')
    end
end