# Testing

## Without building the game

    sh tools/lantest/run.sh

The multiplayer protocol, UDP stream, match records and LAN bot. Needs `haxe` and Python 3 (`PYTHON=python3` where there is no `py`). GitHub Actions runs the same (`.github/workflows/test.yml`).

## In the game

Build with `-DSMOKE_TEST`. `source/debug/SmokeTest.hx` then plays by itself, with its own saves:

    MegaMixEngine.exe --smoke 0 <mod folder>

It writes pictures, `smoke.log` and errors to `SMOKE_OUT`, and exits with 1 if a test mod wrote `FAIL` or a setting wasn't put back. **A song that loads and logs nothing isn't known to play right: look at the pictures, and play it.**

| Variable | |
|---|---|
| `SMOKE_OUT=folder`, `SMOKE_HIDE=1` | where to write; no visible window |
| `SMOKE_SONG=song`, `SMOKE_DIFF=hard` | only that song |
| `SMOKE_SHOTS=12,40`, `SMOKE_EVERY=5` | seconds at which to take pictures |
| `SMOKE_SPEED=1` | the song's speed, 4 if not set |
| `SMOKE_PERF=1` | frame times for each second, in `perf.log` |
| `SMOKE_KEYS=1` | plays with the bound keys instead of the bot |
| `SMOKE_END=1`, `SMOKE_END=song` | pauses and dies after the last picture; or plays to the end |
| `SMOKE_CODENAME=mod,mod/song/difficulty` | Codename mods, then Psych's songs. Without a song, ENTER is pressed in the mod's menus |
| `SMOKE_WALK=DOWN,ENTER` | keys to press in those menus |
| `SMOKE_UI=mods/<mod>`, `freeplay/<search>`, `scroll`, `credits`... | menus |
| `SMOKE_LAN=host` or `join` | a match between two copies of the game; the others are listed above `updateLan()` |
| `SMOKE_SAVES=<empty folder>` | tests the save file and the files that multiplayer sends. Those of the mod converter, note modifiers and achievements always run |

`--detect <mods folder> <output file>` tells which engine each mod is for.

## Test mods

Copy them to `mods`; they write `PASS` or `FAIL` for each thing they try.

| | |
|---|---|
| `tools/testmods/legacytest` | charts and script functions of Psych 0.4 to 1.0, a custom event, note type and shader |
| `codename/testmod` | Codename 1.0.1 |
| `codename/testmod11` | Codename 1.1; copy it over a copy of `testmod` |
| `codename/testswitch` | changes everything that leaving a Codename mod has to put back. Play it several times in one `SMOKE_CODENAME`, then a Psych song: the log says what wasn't put back, and the memory after each |

## By hand

`-DRUNTIME_LOG` writes everything to `logs/<when>/log.txt`, with the events, misses and slow frames of Codename's songs. F8 saves a picture and what is on screen in numbers.
