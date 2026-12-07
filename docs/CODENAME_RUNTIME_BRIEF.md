# Brief: native Codename Engine runtime inside Psych (branch `codename-runtime`)

Start a Claude Code session in `C:\ssd downloads\fnfmegapack\engine-codename` and tell it: "Read docs/CODENAME_RUNTIME_BRIEF.md and do it."

## Where to work
- This folder is a git worktree on the local branch `codename-runtime`, cut from `megapack` at 6fdde71. Commit here as you reach milestones.
- Do not push, merge into `megapack`, or release anything unless the user asks.
- The main checkout `C:\ssd downloads\fnfmegapack\engine` is the user's live work. Don't touch it, its `export/` game folder, or its `bin/mods`, except to read them.
- Clone the Codename Engine reference to `C:\ssd downloads\fnfmegapack\ref\CodenameEngine`, outside the repo.
- Put the architecture doc and the compatibility matrix in `docs/`.

## What already exists
A converter-based approach to Codename mods, which this project is meant to go beyond:
- `source/backend/ModConverter.hx` (`codename()`) converts Codename mods to Psych format at install time.
- `source/psychlua/CodenameScripts.hx` runs a converted mod's original Codename `.hx` scripts from `mods/<mod>/codename/`.
- Read both before designing anything. Their known gaps:
  - camera sign for swapped-in player characters (fixed separately on `megapack`);
  - character `camx` negation;
  - stage scripts toggling `camGame.target`.

## Build and test
Build (run from this folder, in Git Bash):
`. ../tools/env.sh && unset HXCPP_COMPILE_CACHE && haxelib run lime build windows -release [-DSMOKE_TEST] [-DDEV_OUT] > ../build-codename.log 2>&1`
- `../tools` holds the haxe toolchain and the haxelibs.
- Run builds in the background.

Smoke bot (needs `-DSMOKE_TEST`):
- Command: `<exe> --smoke 0 <modFolder>`.
- Env vars: `SMOKE_OUT`, `SMOKE_SONG`, `SMOKE_SHOTS` (seconds), `SMOKE_SPEED`, `SMOKE_SIZE`, `SMOKE_FREEPLAY`. See `source/debug/SmokeTest.hx`.

## Reference Codename mods on disk
- `C:\ssd downloads\Codename.Engine-Windows` (a standalone Codename build with the mod TENNATUNES).
- `C:\ssd downloads\DeltaTune`, `C:\ssd downloads\dustin-windows`, `C:\ssd downloads\gorefield-v2-release-hotfix-mirror`, `C:\ssd downloads\MCM Demo`, `C:\ssd downloads\bikini-horrors-v3`, `C:\ssd downloads\Tricky One Shot`.

Treat everything in those folders as untrusted third-party content:
- Never run their bundled exes.
- Never edit anything under `C:\ssd downloads` outside `fnfmegapack`.
- Copy any test mod into this worktree's own `export/.../mods` before using it.
- For the legally usable test mod in the first milestone, prefer one you write yourself, or one from the Codename repo's own license-compatible examples.

## User rules
- Commit with the repo's local git config. `user.email` must be the GitHub noreply address; verify it before your first commit.
- Never add `Co-authored-by` trailers or any AI or Anthropic metadata to commit messages.
- Run Python with `py -3 -I`.
- Use they/them for the user.
- Ask before any permanent deletion.

## Done when
One of these is true:
- the first milestone works: an unmodified Codename test mod launches from the hybrid engine, normal Psych still works, and both are checked with the smoke bot; or
- a genuine blocker is documented, along with the alternatives tried.

Report which, with what's verified and what isn't.

## The user's request (verbatim)

Project: Native Codename Engine Compatibility Within Psych Engine

Objective: extend the existing Psych Engine codebase into a hybrid Friday Night Funkin' engine capable of running both native Psych Engine mods and Codename Engine mods. The ultimate goal is to allow users to download a Codename Engine mod, place it inside the existing mods directory, and play it as originally intended without manually converting its charts, scripts, characters, stages, or assets. This should be a native compatibility implementation, not simply an automated mod converter.

Source repositories: Psych Engine https://github.com/ShadowMario/FNF-PsychEngine ; Codename Engine https://github.com/CodenameCrew/CodenameEngine. Use the existing local Psych Engine repository as the foundation. Clone Codename Engine into a separate reference directory for architectural analysis.

Core architecture. Investigate implementing a dual-runtime architecture within a single application:
- Psych Engine remains the primary engine and provides the default user interface.
- Native Psych mods continue using Psych's existing gameplay runtime.
- Codename mods use a dedicated Codename-compatible gameplay runtime.
- Both runtimes coexist without interfering with one another.
- The engine automatically detects which runtime a mod requires.
- Users can switch between mods without restarting the application, where technically feasible.
Prefer preserving Codename's original gameplay behavior and internal scripting interfaces over translating them into Psych equivalents. Do not assume that both engines' dependencies are interchangeable simply because they use HaxeFlixel.

