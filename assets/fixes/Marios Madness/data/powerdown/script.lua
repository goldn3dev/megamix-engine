local playedIntro = false
function onCreate()
    makeLuaSprite('intro','modstuff/mxscreen',0,0)
    setObjectCamera('intro','hud')
    scaleObject('intro',3,3)
    screenCenter('intro')

    setProperty('camGame.alpha',0.001)
    setProperty('camHUD.alpha',0.001)

    setProperty('intro.alpha',0.001)

    setProperty('intro.antialiasing',false)
    addLuaSprite('intro',true)

    addCharacterToList('mxV2','dad')
    makeAnimatedLuaSprite('mxTransform','mario/MX/MX_Transformation_Assets',-1500,-1500)
    addAnimationByPrefix('mxTransform','anim','MX Transform',24,false)
    setProperty('mxTransform.alpha',0.001)
    updateHitbox('mxTransform')
    addLuaSprite('mxTransform',true)

    makeAnimatedLuaSprite('mxTalk','mario/MX/MX_Dialogue_Asseta',0,0)
    addAnimationByPrefix('mxTalk','talk','Innocence',32,false)
    addLuaSprite('mxTalk',false)
    setObjectCamera('mxTalk','hud')
    scaleObject('mxTalk',0.4,0.4)
    updateHitbox('mkTalk')
    screenCenter('mxTalk')
    setProperty('mxTalk.y',500)
    setProperty('mxTalk.alpha',0.001)

    makeLuaSprite('blackBG',nil,-2000,-2000)
    makeGraphic('blackBG',screenWidth*7,screenHeight*7,'FFFFFF')
    setScrollFactor('blackBG',0,0)
    setProperty('blackBG.color',getColorFromHex('000000'))
    setProperty('blackBG.alpha',0.001)
    addLuaSprite('blackBG',true)

    makeAnimatedLuaSprite('gfTaken','mario/MX/MX_Transformation_Assets',-1280,-1300)
    addAnimationByPrefix('gfTaken','anim','MX Transform',24,false)
    setProperty('gfTaken.alpha',0.001)
    updateHitbox('gfTaken')
    addLuaSprite('gfTaken',true)
    
    makeAnimatedLuaSprite('powerGlitch','modstuff/Mario_static',0,0)
    addAnimationByPrefix('powerGlitch','anim','static play',24,true)
    setProperty('powerGlitch.alpha',0.001)
    setObjectCamera('powerGlitch','hud')
    addLuaSprite('powerGlitch',false)
end

function onTimerCompleted(tag)
    if tag == 'introAppears' then
        setProperty('camGame.alpha',1)
        setProperty('camHUD.alpha',1)
        setProperty('intro.alpha',1)
        runTimer('introExit',2)
    elseif tag == 'introExit' then
        doTweenAlpha('introAlpha','intro',0,0.5,'cubeIn')
        playedIntro = true
        startCountdown()
    end
end
function onStartCountdown()
   if not playedIntro then
        runTimer('introAppears',1)
        return Function_Stop;
   end 
end
function onSongStart()
    setProperty('camGame.alpha',1)
    setProperty('camHUD.alpha',1)
    cancelTween('introAlpha')
    removeLuaSprite('intro',true)
    callScript('scripts/optimization','removeFromMemory',{'modstuff/mxscreen'})
end
function onEvent(name,v1,v2)
    if name == 'Triggers Powerdown' then
        if v1 == '0' then
            doTweenAlpha('blackAlpha','blackBG',1,1,'quadOut')
        elseif v1 == '2' then
            cancelTween('gameAlpha')
            cancelTween('blackAlpha')
            setProperty('blackBG.alpha',0)
        elseif v1 == '3' then
            doTweenAlpha('blackAlpha','blackBG',1,1,'quadOut')
        elseif v1 == '4' then
            if v2 == '1' then
                setObjectOrder('blackBG',getObjectOrder('mxTransform')-1)
                playAnim('mxTransform','anim',false)
                setProperty('boyfriend.visible',false)
                setProperty('gf.visible',false)
                setProperty('dad.visible',false)
            end

            setProperty('blackBG.color',getColorFromHex('200000'))
            doTweenColor('blackColor','blackBG','000000',1,'quadOut')
            doTweenAlpha('mxTransAlpha','mxTransform',0,0.3,'quadOut')
            setProperty('mxTransform.alpha',0.9)
        elseif v1 == '5' then
            cameraFlash('game','000000',0.5)
            cancelTween('blackAlpha')
            cancelTween('blackColor')
            triggerEvent('Change Character','dad','mxV2')
            triggerEvent('Change Character','gf','gfnew')
            setProperty('boyfriend.visible',true)
            setProperty('gf.visible',true)
            setProperty('dad.visible',true)
            setProperty('blackBG.alpha',0.001)
            cancelTween('mxTransAlpha')
            removeLuaSprite('mxTransform',true)

            callScript('scripts/optimization','removeCharacterFromMemory',{'fakemario'})
            callScript('scripts/optimization','removeCharacterFromMemory',{'gfweird'})
            callScript('scripts/optimization','removeFromMemory',{'mario/MX/MXBG1_2'})
            callScript('scripts/optimization','removeFromMemory',{'mario/MX/MXBG1_3'})
        elseif v1 == '6' then
            doTweenAlpha('glitchAlpha','powerGlitch',1,2,'linear')
        elseif v1 == '7' then
            cancelTween('mxTalkScaleX')
            cancelTween('mxTalkScaleY')
            cancelTween('mxTalkY')
            cancelTween('mxTalkAlpha')
            removeLuaSprite('mxTalk',true)
        end
    end
