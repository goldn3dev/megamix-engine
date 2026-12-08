local strumY = 0
local jumpID = 1

local defaultX = {}
function onCreate()
    addCharacterToList('bfcave','bf')
    addCharacterToList('gfcave','gf')
    addCharacterToList('grandcave','dad')

    strumY = (not downscroll and 50 or screenHeight - 150)

    makeLuaSprite('title','mario/dad7/gdtitle',-200,-1400)
    scaleObject('title',0.8,0.8)
    addLuaSprite('title',false)

    makeLuaSprite('hamster','mario/dad7/hamster',-50,-1400)
    scaleObject('hamster',0.8,0.8)
    addLuaSprite('hamster',false)

    setProperty('camGame.flashSprite.alpha',0.001)
end
function onCreatePost()
    for strums = 0,7 do
        table.insert(defaultX,getPropertyFromGroup('strumLineNotes',strums,'x'))
    end
    setProperty('camHUD.alpha',0)
    setProperty('isCameraOnForcedPos',true)
    setProperty('camFollow.x',600)
    setProperty('camFollow.y',-1100)
    setProperty('camGame.zoom',0.8)
    setProperty('camHUD.height',screenHeight + 200)

end
function onSongStart()
    doTweenZoom('gameZoom','camGame',0.6,0.5,'cubeOut')
    setProperty('camGame.flashSprite.alpha',1)
end
function onCountdownTick(tick)
    if tick == 3 then
        doTweenAlpha('gameAlpha','camGame.flashSprite',1,0.5,'cubeOut')
    end
end
function onUpdate()
    if curBeat >= 131 and curBeat < 160 then
        setProperty('camZooming',false)
    elseif curBeat >= 196 and curBeat < 228 then
        for strums = 0,7 do
            local cal = (getSongPosition()-71270)/bpm/2
            setPropertyFromGroup('strumLineNotes',strums,'angle',40*math.min(1,cal/2)*math.sin(cal +(math.pi*(math.max(0,math.sin((-4*(strums%4)+(cal/3))))))))
        end
    end
end
function onEvent(name,v1,v2)
    if name == 'Triggers Nourishing Blood' then
        if v1 == '0' then
            triggerEvent('Change Character','dad','grandcave')
            triggerEvent('Change Character','bf','bfcave')
            triggerEvent('Change Character','gf','gfcave')
            triggerEvent('Set Cam Pos','','')
        elseif v1 == '1' then
            triggerEvent('Change Character','dad','grand')
            triggerEvent('Change Character','bf','bfGD')
            triggerEvent('Change Character','gf','gfGD')

        elseif v1 == '3' then
            setProperty('hamster.velocity.x',-1500)
            doTweenY('hamsterYGo','hamster',-1700,0.15,'sineOut')
        elseif v1 == '4' then
            setProperty('isCameraOnForcedPos',false)
        elseif v1 == '7' then
            doTweenZoom('gameZoom','camGame',1,0.9,'expoIn')
        end
    end
end

function onTweenCompleted(tag)
    if tag == 'hudAngleGo' then
        doTweenAngle('hudAngleBack','camHUD',0,stepCrochet*0.005,'sineIn')
    elseif tag == 'hamsterYGo' then
        doTweenY('hamsterExit','hamster',-330,0.25,'sineIn')
    elseif tag == 'hamsterExit' then
        removeLuaSprite('hamster',true)
    end
