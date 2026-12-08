--[[
    Code made by Drawoon_
    If use it give credits
]]
local sing={'singLEFT', 'singDOWN', 'singUP', 'singRIGHT'}
local NewsCharacter={{Type='BF',Name='boyfriend'},{Type='DAD',Name='dad'}}--Don't Delete
local DadSinger={}
local BfSinger={}
 --[[
    Types="BF"/'DAD'
    CharName='Name from the json'
    PosX/PosY=Add from Pos json stage

    --CreateCharacter(CharName,Types,PosX,PosY,Tag) 
    EN:Add Character
    ES:Añade un personaje

    --RemoveCharacter(Tag) 
    EN: Delete the Character
    ES: Borra el personaje

    --ChangeSingChar(Tag/'All',Types) 
    EN: Change Charater Singer
    ES: Cambia el personaje que canta

    --CharacterExist(tag):Bool 
    EN:if Character exist=true
    ES:Si el pesonaje existe devuelve true

    --FindArrayPos(Tag):Int 
    EN:Find Charater Array Pos
    ES:Encuentra la posicion del array del personaje

    You can use lua setProperty()/getProperty() and all lua fuctions
    ]]
function onCreatePost()
    for i = 0, getProperty('unspawnNotes.length')-1 do
        setPropertyFromGroup('unspawnNotes', i, 'noAnimation',true)  
        setPropertyFromGroup('unspawnNotes', i, 'noMissAnimation',true)  
    end
    ChangeSingChar('boyfriend','BF')--Set the deafault bf singer
    ChangeSingChar('dad','DAD')--Set the deafault dad singer
end
function onBeatHit()
    if #NewsCharacter>0 then
        for i,Character in ipairs(NewsCharacter) do
            local BeatTag= Character.Name
            if BeatTag~='dad' or BeatTag~='boyfriend' then
                if curBeat% getProperty(BeatTag..'.danceEveryNumBeats')==0 and not stringStartsWith(getProperty(BeatTag..'.animation.curAnim.name'),'sing') and not getProperty(BeatTag..'.stunned') then
                    runHaxeCode([[
                        if(getVar(']]..BeatTag..[[')!=null){
                            getVar(']]..BeatTag..[[').dance(); 
                        }
                    ]])
                end
            end
        end
    end
end
function onUpdate(elapsed)
    if #NewsCharacter>0 then
        for i,Character in ipairs(NewsCharacter) do
            local UpdateTag= Character.Name
            if UpdateTag~='dad' or UpdateTag~='boyfriend' then
                if getProperty(UpdateTag..'.holdTimer') > stepCrochet * (0.0011 / playbackRate) * getProperty(UpdateTag..'.singDuration') and  stringStartsWith(getProperty(UpdateTag..'.animation.curAnim.name'),'sing') and not stringEndsWith(getProperty(UpdateTag..'.animation.curAnim.name'),'miss') then
                    runHaxeCode([[
                        if(getVar(']]..UpdateTag..[[')!=null){
                            getVar(']]..UpdateTag..[[').dance();
                        }
                    ]])
                end
            end  
        end
    end
end
function opponentNoteHit(membersIndex, noteData, noteType, isSustainNote)
    if DadSinger[1]=='All' then
        for i,Character in ipairs(NewsCharacter) do
            if Character.Type=='DAD' then
                CharPlayAnim(Character.Name,sing[noteData+1],true)
            end
        end
    else
        for i,Character in ipairs(DadSinger) do   
            CharPlayAnim(Character,sing[noteData+1],true)
        end
    end
end
function goodNoteHit(membersIndex, noteData, noteType, isSustainNote)
    if BfSinger[1]=='All' then
        for i,Character in ipairs(NewsCharacter) do
            if Character.Type=='BF' then
                CharPlayAnim(Character.Name,sing[noteData+1],true)
            end
        end
    else
        for i,Character in ipairs(BfSinger) do   
            CharPlayAnim(Character,sing[noteData+1],true)
        end
    end
end
function noteMiss(membersIndex, noteData, noteType, isSustainNote)
    if BfSinger[1]=='All' then
        for i,Character in ipairs(NewsCharacter) do
            if Character.Type=='BF' then
                CharPlayAnim(Character.Name,sing[noteData+1]..'miss',false)
            end
    
        end
    else
        for i,Character in ipairs(BfSinger) do
            CharPlayAnim(Character,sing[noteData+1]..'miss',false)
        end
    end
end
function onEvent(eventName, value1, value2)
    if eventName=='Play Animation' then
        if CharacterExist(value2) then
            playAnim(value2,value1,true)
            setProperty(value2..'.specialAnim',true)
        end
    end
    if eventName=='ChangeSingCharacter' then
        ChangeSingChar(value1,value2)
    end
end
function eventEarlyTrigger(event)
    if event=='ChangeSingCharacter' then
        return stepCrochet*2
    end
end
function CreateCharacter(CharName,tYpe,PosX,PosY,Tag)
    if CharacterExist(Tag) then
        RemoveCharacter(Tag)
    end
    local charType='Boyfriend'
    if tYpe =='DAD' then charType='Character' end
    runHaxeCode([[
        var Char2:]]..charType..[[;
        Char2 = new ]]..charType..[[(]]..PosX..[[,]]..PosY..[[,']]..CharName..[[');
        Char2.x +=Char2.positionArray[0];
        Char2.y +=Char2.positionArray[1];
        game.add(Char2);
        Char2.dance();
        setVar(']]..Tag..[[',Char2);
    ]])
    --ChangeSingChar(Tag,tYpe)
    table.insert(NewsCharacter,{Type=tYpe,Name=Tag})


end
function RemoveCharacter(Tag)
    runHaxeCode([[
        getVar(']]..Tag..[[').visible=false;
        getVar(']]..Tag..[[').kill();
        game.remove(getVar(']]..Tag..[['), true);
        removeVar(']]..Tag..[[');
    ]])
    for i,Character in ipairs(NewsCharacter) do
        if Character.Name==Tag then
            table.remove(NewsCharacter, i)
            break
        end
    end
end
function FindArrayPos(Tag)
    for i,Character in ipairs(NewsCharacter) do
        if Character.Name==Tag then
            return i
        end
    end
end
function CharacterExist(tag)
    local isExist=false
    if tag=='dad' or tag=='boyfriend' then isExist=true 
    else isExist=runHaxeCode([[return game.getLuaObject(']]..tag..[[')!=null;]]) end
    return isExist
end
function ChangeSingChar(Tag,Types)
    Tag=stringSplit(Tag,',')
    if Types=='DAD' then
        DadSinger=Tag
    elseif Types=='BF' then 
        BfSinger=Tag
    end
end
function CharPlayAnim(tag,anim,ifSing)
    --if not CharacterExist(tag) then return false end
    playAnim(tag,anim,true)
    if ifSing then setProperty(tag..".holdTimer", 0) end
    return true
end