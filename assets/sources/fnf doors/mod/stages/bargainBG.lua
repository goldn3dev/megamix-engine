-- Made by FNF Mega Pack: this mod's own stage is inside its exe, so this one just shows its background art
local layers = {{'bargainBG/JeffShopBG', false}, {'bargainBG/lights', false}}
function onCreate()
	local zoom = getProperty('defaultCamZoom')
	-- What the camera shows while on each character
	local dadX, dadY = getMidpointX('dad') + 150 + getProperty('dad.cameraPosition[0]') + getProperty('opponentCameraOffset[0]'), getMidpointY('dad') - 100 + getProperty('dad.cameraPosition[1]') + getProperty('opponentCameraOffset[1]')
	local bfX, bfY = getMidpointX('boyfriend') - 100 - getProperty('boyfriend.cameraPosition[0]') + getProperty('boyfriendCameraOffset[0]'), getMidpointY('boyfriend') - 100 + getProperty('boyfriend.cameraPosition[1]') + getProperty('boyfriendCameraOffset[1]')
	local middle = (dadX + bfX) / 2
	local feet = getProperty('boyfriend.y') + getProperty('boyfriend.height')
	local width, height, ground = 2702, 1627, 0.9
	local top, bottom = math.min(dadY, bfY) - 370 / zoom, math.max(dadY, bfY) + 370 / zoom
	local scale = math.max((1280 / zoom + math.abs(bfX - dadX)) * 1.1 / width, (bottom - top) * 1.05 / height)
	local big = scale * 1.5
	scale = math.max(scale, math.min(big, (feet - top) / (height * ground)), math.min(big, (bottom - feet) / (height * (1 - ground))))
	-- Covering the view comes before standing on the ground
	local y = feet - height * scale * ground
	y = math.max(math.min(y, top), bottom - height * scale)
	for i, layer in ipairs(layers) do
		local tag = 'megaStage' .. i
		makeLuaSprite(tag, layer[1], middle - width * scale / 2, y)
		scaleObject(tag, scale, scale)
		addLuaSprite(tag, layer[2])
	end
end
