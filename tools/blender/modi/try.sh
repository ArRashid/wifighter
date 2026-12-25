#!/bin/sh
# Puts the model into the project copy and imports it.
W="$(cd "$(dirname "$0")/../../.." && pwd -W)/art_source/work/modi"
cp $W/modi.glb $W/project/assets/characters/modi.glb; cd $W/project
godot --headless --path . --script view/fighter_import.gd 2>&1 | grep -E "modi|ERROR"
godot --headless --path . --import 2>&1 | grep -E "ERROR|WARN" | head
