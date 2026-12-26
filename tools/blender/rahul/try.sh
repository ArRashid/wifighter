#!/bin/sh
# Puts the model into the project copy and imports it.
W="$(cd "$(dirname "$0")/../../.." && pwd -W)/art_source/work/rahul"
cp $W/rahul.glb $W/project/assets/characters/rahul.glb; cd $W/project
godot --headless --path . --script view/fighter_import.gd 2>&1 | grep -E "rahul|ERROR"
godot --headless --path . --import 2>&1 | grep -E "ERROR|WARN" | head
