--That Code is Made by Drawoon_
local Path='Mechanics/'
local FrostEnd=false
local VocalsVolume=1
function onCreatePost()
    initSaveData('HypnosPref')
    addHaxeLibrary('FlxSound','flixel.system')
    Cold=1
    CanUse=10
    ColdDown=false
    GuideCan=false
    coldnessRate=0
    --LAN: the cold is Gold's, Boyfriend's: his game sends it, and the opponent's game shows the same cold (and camera)
    local lan=getPropertyFromClass('backend.Lan','connected')==true
    lanRival=lan and getProperty('opponentPlay')
    lanSend=lan and not lanRival
    isBotGame=getPropertyFromClass('backend.BotPlayer','on')==true and not lanRival
    camZoomOverwrite=false
    CanThermometer=not getDataFromSave('HypnosPref','Pussy mode',false)
    if getDataFromSave('HypnosPref','Hell mode',false) then
        CanUse=7--8
        makeLuaSprite('FogHell')
        setObjectCamera('FogHell','other')
        makeGraphic('FogHell',screenWidth, screenHeight, 'DFEFF9')
        addLuaSprite('FogHell',false)
    end
    if CanThermometer then
        precacheSound('TyphlosionUse')
        precacheSound('TyphlosionDeath')
      
        makeLuaSprite('Thermometer_BarBG', nil, 1161 + 36 - 1134, 172 + 14)
        makeGraphic('Thermometer_BarBG', 16, 325, '133551')
        setObjectCamera('Thermometer_BarBG', 'hud')
        addLuaSprite('Thermometer_BarBG',false)
      
        makeLuaSprite('Thermometer_Bar', nil, 1161 + 36 - 1134, 172 + 14)
        makeGraphic('Thermometer_Bar', 16, 1, 'AAD6FF')
        setObjectCamera('Thermometer_Bar', 'hud')
        addLuaSprite('Thermometer_Bar',false)
      
        makeAnimatedLuaSprite('Typhlosion_Thermometer',Path..'TyphlosionVit',1164 - 1134, 119)
        addAnimationByPrefix('Typhlosion_Thermometer', '-10', 'Typh1 instance ', 24,true)
        addAnimationByPrefix('Typhlosion_Thermometer', '-8', 'Typh2 instance ', 24,true)
        addAnimationByPrefix('Typhlosion_Thermometer', '-6', 'Typh3 instance ', 24,true)
        addAnimationByPrefix('Typhlosion_Thermometer', '-4', 'Typh4 instance ', 24,true)
        addAnimationByPrefix('Typhlosion_Thermometer', '-2', 'Typh5 instance ', 24,true)
        setObjectCamera('Typhlosion_Thermometer', 'hud')
        addLuaSprite('Typhlosion_Thermometer', false)

        for i=0,10,2 do
            if CanUse<=i then
                playAnim('Typhlosion_Thermometer', '-'..i, true)
                break
            end
        end
      
        makeAnimatedLuaSprite('Thermometer',Path..'Thermometer', 1161 - 1134, 172)
        addAnimationByPrefix('Thermometer', 'cold', 'Therm1', 24,false)
        addAnimationByPrefix('Thermometer', 'veryCold', 'Therm2', 24,false)
        addAnimationByPrefix('Thermometer', 'Frozen', 'Therm3', 24,false)
        setObjectCamera('Thermometer', 'hud')
        addLuaSprite('Thermometer', false);
        playAnim('Thermometer', 'cold', true)
      
        makeAnimatedLuaSprite('Guide',Path..'Extras', 0, 0)
        addAnimationByPrefix('Guide', 'idle', 'Spacebar', 24,true)
        setObjectCamera('Guide', 'hud')
        addLuaSprite('Guide', false);
        playAnim('Guide', 'idle', true)
        screenCenter('Guide','xy')
        setProperty('Guide.alpha',0)
    end

  
    makeAnimatedLuaSprite('Typhlosion', 'characters/Gold/TYPHLOSION_MECHANIC', getProperty('boyfriend.x')+150,getProperty('boyfriend.y')+180)
    addAnimationByIndicesLoop('Typhlosion', 'idle','TYPHLOSION MECHANIC','0,1,2,3,4,5,6,7,8,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14',24)
    addAnimationByIndices('Typhlosion', 'Flame', 'TYPHLOSION MECHANIC', '1516,17,18,19,20,21,22,23,24,25,26,27,28,29',24)
    setObjectOrder('Typhlosion', 20)
    addLuaSprite('Typhlosion', false);
    playAnim('Typhlosion', 'idle', true)



  