end

function onSectionHit()
    if curSection == 121 then
        playAnim('mxTalk','talk',true)
        setProperty('mxTalk.animation.curAnim.curFrame',20)
        doTweenAlpha('mxTalkAlpha','mxTalk',1,1.3,'quadOut')
        doTweenX('mxTalkScaleX','mxTalk.scale',1,1.3,'quadOut')
        doTweenY('mxTalkScaleY','mxTalk.scale',1,1.3,'quadOut')
        doTweenY('mxTalkY','mxTalk',300,1.3,'quadOut')
    elseif curSection == 123 then
        --setProperty('gfGroup.visible',false)
        callScript('scripts/global_functions','deleteGF',{true})
    end
end
-- local xx = 360;
-- local yy = 450;
-- local yyh = 350;
-- local xx2 = 1120;
-- local yy2 = 550;

-- local xx3 = 770;
-- local yy3 = 350;

-- local ofs = 30;
-- local ofs2 = 120;
-- local duet = false;
-- local waittt = true;
-- local followchars = true;
-- local del = 0;
-- local del2 = 0;


-- function onUpdate()
-- 	if del > 0 then
-- 		del = del - 1
-- 	end
-- 	if del2 > 0 then
-- 		del2 = del2 - 1
-- 	end
--     if followchars == true then
--         if mustHitSection == false then
--             if getProperty('dad.animation.curAnim.name') == 'singLEFT' then
--                 triggerEvent('Camera Follow Pos',xx-ofs,yy)
--             end
--             if getProperty('dad.animation.curAnim.name') == 'singRIGHT' then
--                 triggerEvent('Camera Follow Pos',xx+ofs,yy)
--             end
--             if getProperty('dad.animation.curAnim.name') == 'singUP' then
--                 triggerEvent('Camera Follow Pos',xx,yy-ofs)
--             end
--             if getProperty('dad.animation.curAnim.name') == 'singDOWN' then
--                 triggerEvent('Camera Follow Pos',xx,yy+ofs)
--             end
--             if getProperty('dad.animation.curAnim.name') == 'Hey' then
--                 triggerEvent('Camera Follow Pos',xx-ofs,yyh)
--             end
--             if getProperty('dad.animation.curAnim.name') == 'singRIGHT-alt' then
--                 triggerEvent('Camera Follow Pos',xx+ofs,yy)
--             end
--             if getProperty('dad.animation.curAnim.name') == 'singUP-alt' then
--                 triggerEvent('Camera Follow Pos',xx,yy-ofs)
--             end
--             if getProperty('dad.animation.curAnim.name') == 'singDOWN-alt' then
--                 triggerEvent('Camera Follow Pos',xx,yy+ofs)
--             end
--             if getProperty('dad.animation.curAnim.name') == 'idle-alt' then
--                 triggerEvent('Camera Follow Pos',xx,yy)
--             end
--             if getProperty('dad.animation.curAnim.name') == 'idle' then
--                 triggerEvent('Camera Follow Pos',xx,yy)
--             end
--         else

--             if getProperty('boyfriend.animation.curAnim.name') == 'singLEFT' then
--                 triggerEvent('Camera Follow Pos',xx2-ofs,yy2)
--             end
--             if getProperty('boyfriend.animation.curAnim.name') == 'singRIGHT' then
--                 triggerEvent('Camera Follow Pos',xx2+ofs,yy2)
--             end
--             if getProperty('boyfriend.animation.curAnim.name') == 'singUP' then
--                 triggerEvent('Camera Follow Pos',xx2,yy2-ofs)
--             end
--             if getProperty('boyfriend.animation.curAnim.name') == 'singDOWN' then
--                 triggerEvent('Camera Follow Pos',xx2,yy2+ofs)
--             end
-- 	    if getProperty('boyfriend.animation.curAnim.name') == 'idle' then
--                 triggerEvent('Camera Follow Pos',xx2,yy2)
--             end
--         end
--     else
--         triggerEvent('Camera Follow Pos','','')
--     end

