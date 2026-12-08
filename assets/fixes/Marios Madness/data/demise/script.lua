local cut = true

local cutX = -1450
local cutY = -300

function onCreate()
    setProperty('skipCountdown',true)

    addCharacterToList('mx_demiseUG','dad')
    addCharacterToList('bf_demiseUG','bf')


    makeAnimatedLuaSprite('demcut1','mario/MX/demise/cutscene/DemiseBF_Cutscene3', cutX, cutY);
    addAnimationByPrefix('demcut1','anim','Bodies',21, false)

    makeAnimatedLuaSprite('demcut2','mario/MX/demise/cutscene/DemiseBF_Cutscene2', cutX+770, cutY - 50);
    addAnimationByPrefix('demcut2','anim','Bodies',21, false)


    makeAnimatedLuaSprite('demcut3','mario/MX/demise/cutscene/DemiseBF_Cutscene1', cutX+950, cutY+330);
    addAnimationByPrefix('demcut3','anim','BFheadcutscene',21, false)


    makeAnimatedLuaSprite('demcut4','mario/MX/demise/cutscene/DemiseBF_Cutscene4', cutX+420, cutY-30);
    addAnimationByPrefix('demcut4','anim','GFHeadcutscene',21, false)
    for cuts = 1,4 do
        addLuaSprite('demcut'..cuts,false)
        setObjectOrder('demcut'..cuts,getObjectOrder('boyfriendGroup')-1)
        setProperty('demcut'..cuts..'.alpha',0.001)
    end

    addHaxeLibrary('FlxText','flixel.text')
end
function onUpdate()

    if getSongPosition() >= 183000 and getSongPosition() < 195000 then
        local offset = {{0,0},{770,-50},{1230,320},{420,-30}}
        cutX = (cutX + (-600-cutX)*0.0015)--Lerp
        cutY = (cutY + (-400-cutY)*0.0015)--Lerp
        
        for i = 1,4 do
            setProperty('demcut'..i..'.x',cutX + offset[i][1])
            setProperty('demcut'..i..'.y',cutY + offset[i][2])
        end
    end

end
function onStartCountdown()
    if cut then
        startVideo('demise_cutscene_SOUND')
        cut = false
        return Function_Stop;
    else
        cameraFlash('game','FF0000',1)
    end
end

function onEvent(name,v1,v2)
    if name == 'Triggers Demise' then
        if v1 =='0' then
            runHaxeCode(
                [[
                    var text = new FlxText(game.dadGroup.x - 1000, game.dadGroup.y - 670, 600, 'HA!', 120);
                    text.font = Paths.font("mariones.ttf");
                    text.antialiasing = false;
                    text.cameras = [game.camGame];
                    game.insert(game.members.indexOf(game.dadGroup),text);
                    text.angle = FlxG.random.float(-20, 20);

                    FlxTween.tween(text, {x: text.x - 500, y: ((text.angle * 20) - 270), alpha: 0}, 1, {ease: FlxEase.expoOut, onComplete: function(twn)
                    {
                        text.destroy();
                    }});
                ]]
            )
        elseif v1 == '3' then
            doTweenZoom('gameZoom','camGame',0.2,1,'cubeOut')--far away first, then slowly closer (onSectionHit)
            doTweenColor('bfColor','boyfriend','000000',1,'cubeOut')
            doTweenColor('dadColor','dad','000000',1,'cubeOut')
        elseif v1 == '4' then
            doTweenColor('bfColor','boyfriend','FFFFFF',1,'cubeOut')
            doTweenColor('dadColor','dad','FFFFFF',1,'cubeOut')
        elseif v1 == '5' then
            setProperty('boyfriend.visible',false)
            setProperty('isCameraOnForcedPos',true)
            setProperty('camFollow.x',100)
            setProperty('camFollow.y',350)
            setProperty('camZooming',false)
            doTweenAlpha('dadAlpha','dad',0,1,'cubeIn')
            for cuts = 1,4 do
                playAnim('demcut'..cuts,'anim',true)
                setProperty('demcut'..cuts..'.alpha',1)
            end
            doTweenAlpha('hudAlpha','camHUD',0.1,1,'cubeOut')
        elseif v1 == '8' then
            cancelTween('camFollowX')
            cancelTween('camFollowY')

            setProperty('isCameraOnForcedPos',false)
            setProperty('boyfriend.visible',true)
            for cuts = 1,4 do
                removeLuaSprite('demcut'..cuts,true)
            end
        elseif v1== '9' then
            cancelTween('gameZoom')
            setProperty('camZooming',true)
            setProperty('defaultCamZoom',0.4)
            setProperty('dad.alpha',1)
            setProperty('dadGroup.x',4000)
            doTweenX('dadGroupX','dadGroup',1900,3,'expoOut')
            doTweenAlpha('hudAlpha','camHUD',1,1,'cubeOut')
        end
    end