end
local DisplayCold=0
local isDead=false
function Lerp(Min,Max,Ratio)
    return Min + Ratio * (Max - Min)
end
function getColorFromRGB(RR,GG,BB,PassFromHex)
    local FinalColor=string.format("%02x%02x%02x",RR,GG,BB)
    if PassFromHex then return getColorFromHex(FinalColor)
    else return FinalColor end
end
function remapToRange(value,min1,max1,min2,max2)
    return min2 + (value - min1) * ((max2 - min2) / (max1 - min1))
end
local sentCold=-1
function onStepHit()
    if lanSend and Cold~=sentCold then
        sentCold=Cold
        callMethodFromClass('backend.Lan','sendValue',{'cold',Cold})
    end
    if CanThermometer and not lanRival then
        if curStep%4==0 and not getDataFromSave('HypnosPref','Hell mode',false) then
            Cold=Cold+coldnessRate
        elseif curStep%3==0 and getDataFromSave('HypnosPref','Hell mode',false) then
            Cold=Cold+coldnessRate
        end
    end
    if ((math.abs(getPropertyFromClass('flixel.FlxG','sound.music.time')-(getSongPosition() - getPropertyFromClass('Conductor','offset')))> (20 * playbackRate))
    or (getPropertyFromClass('PlayState','SONG.needsVoices') and math.abs(getProperty('VocalsCus.time')-(getSongPosition() - getPropertyFromClass('Conductor','offset')))> (20 * playbackRate))) and not isDead then
        ResetVocals()
    end
