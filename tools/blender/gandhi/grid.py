"""Clay pictures of the head, straight from the front and the side, with a grid in cm for measuring.
blender -b <file> --python grid.py -- <out.png> [object names...]"""
import sys
import bpy
from mathutils import Vector
out = sys.argv[sys.argv.index("--") + 1]
s = bpy.context.scene
try: s.render.engine = "BLENDER_WORKBENCH"
except Exception as e: print(e)
s.display.shading.light = "STUDIO"; s.display.shading.show_cavity = True; s.display.shading.cavity_type = "BOTH"
s.display.shading.color_type = "SINGLE"; s.display.shading.single_color = (.75, .7, .66)
s.render.resolution_x = s.render.resolution_y = 1000
s.view_settings.view_transform = "Standard"
for o in bpy.data.objects:
    if o.type == "MESH":
        o.data.shade_smooth()
        if o.name == "tongue": o.hide_render = True
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); s.collection.objects.link(cam); s.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = 0.30
eyes = bpy.data.objects["eyes"]
c = sum((eyes.matrix_world @ v.co for v in eyes.data.vertices), Vector()) / len(eyes.data.vertices)
print("EYES", tuple(round(v, 4) for v in c))
for n, (off, rot) in enumerate((((0, -2, 0), (1.5708, 0, 0)), ((2, .06, 0), (1.5708, 0, 1.5708)))):
    cam.location = c + Vector(off) ; cam.rotation_euler = rot
    s.render.filepath = out.replace(".png", f"_{n}.png")
    bpy.ops.render.render(write_still=True)
