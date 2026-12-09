function onCreate()
    if checkFileExists('modcharts/'..songName..'.lua') then addLuaScript('modcharts/'..songName) end
end
