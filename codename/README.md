# Codename runtime sources

Third-party code compiled into the game so Codename Engine mods run natively. Nothing in here is used while a Psych mod runs.

| Folder | From | Version | Licence |
|---|---|---|---|
| `source/funkin`, `source/hscript/Config.hx` | [CodenameCrew/CodenameEngine](https://github.com/CodenameCrew/CodenameEngine) | v1.0.1 (9757b00) | Apache-2.0, `LICENSE-CodenameEngine` |
| `hscript` | [CodenameCrew/hscript-improved](https://github.com/CodenameCrew/hscript-improved) | e4861a6 | MIT, `hscript/LICENSE` |
| `flxanimate` | [CodenameCrew/cne-flxanimate](https://github.com/CodenameCrew/cne-flxanimate) | 83663e8, package renamed to `cneflxanimate` (Psych has its own `flxanimate`) | MIT, `flxanimate/LICENSE.md` |
| `flixel` | [HaxeFlixel/flixel](https://github.com/HaxeFlixel/flixel) | 5.6.1, the version Psych uses, plus the fields [cne-flixel](https://github.com/CodenameCrew/cne-flixel) 38c0f548 adds | MIT, `flixel/LICENSE.md` |

The first commit that adds this folder has the files as their authors wrote them (except the package rename and the left-out updater), so
`git log -p codename/` shows every change made here. See `docs/CODENAME_RUNTIME.md` for how it fits together, and its licence section **before publishing**.
