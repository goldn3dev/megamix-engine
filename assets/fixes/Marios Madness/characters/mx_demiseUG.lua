local whoismx = '';
local isON = false;

-- check which character is mx which will allow mx to work as bf for some fucking reason
function detectLegs()
    if getProperty('dad.curCharacter') == 'mx_demiseUG' then
        -- debugPrint(whoismx .. ' is mx');
        whoismx = 'dad';
    elseif getProperty('boyfriend.curCharacter') == 'mx_demiseUG' then
        -- debugPrint('bf is mx, why tf is bf mx whats wrong with u lol');
        whoismx = 'boyfriend';
    else
        removeLegs()
        return
    end
    createLegs()
end
function createLegs()
    makeAnimatedLuaSprite('mxlegsUG','characters/MX_Demise_Assets_Underground', 0, 0);
    addAnimationByPrefix('mxlegsUG', 'exist', 'MX Running Legs', 35, true);
    --legs behind mx, gf behind legs
	-- setObjectOrder(whoismx .. 'Group', getObjectOrder(whoismx .. 'Group') + 13);
    -- setObjectOrder('mxlegsUG', getObjectOrder(whoismx .. 'Group') - 1);
    
	setProperty('mxlegsUG.x', getProperty(whoismx .. '.x'));
    setProperty('mxlegsUG.y', getProperty(whoismx .. '.y'));
	setProperty('mxlegsUG.offset.x', -3);
    setProperty('mxlegsUG.offset.y', -461);

	makeAnimatedLuaSprite('mxrightarmUG', 'characters/MX_Demise_Assets_Underground', 0, 0);
    addAnimationByPrefix('mxrightarmUG', 'exist2', 'MX Running Right Arm', 35, true);
    -- setObjectOrder('mxrightarmUG', getObjectOrder('mxlegsUG') - 1);
    addLuaSprite('mxrightarmUG', false);
    addLuaSprite('mxlegsUG', false);

	setProperty('mxrightarmUG.x', getProperty(whoismx .. '.x'));
    setProperty('mxrightarmUG.y', getProperty(whoismx .. '.y'));
	setProperty('mxrightarmUG.offset.x', 57);
    setProperty('mxrightarmUG.offset.y', -321);
	
	setProperty(whoismx .. '.origin.x', 833);
	setProperty(whoismx .. '.origin.y', 1003);

    isON = true
end
function removeLegs()
    removeLuaSprite('mxlegsUG',true)
    removeLuaSprite('mxrightarmUG',true)
    isON = false
end
function onCreatePost()
    detectLegs()
end

function onUpdatePost()

	-- live animation shit
    -- body is moved and rotated based on what animation frame the legs are on
    -- this happens every frame
    -- i used black magic to get these numbers
    -- no trial and error here.
    if isON then

        setProperty('mxlegsUG.color', getProperty(whoismx .. '.color'));
        setProperty('mxrightarmUG.color', getProperty(whoismx .. '.color'));

        setProperty('mxlegsUG.x', getProperty(whoismx .. '.x'));
        setProperty('mxlegsUG.y', getProperty(whoismx .. '.y'));

        setProperty('mxrightarmUG.x', getProperty(whoismx .. '.x'));
        setProperty('mxrightarmUG.y', getProperty(whoismx .. '.y'));

        setProperty('mxrightarmUG.visible',getProperty(whoismx..'.visible'))
        --setProperty('mxrightarmUG.alpha',getProperty(whoismx..'.alpha'))

        if getProperty(whoismx .. '.animation.curAnim.name') ~= 'idle' then
            setProperty('mxrightarmUG.visible', false);
            if getProperty('mxlegsUG.animation.frameIndex') == 0 then
                setProperty(whoismx .. '.angle', 0);
                setProperty(whoismx .. '.x', getProperty('dadGroup.x') - 930);
                setProperty(whoismx .. '.y', getProperty('dadGroup.y') - 870);
            end
            if getProperty('mxlegsUG.animation.frameIndex') == 2 then
                setProperty(whoismx .. '.angle', -2.7);
                setProperty(whoismx .. '.x', getProperty('dadGroup.x') - 930 - 13.4);
                setProperty(whoismx .. '.y', getProperty('dadGroup.y') - 870 - 72.75);
            end
            if getProperty('mxlegsUG.animation.frameIndex') == 4 then
                setProperty(whoismx .. '.angle', -3.7);
                setProperty(whoismx .. '.x', getProperty('dadGroup.x') - 930 - 18.05);
                setProperty(whoismx .. '.y', getProperty('dadGroup.y') - 870 - 94.8);
            end
            if getProperty('mxlegsUG.animation.frameIndex') == 6 then
                setProperty(whoismx .. '.angle', -2.2);
                setProperty(whoismx .. '.x', getProperty('dadGroup.x') - 930 - 10.8);
                setProperty(whoismx .. '.y', getProperty('dadGroup.y') - 870 - 26.5);
            end
            if getProperty('mxlegsUG.animation.frameIndex') == 8 then
                setProperty(whoismx .. '.angle', 0);
                setProperty(whoismx .. '.x', getProperty('dadGroup.x') - 930);
                setProperty(whoismx .. '.y', getProperty('dadGroup.y') - 870);
            end
            if getProperty('mxlegsUG.animation.frameIndex') == 10 then
                setProperty(whoismx .. '.angle', -2.7);
                setProperty(whoismx .. '.x', getProperty('dadGroup.x') - 930 - 13.4);
                setProperty(whoismx .. '.y', getProperty('dadGroup.y') - 870 - 72.75);
            end
            if getProperty('mxlegsUG.animation.frameIndex') == 12 then
                setProperty(whoismx .. '.angle', -3.7);
                setProperty(whoismx .. '.x', getProperty('dadGroup.x') - 930 - 18.05);
                setProperty(whoismx .. '.y', getProperty('dadGroup.y') - 870 - 94.8);
            end
            if getProperty('mxlegsUG.animation.frameIndex') == 14 then
                setProperty(whoismx .. '.angle', -2.2);
                setProperty(whoismx .. '.x', getProperty('dadGroup.x') - 930 - 10.8);
                setProperty(whoismx .. '.y', getProperty('dadGroup.y') - 870 - 26.5);
            end
        else
            setProperty(whoismx .. '.animation.frameIndex', getProperty('mxlegsUG.animation.frameIndex') + 32)
            setProperty('mxrightarmUG.visible', getProperty(whoismx..'.visible'));
            --setProperty('mxrightarmUG.alpha', getProperty(whoismx..'.alpha'));

            setProperty(whoismx .. '.angle', 0);
            setProperty(whoismx .. '.x', getProperty('dadGroup.x') - 930);
            setProperty(whoismx .. '.y', getProperty('dadGroup.y') - 870);
        end
    end
end

function onEvent(name, value1, value2)
    if name == 'Change Character' then
        detectLegs()
    end
end