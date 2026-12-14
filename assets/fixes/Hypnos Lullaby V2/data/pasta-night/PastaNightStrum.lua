function onCreate()
    addHaxeLibrary('Note')
    addHaxeLibrary('HealthIcon')
    addHaxeLibrary('Song')
    addHaxeLibrary('SwagSong','Song')
    addHaxeLibrary('Section')
    addHaxeLibrary('SwagSection','Section')
    addHaxeLibrary('Std')
    addHaxeLibrary('Math')
    addHaxeLibrary('FlxMath','flixel.math')
    addHaxeLibrary('FlxSort','flixel.util')
    addHaxeLibrary('Json','haxe')
    runHaxeCode([[Note.swagWidth=160 * 0.7*0.9;]])
    setProperty('skipArrowStartTween',true)
    Player='LordX'
end
function onCreatePost()
    GenerateJson()  
end
function StartMechanic(player)
    Player=player
    for i=0,getProperty('unspawnNotes.length') - 1 do
        local NoteType=getPropertyFromGroup('unspawnNotes',i,'noteType') 
        if Player==NoteType then setPropertyFromGroup('unspawnNotes',i,'mustPress',true) end
        if NoteType=='Hypno' then
            if Player~=NoteType then
                setPropertyFromGroup('unspawnNotes',i,'noteData',getPropertyFromGroup('unspawnNotes',i,'noteData')+4)
            end
        elseif NoteType=='LordX' then
            if Player=='Hypno' then
                setPropertyFromGroup('unspawnNotes',i,'noteData',getPropertyFromGroup('unspawnNotes',i,'noteData')+4)
            end
        end
        setPropertyFromGroup('unspawnNotes',i,'noAnimation',true)
        setPropertyFromGroup('unspawnNotes',i,'noMissAnimation',true)
        
    end
end

local Character={MX='dad',LordX='gf',Hypno='boyfriend'}
local Selectin=true
local SelecterCharacters={'MX', 'LordX', 'Hypno'}
local curSelect=0
-- MegaMix LAN, three in the lobby (backend.Lan.trio): they take turns on this screen, the same on every game. backend.Lan says whose turn it is
-- and what's hovered and picked (only that player's keys move it); a picked character keeps its pose and can't be picked again
local LanSelect=getPropertyFromClass('backend.Lan','connected')==true and getPropertyFromClass('backend.Lan','trio')==true
local LanShown=0 -- picks shown so far
local LanStarted=false
function lanGet(name) return getPropertyFromClass('backend.Lan',name) end
function indexOfPart(part)
    for i=1,#SelecterCharacters do if SelecterCharacters[i]==part then return i end end
    return 0
end
function lanPicked(i)
    for part in string.gmatch(lanGet('selectPicked'),'[^,]+') do if part==SelecterCharacters[i] then return true end end
    return false
