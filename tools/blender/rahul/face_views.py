"""Pictures of the bare face from known cameras: face_views.py <prefix> [yaw ...]. Also writes the cameras."""
import json
import sys
sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from common import *

prefix, yaws = args()[0], [float(a) for a in args()[1:]] or [0.0]
body = bpy.data.objects["body"]
co = points(body.data)
vg = body.vertex_groups["head"].index
eye = np.mean([np.array(v.co) for v in bpy.data.objects["eyes"].data.vertices], axis=0)
target = Vector((0, eye[1] + 0.05, eye[2] - 0.035))
PITCH = -0.14 if "raw" not in prefix else 0
out = {}
for yaw in yaws:
    a = math.radians(yaw)
    cam = camera(target + Vector((math.sin(a), -math.cos(a), PITCH)) * 2.0, target, 200, (800, 800))
    render(f"{prefix}{yaw:.0f}.jpg", 16)
    proj = cam.calc_matrix_camera(bpy.context.evaluated_depsgraph_get(), x=800, y=800)
    out[f"{prefix}{yaw:.0f}.jpg".split("/")[-1]] = {"P": [list(r) for r in proj @ cam.matrix_world.inverted()],
            "at": list(cam.location)}
json.dump(out, open(prefix + "cams.json", "w"))
