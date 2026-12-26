#!/bin/sh
# Close views of the clothes: zoom.sh <round>
W="$(cd "$(dirname "$0")/../../.." && pwd -W)/art_source/work/rahul"; rm -f $W/rounds/$1/zoom*
sh "$(dirname "$0")/run.sh" portrait.py $W/s5_cloth.blend $W/rounds/$1/ zoom:0,-0.05,1.42,0.6,-15 zoom:0.25,0,1.28,0.9,0 zoom:-0.2,0,1.3,0.9,-90 zoom:0.2,-0.1,0.1,0.9,30 zoom:0,0,0.75,1.3,-60 zoom:0,0,1.35,0.9,160 2>&1 | grep -E "Error|line "; cd $W; ../modi/venv/Scripts/python.exe sheet.py rounds/$1/zoom.jpg 700 3 rounds/$1/zoom_*.jpg