end
function onBeatHit()
    if getProperty('iconP2.animation.curAnim.curFrame') ~= 0 then
        setProperty('iconP2.angle',-40)
        doTweenAngle('iconP2angle','iconP2',0,0.15,'backOut')
    end
    if curBeat >= 100 and curBeat < 132 then
        cancelTween('hudAngleBack')
        doTweenAngle('hudAngleGo','camHUD',curBeat % 2 == 0 and -3 or 3,stepCrochet*0.002,'expoOut')
    elseif curBeat >= 132 and curBeat < 160 then
        setProperty('camHUD.zoom',getProperty('camHUD.zoom') + 0.05)
        if curBeat % 4 == 0 then
            setProperty('camHUD.zoom',getProperty('camHUD.zoom') + 0.02)
            doTweenZoom('hudZoom','camHUD',1,stepCrochet*0.001,'backIn')
        end
    elseif curBeat >= 163 and curBeat < 228 then
        jumpID = (jumpID + 1)%2
        local code = ''
        if curBeat >= 196 then
            code = [[
            var strumX = []]..table.concat(defaultX,',')..[[];
            if(game.modchartTweens.get('noteUniX'+i) != null){
                game.modchartTweens.get('noteUniX'+i).cancelChain();
                game.modchartTweens.get('noteUniX'+i).destroy();
                game.modchartTweens.remove('noteUniX'+i);
            }
            game.modchartTweens.set('noteUniX'+i,FlxTween.tween
                (
                    game.strumLineNotes.members[i],
                    {x: strumX[i] - (50*]]..jumpID..[[)},
                    step*0.004
                )
            );
            ]]
        end
        runHaxeCode(
            [[
                var step = ]]..stepCrochet..[[;
                var defaultY = ]]..strumY..[[;
                for(i in 0...8){
                    if(game.modchartTweens.get('noteUniY'+i) != null){
                        game.modchartTweens.get('noteUniY'+i).cancel();
                        game.modchartTweens.get('noteUniY'+i).destroy();
                    }
                    if(game.modchartTweens.get('noteUniYBack'+i) != null){
                        game.modchartTweens.get('noteUniYBack'+i).cancel();
                        game.modchartTweens.get('noteUniYBack'+i).destroy();
                    }

                    game.strumLineNotes.members[i].y = defaultY + 50;
                    game.modchartTweens.set('noteUniY'+i,FlxTween.tween
                    (
                        game.strumLineNotes.members[i],
                        {y: defaultY - 20},
                        step*0.0025,
                        {
                            ease: FlxEase.quartOut,
                            onComplete: function(twn)
                            {
                                game.modchartTweens.set('noteUniYBack'+i,FlxTween.tween
                                    (
                                        game.strumLineNotes.members[i],
                                        {y: defaultY},
                                        step*0.0015,
                                        {
                                            ease: FlxTween.cubeIn,
                                            onComplete: function(twn)
                                            {
                                                game.modchartTweens.remove('noteUniY'+i);
                                                
                                            }
                                        }
                                    )
                                );
                                game.modchartTweens.remove('noteUniY'+i);
                            }
                        }
                        )
                    );

                    ]]..code..[[
                    if(game.modchartTweens.get('noteScaleY'+i) != null){
                        game.modchartTweens.get('noteScaleY'+i).cancelChain();
                        game.modchartTweens.get('noteScaleY'+i).destroy();
                    }
                    if(game.modchartTweens.get('noteScaleX'+i) != null){
                        game.modchartTweens.get('noteScaleX'+i).cancelChain();
                        game.modchartTweens.get('noteScaleX'+i).destroy();
                    }

                    game.strumLineNotes.members[i].scale.set(0.8,0.4);
                    game.modchartTweens.set('noteScaleY'+i,FlxTween.tween
                        (
                            game.strumLineNotes.members[i].scale,
                            {x:0.7,y: 0.7},
                            step*0.0025,
                            {
                                ease: FlxEase.cubeOut,
                                onComplete: function(twn)
                                {
          
                                    game.modchartTweens.set('noteScaleX'+i,FlxTween.tween
                                        (
                                            game.strumLineNotes.members[i].scale,
                                            {x: 0.5,y: 0.8},
                                            step*0.0015,
                                            {
                                                ease: FlxTween.quintIn,
                                                onComplete: function(twn)
                                                {
                                                    game.modchartTweens.remove('noteScaleX'+i);
                                                    
                                                }
                                            }
                                        )
                                    );
                                    game.modchartTweens.get('noteScaleY'+i).destroy();
                                    game.modchartTweens.remove('noteScaleY'+i);
                                    
                                },
                            }
                        )
                    );

                }
            ]]
        )
    elseif curBeat >= 236 and curBeat < 292 then
        runHaxeCode(
            [[
                FlxTween.tween(
                    game.strumLineNotes.members[]]..(curBeat % 8)..[[],
                    {y: ]]..strumY..[[ - 30},
                    ]]..(stepCrochet*0.002)..[[,
                    {
                        ease: FlxEase.expoOut,
                        onComplete: function(twn){
                            FlxTween.tween(
                                game.strumLineNotes.members[]]..(curBeat % 8)..[[],
                                {y: ]]..strumY..[[},
                                ]]..(stepCrochet*0.002)..[[,
                                {ease: FlxEase.quintIn}
                            );
                        }
                    }
                );
                return;
            ]]
        )
    end
    if curBeat == 160 then
        setProperty('camZooming',true)
    end
    if getProperty('camZooming') then
        if curBeat >= 4 and curBeat <= 132 or curBeat >= 160 and curBeat <= 228 or curBeat >= 244 and curBeat <= 359 or curBeat >= 392 and curBeat <= 404 then
            triggerEvent('Add Camera Zoom','0.01','')
        end
    end
end
function onSectionHit()
    if curSection == 57 then
        runHaxeCode(
            [[
                for(i in 0...8){
                    if(game.modchartTweens.get('noteScaleY'+i) != null){
                        game.modchartTweens.get('noteScaleY'+i).cancelChain();
                        game.modchartTweens.remove('noteScaleY'+i);
                    }
                    if(game.modchartTweens.get('noteScaleX'+i) != null){
                        game.modchartTweens.get('noteScaleX'+i).cancelChain();
                        game.modchartTweens.remove('noteScaleX'+i);
                    }
                    FlxTween.tween(game.strumLineNotes.members[i].scale,{x: 0.7,y: 0.7},0.2,{ease: FlxEase.backInOut});
    

                    var strumX = 0;
                    ]]..(middlescroll and [[
                    if(i >= 4){
                        strumX = 432 + (112*(i-4));
                    }
                    else{
                        if(i < 2){
                            strumX = 92 + (112*i);
                        }
                        else{
                            strumX = 732 + (112*i);
                        }
                    }
                    ]] or [[
                    if(i >= 4){
                        strumX = 732 + (112*(i-4));
                    }
                    else{
                        strumX = 92 + (112*i);
                    }
                    ]])..[[
                    FlxTween.tween(game.strumLineNotes.members[i],{x: strumX, y: ]]..strumY..[[,angle: 0},0.2,{ease: FlxEase.backInOut});
                }
            ]]
        )
    end
end