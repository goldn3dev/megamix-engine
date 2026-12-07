# FNF Mega Mix Psych

A Psych Engine fork that plays dozens of Friday Night Funkin' mods (Psych, Codename, V-Slice, Leather and standalone ones) from one game.

**Download:** link coming soon. Unzip it anywhere and run `FNFMegaPack.exe`. The game checks this repo for updates and installs them from the main menu.

## Mod credits

None of these mods are ours. All songs, art, charts and code belong to the people below; the pack only makes them run together. Each mod's own credits menu has its full team. **If you made one of these mods and want it out of the pack, open an issue and it will be removed.**

| Mod | Made by |
|---|---|
| Animania | KerSive, d4rkwinged and G (directors); naisonji, pursnake and simnstar (co-directors) and team |
| Bikini Horrors | SPONGEPHANES (director) and team: Spongelord Xquarepants, Fatal Bob, Bubbletwister and others |
| Blammed Erect (fan chart) | Herox |
| Chaos + bonus | Psych port by SuperTubbie; Chaos is from the Vs Sonic.exe team (music by MeDicenKay) |
| DeltaTune | The DeltaTune team (not named in the mod's files) |
| Dustin | Chezzar (main director), Mar Mar, Demo Ash, Skie, Floid and team |
| FNF Doors | Yosibu and Leetram (owners), Catimbas and Callu (directors), PurpleDerple, Puppet Master and team |
| FNF Rivals (and catfight) | The FNF Rivals team (not named in the mod's files) |
| Friday Night Dashing | The Friday Night Dashing team ([GameBanana](https://gamebanana.com/mods/399300)) |
| Funkin' Peanuts | BAnims and team; Peanuts by Charles M. Schulz |
| Gorefield V2 | Jloor, Zero Artist and BitfoxOriginal (directors) and team |
| Halloween Mod | Rozebud ([GameBanana](https://gamebanana.com/mods/549207)) |
| High Erect (fan chart) | Roval |
| Hypno's Lullaby | The Hypno's Lullaby team |
| Hypno's Lullaby V2 (Psych port) | Port by Drawoon_ |
| Hypno's Lullaby REBOOT (Psych port) | Port by [FelixBand](https://github.com/FelixBand/Psych-LullabyReboot) |
| Mario's Madness | Marco Antonio (director), DewottDev (main coder), Kenny L and team |
| Mario's Madness V2 (V-Slice port) | Port by YAY |
| Me n Noah | Not named in the mod's files |
| Mid-Fight Masses | kuroao-anomal (programming, animation), dokki.doodlez (art), Mike Geno (music); Psych port by toastergoldie |
| Mistful Crimson Morning (and its Psych demo port) | Stonesteve (owner, director), VanillaaVani (co-owner, director) and team |
| Silly Billy (Hit Single) | Sturm and SPACENAUTICA; Psych port by CogsWorth, V-Slice port by radpas1213 |
| Silly Billy song folders (CAR, CONAN, LORDX, NMI, RETRO, SQUIDWARD, VOLTEX, YOURSELF and one more) | Not named in the files |
| SONIC | Springless, JasperCat, SnowTheFox, DaPootisBird, ahlyess, DylanZeMuffin, LandyRS and Sturm |
| TENNATUNES (Deltarune: Shattered Harmony demo) | MiracleWeaver and Vibreee (directors) and team; DELTARUNE by Toby Fox |
| Topload | Not named in the mod's files |
| Tricky One Shot (Tricky, Tricky Erect) | The Tricky One Shot team ([GameBanana](https://gamebanana.com/mods/530079)) |
| Vs Chara | SnowTheFox (director) and team; original VS CHARA by s0kudo |
| Vs Matt (V-Slice port) | Port by Sanic; [original mod](https://gamebanana.com/mods/44511) |
| Vs Matt Wiik3 (V-Slice port) | The WIIK3+ team; port by ImVeryBad |
| Vs Sonic.exe (unofficial) | RightBurstUltra (creator), Treno (lead director), MeDicenKay, Kiv.FLP, ComGamingNZ, Saster and team |
| Vs Tabi Revival (V-Slice port) | The Vs Tabi team; port by SangMzG |
| Voiid Chronicles | LordVoiid (owner), RhysRJJ (co-director) and team |
| VS Zardy | SwankyBox (lead), Rozebud, StarnyArt and KadeDev; from Zardy's Maze |
| Wii Funkin' (VS Matt V2) | TheOnlyVolume (creator, director), Sulayre and SamTheSly (directors) and team |

Friday Night Funkin' is by ninjamuffin99, PhantomArcade, evilsk8r and Kawai Sprite. The engine is Psych Engine by Shadow Mario and team (credits below); Codename Engine mods run through a compatibility layer modeled on Codename Engine by its team.

***

![PsychionalEngineLogo](docs/img/PsychEngineLogoTweak.png)

Engine originally used on [Mind Games Mod](https://gamebanana.com/mods/301107), intended to be a fix for the vanilla version's many issues while keeping the casual play aspect of it. Also aiming to be an easier alternative to newbie coders.

## Installation:

Refer to [the Build Instructions](/docs/BUILDING.md)

## Customization:

If you wish to disable things like *Lua Scripts* or *Video Cutscenes*, you can refer to the `Project.xml` file.

Inside `Project.xml`, you will find several variables to customize Psych Engine to your liking.

To start you off, disabling *Video Cutscenes* should be simple, simply delete the line `"VIDEOS_ALLOWED"` or comment it out by wrapping the line in XML-like comments, like this: `<!-- YOUR_LINE_HERE -->`

Same goes for *Lua Scripts*, comment out or delete the line with `LUA_ALLOWED`, this and other customization options are all available within the `Project.xml` file.

## Softcoding (.lua/.hx)
For this you can head over to [the wiki](https://shadowmario.github.io/psychengine.lua)

There you can learn how to use the 212 PlayState funcions in your mod!

## Credits:
* Shadow Mario - Main Programmer and Head of Psych Engine.
* Riveren - Main Artist/Animator of Psych Engine.

### Special Thanks
* bbpanzu - Ex-Team Member (Programmer).
* crowplexus - HScript Iris, Input System v3, and Other PRs.
* Kamizeta - Creator of Pessy, Psych Engine's mascot.
* MaxNeton - Loading Screen Easter Egg Artist/Animator.
* Keoiki - Note Splash Animations and Latin Alphabet.
* SqirraRNG - Crash Handler and Base code for Chart Editor's Waveform.
* EliteMasterEric - Runtime Shaders support and Other PRs.
* MAJigsaw77 - .MP4 Video Loader Library (hxvlc).
* iFlicky - Composer of Psync, Tea Time and some sound effects.
* KadeDev - Fixed some issues on Chart Editor and Other PRs.
* superpowers04 - LUA JIT Fork.
* CheemsAndFriends - Creator of FlxAnimate.
* Ezhalt - Pessy's Easter Egg Jingle.
* MaliciousBunny - Video for the Final Update.

***

# Features

## Attractive animated dialogue boxes:

![Animated Dialogue Boxes](docs/img/dialogue.gif)

## New Main Menu
* A brand new menu that makes your experience even better!
![Main Menu](docs/img/MainMenu.png)

## Mod Support
* Probably one of the main points of this engine, you can code in .lua files outside of the source code, making your own weeks without even messing with the source!
* Comes with a Mod Organizing/Disabling Menu.
![Mod Support](docs/img/ModsMenu.png)


## Atleast one change to every week:
### Week 1:
  * New Dad Left sing sprite
  * Unused stage lights are now used
  * Dad Battle has a spotlight effect for the breakdown
### Week 2:
  * Both BF and Skid & Pump does "Hey!" animations
  * Thunders does a quick light flash and zooms the camera in slightly
  * Added a quick transition/cutscene to Monster
### Week 3:
  * BF does "Hey!" during Philly Nice
  * Blammed has a cool new colors flash during that sick part of the song
### Week 4:
  * Better hair physics for Mom/Boyfriend (Maybe even slightly better than Week 7's :eyes:)
  * Henchmen die during all songs. Yeah :(
### Week 5:
  * Bottom Boppers and GF does "Hey!" animations during Cocoa and Eggnog
  * On Winter Horrorland, GF bops her head slower in some parts of the song.
### Week 6:
  * On Thorns, the HUD is hidden during the cutscene
  * Also there's the Background girls being spooky during the "Hey!" parts of the Instrumental

## Cool new Chart Editor changes and countless bug fixes
![Chart Editor](docs/img/chart.png)
* You can now chart "Event" notes, which are bookmarks that trigger specific actions that usually were hardcoded on the vanilla version of the game.
* Your song's BPM can now have decimal values
* You can manually adjust a Note's strum time if you're really going for milisecond precision
* You can change a note's type on the Editor, it comes with five example types:
  * Alt Animation: Forces an alt animation to play, useful for songs like Ugh/Stress
  * Hey: Forces a "Hey" animation instead of the base Sing animation, if Boyfriend hits this note, Girlfriend will do a "Hey!" too.
  * Hurt Notes: If Boyfriend hits this note, he plays a miss animation and loses some health.
  * GF Sing: Rather than the character hitting the note and singing, Girlfriend sings instead.
  * No Animation: Character just hits the note, no animation plays.

## Multiple editors to assist you in making your own Mod
![Master Editor Menu](docs/img/editors.png)
* Working both for Source code modding and Downloaded builds!

## Story mode menu rework:
![Story Mode Menu](docs/img/storymode.png)
* Added a different BG to every song (less Tutorial)
* All menu characters are now in individual spritesheets, makes modding it easier.

## Credits menu
![Credits Menu](docs/img/credits.png)
* You can add a head icon, name, description and a Redirect link for when the player presses Enter while the item is currently selected.

## Awards/Achievements
* The engine comes with 16 example achievements that you can mess with and learn how it works (Check Achievements.hx and search for "checkForAchievement" on PlayState.hx)
![Achievements](docs/img/Achievements.png)

## Options menu:
* You can change Note colors, Delay and Combo Offset, Controls and Preferences there.
 * On Preferences you can toggle Downscroll, Middlescroll, Anti-Aliasing, Framerate, Low Quality, Note Splashes, Flashing Lights, etc.
![Options](docs/img/Options.png)

## Other gameplay features:
* When the enemy hits a note, their strum note also glows.
* Lag doesn't impact the camera movement and player icon scaling anymore.
* Some stuff based on Week 7's changes has been put in (Background colors on Freeplay, Note splashes)
* You can reset your Score on Freeplay/Story Mode by pressing Reset button.
* You can listen to a song or adjust Scroll Speed/Damage taken/etc. on Freeplay by pressing Space.
* You can enable "Combo Stacking" in Gameplay Options. This causes the combo sprites to just be one sprite with an animation rather than sprites spawning each note hit.


#### Psych Engine by ShadowMario, Friday Night Funkin' by ninjamuffin99
