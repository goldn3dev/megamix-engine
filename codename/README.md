# Codename runtime sources

Third-party code compiled into the game so Codename Engine mods run natively. Nothing in here is used while a Psych mod runs.

| Folder | From | Version | Licence |
|---|---|---|---|
| `source/funkin`, `source/hscript/Config.hx` | [CodenameCrew/CodenameEngine](https://github.com/CodenameCrew/CodenameEngine) | 1.1 development (8f56593a) | Apache-2.0, `LICENSE-CodenameEngine` |

Its libraries are not in here: see `setup/libraries.sh` and `setup/patches`. Commit 882568a has the files as their authors wrote them, so
`git log -p 882568a.. -- codename` shows every change made here. See `docs/CODENAME_RUNTIME.md` for how it fits together, and its licence section **before publishing**.
