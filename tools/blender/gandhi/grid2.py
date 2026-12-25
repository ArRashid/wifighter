"""As grid.py for the trunk: front and back, 70 cm wide, and the legs."""
import sys
import bpy
from mathutils import Vector
out = sys.argv[sys.argv.index("--") + 1]
s = bpy.context.scene
s.render.engine = "BLENDER_WORKBENCH"
s.display.shading.light = "STUDIO"; s.display.shading.show_cavity = True; s.display.shading.cavity_type = "BOTH"
s.display.shading.color_type = "SINGLE"; s.display.shading.single_color = (.75, .7, .66)
s.render.resolution_x = s.render.resolution_y = 1000
s.view_settings.view_transform = "Standard"
for o in bpy.data.objects:
    if o.name in ("tongue", "teeth"): o.hide_render = True
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); s.collection.objects.link(cam); s.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = 0.70
c = Vector(s["eyes"])
low = c + Vector((0, 0, -0.40))
for n, (at, off, rot) in enumerate(((low, (0, -2, 0), (1.5708, 0, 0)), (low, (0, 2, 0), (1.5708, 0, 3.14159)), (low, (2, 0.1, 0), (1.5708, 0, 1.5708)))):
    cam.location = at + Vector(off); cam.rotation_euler = rot
    s.render.filepath = out.replace(".png", f"_{n}.png")
    bpy.ops.render.render(write_still=True)
