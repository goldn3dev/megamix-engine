# Codename compatibility

Against Codename Engine 1.0.1. See [CODENAME_RUNTIME.md](CODENAME_RUNTIME.md) for how it works.

- **Verified**: seen working, by a `PASS` of `codename/testmod`, or in screenshots of it or of Codename's own songs.
- **Implemented**: Codename's own code for it is compiled in, and no test has used it.
- **Partial**: works except for what is noted.
- **Unsupported**: doesn't work.

**No downloaded Codename mod has been played with it yet**, only the test mod and six songs of Codename's own repository. For seven downloaded ones, detection was checked, and what their 761 scripts import was compared with what is there, without running them. And it has not been compared side by side with Codename Engine itself.

## Mods and switching

| Feature | State | Notes |
|---|---|---|
| Detection | Verified | 7 downloaded Codename mods and the 54 mods of the main game, all right |
| Changing the engine by hand | Implemented | C in the Mods menu. The mods menu shows it, the key itself is untested |
| Starting from the Mods menu and Freeplay | Verified | |
| Going back: F10, the mod switch menu, the end of a song | Verified | |
| Repeated switching | Verified | 24 launches in a row in one run: memory stays level, 240 fps |
| Psych after Codename | Verified | all 26 base songs, Lua, HScript, a shader, a converted Codename mod. Memory is that of a run without Codename |
| Installing without changes | Verified | the installed files are identical |
| Broken mods | Verified | bad scripts, XML and JSON, missing images, charts and songs: logged, or back to Psych with a message |
| Mod's `addons` folder | Implemented | |
| Mods in a `.zip` | Unsupported | extract them; the Mods menu lists folders |
| Mods for Codename 1.1 or newer | Partial | those that use something newer than 1.0.1 fail at that |

## Gameplay

| Feature | State | Notes |
|---|---|---|
| Codename charts, `meta.json`, `events.json` | Verified | |
| Older FNF and Psych charts in a Codename mod | Implemented | |
| Characters (XML, scripts), icons | Verified | Sparrow sheets; Animate atlases are only Implemented |
| Stages (XML, scripts, `high-memory`, `solid`) | Verified | |
| Notes, holds, several strumlines, pixel notes | Verified | |
| Keys, score, rating, misses | Verified | the bound keys, pressed by the bot |
| Timing against the music | Partial | Codename's own code, on Psych's flixel sound. Notes hit at their time rate "sick"; the delay of the audio device is not compensated for |
| Events: camera, scroll speed, HScript call, custom | Verified | those the test mod has; the others are Implemented |
| Note types | Verified | |
| Pause, game over, countdown | Verified | |
| Story mode | Verified | starting one; not a whole week |
| Cutscenes, dialogue | Implemented | |
| Videos | Implemented | on hxvlc 2.0.1, Codename has 1.9.3 |
| Opponent and co-op modes | Implemented | |
| Saved scores | Implemented | in Codename's save, and not shown in Psych's Freeplay |

## Scripts

| Feature | State | Notes |
|---|---|---|
| Callbacks of songs, characters, stages, events, note types, states | Verified | 30 of them |
| `data/global.hx`, static and public variables | Verified | |
| Imports, `importScript`, classes of the mod's own | Verified | |
| Cancelling events | Implemented | |
| Own states, replaced menus | Verified | by `FlxG.game._requestedState` in a global script |
| `[StateRedirects]` of `modpack.ini` | Partial | not for states that are switched to by a function instead of an object |
| Own substates | Implemented | |
| Own transitions, options, controls | Implemented | |
| Tweens, timers, saves, flags | Verified | |
| Shaders on sprites and the whole game | Verified | on cameras: Implemented |
| Translations | Implemented | |
| Newer flixel (6) things: `FlxContainer`, `FlxInputText`, sound effects... | Unsupported | 1.0.1 itself has some of them in its newer forks; importing one is an error in the log |
| **Modcharts** (`ModchartManager`) | **Unsupported** | FunkinModchart is left out. Modcharts that move strums by script work |
| **3D** (away3d) | **Unsupported** | |
| **`.ndll` extensions** | **Unsupported** | |
| Lua | Unsupported | Codename doesn't have it either |

## Menus, system

| Feature | State | Notes |
|---|---|---|
| Title, main, story and freeplay menus, mod switcher | Verified | |
| Options, credits | Implemented | the credits need GitHub's API, which is left out |
| Settings from Psych | Verified | downscroll and keys, by playing. Codename's options aren't copied back |
| Editors, console | Partial | compiled in, off (`Options.devMode`). Some of their looks need Codename's forks |
| Base game songs and videos | Unsupported | not included; a mod that counts on finding them fails at that |
| Mod's Discord status | Unsupported | Psych's shows the mod's name |
| Updater | Unsupported | on purpose |
| Streamed audio, GPU-only bitmaps | Unsupported | more memory than Codename would use |
| Linux, macOS | Unsupported | untested, so not compiled in |
