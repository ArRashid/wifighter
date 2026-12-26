#!/bin/sh
# Renders the bare face at the angles of the reference pictures: look.sh <blend> <name>
W="$(cd "$(dirname "$0")/../../.." && pwd -W)/art_source/work/kejriwal"
sh "$(dirname "$0")/run.sh" face_views.py $W/$1 $W/fit/$2_ 0 -13 28 90 2>&1 | grep -E "Error|line "
cd $W && ../modi/venv/Scripts/python.exe compare.py $2
