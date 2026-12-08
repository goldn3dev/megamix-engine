local Path='stage/Mountain/'
local AmountSnow=100
local IntensitySnow=0.2
function onCreate()
	setProperty('skipCountdown',true)
    addCharacterToList('Red_Dead', 'dad')
    
	addLuaScript('scripts/Stuff/PlayStuff.lua')
	addLuaScript('scripts/Mechanics/Thermometer.lua')
	setGlobalFromScript('scripts/Stuff/CameraMove','cameraCentred',true)
	setGlobalFromScript('scripts/Stuff/CameraMove','FirstPerson',true)
	callScript('scripts/Stuff/PlayStuff','FlipHealthBar')

	makeLuaSprite('Back',Path..'bg', -800, -300)
	setScrollFactor('Back',0.6, 0.6)

	makeLuaSprite('Charizard',Path..'Charizard', -50, -50)
	scaleObject('Charizard', 0.5, 0.5)
	setScrollFactor('Charizard',0.7, 0.7)

	makeLuaSprite('Blastoise',Path..'Blastoise', -400, 100)
	scaleObject('Blastoise', 0.4, 0.4)
	setScrollFactor('Blastoise',0.8, 0.8)

	makeLuaSprite('Pokemon',Path..'pokemons', 300, 200)
	scaleObject('Pokemon', 0.25, 0.25)
	setScrollFactor('Back',0.9, 0.9)

	makeLuaSprite('Fog',Path..'fog', 0, 0)
	setObjectCamera('Fog', 'other')
	setGraphicSize('Fog', screenWidth, screenHeight)
	

	addLuaSprite('Back', false)
	addLuaSprite('Charizard', false)
	addLuaSprite('Blastoise', false)
	addLuaSprite('Pokemon', false)

	addLuaSprite('Fog', true)
	
	
    makeLuaSprite("ShaderCont",nil,AmountSnow,IntensitySnow)
	if shadersEnabled then
		runHaxeCode([[
			var shaderName = "snowfall";
			
			game.initLuaShader(shaderName);
			
			var shader0 = game.createRuntimeShader(shaderName);
			//game.camGame.setFilters([new ShaderFilter(shader0)]);
			game.camHUD.setFilters([new ShaderFilter(shader0)]);
			game.getLuaObject("ShaderCont").shader = shader0;
			
			var divisor=1;
			if(ClientPrefs.lowQuality){
				divisor=6;
			}
			shader0.setFloat('intensity', 0.2);
			shader0.setInt('amount', 100/divisor);
			shader0.setFloat('time', 1);
		]])
	end
end
function onCreatePost()
    if not middlescroll then
        for i=0,7 do
			local formulaPart=(160 * 0.7) *(i%4)+50+42
            setPropertyFromGroup('strumLineNotes',i,'x',formulaPart+((screenWidth / 2) * 1))
            if i>3 then
                setPropertyFromGroup('strumLineNotes',i,'x',formulaPart+((screenWidth / 2) * 0))
            end
        end
    else
        for i=0,3 do
            setPropertyFromGroup('strumLineNotes',i,'alpha',0.35)
        end
    end
end
function onUpdate(elapsed)
    if luaSpriteExists("ShaderCont") then
		setShaderFloat('ShaderCont','time',getSongPosition() / (stepCrochet * 8))
		IntensitySnow=getProperty('ShaderCont.y')
        AmountSnow=toInt(getProperty('ShaderCont.x'))
        setShaderFloat('ShaderCont','intensity',IntensitySnow)
        local divisor=1
        if lowQuality then divisor=6 end
        setShaderInt('ShaderCont','amount',AmountSnow/divisor)
	end
end
function onEvent(tag,v1,v2)
    if tag =='SnowFall_amount' then
		if v2=='' then
			setProperty('ShaderCont.x',tonumber(v1))
		else
			doTweenX('Amount','ShaderCont',tonumber(v1),(tonumber(v2)*stepCrochet)/1000,'linear')
		end
	end
	if tag =='SnowFall_intensity' then
		if v2=='' then
			setProperty('ShaderCont.y',tonumber(v1))
		else
			doTweenY('Intensity','ShaderCont',tonumber(v1),(tonumber(v2)*stepCrochet)/1000,'linear')
		end
	end
