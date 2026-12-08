local rings = 0
function onCreate()
    makeAnimatedLuaSprite('gbSpotlight','mario/Somari/spot',370,320)
    addAnimationByPrefix('gbSpotlight','full','spot 0',0,false)
    addAnimationByPrefix('gbSpotlight','left','spot 1',0,false)
    addAnimationByPrefix('gbSpotlight','right','spot 2',0,false)
    addAnimationByPrefix('gbSpotlight','double','spot 3',0,false)
    scaleObject('gbSpotlight',4,4)
    setProperty('gbSpotlight.antialiasing',false)
    playAnim('gbSpotlight','double')
    addLuaSprite('gbSpotlight',true)
    setProperty('gbSpotlight.alpha',0.001)

    makeLuaSprite('ringImage','mario/Somari/image',screenWidth - 260,downscroll and 10 or screenHeight-50)
    setObjectCamera('ringImage','hud')
    scaleObject('ringImage',8,8)
    setProperty('ringImage.antialiasing',false)
    addLuaSprite('ringImage',true)

    makeLuaText('ringText','0',100,getProperty('ringImage.x')+50,getProperty('ringImage.y'))
    setProperty('ringText.color',getColorFromHex('FCE4A0'))
    setTextSize('ringText',40)
    setTextBorder('ringText',4,'A40000')
    setTextFont('ringText','mariones.ttf')

    addLuaText('ringText',true)
end
function updateRings(ring)
    rings = ring
    setTextString('ringText',tostring(rings))
end
function goodNoteHit(id,data,type,sus)
    if type == 'Ring Note' then
        updateRings(rings + 1)
    end
end
function noteMiss()
    if rings <= 0 then
        setHealth(-1)
    else
        updateRings(rings - 1)
    end
    
end
function onEvent(name,v1,v2)
    if name == 'Triggers MARIO SING AND GAME RYTHM 9' then
        if v1 == '1' then
            if v2 ~= 'none' then
                setProperty('gbSpotlight.alpha',1)
                playAnim('gbSpotlight',v2)
            else
                setProperty('gbSpotlight.alpha',0)
            end
        end
    end
end