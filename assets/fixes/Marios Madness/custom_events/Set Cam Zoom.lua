function onEvent(name,value1,value2)
    if songName == 'Missingno' then
        theease = 'expoIn'
    elseif songName == 'Shitno' then
        theease = 'quadInOut'
    else
        theease = 'sineInOut'
    end
    if name == "Set Cam Zoom" then
        -- MegaMix: as in the original game, value 2 says whose zoom this is (bf, gf, dad) or, empty, everyone's
        local targets = {bf = 'boyfriend', boyfriend = 'boyfriend', gf = 'gf', girlfriend = 'gf', dad = 'dad', opponent = 'dad'}
        local zoom = tonumber(value1)
        if tonumber(value2) ~= nil then
            doTweenZoom('camz','camGame',zoom,tonumber(value2),theease)
            setZoom(zoom)
        elseif curStage == 'luigiout' then -- the original doesn't zoom by singer here
            setProperty("defaultCamZoom",zoom)
        elseif targets[value2] ~= nil then
            setZoom(zoom,targets[value2])
        elseif zoom ~= nil then
            setZoom(zoom)
            setProperty("defaultCamZoom",zoom)
        end
    end

end

function setZoom(zoom,target) -- MegaMix: the songs call this, the camera script knows who is singing
    callScript('scripts/cameraMoviment','setZoom',{zoom,target})
end

function onTweenCompleted(name)

if name == 'camz' then


      	 setProperty("defaultCamZoom",getProperty('camGame.zoom')) 

end


end