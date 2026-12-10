#!/bin/sh
# Tests LAN play without building the game: the protocol and match logic (haxe --interp), then the LAN bot's (python).
# Needs haxe on PATH (in this repo: . ../tools-mmx/env.sh). LanProto.hx is copied out of source/, whose import.hx needs the whole game.
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
mkdir -p "$tmp/backend"
cp "$here/../../source/backend/LanProto.hx" "$tmp/backend/"
w() { if command -v cygpath >/dev/null; then cygpath -w "$1"; else echo "$1"; fi; } # Windows' haxe and Git Bash's paths
haxe -cp "$(w "$tmp")" -cp "$(w "$here")" -main LanProtoTest --interp; r1=$?
rm -rf "$tmp"
cd "$here/../lanbot" && ${PYTHON:-py -3} -m unittest -q test_lanbot; r2=$?
[ $r1 = 0 ] && [ $r2 = 0 ]
