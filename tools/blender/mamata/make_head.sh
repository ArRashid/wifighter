#!/bin/sh
# Head from sculpt to portrait: make_head.sh <round> [texture size]
W="$(cd "$(dirname "$0")/../../.." && pwd -W)/art_source/work/mamata"; D="$(cd "$(dirname "$0")" && pwd -W)"; P=$W/../modi/venv/Scripts/python.exe
R=$W/rounds/$1; mkdir -p $R
sh $D/run.sh sculpt.py $W/s1_base.blend $W/fit/shape1.json $W/s2_head.blend 2>&1 | grep -E "^left|Error|line "
sh $D/run.sh parts.py $W/s2_head.blend $W/s3_parts.blend 2>&1 | grep -E "Error|line |HEADT|MOUTH|PULLED" &&
$P $D/paint_face.py ${2:-1024} && { [ -f $W/tex/hair_albedo.png ] && [ $W/tex/hair_albedo.png -nt $D/paint_hair.py ] || $P $D/paint_hair.py; }
sh $D/run.sh hair.py $W/s3_parts.blend $W/s4_hair.blend 2>&1 | grep -E "Error|line |CARD|BUN|NOSE"
sh $D/run.sh portrait.py $W/s4_hair.blend $R/face_ -14 22 -4 62 2>&1 | grep -E "Error|line "
cd $W && $P compare2.py $R