--     if duet == true then
--         if getProperty('boyfriend.animation.curAnim.name') == 'singLEFT-miss' then
--             triggerEvent('Camera Follow Pos',xx3-ofs,yy3)
--         end
--         if getProperty('boyfriend.animation.curAnim.name') == 'singRIGHT-miss' then
--             triggerEvent('Camera Follow Pos',xx3+ofs,yy3)
--         end
--         if getProperty('boyfriend.animation.curAnim.name') == 'singUP-miss' then
--             triggerEvent('Camera Follow Pos',xx3,yy3-ofs)
--         end
--         if getProperty('boyfriend.animation.curAnim.name') == 'singDOWN-miss' then
--             triggerEvent('Camera Follow Pos',xx3,yy3+ofs)
--         end

--         if getProperty('boyfriend.animation.curAnim.name') == 'singLEFT' then
--             triggerEvent('Camera Follow Pos',xx3-ofs,yy3)
--         end
--         if getProperty('boyfriend.animation.curAnim.name') == 'singRIGHT' then
--             triggerEvent('Camera Follow Pos',xx3+ofs,yy3)
--         end
--         if getProperty('boyfriend.animation.curAnim.name') == 'singUP' then
--             triggerEvent('Camera Follow Pos',xx3,yy3-ofs)
--         end
--         if getProperty('boyfriend.animation.curAnim.name') == 'singDOWN' then
--             triggerEvent('Camera Follow Pos',xx3,yy3+ofs)
--         end
--         if getProperty('boyfriend.animation.curAnim.name') == 'idle' then
--             triggerEvent('Camera Follow Pos',xx3,yy3)
--         end
--     end

--     if duet == false and waittt == false then
--     if mustHitSection == false then
--         setProperty("defaultCamZoom", "0.3")
--         else
--         setProperty("defaultCamZoom", "0.5")
--     end
--     end
    
-- end

-- function onBeatHit()

--     if curBeat == 64 then
--         duet = true
--         followchars = false
--     end

--     if curBeat >= 64 and curBeat <= 128 then
--         triggerEvent('Add Camera Zoom','0.01','')
--     end

--     if curBeat >= 168 and curBeat <= 196 then
--         triggerEvent('Add Camera Zoom','0.01','')
--     end

--     if curBeat >= 200 and curBeat <= 231 then
--         triggerEvent('Add Camera Zoom','0.01','')
--     end

--     if curBeat >= 264 and curBeat <= 295 then
--         triggerEvent('Add Camera Zoom','0.01','')
--     end

--     if curBeat >= 360 and curBeat <= 424 then
--         triggerEvent('Add Camera Zoom','0.01','')
--     end

--     if curBeat >= 492 and curBeat == 495 then
--         triggerEvent('Add Camera Zoom','0.02','')
--     end

--     if curBeat >= 508 and curBeat <= 568 then
--         triggerEvent('Screen Shake','0.345, 0.005','0.345, 0.002')
--     end

--     if curBeat >= 509 and curBeat <= 560 then
--         triggerEvent('Add Camera Zoom','0.02','')
--     end

--     if curBeat == 120 then
--         duet = false
--         followchars = true
--     end

--     if curBeat == 132 then
--         waittt = false
--         followchars = true
--         xx = 80;
--         yy = -150;
--     end

--     if curBeat == 524 then
--         waittt = true
--         doTweenZoom('omgqueepicopapus', 'camGame', 0.7, 1.34, 'quadIn')
--     end

--     if curBeat == 528 then
--         xx3 = 470;
--         yy3 = 50;
--         duet = true
--         followchars = false
        
--     end

--     if curBeat % 2 == 0 then
--     if curBeat >= 136 and curBeat <= 167 then
--         triggerEvent('Add Camera Zoom','0.04','')
--         triggerEvent('Screen Shake','0.345, 0.005','0.345, 0.002')
--     end

--     if curBeat >= 232 and curBeat <= 263 then
--         triggerEvent('Add Camera Zoom','0.02','')
--         triggerEvent('Screen Shake','0.345, 0.005','0.345, 0.002')
--     end

--     if curBeat >= 296 and curBeat <= 328 then
--         triggerEvent('Add Camera Zoom','0.02','')
--         triggerEvent('Screen Shake','0.345, 0.005','0.345, 0.002')
--     end

--     if curBeat == 488 or curBeat == 489 then
--         triggerEvent('Add Camera Zoom','0.02','')
--         triggerEvent('Screen Shake','0.345, 0.005','0.345, 0.002')
--     end
    
--     end

--     if curBeat % 4 == 0 then
--         if curBeat >= 496 and curBeat <= 508 then
--             triggerEvent('Add Camera Zoom','0.03','')
--         end
--     end
-- end