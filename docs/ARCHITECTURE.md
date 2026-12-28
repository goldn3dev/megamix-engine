# Architecture

MegaMix Engine is Psych Engine 1.0.4 with Codename Engine 1.1 compiled into the same program. Psych is the host: menus, settings, saves and multiplayer are its own or built on it.

| Folder | |
|---|---|
| `source` | Psych Engine and what MegaMix adds to it. `git diff 5c67ced4 -- source` is everything that differs from Psych |
| `codename` | Codename Engine and its test mods; [README](../codename/README.md) |
| `setup` | the libraries, at fixed commits, and the patches put on them |
| `assets/fixes` | files that replace a downloaded mod's, by mod folder. `assets/fixes/manifest.json` has their hashes |
| `assets/sources` | where each mod is downloaded from, and how its files become the mod folder |
| `updater` | packing a release, and the downloader's list of mods with their covers |
| `tools` | tests that don't need a mod or the internet |

## Two engines

`CodenameRuntime` switches between them, and `ModRuntime` tells which one a mod is for: [CODENAME_RUNTIME.md](CODENAME_RUNTIME.md).

## Old Psych mods, and mods of other engines

They run in Psych's own `PlayState`, with what they expect added around it.

| | |
|---|---|
| `psychlua/FunkinLua`, `HScript`, `LuaUtils` | Psych's scripting, with the names and argument orders of 0.4 to 0.7 that 1.0 dropped |
| `psychlua/ModCompat` | functions that a mod's own engine had built in and that more than one mod uses, NightmareVision's scripts, and note modifiers |
| `psychlua/HypnoCompat`, `SonicCompat` | the same for one mod each: Hypno's Lullaby, and Vs Sonic.exe. They only run for those folders |
| `backend/ModConverter` | charts, characters and stages of other engines, rewritten as Psych's when the mod is installed |
| `psychlua/CodenameScripts` | scripts of Codename mods that were converted before the runtime existed. New ones play in Codename itself |

A song may change the player's settings (`ClientPrefs.data`) and the window. `ClientPrefs.keepForSong` and `PlayState.scriptSets` remember them, and leaving the song puts them back.

A problem in one mod belongs in `assets/fixes`. Code is for what the engine gets wrong, or what several mods need.

## Mods and updates

`ModDownloaderState` shows the list, `MegaUpdater` downloads, `ModInstaller` turns a folder or archive into folders in `mods`, and `MegaUpdater` puts `assets/fixes` over them. The installer works on another thread and touches nothing of Flixel's. The game updates itself from the newest GitHub release (`MegaUpdater`).

## Multiplayer

| | |
|---|---|
| `LanProto` | messages, and the rules of a match. No game code, so it's tested on its own |
| `LanUdp` | a reliable stream over UDP, for tunnels such as playit.gg's |
| `Lan` | the lobby, the connections, and keeping the songs in step |
| `LanFiles` | sends a mod's changed files to the others for a match, and puts theirs back after |
| `LanRecord`, `MegaAchievements` | results |
| `BotPlayer` | a second copy of the game that plays the other side |

Every game plays its own notes and sends what it hit. The host's clock counts.

## Saves

`SaveFile` keeps every save as a section of `ShadowMario/MegaMixEngine/save.json`. It writes to a second file and renames it, so a crash leaves the old one whole. What must be read while a Codename mod runs goes through `Achievements.saveSlot`, because `FlxG.save` is the mod's then.
