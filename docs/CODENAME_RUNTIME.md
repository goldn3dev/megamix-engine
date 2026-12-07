# Codename runtime

The game plays Codename Engine mods as they are, next to Psych's. Codename Engine **1.0.1** is compiled into the same program, and the two engines take turns.
What works and what doesn't is in [CODENAME_COMPATIBILITY.md](CODENAME_COMPATIBILITY.md). The task this came from is [CODENAME_RUNTIME_BRIEF.md](CODENAME_RUNTIME_BRIEF.md).

## Playing a Codename mod

1. Put the mod's folder in `mods`, or drop it (or the whole game it came with) on the window.
2. **Mods menu**: pick it, then PLAY or ENTER. It starts at its own title screen, with its own menus.
   **Freeplay**: its songs are listed with all the others, and come back to Freeplay when they end.
3. **F10** goes back to Psych from anywhere. So does TAB in Codename's main menu, "Back to Psych Engine".

If the engine was guessed wrong, **C** in the Mods menu changes it. That is kept in the game's save, never in the mod.

## Before publishing

Nothing here has been published. Two things to settle first:

- **Ask the Codename team.** The licences allow this (Codename is Apache-2.0; hscript-improved, flxanimate and flixel are MIT; the licence files are in `codename/`).
  But Codename's README asks people not to make a "side/new" engine with its code, and not to release all of Codename. It asks to be contacted about anything else, and their CONTRIBUTING refuses AI-generated code (for pull requests).
  That is not part of the licence, but a public release of this is arguably what they ask not to do.
- **The art and music in `assets/codename`** (80 MB, what mods expect to find in the base game) are mostly Friday Night Funkin's, which no code licence covers.

Apache-2.0 also wants changed files to be marked as such: `git diff dd6e671 -- codename` is every change, and `codename/README.md` says where each folder is from.

## How it fits together

```
Psych's states ── CodenameRuntime.start(mod, song?, back) ──> CodenameSwitchState ──> Codename's MainState, menus, PlayState
      ^                                                                                         │
      └───────── back() <── CodenameSwitchState <── CodenameRuntime.stop() <── F10, mod switch menu, end of the one song, an error
```

| Brief's name | Here |
|---|---|
| RuntimeManager, CodenameRuntime, RuntimeContext | `source/backend/CodenameRuntime.hx` |
| ModDetector | `source/backend/ModRuntime.hx` |
| PsychRuntime | Psych itself, which is not wrapped in anything: it's what is there whenever `CodenameRuntime.mod` is null |

There is no interface that both implement. With two engines, one of which is the host, it would have one implementation. A third engine would add a value to `ModRuntime.Runtime`, a rule in `detect()`, and a class with the same `start`/`stop`.

**Switching.** `CodenameSwitchState` is an empty state, so neither engine has anything on screen. `enter()` first records everything Codename will change (listeners on signals and window events, sound and mouse settings, scale mode, frame rate, plugins, the asset library and cache, the save, the transition, `trace`), each as a function in `undo`; `leave()` runs them backwards. Both clear the graphics and sound caches, because neither engine can use the other's.

**Errors.** Codename reports mistakes in scripts and files in the log and goes on. Those that it doesn't catch used to end the game; they now go back to Psych with a message (`CodenameRuntime.failed`).

**Saves and settings.** Codename's saves are in `ShadowMario/FNFMegaPack-Codename`, apart from Psych's and from any Codename Engine installed on its own. Psych's settings and keys are copied over every time Codename starts (`syncSettings`); what is changed in Codename's options is not copied back.

**Detection** goes by what is in the mod's folder:

| Psych | Codename |
|---|---|
| `pack.json`; `weeks`, `characters` or `stages` with `.json`; `data/<song>` with Lua or a chart | `songs/<song>/charts` or `meta.json`; `data/characters`, `data/stages`, `data/weeks/weeks` with `.xml`; `data/config/modpack.ini`; `data/global.hx`; `data/states` |

Both at once count as Psych, so that no mod that worked stops working, and the Mods menu says so and offers C.

## Why this way

