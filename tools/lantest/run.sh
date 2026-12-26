#!/bin/sh
# Tests LAN play without building the game: the protocol, match logic and achievements (haxe --interp), then the LAN bot's (python).
# Needs haxe on PATH (in this repo: . ../tools-mmx/env.sh). LanProto.hx, LanRecord.hx and LanUdp.hx are copied out of source/, whose import.hx needs the whole game.
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
mkdir -p "$tmp/backend"
cp "$here/../../source/backend/LanProto.hx" "$here/../../source/backend/LanRecord.hx" "$here/../../source/backend/LanUdp.hx" "$tmp/backend/"
w() { if command -v cygpath >/dev/null; then cygpath -w "$1"; else echo "$1"; fi; } # Windows' haxe and Git Bash's paths
haxe -cp "$(w "$tmp")" -cp "$(w "$here")" -main LanProtoTest --interp; r1=$?
haxe -cp "$(w "$tmp")" -cp "$(w "$here")" -main LanUdpTest --interp; r4=$?
haxe -cp "$(w "$tmp")" -cp "$(w "$here")" --run LanRecordTest "$(w "$here/../../assets/shared/data/megaAchievements.json")"; r3=$?
rm -rf "$tmp"
cd "$here/../lanbot" && ${PYTHON:-py -3} -m unittest -q test_lanbot; r2=$?
[ $r1 = 0 ] && [ $r2 = 0 ] && [ $r3 = 0 ] && [ $r4 = 0 ]
