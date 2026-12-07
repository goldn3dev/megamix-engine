-- Camera zooms of converted base game charts: value 1 is the zoom ("x1.2" multiplies the stage's own), value 2 the seconds it takes
local stageZoom = 1

function onCreatePost()
	stageZoom = getProperty('defaultCamZoom')
end

function onEvent(name, value1, value2)
	if name ~= 'Mega Pack Zoom' then return end

	local zoom = tonumber(value1)
	if value1:sub(1, 1) == 'x' then zoom = stageZoom * tonumber(value1:sub(2)) end
	local time = tonumber(value2) or 0

	setProperty('defaultCamZoom', zoom)
	if time > 0 then
		doTweenZoom('megaPackZoom', 'camGame', zoom, time, 'sineInOut')
	else
		setProperty('camGame.zoom', zoom)
	end
end
