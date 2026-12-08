
local swapToLuigi = {}
local swapToBf = {}
local curFocus = ''
function onCreate()
    setProperty('camHUD.alpha',0.001)
    setProperty('camGame.alpha',0.001)
    for notes = 0,getProperty('unspawnNotes.length')-1 do
        if getPropertyFromGroup('unspawnNotes',notes,'mustPress') then
            local strum = getPropertyFromGroup('unspawnNotes',notes,'strumTime')-500
            if getPropertyFromGroup('unspawnNotes',notes,'noteType') == 'GF Sing' then
                --setPropertyFromGroup('unspawnNotes',notes,'texture','Luigi_NOTE_assets')
                --setPropertyFromGroup('unspawnNotes',notes,'noteSplashData.texture','noteSplashes-luigi')
                if not middlescroll and #swapToLuigi == 0 or (#swapToBf > 0 and swapToLuigi[#swapToLuigi] < swapToBf[#swapToBf])  then
                    table.insert(swapToLuigi,strum)
                end
            else
                if not middlescroll and #swapToLuigi > 0 and (#swapToBf == 0 or swapToBf[#swapToBf] < swapToLuigi[#swapToLuigi] ) then
                    table.insert(swapToBf,strum)
                end
            end
        end
    end

    makeAnimatedLuaSprite('bfWalk','mario/cityout/they-walkin',-40,300)
    addAnimationByPrefix('bfWalk','walk','ldo bf end dialogue',21,false)
    scaleObject('bfWalk',1.1,1.1)
    setObjectOrder('bfWalk',getObjectOrder('dadGroup'))
    setProperty('bfWalk.alpha',0.001)
    addLuaSprite('bfWalk')

    makeAnimatedLuaSprite('marioWalk','mario/cityout/they-walkin',360,245)
    addAnimationByPrefix('marioWalk','walk','ldo mario end dialogue',21,false)
    setObjectOrder('marioWalk',getObjectOrder('dadGroup'))
    setProperty('marioWalk.alpha',0.001)
    addLuaSprite('marioWalk')

    makeAnimatedLuaSprite('gfWalk','mario/cityout/they-walkin',-390,280)
    addAnimationByPrefix('gfWalk','walk','ldo gf end dialogue',21,false)
    setObjectOrder('gfWalk',getObjectOrder('boyfriendGroup'))
    setProperty('gfWalk.alpha',0.001)
    addLuaSprite('gfWalk')

    makeAnimatedLuaSprite('lgWalk','mario/cityout/they-walkin',800,150)
    addAnimationByPrefix('lgWalk','walk','ldo luigi end dialogue',21,false)
    setObjectOrder('lgWalk',getObjectOrder('gfGroup'))
    setProperty('lgWalk.alpha',0.001)
    addLuaSprite('lgWalk')
    
end
function onCreatePost()
    setProperty('boyfriend.alpha',0.001)
    setProperty('gfOut.alpha',0.001)-- from "stages/luigiOut" script
end
function doCamTween(x,y,time,easing)
    callScript('scripts/cameraMoviment','doCamTween',{x,y,time,easing})
end
function setCamPos(x,y,target)
    callScript('scripts/cameraMoviment','setCamPos',{x,y,target})
end
function onEvent(name,v1,v2)
    if name == 'Triggers Universal' then
        if v1 == '1' then
            setProperty('isCameraOnForcedPos',true)
            doCamTween(1100,450,2,'quintInOut')
            setCamPos(1100,450,'all')
        elseif v1 == '2' then
            setCamPos(nil,nil,'all')

        elseif v1 == '5' then
            setProperty('isCameraOnForcedPos',false)
            setCamPos(nil,nil,'all')
        elseif v1 == '6' then
            setProperty('isCameraOnForcedPos',true)
            doCamTween(950,430,2,'quintInOut')

        elseif v1 == '7' then
            doCamTween(400,450,1.5,'quintInOut')
            doTweenZoom('gameZoom','camGame',0.7,1.5,'sineInOut')
            setCamPos(400,450,'all')
            
            setProperty('boyfriend.alpha',1)
            setProperty('gfOut.alpha',1)
        elseif v1 == '8' then
            setProperty('isCameraOnForcedPos',true)
            doCamTween(700,450,0.5,'quintOut')
            setCamPos(700,450,'all')
        end
    elseif name == 'Triggers Day Out' then
        setProperty('dad.visible',false)
        setProperty('boyfriend.visible',false)
        setProperty('gf.visible',false)
        for i, char in pairs({'bfWalk','marioWalk','gfWalk','lgWalk'}) do
            playAnim(char,'walk',true)
            setProperty(char..'.alpha',1)
        end
        setProperty('gfOut.visible',false)
    end
