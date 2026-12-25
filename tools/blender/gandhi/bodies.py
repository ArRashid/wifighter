"""Pictures of the whole figure. blender -b build/built.blend --python bodies.py -- <folder> [views]"""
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
middle = Vector((0, 0, 0.85))
looks.studio(scene, middle, 2.2, 0.9)
full, bust = (600, 1000), (800, 800)
VIEWS = {
    "b_front": (0, 3, 0, 112, full, (0, 0), 6, middle), "b_three": (-40, 3, 0, 112, full, (0, 0), 6, middle),
    "b_side": (-90, 3, 0, 112, full, (0, 0), 6, middle), "b_back": (180, 3, 0, 112, full, (0, 0), 6, middle),
    "t_front": (0, 0, 0, 56, bust, (0, 0), 3, Vector((0, 0, 1.28))), "t_three": (-45, 0, 0, 56, bust, (0, 0), 3, Vector((0, 0, 1.28))),
    "t_back": (150, 0, 0, 56, bust, (0, 0), 3, Vector((0, 0, 1.28))),
    "l_front": (-25, 5, 0, 62, bust, (0, 0), 3, Vector((0, 0, 0.45))),
}
only = args[1].split(",") if len(args) > 1 else VIEWS
for name in only:
    yaw, pitch, roll, wide, shape, shift, away, at = VIEWS[name]
    looks.camera(scene, at, yaw, pitch, roll, wide, shape, shift, away)
    scene.render.filepath = f"{args[0]}/{name}.png"
    bpy.ops.render.render(write_still=True)
