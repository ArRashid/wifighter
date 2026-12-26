#!/bin/sh
# Runs one build script: run.sh <script.py> [blend file or -] [args for the script]
here=$(cd "$(dirname "$0")" && pwd -W 2>/dev/null || pwd)
export BLENDER_USER_RESOURCES="$here/../../../art_source/work/kejriwal/blender_user"
script=$1; blend=$2; shift 2 2>/dev/null
[ "$blend" = "-" ] && blend=""
exec blender --background $blend --python-exit-code 1 --python "$here/$script" -- "$@"
