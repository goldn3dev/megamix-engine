#!/bin/sh
# SETUP FOR MAC AND LINUX SYSTEMS!!!
# REMINDER THAT YOU NEED HAXE INSTALLED PRIOR TO USING THIS
# https://haxe.org/download
mkdir -p ~/haxelib && haxelib setup ~/haxelib
sh "$(dirname "$0")/libraries.sh"
