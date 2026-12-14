--Code made by Drawoon_
--if you use this please give me credit
local startReverse=0
local doReverse=false
local moveNotes={true,true,true,true}
local Patterns={
    {true,true,true,true},
    {false,false,true,true},
    {false,true,false,true},
    {true,false,true,false},
    {true,false,false,true},
    {true,false,false,false},
    {true,false,true,true},
    {true,true,false,false},
    {true,false,false,true}
}
-- MegaMix LAN, Pasta Night for three (backend.Lan.trio): MX's slam flips every other part's notes, the same on every game, whichever part is this one's
local Trio=false
local Lines={} -- the strums that flip: {group, index}
function flipLines()
    local lines={}
    local part=Trio and getPropertyFromClass('backend.Lan','part') or ''
    if part~='MX' then
        for i=0,3 do table.insert(lines,{'playerStrums',i}) end
    end
    if Trio then
        -- the others' notes are the opponent's: whoever isn't MX on 0-3 for MX's player, the third part on 4-7 (PastaNightStrum.lua)
        for i=(part=='MX' and 0 or 4),7 do table.insert(lines,{'opponentStrums',i}) end
    end
    return lines
end
function flips(i)
    if Trio then return getPropertyFromGroup('notes',i,'noteType')~='MX' end
    return getPropertyFromGroup('notes',i,'mustPress')
end
function strumOf(i)
    return getPropertyFromGroup('notes',i,'mustPress') and 'playerStrums' or 'opponentStrums'
end
function onEvent(eventName, value1, value2)
    if eventName=='Pow' and not isPussyMode then
        startReverse=0
        doReverse=false
        if getDataFromSave('HypnosPref','Hell mode',false) and not Trio then -- three games would each pick their own
            moveNotes=Patterns[getRandomInt(1, #Patterns)]
        end
        if luaSpriteExists('MXArms') then
            playSound('HandUp',1)
            playAnim('dad','Hit1',true)
            setProperty('dad.specialAnim',true)
        else
            dropStart()
        end
        
    end
end
function onCreate()
    initSaveData('HypnosPref')
    isPussyMode=getDataFromSave('HypnosPref','Pussy mode',false)
    precacheSound('HandUp')
    precacheSound('POW')
    Trio=getPropertyFromClass('backend.Lan','connected')==true and getPropertyFromClass('backend.Lan','trio')==true
    if Trio then isPussyMode=false end -- everyone sees the same flips
end
function onSongStart()
    if Trio then return end
    for i=0,getProperty('unspawnNotes.length')-1 do
        if getPropertyFromGroup('unspawnNotes',i,'mustPress') then
            if getPropertyFromGroup('unspawnNotes',i,'noteType')=='MX' then
                isPussyMode=true
            end
            break
        end
    end
end
function onUpdate(elapsed)
    if getProperty('dad.animation.curAnim.finished') and getProperty('dad.animation.curAnim.name')=='Hit1' then
        playAnim('dad','Hit2',true)
        setProperty('dad.specialAnim',true)
        playAnim('MXArms','Hit2',true)
        setProperty('POW.visible',false)
        dropStart()
    end
    if  getProperty('dad.animation.curAnim.name')~='Hit2' then
        setProperty('POW.visible',true)
    end   
    if doReverse then
        local realbeats = (getSongPosition() / 1000) * (curBpm / 60)

        if startReverse==0 then
            startReverse = realbeats
            Lines=flipLines()
            for _,l in ipairs(Lines) do
                if moveNotes[l[2]%4+1] then
                    setPropertyFromGroup(l[1],l[2],'downScroll',not getPropertyFromGroup(l[1],l[2],'downScroll'))
                end
            end
        end
        local perc=easeOutBounce((realbeats - startReverse) / 2.5)
        
        if perc<1 then
            for i=0,getProperty('notes.length')-1 do
                if flips(i) and moveNotes[getPropertyFromGroup('notes',i,'noteData')%4+1] then
                    setPropertyFromGroup('notes',i,'multSpeed',Lerp(-1,1,perc))
                    if stringEndsWith(getPropertyFromGroup('notes',i,'animation.curAnim.name'),'end') then
                        setPropertyFromGroup('notes',i,'flipY',getPropertyFromGroup(strumOf(i),getPropertyFromGroup('notes',i,'noteData'),'downScroll'))
                    end
                end
            end
            local multi=1
            for _,l in ipairs(Lines) do
                if l[2]%4==0 then multi=1 end -- each line of four as one
                local localPerc = perc * multi
                if localPerc > 1 then localPerc=1 end
                if moveNotes[l[2]%4+1] then
                    if getPropertyFromGroup(l[1],l[2],'downScroll') then
                        setPropertyFromGroup(l[1],l[2],'y',Lerp(50,screenHeight- 150, localPerc))
                    else
                        setPropertyFromGroup(l[1],l[2],'y',Lerp(screenHeight- 150,50, localPerc))
                    end
                    multi=multi+0.05
                end
                
                
            end
        end  
        for i=0,getProperty('notes.length')-1 do
            if flips(i) then
                if getPropertyFromGroup('notes',i,'isSustainNote') then
                    setPropertyFromGroup('notes',i,'flipY',getPropertyFromGroup(strumOf(i),getPropertyFromGroup('notes',i,'noteData'),'downScroll'))
                end
            end
        end
    end
end

function Lerp(Min,Max,Ratio)
    return Min + Ratio * (Max - Min)
end
function easeOutBounce(x)
	local n1 = 7.5625
	local d1 = 2.75
	
	if x < 1 / d1 then
		return n1 * x * x
    end
	if x < 2 / d1 then
		return n1 * (x - 1.5 / d1) * (x - 1.5 / d1) + 0.75
    end
	if x < 2.5 / d1 then
		return n1 * (x - 2.25 / d1) * (x - 2.25 / d1) + 0.9375
    end
	return n1 * (x - 2.625 / d1) * (x - 2.625 / d1) + 0.984375
end
function dropStart()
    playSound('POW',1)
    cameraShake('game',0.05,0.5)
    doReverse=true
end




	

    


