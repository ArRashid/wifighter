#!/bin/sh
# Sculpts the face again and shows it beside the pictures.
W="$(cd "$(dirname "$0")/../../.." && pwd -W)/art_source/work/kejriwal"; D="$(dirname "$0")"
sh $D/run.sh sculpt.py $W/s1_base.blend $W/fit/${2:-shape1}.json $W/s2_head.blend 2>&1 | grep -E "mm|Error|line |PLACES|^ear"
sh $D/look.sh s2_head.blend ${1:-s2}
