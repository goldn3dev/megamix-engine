local whoisbf = 'boyfriend'
local isON = false
-- check which character is mx which will allow mx to work as bf for some fucking reason
function detectLegs()
    if getProperty('boyfriend.curCharacter') == 'bf_demiseUG' then
        whoisbf = 'boyfriend'
    elseif getProperty('dad.curCharacter') == 'bf_demiseUG' then
        whoisbf = 'dad'
    else
        isON = false
        whoisbf = ''
        removeLegs()
        return
    end
    createLegs()
end
function removeLegs()
    removeLuaSprite('bfrightarmUG',true)
    removeLuaSprite('bflegsUG',true)
    isON = false
end
function createLegs()
    makeAnimatedLuaSprite('bfrightarmUG', 'characters/Demise_BF_Assets_Underground', 0, 0)
    addAnimationByPrefix('bfrightarmUG', 'exist2', 'BF Right Arm', 40, true)
    addLuaSprite('bfrightarmUG', false)

	setProperty('bfrightarmUG.offset.x', -13)
    setProperty('bfrightarmUG.offset.y', -155)

    makeAnimatedLuaSprite('bflegsUG','characters/Demise_BF_Assets_Underground', 0, 0)
    addAnimationByPrefix('bflegsUG', 'exist', 'Bottom', 40, true)

	setProperty('bflegsUG.offset.x', 33)
    setProperty('bflegsUG.offset.y', -236)
    addLuaSprite('bflegsUG', false)


    setProperty('bfrightarmUG.visible', isON)
    setProperty('bflegsUG.visible', isON)

    setObjectOrder('bfrightarmUG', getObjectOrder(whoisbf..'Group')-1)
    setObjectOrder('bflegsUG',getObjectOrder(whoisbf..'Group')-1)

    isON = true
end
function onCreatePost()
    detectLegs()
end

function onUpdate()
    if isON then
        setProperty('bflegsUG.color', getProperty(whoisbf..'.color'))
        setProperty('bfrightarmUG.color', getProperty(whoisbf..'.color'))

        setProperty('bflegsUG.x', getProperty(whoisbf .. '.x'))
        setProperty('bflegsUG.y', getProperty(whoisbf .. '.y'))

        setProperty('bfrightarmUG.x', getProperty(whoisbf .. '.x'))
        setProperty('bfrightarmUG.y', getProperty(whoisbf .. '.y'))

        setProperty('bflegsUG.visible',getProperty(whoisbf..'.visible'))
        setProperty('bflegsUG.alpha',getProperty(whoisbf..'.alpha'))
        if getProperty(whoisbf .. '.animation.curAnim.name') ~= 'idle' then
            setProperty('bfrightarmUG.visible', false)
            if getProperty('bflegsUG.animation.frameIndex') == 31 then
                setProperty(whoisbf .. '.y', getProperty('boyfriendGroup.y') + 270)
            end
            if getProperty('bflegsUG.animation.frameIndex') == 33 then
                setProperty(whoisbf .. '.y', getProperty('boyfriendGroup.y') + 270 + (7.35 / 2))
            end
            if getProperty('bflegsUG.animation.frameIndex') == 35 then
                setProperty(whoisbf .. '.y', getProperty('boyfriendGroup.y') + 270 + (14.7 / 2))
            end
            if getProperty('bflegsUG.animation.frameIndex') == 37 then
                setProperty(whoisbf .. '.y', getProperty('boyfriendGroup.y') + 270 + (2.25 / 2))
            end
            if getProperty('bflegsUG.animation.frameIndex') == 39 then
                setProperty(whoisbf .. '.y', getProperty('boyfriendGroup.y') + 270 + (5.05 / 2))
            end
            if getProperty('bflegsUG.animation.frameIndex') == 41 then
                setProperty(whoisbf .. '.y', getProperty('boyfriendGroup.y') + 270 + (9.2 / 2))
            end
            if getProperty('bflegsUG.animation.frameIndex') == 43 then
                setProperty(whoisbf .. '.y', getProperty('boyfriendGroup.y') + 270 + (12.6 / 2))
            end
            if getProperty('bflegsUG.animation.frameIndex') == 45 then
                setProperty(whoisbf .. '.y', getProperty('boyfriendGroup.y') + 270 + (3.15 / 2))
            end
        else
            setProperty(whoisbf .. '.animation.frameIndex', getProperty('bflegsUG.animation.frameIndex') - 16)
            setProperty('bfrightarmUG.visible', getProperty(whoisbf..'.visible'))
            setProperty(whoisbf .. '.angle',0)
            --setProperty(whoisbf .. '.y', getProperty('boyfriendGroup.y') + 230)
        end
    end

    -- 210.95 fla y values of torso
    -- 218.3 
    -- 225.65
    -- 213.2
    -- 216
    -- 220.15
    -- 223.55
    -- 214.1

    -- 0 after subtracting 210.95 from all values
    -- 7.35 
    -- 14.7
    -- 2.25
    -- 5.05
    -- 9.2
    -- 12.6
    -- 3.15
end

function onEvent(name, value1, value2)
    if name == 'Change Character' then
        detectLegs()
    end
end