end
local WasTrigger=false
function onGameOver()
    setGlobalFromScript('scripts/Stuff/CameraMove','cameraCentred',false)
    if not WasTrigger then
        WasTrigger=true
        if not isRunning('scripts/Stuff/CameraMove') then
            addLuaScript('scripts/Stuff/CameraMove')
        end
        
        setGlobalFromScript('scripts/Stuff/CameraMove','ForceCamPos',true)
        setGlobalFromScript('scripts/Stuff/CameraMove','ManualPos',{50,550})
        
        setProperty('camHUD.visible',false)
        openCustomSubstate('FrostbiteGameOver',false)
    end
    return Function_Stop
end
local IsGameOver=false
function onCustomSubstateCreate(name)
    if name=='FrostbiteGameOver' and not IsGameOver then
        IsGameOver=true
        doTweenAlpha('FGm','Freakachu',0,1,'QuadInout')
        local BackSprites={'Back','Charizard','Blastoise','Pokemon'}
        for i=1,#BackSprites do
            doTweenColor("Back"..i,BackSprites[i],'313131',2,'QuadInout')
        end
        MakeVideoSprite("FrostbiteGameOverVideo",getProperty('boyfriend.x')-500,getProperty('boyfriend.y')-50,'frostbite')
        playSound('MtSilverStart',1,'StartGameOver')
    end
end
function onPause()
    if IsGameOver then
        return Function_Stop
    end
end
local EndGame=false
local RedTween=true
function onCustomSubstateUpdate(name, elapsed)
    if name=='FrostbiteGameOver' then
        setProperty('paused',true)
        setProperty('persistentUpdate',true)
        runHaxeCode([[
            FlxG.sound.music.volume=0;
            game.vocals.volume=0;
            FlxG.sound.music.pause();
            PlayState.instance.vocals.pause();
            game.KillNotes();
        ]])
        if keyJustPressed('accept') and not EndGame then
            pauseSound('StartGameOver')
            playSound('MtSilverEnd',1,'EndGameOver')
            EndGame=true
        end
        if keyJustPressed('back') then
            callScript('scripts/Stuff/PlayStuff','toMenu')
        end
        if EndGame then
            stopSound('LoopGameOver')
        end
        if getSoundTime('StartGameOver')>=2500 and RedTween then
            RedTween=false
            doTweenColor("FogGM",'Fog','0x6CFC0000',2.75,'expoIn')
            if getProperty('Fog.alpha')<0.5 then
                doTweenAlpha("FogGMAlpha",'Fog',0.5,1.25,'expoIn')
            end
        end
        --setProperty('defaultCamZoom',lerp(0.9,getProperty('camGame.zoom'),0.95))
        --setProperty('camGame.zoom',getProperty('defaultCamZoom'))
        if runHaxeCode("return getVar(\"FrostbiteGameOverVideo\")!=null") then
            --setProperty('FrostbiteGameOverVideo.alpha',1)
            scaleObject('FrostbiteGameOverVideo',0.6,0.6)
        end
    end
end

function onSoundFinished(tag)
    if tag=='EndGameOver' then
        restartSong()
    end
    if tag=='LoopGameOver' and EndGame then
        playSound('MtSilverLoop',1,'LoopGameOver')
    end
    if tag=='StartGameOver' then
        playSound('MtSilverLoop',1,'LoopGameOver')
    end
end
function MakeVideoSprite(tag,x,y,VideoName)
    addHaxeLibrary('MP4Handler','vlc')
    runHaxeCode([[
        var filepath:String = Paths.video("]]..VideoName..[[");
        var Video:MP4Handler = new MP4Handler();
        Video.playVideo(filepath);
        Video.alpha=0;
        
        setVar("]]..tag..[["+"Video",Video);
        Video.readyCallback = function()
        {
            Video.volume=0;
            var VideoSprite:FlxSprite= new FlxSprite(]]..x..[[,]]..y..[[).loadGraphic(Video.bitmapData);
            game.insert(game.members.indexOf(game.boyfriendGroup)+1,VideoSprite);
            setVar("]]..tag..[[",VideoSprite);
        }
        Video.finishCallback = function()
        {
            game.callOnLuas("onFinishedSpriteVideo",["]]..tag..[[","]]..VideoName..[["]);
            return;
        }
    ]])
end
function toInt(float)
    if float<=math.floor(float)+0.5 then return math.floor(float)
	else return math.ceil(float) end
end
function lerp(Min,Max,Ratio)
    return Min + Ratio * (Max - Min)
end