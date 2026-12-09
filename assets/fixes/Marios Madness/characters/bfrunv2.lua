local allowLegs = false
local onMiss = false
function detectLegs()
    if getProperty('boyfriend.curCharacter') == 'bfrunv2' then
        createLegs()
    else
        removeLegs()
    end
 end
function onCreatePost()
    detectLegs()
 end
function removeLegs()
    if allowLegs then
        removeLuaSprite('bfRunFrontLegs',true)
        removeLuaSprite('bfRunBackLegs',true)
        allowLegs = false
    end
end
function createLegs()
    if not allowLegs then
        makeAnimatedLuaSprite('bfRunFrontLegs','characters/apparitionbf/BFRUNNING_frontlegs')
        addAnimationByPrefix('bfRunFrontLegs','anim','front0',48,true)
        addAnimationByPrefix('bfRunFrontLegs','anim-miss','front fail',48,true)
        playAnim('bfRunFrontLegs','anim')

        addLuaSprite('bfRunFrontLegs',false)
        setObjectOrder('bfRunFrontLegs',getObjectOrder('boyfriendGroup')+2)
        
        makeAnimatedLuaSprite('bfRunBackLegs','characters/apparitionbf/BFRUNNING_backlegs')
        addAnimationByPrefix('bfRunBackLegs','anim','back0',48,true)
        addAnimationByPrefix('bfRunBackLegs','anim-miss','back fail',48,true)
        playAnim('bfRunBackLegs','anim')

        addLuaSprite('bfRunBackLegs',false)
        setObjectOrder('bfRunBackLegs',getObjectOrder('boyfriendGroup')-1)
        allowLegs = true
    end
end
function onEvent(name,v1,v2)
    if name == 'Change Character' then
        detectLegs()
    end
end
function legAnim(anim)
    local legFrame = getProperty('bfRunFrontLegs.animation.curAnim.curFrame')
    playAnim('bfRunFrontLegs',anim)
    setProperty('bfRunFrontLegs.animation.curAnim.curFrame',legFrame)

    legFrame = getProperty('bfRunBackLegs.animation.curAnim.curFrame')
    playAnim('bfRunBackLegs',anim)
    setProperty('bfRunBackLegs.animation.curAnim.curFrame',legFrame)
end
function onUpdatePost()
    if allowLegs then
        setProperty('bfRunFrontLegs.x',getProperty('boyfriendGroup.x') - 40)
        setProperty('bfRunFrontLegs.y',getProperty('boyfriendGroup.y') + 550)

        setProperty('bfRunBackLegs.x',getProperty('boyfriendGroup.x') + 20)
        setProperty('bfRunBackLegs.y',getProperty('boyfriendGroup.y') + 590)
        if stringEndsWith(getProperty('boyfriend.animation.curAnim.name'),'miss') then
            if not onMiss then
                legAnim('anim-miss')
                onMiss = true
            end
        else
            if onMiss then
                legAnim('anim')
                onMiss = false
            end
        end
        setProperty('boyfriend.y',getProperty('boyfriendGroup.y') + 370 + (20*math.abs(math.sin(math.pi*(getProperty('bfRunFrontLegs.animation.curAnim.curFrame')/13.5)))))
        if getProperty('boyfriend.animation.curAnim.name') == 'idle' then
            setProperty('boyfriend.animation.curAnim.curFrame', getProperty('bfRunFrontLegs.animation.curAnim.curFrame'))
            -- debugPrint(getProperty('bftors.animation.frameIndex') + 14, ' ', getProperty('boyfriend.animation.curAnim.name'))
            -- debugPrint(getProperty('bftors.animation.frameIndex') + 8)
        end
    end
end