end
function lanSelectUpdate()
    local picks={}
    for part in string.gmatch(lanGet('selectPicked'),'[^,]+') do table.insert(picks,part) end
    while LanShown<#picks do -- the select pose, kept
        LanShown=LanShown+1
        local tag=picks[LanShown]
        setProperty(tag..'1.visible',false)
        setProperty(tag..'3.visible',false)
        setProperty(tag..'2.visible',true)
    end
    setTextString('LanOrder',lanGet('selectList'))
    if lanGet('selectDone')==true then
        if not LanStarted then
            LanStarted=true
            curSelect=indexOfPart(lanGet('part'))
            setProperty('Arrow.visible',false)
            setProperty('LanPicker.visible',false)
            runTimer('StartingSong',0.5)
        end
        return
    end
    local hover=indexOfPart(lanGet('selectHovered'))
    if hover>0 then
        curSelect=hover
        for i=1,#SelecterCharacters do
            if not lanPicked(i) then setProperty(SelecterCharacters[i]..'3.visible',i~=hover) end
        end
        local position=getProperty(SelecterCharacters[hover]..'1.x')+getProperty(SelecterCharacters[hover]..'1.width')/2-getProperty('Arrow.width')/2
        if hover==3 then position=position-12 end
        setProperty('Arrow.x',position)
        setTextString('LanPicker',lanGet('selectName'))
        setProperty('LanPicker.x',getProperty('Arrow.x')+getProperty('Arrow.width')/2-getProperty('LanPicker.width')/2)
    end
    if lanGet('selectMine')~=true then return end
    for _,dir in ipairs({{'left',-1},{'right',1}}) do
        if keyJustPressed(dir[1]) or keyJustPressed('ui_'..dir[1]) then -- the next one nobody has (the note keys, or the menus' arrows)
            for step=1,#SelecterCharacters-1 do
                local i=(curSelect-1+dir[2]*step)%#SelecterCharacters+1
                if not lanPicked(i) then callMethodFromClass('backend.Lan','selectHover',{SelecterCharacters[i]}) break end
            end
        end
    end
    if keyJustPressed('accept') then callMethodFromClass('backend.Lan','selectPick',{SelecterCharacters[curSelect]}) end
end
function onStartCountdown()
    if Selectin then
        playMusic('PastaNightSelect',1,true)
        setProperty('camGame.visible',false)
        setProperty('camHUD.visible',false)
        makeLuaSprite('SelectorShader')
        runHaxeCode([[
            FlxG.cameras.remove(game.camOther,false);
            var SelectorCam:FlxCamera =new FlxCamera(0, 0, 768,672,1);
            SelectorCam.x += (FlxG.width / 2 - SelectorCam.width / 2);
		    SelectorCam.y += (FlxG.height / 2 - SelectorCam.height / 2);
            setVar("SelectorCam",SelectorCam);
            FlxG.cameras.add(SelectorCam,false);
            FlxG.cameras.add(game.camOther,false);
            if(ClientPrefs.shaders){
                var shaderName="crt";
                game.initLuaShader(shaderName);
                var shader0 = game.createRuntimeShader(shaderName);
                SelectorCam.setFilters([new ShaderFilter(shader0)]);
                game.getLuaObject("SelectorShader").shader = shader0;
            }
            
        ]])
        makeLuaSprite('bg','pasta/PastaSelect_BG')
        scaleObject('bg',3,3)
        setProperty('bg.antialiasing',false)
        setProperty('bg.x',getProperty('SelectorCam.width')/2-getProperty('bg.width')/2)
        setProperty('bg.y',getProperty('SelectorCam.height')/2-getProperty('bg.height')/2)
        SetSelecterCamera('bg')
        addLuaSprite('bg')
        local DisplacementList={-4,2,0}
        for i=1,#SelecterCharacters do
            for j=1,3 do
                local tag=SelecterCharacters[i]..j
                makeLuaSprite(tag,'pasta/PastaSelect_'..SelecterCharacters[i]..'_0'..tostring(j))
                if j==2 then
                    setProperty(tag..'.visible',false)
                end
                scaleObject(tag,3,3,false)
                setProperty(tag..'.antialiasing',false)
                setProperty(tag..'.x',getProperty('bg.x')+getProperty('bg.width')/2-getProperty(tag..'.width')/2)
                setProperty(tag..'.y',(176 * 3) - getProperty(tag..'.height') + (DisplacementList[i]*3))
                setProperty(tag..'.x',math.floor(getProperty(tag..'.x')+(i-2)*(3 * 45) + 3))
                SetSelecterCamera(tag)
                addLuaSprite(tag)
            end
        end
        makeLuaSprite('Arrow','pasta/PastaSelect_Arrow',0,124*3)
        scaleObject('Arrow',3,3,false)
        setProperty('Arrow.antialiasing',false)
        SetSelecterCamera('Arrow')
        addLuaSprite('Arrow')
        if LanSelect then
            makeLuaText('LanPicker','',300,0,getProperty('Arrow.y')-34)
            setTextSize('LanPicker',24)
            setTextAlignment('LanPicker','center')
            SetSelecterCamera('LanPicker')
            addLuaText('LanPicker')
            makeLuaText('LanOrder','',500,16,60) -- under the FPS counter
            setTextSize('LanOrder',26)
            setTextAlignment('LanOrder','left')
            setObjectCamera('LanOrder','other')
            addLuaText('LanOrder')
            lanSelectUpdate()
        else
            updateSelection(1)
        end
        return Function_Stop
    else
        return Function_Continue
    end
end
function onCountdownStarted()
    Create3rStrum()
    StartMechanic(SelecterCharacters[curSelect])
    for i=1,4 do
        setPropertyFromGroup('opponentStrums',i-1,'alpha',0.5)
        setProperty('Strum'..i..'.alpha',0.5)
    end
    if Player=='Hypno' then
        UpdateStrumlinePosX(0,((screenWidth/3)*2))
        UpdateStrumlinePosX(1,((screenWidth/3)*0))
        UpdateStrumlinePosX(2,((screenWidth/3)*1))
    elseif Player=='MX' then
        UpdateStrumlinePosX(0,((screenWidth/3)*0))
        UpdateStrumlinePosX(1,((screenWidth/3)*1))
        UpdateStrumlinePosX(2,((screenWidth/3)*2))
    else
        UpdateStrumlinePosX(0,((screenWidth/3)*1))
        UpdateStrumlinePosX(1,((screenWidth/3)*0))
        UpdateStrumlinePosX(2,((screenWidth/3)*2))
    end
    SetHealthBar()
end
local totalElapsed=0
local canSelecter=true
function onUpdate(elapsed)
    
    if Selectin then
        totalElapsed =totalElapsed+ elapsed
		if shadersEnabled then
            setShaderFloat('SelectorShader','time',totalElapsed)
        end
        if LanSelect then lanSelectUpdate() return end
        if keyJustPressed('left') then updateSelection(curSelect-1) end
        if keyJustPressed('right') then updateSelection(curSelect+1) end
        if keyJustPressed('accept') then
            canSelecter=false
            setProperty(SelecterCharacters[curSelect]..'3.visible',false)
            setProperty(SelecterCharacters[curSelect]..'2.visible',true)
            setProperty(SelecterCharacters[curSelect]..'1.visible',false)
            runTimer('StartingSong',0.5)
        end
    end
end
function onTimerCompleted(tag, loops, loopsLeft)
    if tag=='StartingSong' then
        soundFadeOut('',0.0001,0)
        if not LanSelect then
            setProperty(SelecterCharacters[curSelect]..'2.visible',false)
            setProperty(SelecterCharacters[curSelect]..'1.visible',true)
        end
        Selectin=false
        if LanSelect then removeLuaText('LanOrder') end
        
        runTimer('StartPastaSong',0.5)
    end
    if tag=='StartPastaSong' then
        setProperty('camGame.visible',true)
        setProperty('camHUD.visible',true)
        setProperty('SelectorCam.visible',false)
        startCountdown()
    end
end
function updateSelection(pos)
    if canSelecter and curSelect~=pos then
        if pos>#SelecterCharacters then
            pos=1
        elseif pos<1 then
            pos=#SelecterCharacters
        end
        curSelect=pos
        for i=1,#SelecterCharacters do
            setProperty(SelecterCharacters[i]..'3.visible',true)
        end
        setProperty(SelecterCharacters[curSelect]..'3.visible',false)
        
        local position=getProperty(SelecterCharacters[curSelect]..'1.x')+getProperty(SelecterCharacters[curSelect]..'1.width')/2-getProperty('Arrow.width')/2
        if curSelect==3 then position=position-12 end
        setProperty('Arrow.x',position)
    end
end
function SetHealthBar()
    local noPlayers={}
    for i=1,3 do
        if Character[Player]~=Character[SelecterCharacters[i]] then
            table.insert(noPlayers,SelecterCharacters[i])
        end
    end
    runHaxeCode([[
        game.healthBar.setColors(]]..getColorFromRGB(getProperty(Character[noPlayers[1]]..'.healthColorArray'),true)..[[, ]]..getColorFromRGB(getProperty(Character[Player]..'.healthColorArray'),true)..[[);
    ]])
    runHaxeCode([[
        
        game.iconP1.changeIcon(game.]]..Character[Player]..[[.healthIcon);
        game.iconP2.changeIcon(game.]]..Character[noPlayers[2]]..[[.healthIcon);
        var iconP3= new HealthIcon(game.]]..Character[noPlayers[1]]..[[.healthIcon);
        iconP3.cameras=[game.camHUD];
        game.add(iconP3);
        setVar("iconP3",iconP3)
    ]])
    setObjectOrder('iconP2',getObjectOrder('healthBar')+2)
    setObjectOrder('iconP3',getObjectOrder('healthBar')+1)
    setObjectOrder('iconP1',getObjectOrder('healthBar')+3)
    local top=true
    
    for i=1,3 do
        local icon='iconP'..i
        if i~=1 then
            scaleObject(icon,1,1)
            if getProperty('iconP3.char')=='lord-x' and getProperty('iconP2.char')=='hypno-cards' then
                setProperty(icon..'.y',getProperty('healthBar.y')-(getProperty(icon..'.height')/3)+(getProperty(icon..'.height')/6)*Selection(top,1,-1))
            else
                setProperty(icon..'.y',getProperty('healthBar.y')+(getProperty('healthBar.height')/2)-(getProperty(icon..'.height')*Selection(top,0.15,1))+(getProperty(icon..'.height')/5)*Selection(top,-1,1))
            end
            top=false
        else
            if getProperty(icon..'.char')=='lord-x' or getProperty(icon..'.char')=='mx' then
                setProperty(icon..'.y',getProperty('healthBar.y')-(getProperty(icon..'.height')/2)-16)
            end
        end
    end
end
function onUpdatePost(elapsed)
    local mult=Lerp(0.4,getProperty('iconP2.scale.x'),boundTo(1 - (elapsed * 9 * playbackRate), 0, 1))
    scaleObject('iconP2',mult,mult)
    
    local Xoffset=getProperty('healthBar.x')+((-getProperty('healthBar.width')*getProperty('healthBar.percent')*0.01)+getProperty('healthBar.width'))-(150*mult)/2 - 26*2
    if getProperty('iconP1.char')=='lord-x' or getProperty('iconP1.char')=='mx' or getProperty('iconP1.char')=='hypno-cards' then
        getProperty('iconP1.x',getProperty('iconP1.x')+24)
    end
    setProperty('iconP2.x',Xoffset-16)	
    if getProperty("iconP3")~=nil then
        setProperty('iconP3.animation.curAnim.curFrame',getProperty('iconP2.animation.curAnim.curFrame'))	
        scaleObject('iconP3',mult,mult)	
        setProperty('iconP3.x',Xoffset+16)	
    end
end
function Selection(If,True,False)
    if If then return True
    else return False end
end
function boundTo(value, min, max)
    return math.max(min, math.min(max, value))
end
function Lerp(Min,Max,Ratio)
    return Min + Ratio * (Max - Min)
end
function getColorFromRGB(RGB,PassFromHex)
    local FinalColor=string.format("%02x%02x%02x",RGB[1],RGB[2],RGB[3])
    if PassFromHex then return getColorFromHex(FinalColor)
    else return FinalColor end
end
function GenerateJson()
    runHaxeCode([[
        //the raw chart: the engine's chart loader folds old charts' lanes 8-11 (Hypno's) into 0-7
        var Notedata:Array<Dynamic>=Json.parse(Paths.getTextFromFile('data/pasta-night/pasta-night-Real.json')).song.notes;
        for (Section in Notedata)
		{
			for (songNotes in Section.sectionNotes)
			{
                if(songNotes[1]!=-1){
                    var Strum:Float =songNotes[0];
                    var NoteData:Int = Std.int(songNotes[1] % 4);
                    var Line="Hypno";
                    if (songNotes[1] <= 3) Line="MX";
                    else if (songNotes[1] <= 7) Line="LordX";
                    else if(songNotes[1] > 7) Line="Hypno";
                    
                    var LastNote:Note;
                    if (game.unspawnNotes.length > 0) LastNote = game.unspawnNotes[Std.int(game.unspawnNotes.length - 1)];
                    else LastNote = null;
                    var NewNote:Note = new Note(Strum, NoteData, LastNote);
                    NewNote.sustainLength = songNotes[2];
                    NewNote.gfNote = false;
                    NewNote.noteType = Line;
                    NewNote.scrollFactor.set();
                    var Length:Float = NewNote.sustainLength;
                    Length=Length / Conductor.stepCrochet;
                    game.unspawnNotes.push(NewNote);
                    var floor:Int = Math.floor(Length);
                    if(floor > 0) {
                        for (susNote in 0...floor+1)
                        {
                            LastNote = game.unspawnNotes[Std.int(game.unspawnNotes.length - 1)];
                            var NewSustan:Note = new Note(Strum + (Conductor.stepCrochet * susNote) + (Conductor.stepCrochet / FlxMath.roundDecimal(]]..getProperty('songSpeed')..[[, 2)), NoteData, LastNote, true);
                            NewSustan.mustPress=NewNote.mustPress;
                            NewSustan.gfNote = false;
                            NewSustan.noteType = Line;
                            NewSustan.scrollFactor.set();
                            NewNote.tail.push(NewSustan);
                            NewSustan.parent = NewNote;
                            game.unspawnNotes.push(NewSustan);
                        }
                    }

                }
            }
        }
    ]])

    runHaxeCode([[
        game.unspawnNotes.sort(function(Obj1:Note, Obj2:Note){
            return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);
        });
    ]])
