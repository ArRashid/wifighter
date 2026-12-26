#!/bin/sh
# Step 1b: base body, pictures of its raw face, landmarks, and the shape measured from the reference pictures.
W="$(cd "$(dirname "$0")/../../.." && pwd -W)/art_source/work/rahul"; D="$(cd "$(dirname "$0")" && pwd -W)"; P=$W/../modi/venv/Scripts/python.exe
sh $D/run.sh base.py - 2>&1 | grep -E "Error|BODY|EYE"
sh $D/run.sh face_views.py $W/s1_base.blend $W/fit/raw_ 0 30 -30 2>&1 | grep -E "Error"
cd $W && $P -I lm.py fit/raw_lm.json fit/raw_0.jpg fit/raw_30.jpg fit/raw_-30.jpg 2>&1 | grep facepx
sh $D/run.sh lift.py $W/s1_base.blend $W/fit/raw_ $W/fit/raw_lm.json $W/fit/raw_lift.json 2>&1 | grep -E "Error|LIFT"
$P $D/fit_face.py fit/raw_lift.json ref_lm.json fit/shape1.json | tail -3