end
function doSwap(left)
    local target = 'gf'
    if left then
        target = 'boyfriend'
    end
    if not middlescroll then
        for strums = 0,3 do
            if left then
                --noteTweenX('noteUniXLuigi'..(strums+4),strums+4,(92/2) + (112*strums),0.6,'backInOut')
                noteTweenX('noteUniX'..(strums+4),strums+4,92 + (112*strums),1,'backInOut')
                --noteTweenX('noteUniX'..strums,strums,732 + (112*strums),0.6,'backInOut')
            else
                noteTweenX('noteUniX'..(strums+4),strums+4,732 + (112*strums),1,'backInOut')
                --noteTweenX('noteUniX'..strums,strums,92 + (112*strums),0.6,'backInOut')
            end
        end
    end
    runHaxeCode(
        [[
            game.iconP1.changeIcon("]]..getProperty(target..'.healthIcon')..[[");
            game.healthBar.setColors(null,]]..getColorFromHex(rgbToHex(getProperty(target..'.healthColorArray')))..[[);
            return;
        ]]
    )
end
function rgbToHex(array)
	return string.format('%.2x%.2x%.2x', array[1], array[2], array[3])
end
function onUpdate()
    local songPos = getSongPosition()
    if songPos < 173220 then
        if curFocus == 'luigi' then
            if swapToBf[1] ~= nil and swapToBf[1] <= songPos then
                doSwap(true)
                curFocus = 'bf'
                table.remove(swapToBf,1)
            end
        else
            if swapToLuigi[1] ~= nil and swapToLuigi[1] <= songPos then
                if curFocus == '' and not middlescroll then
                    for strums = 0,3 do
                        noteTweenAlpha('noteUniAlpha'..strums,strums,0,0.6,'sineIn')
                    end
                end
                doSwap(false)
                curFocus = 'luigi'
                table.remove(swapToLuigi,1)
            end
        end
    else
        if getProperty('marioWalk.animation.curAnim.curFrame') > 128 then
            setProperty('marioWalk.velocity.x',400)
            setProperty('marioWalk.velocity.y',60)
        end
        if getProperty('bfWalk.animation.curAnim.curFrame') > 160 then
            setProperty('bfWalk.velocity.x',400)
            setProperty('bfWalk.velocity.y',60)
        end
        if getProperty('gfWalk.animation.curAnim.curFrame') > 160 then
            setProperty('gfWalk.velocity.x',400)
            setProperty('gfWalk.velocity.y',60)
        end
        if getProperty('lgWalk.animation.curAnim.curFrame') > 190 then
            setProperty('lgWalk.velocity.x',400)
            setProperty('lgWalk.velocity.y',60)
        end
    end
end
function onSongStart()
    setProperty('camGame.zoom',getProperty('camGame.zoom')-0.1)
    doTweenZoom('gameZoom','camGame',getProperty('camGame.zoom')+0.1,3,'sineOut')
    setProperty('camGame.alpha',1)
    cameraFlash('game','000000',3)
end
-- local xx = 620;
-- local yy = 450;
-- local yyh = 350;

-- local xx2 = 320;
-- local yy2 = 450;

-- local yR = 0;
-- local xR = 0;

-- local xx3 = 920;
-- local yy3 = 450;

-- local xxC = 0;
-- local yyC = 0;

-- local ofs = 30;
-- local ofs2 = 5;
-- local followchars = true;
-- local lsing = false;
-- local cutscene = false;
-- local zoomcam = false;
-- local extrazoom = false;
-- local del = 0;
-- local del2 = 0;
-- local syncqliao = 0;

-- function onSongStart()
--     noteTweenX("NoteMove1", 4, 92, 0.6, cubeInOut)
--     noteTweenX("NoteMove2", 5, 204, 0.6, cubeInOut)
--     noteTweenX("NoteMove3", 6, 316, 0.6, cubeInOut)
--     noteTweenX("NoteMove4", 7, 428, 0.6, cubeInOut)

--     noteTweenX("NoteMove5", 0, 732, 0.6, cubeInOut)
--     noteTweenX("NoteMove6", 1, 844, 0.6, cubeInOut)
--     noteTweenX("NoteMove7", 2, 956, 0.6, cubeInOut)
--     noteTweenX("NoteMove8", 3, 1068, 0.6, cubeInOut)

--     setProperty('gfspeak.x', -390)
--     setProperty('gfspeak.y', 640)

--     setProperty('gfwalk.x', -390)
--     setProperty('gfwalk.y', 280)
-- end

-- function onUpdate()
--     --setProperty("defaultCamZoom", "0.4")
-- 	if del > 0 then
-- 		del = del - 1
-- 	end
-- 	if del2 > 0 then
-- 		del2 = del2 - 1
-- 	end
--     if followchars == true and lsing == false then
--         if mustHitSection == false then
--             if getProperty('dad.animation.curAnim.name') == 'singLEFT' then
--                 triggerEvent('Camera Follow Pos',xx-ofs,yy)
--                 lsing = false
--             end
--             if getProperty('dad.animation.curAnim.name') == 'singRIGHT' then
--                 triggerEvent('Camera Follow Pos',xx+ofs,yy)
--                 lsing = false
--             end
--             if getProperty('dad.animation.curAnim.name') == 'singUP' then
--                 triggerEvent('Camera Follow Pos',xx,yy-ofs)
--                 lsing = false
--             end
--             if getProperty('dad.animation.curAnim.name') == 'singDOWN' then
--                 triggerEvent('Camera Follow Pos',xx,yy+ofs)
--                 lsing = false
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
--     end

