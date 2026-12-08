#!/bin/sh
# The libraries the game is built with, at the versions it is tested with, and this game's changes to them (setup/patches).
# On Windows, run it in Git Bash. They're newer than Psych Engine's: to keep both, do "haxelib setup <a new folder>" first.
set -e
patches=$(cd "$(dirname "$0")/patches" && pwd)

get() { haxelib install "$1" "$2" --skip-dependencies --always; }
github() { haxelib git "$1" "https://github.com/$2" "$3" --skip-dependencies --always; }
path() { haxelib libpath "$1" | tr -d '\r' | tr '\' '/'; }

# Codename Engine 1.1's
github hxcpp CodenameCrew/cne-hxcpp 68faa524aa7a10af4fd6e835bb58d1ec4582ca1f
github lime CodenameCrew/cne-lime 2805caf494ea0a569b673e742da52afe9cc7bf54
github openfl CodenameCrew/cne-openfl de666725941f55b2612e3f86f8571f5bf8116607
github flixel CodenameCrew/cne-flixel 687264e548d9e8ea18430f3b110c7705167b5ba1
github flixel-addons CodenameCrew/cne-flixel-addons 3b35866c391ae44e8c9a7e3684c43821d4a86d29
github flixel-animate CodenameCrew/cne-flixel-animate 49cd4753f3227ab89e148f3c73d91fa18133b12a
github hscript-improved CodenameCrew/hscript-improved 336f826b72b0b7fc9b23fe0f5fac9fb5c9082a64
github hxvlc CodenameCrew/cne-hxvlc 4908c7ca391184688bb639c820bb865d692acd2e
github foxlite CodenameCrew/cne-foxlite 279010734d5ae40afc879cbd122b96fbe7ed1e2b
github funkin-modchart TheoDevelops/FunkinModchart f25bad05291666afde690d9285348880f2311781 # 1.0.1's
get hxWebSockets 1.4.0
get markdown 1.1.3
get format 3.8.0
get hxp 1.3.2
get svg 1.2.0

# Psych Engine's
get hscript-iris 1.1.3
get tjson 1.4.0
get hxdiscord_rpc 1.2.4
get nape-haxe4 2.0.22
get tink_core 1.26.0
github flxanimate Dot-Stuff/flxanimate 768740a56b26aa0c072720e0d1236b94afe68e3e
github linc_luajit superpowers04/linc_luajit 1906c4a96f6bb6df66562b3f24c62f4c5bba14a7
github funkin.vis FunkinCrew/funkVis 22b1ce089dd924f15cdc4632397ef3504d464e90
haxelib git grig.audio https://gitlab.com/haxe-grig/grig.audio.git cbf91e2180fd2e374924fe74844086aab7891666 --skip-dependencies --always

for patch in "$patches"/*.patch; do
	library=$(path "$(basename "$patch" .patch)")
	root=$(git -C "$library" rev-parse --show-toplevel 2>/dev/null || echo "$library") # those that "get" gets are not repositories
	git -C "$root" apply --ignore-whitespace --reverse --check "$patch" 2>/dev/null || git -C "$root" apply --ignore-whitespace "$patch"
done

# neither of these comes compiled
(cd "$(path hxcpp)/tools/hxcpp" && haxe compile.hxml)
[ -f "$(path lime)/ndll/Windows64/lime.ndll" ] || case "$(uname)" in
	MINGW*|MSYS*) haxelib run lime rebuild windows -release -nocffi ;;
	Darwin) haxelib run lime rebuild mac -release -nocffi ;;
	*) haxelib run lime rebuild linux -release -nocffi ;;
esac
echo Finished!
