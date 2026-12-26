#!/bin/sh
# Clothes, their pictures, and views of the whole: make_body.sh <round> [cloth texture size]
W="$(cd "$(dirname "$0")/../../.." && pwd -W)/art_source/work/mamata"; D="$(cd "$(dirname "$0")" && pwd -W)"; P=$W/../modi/venv/Scripts/python.exe
R=$W/rounds/$1; mkdir -p $R
sh $D/run.sh cloth.py $W/s4_hair.blend $W/s5_cloth.blend 2>&1 | grep -E "Error|line |PIECE|THIN|no place|STUD|CHAIN"
$P $D/paint_cloth.py ${2:-1024}
sh $D/run.sh portrait.py $W/s5_cloth.blend $R/ body0 body-40 body90 body180 2>&1 | grep -E "Error|line "
cd $W && $P sheet.py $R/body.jpg 1000 4 $R/body0.jpg $R/body-40.jpg $R/body90.jpg $R/body180.jpg