--     if lsing == true then
--         if getProperty('gf.animation.curAnim.name') == 'singLEFT' then
--             triggerEvent('Camera Follow Pos',xx3-ofs,yy3)
--         end
--         if getProperty('gf.animation.curAnim.name') == 'singRIGHT' then
--             triggerEvent('Camera Follow Pos',xx3+ofs,yy3)
--         end
--         if getProperty('gf.animation.curAnim.name') == 'singUP' then
--             triggerEvent('Camera Follow Pos',xx3,yy3-ofs)
--         end
--         if getProperty('gf.animation.curAnim.name') == 'singDOWN' then
--             triggerEvent('Camera Follow Pos',xx3,yy3+ofs)
--         end
--         if getProperty('gf.animation.curAnim.name') == 'idle' then
--             triggerEvent('Camera Follow Pos',xx3,yy3)
--         end
--     end

--     if cutscene == true then
--         triggerEvent('Camera Follow Pos',xxC + xR ,yyC + yR)
--     end
-- end

-- function onBeatHit()

--     if curBeat == 172 or curBeat == 188 then
--         lsing = false
--     end

--     if curBeat == 13 then
--         followchars = false
--         cutscene = true
--         xxC = 1050
--         yyC = 450
--         triggerEvent('Camera Follow Pos','1050','450')
--         triggerEvent('Cambiar Zoom Default','1.0')
--     end
    
--     if curBeat == 26 then
--         cutscene = false
--     end

--     if curBeat == 32 then
--         followchars = true
--         triggerEvent('Camera Follow Pos','','')
--         setProperty("defaultCamZoom", "0.75")
--     end

--     if curBeat == 188 then
--         followchars = false
--         triggerEvent('Camera Follow Pos','320','450')
--     end
--     if curBeat == 196 then
--         followchars = true
--         triggerEvent('Camera Follow Pos','','')
--     end

--     if curBeat == 329 then
--         cutscene = true
--         xxC = 320
--         yyC = 450
--         setProperty("defaultCamZoom", "0.75")
--     end

--     if curBeat == 339 then
--         cutscene = false
--         followchars = false
--         lsing = false
--     end
-- end

-- function onStepHit()

--     if curStep %2 == 0 then
--     if cutscene == true then
--         xR = math.random(-5,5)
--         yR = math.random(-5,5)
--     end
--     end

--     if curStep % 2 == 0 and curStep % 4 ~= 0 and zoomcam == true then
--         triggerEvent('Add Camera Zoom','0.015','')
--         syncqliao = syncqliao + 1

--         if syncqliao % 3 == 0 and syncqliao > 1 then
--             extrazoom = true
--             syncqliao = -1
--         end
--     end

--     if extrazoom == true and curStep % 2 ~= 0 then
--     extrazoom = false
--     triggerEvent('Add Camera Zoom','0.015','')
--     end


--     if curStep >= 144 and curStep <= 400 then
--         zoomcam = true
--     elseif curStep >= 528 and curStep <= 656 then
--         zoomcam = true
--     elseif curStep >= 784 and curStep <= 1040 then
--         zoomcam = true
--     else
--         zoomcam = false
--     end
-- end

-- function goodNoteHit(id, noteData, noteType, isSustainNote)


-- 	if noteType == 'GF Sing' then
--        lsing = true
--        noteTweenX("NoteMove1", 4, 732, 0.6, cubeInOut)
--        noteTweenX("NoteMove2", 5, 844, 0.6, cubeInOut)
--        noteTweenX("NoteMove3", 6, 956, 0.6, cubeInOut)
--        noteTweenX("NoteMove4", 7, 1068, 0.6, cubeInOut)
--        noteTweenAlpha("NoteMove5", 0, 0, 0.2, cubeInOut)
--        noteTweenAlpha("NoteMove6", 1, 0, 0.2, cubeInOut)
--        noteTweenAlpha("NoteMove7", 2, 0, 0.2, cubeInOut)
--        noteTweenAlpha("NoteMove8", 3, 0, 0.2, cubeInOut)
--        setPropertyFromClass('GameOverSubstate', 'characterName', 'luigi-ldoDEATH')
--     else
--        lsing = false
--        noteTweenX("NoteMove1", 4, 92, 0.6, cubeInOut)
--        noteTweenX("NoteMove2", 5, 204, 0.6, cubeInOut)
--        noteTweenX("NoteMove3", 6, 316, 0.6, cubeInOut)
--        noteTweenX("NoteMove4", 7, 428, 0.6, cubeInOut)
--        setPropertyFromClass('GameOverSubstate', 'characterName', 'bf-ldo')
-- 	end

-- end