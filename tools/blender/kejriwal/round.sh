#!/bin/sh
# Everything of one round: round.sh <n> [texture size] ; pictures in the work folder, rounds/<n>.
W="$(cd "$(dirname "$0")/../../.." && pwd -W)/art_source/work/kejriwal"; D="$(cd "$(dirname "$0")" && pwd -W)"
{ sh $D/make_head.sh $1 $2; sh $D/make_body.sh $1 $2; sh $D/make_glb.sh 16; sh $D/try.sh; } 2>&1 | grep -v INFO
mkdir -p $W/rounds/$1/g; cd $W/project
godot --path . --script tools/gallery.gd -- $W/rounds/$1/g still 2>&1 | grep -E "SCRIPT|gallery"
cd ..; ../modi/venv/Scripts/python.exe sheet.py rounds/$1/g/still.jpg 720 4 rounds/$1/g/body_*.jpg rounds/$1/g/face_idle_0.jpg rounds/$1/g/face_idle_-30.jpg rounds/$1/g/face_idle_40.jpg rounds/$1/g/face_idle_90.jpg