**Version 1.0.1 and not the newest.** Codename 1.1 needs its own forks of flixel 6.1, openfl 9.5 and lime 8.3. Psych needs 5.6.1, 9.3.3 and 8.1.2, and one program can only have one of each. 1.0.1 is from the flixel 5 time.

| | Psych (this fork) | Codename 1.0.1 | Here |
|---|---|---|---|
| Haxe / hxcpp | 4.3.6 / 4.3.2 | 4.3 / own fork | Psych's |
| flixel | 5.6.1 | own fork of 5.x | Psych's, with the fork's additions (`codename/flixel`) |
| flixel-addons | 3.2.2 | own fork | Psych's |
| openfl, lime | 9.3.3, 8.1.2 | own fork, 8.1.2 | Psych's. The fork's GPU-only bitmaps are off |
| hscript | hscript-iris (`crowplexus.*`) | hscript-improved (`hscript.*`) | both, the packages differ |
| flxanimate | its own | own fork | both; Codename's is renamed to `cneflxanimate`, and scripts' imports are redirected |
| hxvlc | 2.0.1 | 1.9.3 | Psych's |
| hxdiscord_rpc | 1.2.4 | own fork | Psych's. A mod's own Discord status is off |
| FunkinModchart, away3d, markdown | no | yes | left out |
| States, gameplay, notes, input, score | `states`, `objects`, `backend` | `funkin.*` | both, untouched by each other. Hits are judged by Codename's 250 ms window in Codename and by Psych's 45/90/135 in Psych |
| Charts | sections (`psych_v1`) | strumlines, with events | each its own |
| Characters, stages | JSON, Lua | XML, HScript | each its own |
| Assets | `Paths`, files in `mods` | `Paths`, openfl libraries for `assets` + the mod | each its own |
| Native extensions | no | `.ndll` | left out: they are compiled for the other lime, and are programs that came with a download |

**Flixel.** `codename/flixel` has copies of Psych's own flixel files, with what cne-flixel adds. Additions are always there; anything that *behaves* differently asks `FlxG.codename`, which is false under Psych.

**Considered and not chosen:**
- *Two programs behind one menu*, the brief's fallback. No conflicts, but the window closes and opens on every switch, two copies of everything are shipped, and settings have to go through files. There was no need.
- *Codename's forks for both engines*: Psych and its 54 installed mods would run on a flixel they were never tested with.
- *Converting mods* (`ModConverter`, `CodenameScripts`): what the game did before. It's still there for mods that were installed that way, and on platforms other than Windows. A Codename mod installed on Windows from now on is left as it is.

## Limits that are about the design

- **Windows only** (`CODENAME_ALLOWED` in `Project.xml`). Nothing is known to prevent the others, it's untested.
- **Mods' scripts can do anything the game can**, files and network included, as in Codename itself. Psych's scripts are no different. Only play mods you trust.
- What a mod's script adds to the openfl stage, or the icon it gives the window, stays after leaving.
- `-dce no` keeps all classes for scripts to use, and makes the program bigger (65 MB).

## Testing

The smoke bot (`source/debug/SmokeTest.hx`, builds with `-DSMOKE_TEST`) plays Codename mods with `SMOKE_CODENAME`, and Psych's songs after them in the same run:

| Variable | |
|---|---|
| `SMOKE_CODENAME=mod,mod/song/difficulty,...` | what to play. Without a song, ENTER is pressed in its menus |
| `SMOKE_KEYS=1` | plays the notes with the bound keys instead of the bot |
| `SMOKE_WALK=DOWN,ENTER,...` | keys to press in the menus, one after every shot |
| `SMOKE_END=1`, `SMOKE_END=song` | pauses and dies after the last shot; or plays the song to its end |
| `SMOKE_UI=mods/<mod>`, `SMOKE_UI=freeplay/<search>` | starts it from that menu with ENTER, and leaves with F10 |

`codename/testmod` is a Codename mod made for this. Copy it to `mods`; its scripts write `PASS` or `FAIL` to the output for each thing that they try.
`--detect <mods folder> <output file>` tells which engine each mod is for.