end
function onTimerCompleted(tag)
    if tag == 'TransCave' then--Called on stages/demiseport.lua

        cancelTween('bfColor')--Fix boyfriend clone bug on skip time
        cancelTween('dadColor')--Fix dad clone bug on skip time

        triggerEvent('Change Character','bf','bf_demiseUG')
        triggerEvent('Change Character','dad','mx_demiseUG')
    elseif tag == 'TransWorld' then--Called on stages/demiseport.lua

        cancelTween('bfColor')--Fix boyfriend clone bug on skip time
        cancelTween('dadColor')--Fix dad clone bug on skip time
        
        triggerEvent('Change Character','bf','bf_demise')
        triggerEvent('Change Character','dad','mx_demise')
        callScript('scripts/optimization','removeCharacterFromMemory',{'mx_demiseUG',false})
        callScript('scripts/optimization','removeCharacterFromMemory',{'bf_demiseUG',false})
        callScript('scripts/optimization','removeFromMemory',{'mario/MX/demise/2/Demise_BG2_Mountains',false})
        callScript('scripts/optimization','removeFromMemory',{'mario/MX/demise/2/Demise_BG2_techo',false})

        for stages = 1,2 do
            callScript('scripts/optimization','removeFromMemory',{'mario/MX/demise/2/Demise_BG2_BG'..stages,false})
            callScript('scripts/optimization','removeFromMemory',{'mario/MX/demise/2/Demise_BG2_Foreground'..stages,false})
        end
    end
end
function onSongStart()
    if getSongPosition() < 15100 then
        setProperty('vocals.time',15100)
        setPropertyFromClass('flixel.FlxG','sound.music.time',15100)
        setPropertyFromClass('backend.Conductor','songPosition',15100)
    end
end
function onSectionHit()
    if curSection == 117 then
        doTweenZoom('gameZoom','camGame',0.35,21,'linear')
    elseif curSection == 133 then
        cancelTween('gameZoom')
    elseif curSection == 145 then
        setProperty('defaultCamZoom',0.6)
    elseif curSection == 146 then
        setProperty('camZooming',false)
        doTweenX('camFollowX','camFollow',500,5,'sineInOut')
        doTweenY('camFollowY','camFollow',100,4,'sineInOut')
        doTweenZoom('gameZoom','camGame',0.7,4,'sineInOut')
    end
end
-- local xx = 1220;
-- local yy = 0;
-- local yyh = 350;
-- local xx2 = 380;
-- local yy2 = 350;
-- local ofs = 60;
-- local ofs2 = 120;
-- local followchars = true;
-- local del = 0;
-- local del2 = 0;
-- local lol = 0;
-- local dadzoom = 0.4;
-- local bfzoom = 0.6;

-- function onBeatHit()

--     if curBeat >= 64 and curBeat <= 76 then
-- 		triggerEvent('Add Camera Zoom','','')
-- 	end

--     if curBeat >= 80 and curBeat <= 91 then
-- 		triggerEvent('Add Camera Zoom','','')
-- 	end

