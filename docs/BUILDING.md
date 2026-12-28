# Building

Releases are built on Windows 11 (x64) and macOS (Apple silicon). Linux has the setup below from Psych Engine, but nobody has built or played MegaMix there.

## What you need

- [git](https://git-scm.com/downloads) and [Haxe](https://haxe.org/download/) 4.3.6
- **Windows:** Visual Studio 2022 with its C++ tools. `setup/windows-msvc.bat` downloads and starts the installer with what is needed
- **Mac:** Xcode's command line tools (`xcode-select --install`)
- **Linux:** `g++`, and VLC's libraries: `libvlc-dev libvlccore-dev` on Ubuntu and Debian, `vlc` on Arch and Gentoo

## Libraries

Run `setup/windows.bat`, or `setup/unix.sh` on Mac and Linux. Both run `libraries.sh`, which installs the libraries at fixed commits, puts `setup/patches` on them and compiles lime. It's done when it says "Finished!".

They are Codename Engine 1.1's forks, and other Psych Engine forks can't use them. If you build those too, run `haxelib setup <a new folder>` first. (`unix.sh` always uses `~/haxelib`; on a Mac or Linux with other projects, run `libraries.sh` itself.)

## The game

    haxelib run lime build windows -release

or `mac`, `linux`. The first time takes 5 to 10 minutes or more. The game is in `export/release/<system>/bin`.

| Add | for |
|---|---|
| `-DSMOKE_TEST` | the build that tests itself: [TESTING.md](TESTING.md). Never release this one |
| `-DRUNTIME_LOG` | a log of all that happens in Codename mods |
| `-clean` | everything again, for example after `LNK1120: unresolved externals` |

## A release

1. After changing `assets/fixes`: `py -3 updater/make_fix_manifest.py`, then build.
2. `py -3 updater/make_megamix.py <version> <exe> <the first release's zip> <later full zips>` makes the full zip, the update zip and `version.txt`. It refuses test builds and fixes that don't match their manifest.
3. The Mac's `.app` is signed, and released as a `.zip` (what the game updates from) and a `.pkg`.

`updater/catalog.json`, `extra.json` and `covers` are the mod downloader's list. The game reads them from the release named `mods`, not from here: upload them there after a change.