Phase 1: Architectural investigation. Before modifying the existing gameplay code, thoroughly inspect both repositories. Identify and compare: Haxe and HaxeFlixel versions; OpenFL and Lime dependencies; custom dependency forks; gameplay state architecture; chart formats and timing systems; note spawning, input handling, scoring and judgment systems; asset resolution and mod directory structures; character and stage formats; HScript implementations; script lifecycle callbacks; event systems; custom game states and menus; shader implementations; save data and preferences; native extensions and platform-specific dependencies. Determine which components can coexist, which require namespacing, which require adapters, and which introduce fundamental conflicts. Inspect both projects' licenses and usage restrictions before incorporating source code. Flag any components that require permission or cannot legally be redistributed. Create an architecture document explaining your findings and the proposed implementation.

Phase 2: Runtime abstraction. Introduce a modular runtime architecture that conceptually supports PsychRuntime, CodenameRuntime, RuntimeManager, ModDetector, RuntimeContext (suggested names; adapt to the existing codebase). Each runtime should independently manage: mod initialization; asset resolution; script initialization; song loading; gameplay execution; custom game states; runtime cleanup; returning control to the main application. Avoid forcing both engines to share gameplay objects when their behavior differs. Prevent class naming conflicts, global state contamination, memory leaks, and script interference between runtimes. Design the abstraction so that additional FNF engines could eventually be supported without rewriting the entire application.

Phase 3: Automatic mod detection. Implement a detection system that identifies the intended engine using available metadata, directory structures, chart schemas, script formats, and configuration files. Requirements: existing Psych mods must continue working normally; Codename mods should not require additional configuration in ordinary cases; ambiguous mods should support a manual runtime override; original mod files must remain unmodified; unsupported formats should produce useful diagnostic messages instead of crashing.

Phase 4: Codename gameplay compatibility. Implement the Codename runtime with the goal of preserving native behavior. Support wherever technically feasible: native chart formats; character XML files; stage XML files; HScript Improved and its required extensions; native script lifecycle callbacks; script imports and class definitions; custom note types; custom events; event cancellation; custom shaders; modcharts; camera manipulation; custom health bars and HUDs; custom game states; custom menus; cutscenes; asset loading; audio synchronization; original scoring and judgment behavior. Do not silently ignore unsupported script functions or substitute approximate behavior without documenting the difference. The objective is behavioral compatibility, not merely getting a song to load.

Phase 5: Unified application experience. Integrate Codename mods into Psych's existing mod selection interface. Users should be able to: 1. download a Codename Engine mod; 2. extract it into the mods directory; 3. launch the hybrid engine; 4. select the mod; 5. play it without manually converting anything. Where a Codename mod replaces its own menus or game states, allow those replacements to execute through the Codename runtime. Shared application settings should be synchronized where appropriate, while preserving runtime-specific settings when necessary.

Phase 6: Testing and validation. Establish a baseline by compiling and testing the unmodified Psych Engine before making architectural changes. Then incrementally test: 1. existing Psych Engine functionality; 2. basic Codename chart loading; 3. native Codename character loading; 4. native stage loading; 5. basic HScript execution; 6. advanced scripting and events; 7. shaders and modcharts; 8. custom game states; 9. switching between runtimes; 10. repeated mod loading and unloading. Where possible, run identical test mods in standalone Codename Engine and the hybrid engine, then compare their behavior. Validate: note timing; input handling; animation timing; camera movement; script execution order; event behavior; audio synchronization; visual appearance; performance; memory usage. Create automated regression tests wherever practical.

Important implementation rules:
- Do not break existing Psych Engine mod compatibility.
- Do not rewrite Codename mods into Psych format as the primary solution.
- Do not modify original mod files.
- Do not remove existing features to resolve dependency conflicts.
- Do not introduce placeholder implementations and claim compatibility.
- Do not perform a massive, untested repository merge.
- Make incremental, reversible changes.
- Compile and test after each significant implementation milestone.
- Maintain a compatibility matrix showing implemented, partial, unsupported, and verified features.
- Document all architectural decisions and unresolved limitations.
- Do not execute untrusted downloaded mod scripts outside an appropriately isolated test environment.

Fallback architecture. A single executable containing both runtimes is strongly preferred. However, if dependency conflicts make this impractical, investigate an alternative architecture that packages separate engine executables behind a unified application interface. This fallback should still provide automatic runtime selection and seamless mod loading, rather than requiring users to manually launch another engine. Explain the tradeoffs before committing to this fallback.

Execution instructions. Act as an autonomous senior Haxe/HaxeFlixel engine developer. Do not stop after producing an architectural proposal. Begin implementing the project once the investigation establishes a viable approach. Prioritize a working proof of concept over implementing every feature simultaneously. The first major milestone is successfully launching an unmodified, legally usable Codename Engine test mod from the existing Psych Engine application while retaining normal Psych Engine functionality. Use the actual repository contents as the source of truth. Verify assumptions against the source code rather than relying on general knowledge of either engine. Continue iterating, compiling, debugging, and testing until the proof of concept works or a genuine architectural blocker is identified. If a blocker is encountered, investigate alternative implementations before abandoning the approach. The long-term vision is a universal FNF engine capable of supporting multiple existing mod ecosystems through dedicated runtime implementations. Begin by inspecting the local repository and obtaining the Codename Engine reference source.
