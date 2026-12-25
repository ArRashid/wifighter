"""Pictures of the face from the same sides as the photographs. blender -b build/built.blend --python faces.py -- <folder> [clay]"""
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import looks  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
os.makedirs(args[0], exist_ok=True)
scene = bpy.context.scene
looks.dress_all()
looks.render_setup(scene)
c = Vector(scene["eyes"])
looks.studio(scene, c)
# name: yaw, pitch, roll, width in cm, shape, where the eyes are (cm right, up of the middle)
VIEWS = {
    "front": (0, 1, 0, 21.8, (640, 762), (-0.4, 2.35)),
    "bowed": (-4, 12, 4, 22.6, (640, 762), (0.0, 1.2)),
    "three": (-48, -4, 6, 24.2, (560, 754), (5.6, 4.6)),
    "close": (-20, 0, 0, 11.5, (900, 900), (0.8, 2.6)),
    "smile": (22, 3, 5, 24.5, (800, 556), (-3.0, 3.75)),
    "side": (-68, 0, 9, 25.5, (560, 646), (5.6, 1.9)),
}
only = args[1].split(",") if len(args) > 1 else VIEWS
for name in only:
    yaw, pitch, roll, wide, shape, shift = VIEWS[name]
    looks.camera(scene, c, yaw, pitch, roll, wide, shape, shift)
    scene.render.filepath = f"{args[0]}/{name}.png"
    bpy.ops.render.render(write_still=True)