end
function goodNoteHit(membersIndex, noteData, noteType, isSustainNote)
    CharacterAnim(noteType,noteData)
end
function opponentNoteHit(membersIndex, noteData, noteType, isSustainNote)
    CharacterAnim(noteType,noteData)
end
function CharacterAnim(notetype,notedata)
    local singAnim={'singLEFT', 'singDOWN', 'singUP', 'singRIGHT'}
    playAnim(Character[notetype],singAnim[(notedata%4)+1],true)
    setProperty(Character[notetype]..'.holdTimer',0)
end
function SetSelecterCamera(tag)
    runHaxeCode([[
        game.getLuaObject("]]..tag..[[").camera=getVar("SelectorCam");
    ]])
end
--0boyfriend 1dad 2gf
function UpdateStrumlinePosX(id,x)
    local noteWidth=getPropertyFromClass('Note','swagWidth')
    local offset=0
    local PosX=x+5
    if id==0 then
        for i=0,3 do
            setPropertyFromGroup('playerStrums',i,'x',PosX+((noteWidth+offset)*i))
        end
    elseif  id==1 then
        for i=0,3 do
            setPropertyFromGroup('opponentStrums',i,'x',PosX+((noteWidth+offset)*i))
        end
    elseif  id==2 then
        for i=1,4 do
            setProperty('Strum'..i..'.x',PosX+((noteWidth+offset)*(i-1)))
        end
    end
