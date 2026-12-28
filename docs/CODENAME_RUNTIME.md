# Codename runtime

MegaMix Engine plays Codename Engine mods as they are, next to Psych's. Codename Engine **1.1** (8f56593a) is compiled into the same program, and the two engines take turns. It plays mods made for 1.0.1 too.
What works and what doesn't is in [CODENAME_COMPATIBILITY.md](CODENAME_COMPATIBILITY.md); the rest of the game is in [ARCHITECTURE.md](ARCHITECTURE.md).

## Playing a Codename mod

1. Put the mod's folder in `mods`, or drop it (or the whole game it came with) on the window.
2. **Mods menu**: pick it, then PLAY or ENTER. It starts at its own title screen, with its own menus.
   **Freeplay**: its songs are listed with all the others, and come back to Freeplay when they end.
3. **F10** goes back to Psych from anywhere. So does TAB in Codename's main menu, "Back to Psych Engine".

If the engine was guessed wrong, **C** in the Mods menu changes it. That is kept in the game's save, never in the mod.

## Licences

- **Codename's code.** The licences allow this (Codename is Apache-2.0; FunkinModchart too; flixel and the other libraries are MIT).
  But Codename's README asks people not to make a "side/new" engine with its code, and not to release all of Codename. It asks to be contacted about anything else, and their CONTRIBUTING refuses AI-generated code (for pull requests).
  That is not part of the licence, but this game is arguably what they ask not to do, and they haven't been asked.
- **The art and music in `assets/codename`** (what mods expect to find in the base game) are mostly Friday Night Funkin's, which no code licence covers.

Apache-2.0 also wants changed files to be marked as such: `git log -p 882568a.. -- codename` is every change, and `codename/README.md` says where each folder is from.

## How it fits together

```
Psych's states ── CodenameRuntime.start(mod, song?, back) ──> CodenameSwitchState ──> Codename's MainState, menus, PlayState
      ^                                                                                         │
      └───────── back() <── CodenameSwitchState <── CodenameRuntime.stop() <── F10, mod switch menu, end of the one song, an error
```

`source/backend/CodenameRuntime.hx` switches, and `source/backend/ModRuntime.hx` tells which engine a mod is for. Psych isn't wrapped in anything: it's what is there whenever `CodenameRuntime.mod` is null.

**Switching.** `CodenameSwitchState` is an empty state, so neither engine has anything on screen. `enter()` first records everything Codename will change (listeners on signals and window events, sound and mouse settings, scale mode, frame rate, plugins, the asset library and cache, the save, the transition, `trace`), each as a function in `undo`. `leave()` runs them backwards, and goes on if one fails, so one error can't leave the rest changed. What the mod does when the game closes (its save, for example) is done on leaving. Both clear the graphics and sound caches, because neither engine can use the other's.

**Errors.** Codename reports mistakes in scripts and files in the log and goes on. Those that it doesn't catch go back to Psych with a message (`CodenameRuntime.failed`), if they happen in the game loop. One in a window or thread callback still ends the game.

**Saves and settings.** Every save is a section of one file, `ShadowMario/MegaMixEngine/save.json` (`SaveFile`), apart from any Codename Engine installed on its own. While a Codename mod runs, all that it opens goes to its own sections (`FlxSave.room`), so it can't see, change or erase another mod's or Psych's. Psych's settings and keys are copied over every time Codename starts (`syncSettings`); what is changed in Codename's options is not copied back.

**Options.** A mod that opens Codename's options gets MegaMix's: `redirect()` leaves Codename for them, and closing them (`resume`) starts it again, with the song that was paused or with the mod's main menu. If the mod has options, keys or an options menu of its own, "Mod Options" there goes to it.

**Detection** goes by what is in the mod's folder:

| Psych | Codename |
|---|---|
| `pack.json`; `weeks`, `characters` or `stages` with `.json`; `data/<song>` with Lua or a chart | `songs/<song>/charts` or `meta.json`; `data/characters`, `data/stages`, `data/weeks/weeks` with `.xml`; `data/config/modpack.ini`; `data/global.hx`; `data/states` |

Both at once count as Psych, so that no mod that worked stops working, and the Mods menu says so and offers C. The installer goes by the same rules: what counts as Codename's is installed as it is, and the rest is converted as before.

## Why this way

**Psych was moved to Codename 1.1's libraries, not Codename to Psych's.** One program can only have one flixel, openfl and lime.