end
function onUpdate(elapsed)
    if getHealth()<=0 then
        isDead=true
    end
    if keyJustPressed('space') and CanUse> 0 and not ColdDown and CanThermometer and not lanRival then
        Change_TyphlosionVit()
        doTweenAlpha('Guiade', 'Guide', 0, 0.5, 'cubeInOut')
    end
    if isDead then
        DisplayCold=0
        camZoomOverwrite=true
    else
        DisplayCold=Lerp(DisplayCold,Cold,(elapsed / (1 / 120)) * 0.03)
      
    end
    if DisplayCold<=0 then setProperty('Thermometer_Bar.visible',false)
    else setProperty('Thermometer_Bar.visible',true) end
    if luaSpriteExists('Fog') and not isDead then
        setProperty('Fog.alpha',DisplayCold/100)
    end
    if luaSpriteExists('FogHell')  then
        local RealCold=DisplayCold/100
        local CurrentAlpha=0.2
        if RealCold<0.5 then
            CurrentAlpha=Lerp(CurrentAlpha,0.95,RealCold*2)
        else
            
            CurrentAlpha=Lerp(0.95,1,(RealCold-0.5)*2)
        end
        if isDead then CurrentAlpha=0.1 end
        VocalsVolume=1-(CurrentAlpha*0.5)
        runHaxeCode([[
            if(FlxG.sound.music!=null){
                FlxG.sound.music.volume=]]..VocalsVolume..[[;
            }
        ]])
        if CurrentAlpha~=getProperty('FogHell.alpha') then
            setProperty('FogHell.alpha',CurrentAlpha)
        end
        local OppAlpha=1
        if RealCold>0.65 then
            OppAlpha=Lerp(1,0,remapToRange(RealCold,0.65,0.75,0,1))
        end
        if OppAlpha~=getProperty('dad.alpha') then
            setProperty('dad.alpha',OppAlpha)
            if luaSpriteExists('Summon') then setProperty('Summon.alpha',OppAlpha) end
            if luaSpriteExists('Freakachu') then setProperty('Freakachu.alpha',OppAlpha) end
            if luaSpriteExists('Blastoise') then setProperty('Blastoise.alpha',OppAlpha) end
            if luaSpriteExists('Pokemon') then setProperty('Pokemon.alpha',OppAlpha) end
        end
        local PlayerAlpha=1
        if RealCold>0.8 then
            PlayerAlpha=Lerp(1,0,remapToRange(RealCold,0.8,0.95,0,1))
        end
        if PlayerAlpha~=getProperty('boyfriend.alpha') then
            setProperty('boyfriend.alpha',PlayerAlpha)
            if luaSpriteExists('Typhlosion') then setProperty('Typhlosion.alpha',PlayerAlpha) end
        end
        
        local finalColor=getColorFromHex('ffffff')
        if CurrentAlpha>=0.5 then
            local color=Lerp(255,0,(CurrentAlpha-0.5)*2)
            if color<=0 then
                finalColor=getColorFromHex('000000')
            else
                finalColor=getColorFromRGB(color,color,color,true)
            end
            
        end
        if isDead then
            finalColor=getColorFromHex('ffffff')
        end
        setProperty('boyfriend.color',finalColor)
        setProperty('dad.color',finalColor)
        if luaSpriteExists('Typhlosion') then setProperty('Typhlosion.color',finalColor) end
        if luaSpriteExists('Summon') then setProperty('Summon.color',finalColor) end
        if luaSpriteExists('Freakachu') then setProperty('Freakachu.color',finalColor) end
    end
    if luaSpriteExists('Thermometer_Bar') then
        setGraphicSize('Thermometer_Bar',15,getProperty('Thermometer_BarBG.height')*DisplayCold/100)  
        setProperty('Thermometer_Bar.y',getProperty('Thermometer_BarBG.y')+getProperty('Thermometer_BarBG.height')-getProperty('Thermometer_Bar.height'))
    end
    if (botPlay or isBotGame) and CanUse> 0 and ColdDown==false and Cold>42 and CanThermometer then
        Change_TyphlosionVit()
        doTweenAlpha('Guiade', 'Guide', 0, 0.5, 'cubeInOut')
    end
    if CanThermometer and Cold~=0 and not getProperty('inCutscene') and getProperty('camHUD.alpha')==1 and not FrostEnd and not lanRival then
        local Multiply=1
        if getDataFromSave('HypnosPref','Hell mode',false) then
            Multiply=6
        end
        addHealth(-(((DisplayCold/1000)*0.00300) * ((elapsed) * 120))*Multiply)
    end
    if not camZoomOverwrite then
        setProperty('defaultCamZoom',0.8 + ((DisplayCold/100)* 0.15))
        setProperty('boyfriendCameraOffset',{0 + ((DisplayCold/100) * 300),-160 + ((DisplayCold/100) * 150)})
    end
    if Cold>=100 and not lanRival then
        setHealth(-1)
    end
    if Cold<33 then
        playAnim('Thermometer', 'cold', true)
    elseif Cold<66  then
        playAnim('Thermometer', 'veryCold', true)
    else
        playAnim('Thermometer', 'Frozen', true)
    end
    if Cold>35 and GuideCan==false and CanThermometer and not getDataFromSave('HypnosPref','Hell mode',false) then
        GuideCan=true
        doTweenAlpha('Guiade', 'Guide', 1, 0.5, 'cubeInOut')
    end
    if getProperty('Summon.animation.curAnim.finished') and camZoomOverwrite then
        camZoomOverwrite=false
    end
end
function onTimerCompleted(tag, loops, loopsLeft)
    if tag =='Coldown'then ColdDown=false end
    if tag =='change'then playAnim('Typhlosion', 'idle', true) end
    if tag=="ResetVocals" then
        ResetVocals()
    end