end
function onStepHit()
    --Repair Notes spawn
    runHaxeCode([[
        for (curNote in game.unspawnNotes){
            var time=game.spawnTime;
            if(game.songSpeed<1) time /=game.songSpeed;
            if(curNote!=null){
                if(curNote.multSpeed<1) time /=curNote.multSpeed;
                if(curNote.strumTime-Conductor.songPosition<time && !curNote.spawned){
                    game.notes.insert(0, curNote);
                    curNote.spawned=true;
                    var index = game.unspawnNotes.indexOf(curNote);
                    game.callOnLuas('onSpawnNote', [game.notes.members.indexOf(curNote), curNote.noteData, curNote.noteType, curNote.isSustainNote]);
                    game.unspawnNotes.splice(index, 1);
                }
            }
        }
    ]])
end
function Create3rStrum()
    addHaxeLibrary('StrumNote')
    for i=1,4 do
        runHaxeCode([[
            var NewStrum:StrumNote= new StrumNote(0,ClientPrefs.downScroll ? FlxG.height - 150 : 50, 3+]]..i..[[, 0);
            
            NewStrum.playAnim('static', true);
            game.opponentStrums.add(NewStrum);
            NewStrum.downScroll= ClientPrefs.downScroll;
            game.strumLineNotes.insert(3+]]..i..[[, NewStrum);
            setVar("Strum]]..i..[[",NewStrum);
         ]])
    end
end
function onDestroy()
    setPropertyFromClass('Note','swagWidth',160 * 0.7)
end