| | Psych before | Codename 1.1 | Here |
|---|---|---|---|
| flixel, flixel-addons | 5.6.1, 3.2.2 | its own forks of 6.1.2, 4.0.0 | Codename's |
| openfl, lime | 9.3.3, 8.1.2 (SDL 2) | its own forks of 9.5.2, 8.3.1 (SDL 3) | Codename's |
| hxcpp | 4.3.2 | its own fork | Codename's |
| hxvlc | 2.0.1 | its own fork of 2.3.1 | Codename's |
| hscript | hscript-iris (`crowplexus.*`) | hscript-improved (`hscript.*`) | both, the packages differ |
| Animate atlases | flxanimate | flixel-animate | both |
| 3D | no | foxlite | Codename's |
| Modcharts | no | no (1.0.1: FunkinModchart) | FunkinModchart 1.2.5, for both engines |
| States, gameplay, charts, characters, assets | `states`, `objects`, `backend` | `funkin.*` | both, untouched by each other |

`setup/libraries.sh` installs them all. Their changes are in `setup/patches`: additions are always there, and what *behaves* differently asks `FlxG.codename`, which is false under Psych.

- *Putting 1.1 on Psych's libraries* was the other way. It needs flixel 6, SDL 3, openfl's new shaders and 3D, ImGui and streamed sound all rewritten for versions that their authors have left, again for every version of Codename. The other way round, Psych needed edits in about 40 places once.
- *Both 1.0.1 and 1.1*: not needed. 1.1 has a compatibility mode of its own for mods without `MOD_API_VERSION` (`Flags.MOD_API_VERSION`), which is how it tells 1.0.1's.
- *Two programs behind one menu*: the window closes and opens on every switch. There was no need.
- *Converting mods* (`ModConverter`, `CodenameScripts`): what the game did before. It's still there for mods that were installed that way.

**MeguminBOT's [FNF-PsychEngine-Template](https://github.com/MeguminBOT/FNF-PsychEngine-Template)** has moved Psych to flixel 6 too, and was read for this. Taken from it: hxvlc's own options at the start, and the caret that can't be past the end of a text. Not taken: its libraries (the usual flixel, which Codename doesn't run on), and its script libraries (hxluajit, hxscript), which would change how Psych's mods run. Its [SCRIPT_MIGRATION.md](https://github.com/MeguminBOT/FNF-PsychEngine-Template/blob/main/docs/SCRIPT_MIGRATION.md) tells modders what to change; here nothing has to be, because Codename's flixel has kept most of what flixel 6 removed, and the rest was put back.

### What was put back for Psych's mods

Found by comparing every public name of the old and the new libraries with what the installed mods use, and flixel's main classes and changelog for what behaves differently.

| | |
|---|---|
| Shaders | those of mods are compiled with flixel-addons 3's headers, as version 1.20 unless they use `texture()`; `.vert` files get its vertex header and body; `setSampler2D` |
| `FlxSound.loadEmbedded(sound, looped, autoDestroy, onComplete)` | the order of 5.6 |
| `FlxSound.time` | without the sound device's delay, which 5.6 didn't know |
| `FlxAngle.TO_RAD`, `TO_DEG`, `FlxEmitterMode` | had become constants that scripts can't see |
| `new FlxVideoSprite(x, y)`, `volumeAdjust` | hxvlc 2.0's |
| `window.alert(message, title)` | lime 8.1's |
| Sounds | volume without a curve; `FlxG.timeScale` doesn't change their speed |
| `FlxTrail` | its delay is in frames, not seconds |
| `getGraphicMidpoint`, the origin of a sprite group | what they give, which mods have numbers for |
| Blend modes | overlay, hardlight and others that OpenFL 9.3 couldn't draw are still drawn as normal |

Not put back, and not used by any of the 54 installed mods: `FlxG.addPostProcess`, `FlxGraphic.dump`, `FlxSoundTray.volumeUpSound`, `FlxMouseControl`, `lime.ui.FileDialog`'s old functions.

## Limits that are about the design

- **Windows and Mac** are tested. `CODENAME_ALLOWED` in `Project.xml` has it on for Linux too, where nobody has tried it.
- **Mods' scripts can do anything the game can**, files and network included, as in Codename itself. Psych's scripts are no different. Only play mods you trust.
- What a mod's script adds to the openfl stage stays after leaving.
- `-dce no` keeps all classes for scripts to use, and makes the program bigger.

## Testing

See [TESTING.md](TESTING.md): the smoke bot, and the test mods in `codename`.
