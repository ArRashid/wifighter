#!/bin/sh
# Puts the model into the project copy and imports it.
W="$(cd "$(dirname "$0")/../../.." && pwd -W)/art_source/work/kejriwal"
cp $W/kejriwal.glb $W/project/assets/characters/kejriwal.glb; cd $W/project
godot --headless --path . --script view/fighter_import.gd 2>&1 | grep -E "kejriwal|ERROR"
godot --headless --path . --import 2>&1 | grep -E "ERROR|WARN" | head
python -I $W/imports.py $W/project/assets/characters; godot --headless --path . --import 2>&1 | grep -E "ERROR|WARN" | head