--     if curBeat % 4 == 0 then
--     if curBeat >= 96 and curBeat <= 111 then
-- 		triggerEvent('Add Camera Zoom','0.04','0.06')
--         triggerEvent('Screen Shake','0.27, 0.003','0.27, 0.0015')
-- 	end

--     end

--     if curBeat >= 132 and curBeat <= 191 then
-- 		triggerEvent('Add Camera Zoom','0.03','0.05')
-- 	end

--     if curBeat >= 132 and curBeat <= 130 then
-- 		triggerEvent('Add Camera Zoom','0.03','0.05')
-- 	end

--     if curBeat >= 256 and curBeat <= 320 then
-- 		triggerEvent('Add Camera Zoom','','')
-- 	end

--     if curBeat >= 288 and curBeat <= 320 and curBeat ~= 302 and curBeat ~= 303 then
--         triggerEvent('Screen Shake','0.20, 0.002','0.20, 0.001')
-- 	end

--     if curBeat == 302 then
--         triggerEvent('Screen Shake','0.50, 0.01','0.50, 0.008')
--     end

--     if curBeat % 2 == 0 then
--         if curBeat >= 192 and curBeat <= 223 then
--             triggerEvent('Add Camera Zoom','','')
--         end

--         if curBeat >= 224 and curBeat <= 255 then
--             triggerEvent('Add Camera Zoom','0.02','0.03')
--             triggerEvent('Screen Shake','0.20, 0.003','0.20, 0.0015')
--         end
    
--         end

--     if curBeat == 206 then
--         dadzoom = 0.5
--         xx = 1400
--         yy = -100
--         doTweenAlpha('camalp', 'camHUD', 0.4, 0.2)
--     end

--     if curBeat == 208 then
--         dadzoom = 0.4
--         xx = 1220
--         yy = 0
--         doTweenAlpha('camalp', 'camHUD', 1, 0.2)
--     end

--     if curBeat == 449 then
--         dadzoom = 0.2
--     end
--     if curBeat == 452 then
--         doTweenZoom('zoom', 'camGame', 0.4, 20.21)
--     end

--     if curBeat == 501 then
--         dadzoom = 0.4
--     end

--     if curBeat == 552 then
--         bfzoom = 1
--         xx2 = 280;
--         yy2 = 450;
--         doTweenAlpha('camalp', 'camHUD', 0.1, 0.5)
--     end

--     if curBeat == 561 then
--         followchars = false
--         setProperty('defaultCamZoom', 1.5)
--         doTweenZoom('camZ1', 'camGame', 1.5, 0.2, 'expoOut')
--         doTweenX('camX1', 'camFollowPos', 200, 0.2)
--         doTweenY('camY1', 'camFollowPos', 550, 0.2)
--         triggerEvent('Camera Follow Pos',200,550)
--     end

--     if curBeat == 562 then
--         bfzoom = 0.6
--         xx2 = 380;
--         yy2 = 350;
--         doTweenZoom('camZ1', 'camGame', 0.8, 5)
--         setProperty('defaultCamZoom', 0.8)
--         doTweenX('camX2', 'camFollowPos', 1200, 6, 'quadInOut')
--         doTweenY('camY2', 'camFollowPos', -100, 6, 'quadInOut')
--         triggerEvent('Camera Follow Pos',1200,-100)
--     end

--     if curBeat == 590 then
--         followchars = true
--         doTweenAlpha('camalp', 'camHUD', 1, 0.5)
--     end

--     if curBeat >= 590 and curBeat <= 595 then
--         triggerEvent('Screen Shake','0.25, 0.002','0.25, 0.001')
--     end

--     if curBeat == 596 then
--         triggerEvent('Screen Shake','0.3, 0.05', '0.3, 0.004')
--     end
    

--     if curBeat == 660 then
--        setProperty('camGame.alpha', 0)
--     end
-- end