// Added by MegaMix Engine: the pause menu and credits read what the mod's warning screen (data/states/BHWarningState.hx) loads, and songs can start without it
import funkin.backend.assets.ModsFolder;
import PackManager;
import SongJsonMerger;

var modPath = ModsFolder.modsPath + ModsFolder.currentModFolder;
PackManager.loadPacks(modPath + "/packs");
FlxG.save.data.loadedTcards = SongJsonMerger.load(modPath, FlxG.save.data.packList, "data/config/tcards.json");
FlxG.save.data.loadedSongDescs = SongJsonMerger.load(modPath, FlxG.save.data.packList, "data/config/pauseDesc.json");
