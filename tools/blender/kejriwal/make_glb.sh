#!/bin/sh
# Joins, bakes, packs and exports into the work folder: make_glb.sh [ao samples]
W="$(cd "$(dirname "$0")/../../.." && pwd -W)/art_source/work/kejriwal"; D="$(cd "$(dirname "$0")" && pwd -W)"; P=$W/../modi/venv/Scripts/python.exe
sh $D/run.sh finish.py $W/s5_cloth.blend x ${1:-16} 2>&1 | grep -E "Error|line |BAKED|TRIS"
$P $D/pack.py
sh $D/run.sh export.py $W/s6_joined.blend $W/kejriwal.glb 2>&1 | grep -E "Error|line |GLB|TRIANG"