end
local UseCharges=''
function Change_TyphlosionVit()
    CanUse=CanUse-1
    playSound('TyphlosionUse',0.5)
    ColdDown=true
    local Warn=((0.35 * (CanUse * 0.075)) + 0.20)*100
    if getDataFromSave('HypnosPref','Hell mode',false) then
        local WarmUse={35,39,44,49,55,62,70}--31
        local finalUse=getRandomInt(1,#WarmUse,UseCharges)
        if #WarmUse==CanUse then
            UseCharges=tostring(finalUse)
        else
            UseCharges=UseCharges..','..finalUse
        end
        Warn=WarmUse[finalUse]
    end
    Cold=Cold-Warn
    if Cold<=0 then Cold=0 end
    runTimer('Coldown',1,1)
    for i=0,10,2 do
        if CanUse<=i then
            playAnim('Typhlosion_Thermometer', '-'..i, true)
            break
        end
    end
    playAnim('Typhlosion', 'Flame', true)
    runTimer('change',0.5,1)
    if CanUse==0 then
        playSound('TyphlosionDeath',1)
        doTweenY('death','Typhlosion',getProperty('Typhlosion.y')+500,1.5,'quadInOut')
    end
end
local OneTrigger=false
function onGameOver()
    camZoomOverwrite=true
    if not OneTrigger and CanUse>0 then
        OneTrigger=true
        playSound('TyphlosionDeath',0.75,'GameOverTyphlosion')
        playAnim('Typhlosion', 'Flame', true)
        soundFadeOut('GameOverTyphlosion',1,0)
        doTweenY('death','Typhlosion',getProperty('Typhlosion.y')+500,1.5,'quadInOut')
    end
    runHaxeCode([[
    if(getVar("VocalsCus")!=null){
        getVar("VocalsCus").pause();
    }
]])
end
function goodNoteHit(membersIndex, noteData, noteType, isSustainNote)
    runHaxeCode([[
        if(getVar("VocalsCus")!=null) {
            getVar("VocalsCus").volume=]]..VocalsVolume..[[;
        }
    ]])
end
function opponentNoteHit(membersIndex, noteData, noteType, isSustainNote)
    runHaxeCode([[
        if(getVar("VocalsCus")!=null) {
            getVar("VocalsCus").volume=]]..VocalsVolume..[[;
        }
    ]])
end
function noteMiss(membersIndex, noteData, noteType, isSustainNote)
    runHaxeCode([[
        if(getVar("VocalsCus")!=null) {
            getVar("VocalsCus").volume=0;
        }
    ]])
end
function onEvent(tag,v1,v2)
    if tag =='Tylosion_Cry' then
        playAnim('Typhlosion', 'Flame', true)
        runTimer('change',0.5,1)
        runTimer('Coldown',1,1)
    end
    if tag=='End_Frostbite' then
        coldnessRate=0
        CanUse=-1
        FrostEnd=true
    end
    if tag=='summonFreakachu'then camZoomOverwrite=true end
    if tag=='StartFreeze' then coldnessRate=1 end
end
function onUpdatePost(elapsed)
    if getDataFromSave('HypnosPref','Hell mode',false) then
        runHaxeCode([[
            if(getVar("VocalsCus")==null && !game.startingSong){
                var Vocals=game.vocals;
                game.vocals=new FlxSound();
                setVar("VocalsCus",Vocals);
            }
        ]])
    end
    
end
function onCustomSubstateCreate(name)
if getProperty('paused') then
    runHaxeCode([[
        if(getVar("VocalsCus")!=null) {
            getVar("VocalsCus").pause();
        }
    ]])
end
end
function onPause()
runHaxeCode([[
    if(getVar("VocalsCus")!=null) {
        getVar("VocalsCus").pause();
    }
]])
end
function onResume()
    ResetVocals()
end
function onSongStart()
    runTimer('ResetVocals',0.2)
end
function ResetVocals()
    runHaxeCode([[
    if (FlxG.sound.music != null && getVar("VocalsCus")!=null && !game.startingSong)
    {
        getVar("VocalsCus").pause();

        if (Conductor.songPosition <= getVar("VocalsCus").length)
        {
            getVar("VocalsCus").time = Conductor.songPosition;
            getVar("VocalsCus").pitch = game.playbackRate;
        }
        getVar("VocalsCus").play();
    }
    ]])
end

function onRivalValue(name,value)
    if name~='cold' or not lanRival then return end
    if value<Cold-5 then --he used Typhlosion
        playAnim('Typhlosion', 'Flame', true)
        runTimer('change',0.5,1)
    end
    Cold=value
end
