# Codename compatibility

Mods made for Codename Engine 1.0.1 and 1.1, both on its 1.1 runtime (8f56593a, as 1.1 has no final release yet). See [CODENAME_RUNTIME.md](CODENAME_RUNTIME.md) for how it works.

- **Verified**: seen working, by a `PASS` of `codename/testmod` (1.0.1) or `codename/testmod11` (1.1), or in screenshots of it or of Codename's own songs.
- **Implemented**: Codename's own code for it is compiled in, and no test has used it.
- **Partial**: works except for what is noted.
- **Unsupported**: doesn't work.

## Real mods

The bot played the first 45 seconds or more of every song of seven downloaded Codename mods, unmodified and in a sandbox, next to the copies of them that were converted to Psych. All but two songs ran, and both of those are explained below. On every mod Codename looked as good as the converted copy or better, so the Codename version is the one to use; the converted copy stays installed, turned off, as a fallback. One song (Steamunlocked of Bikini Horrors) has also been compared with Codename Engine itself, to its end. Nobody has played them by hand yet.

| Mod | What is better on Codename | What is still wrong |
|---|---|---|
| Bikini Horrors | health icons, cameras, videos that cover the song in the converted copy | Some songs end in the mod's own menus instead of Freeplay (F10 goes back): Flintstone, Rumbeling, Unheard, Mega Mortal Madness, Corre Corre. Cucarachabob goes straight back to Freeplay. No Phone Zone has a key to press, which the bot doesn't. `PlayScripts.hx:74` (`setFormat`) and Infinete ES mix (`rand`) log errors |
| Gorefield | health icons, cameras, the colour of shaders | |
| Dustin | whole backgrounds and dialogue that the converted copy lacks | songs with `{"events":null}` and the close-up of Bonetravaganza log errors |
| DELTATUNE | its own screens | pausing and leaving opens the mod's TV menu (F10 goes back); `onFocusLostFramerate` is logged |
| TENNATUNES | its own screens | `DR_UI_ES.hx:173` logs an error. One crash in an older build, never again |
| MCM | stages and scripts | Surrogate logs an error (`shadowOffset`) |
| Tricky erect mix | stages and scripts | `catbotEnabled` is logged |

The errors that are logged are of the mods' own scripts; they don't stop the song.

## Mods and switching

| Feature | State | Notes |
|---|---|---|
| Detection | Verified | 7 downloaded Codename mods and the 54 mods of the main game, all right |
| Changing the engine by hand | Implemented | C in the Mods menu. The mods menu shows it, the key itself is untested |
| Starting from the Mods menu and Freeplay | Verified | |
| Going back: F10, the mod switch menu, the end of a song | Verified | also when the mod's `preStateSwitch` asks for a menu of its own instead |
| A song straight from Freeplay | Verified | the mod's global scripts start first, as when it is opened from the Mods menu; a menu they ask for is skipped |
| Repeated switching | Verified | 16 launches in a row of mods for 1.0.1 and 1.1 in one run: 240 fps, memory levels off |
| Psych after Codename | Verified | all 26 base songs, Lua, HScript, a shader, a converted Codename mod. Memory is that of a run without Codename |
| Installing without changes | Verified | the installed files are identical |
| Broken mods | Verified | bad scripts, XML and JSON, missing images and charts: logged, or back to Psych with a message. A song without its music is logged and doesn't start, as in Codename 1.1; F10 leaves it |
| Mod's `addons` folder | Implemented | |
| Mods in a `.zip` | Unsupported | extract them; the Mods menu lists folders |
| Mods for Codename 1.1 | Verified | `codename/testmod11`: `MOD_API_VERSION` 3, packages, classes that extend flixel's, `FunkinShader`, ImGui, 3D |

## Gameplay

| Feature | State | Notes |
|---|---|---|
| Codename charts, `meta.json`, `events.json` | Verified | |
| Older FNF and Psych charts in a Codename mod | Implemented | |
| Characters (XML, scripts), icons | Verified | Sparrow sheets and Animate atlases |
| Stages (XML, scripts, `high-memory`, `solid`) | Verified | |
| Notes, holds, several strumlines, pixel notes | Verified | |
| Keys, score, rating, misses | Verified | the bound keys, pressed by the bot |
| Timing against the music | Implemented | Codename's own, with the delay of the audio device compensated for |
| Events: camera, scroll speed, HScript call, custom | Verified | those the test mod has; the others are Implemented |
| Note types | Verified | |
| Pause, game over, countdown | Verified | |
| Story mode | Verified | starting one; not a whole week |
| Cutscenes, dialogue | Implemented | |
| Videos | Verified | in both engines |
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
| `[StateRedirects]` of `modpack.ini` | Implemented | |
| Own substates | Implemented | |
| Own transitions, options, controls | Implemented | |
| Tweens, timers, saves, flags | Verified | |
| Shaders on sprites and the whole game | Verified | on cameras: Implemented |
| Translations | Implemented | |
| flixel 6: `FlxContainer`, `FlxInputText`... | Implemented | it is Codename's own flixel now |
| Modcharts (`modchart.Manager`) | Verified | FunkinModchart 1.2.5, newer than 1.0.1's. Modifiers that a mod's script makes: Implemented. Psych's HScript can use it too |
| 3D: foxlite | Verified | 1.1's |
| **3D: away3d** | **Unsupported** | 1.0.1's. Codename itself has left it for foxlite, which it isn't compatible with |
| **`.ndll` extensions** | **Unsupported** | on purpose: they are programs that came with a download |
| Lua | Unsupported | Codename doesn't have it either |

## Menus, system

| Feature | State | Notes |
|---|---|---|
| Title, main, story and freeplay menus, mod switcher | Verified | |
| `postGameStart` of global scripts | Verified | from the Mods menu and from Freeplay |
| Options, credits | Implemented | the credits need GitHub's API, which is left out |
| Settings from Psych | Verified | downscroll and keys, by playing. Codename's options aren't copied back |
| Editors, console | Implemented | off, until "developer mode" is turned on in the options of the mod's menu, and off again the next time |
| Base game songs and videos | Unsupported | not included; a mod that counts on finding them fails at that |
| Mod's Discord status | Unsupported | on purpose: a mod's script could show anything on the player's profile. Psych's shows the mod's name |
| Updater | Unsupported | on purpose |
| Streamed audio, GPU-only bitmaps | Implemented | on, as in Codename 1.1 |
| Linux, macOS | Unsupported | untested, so not compiled in |
