"""Finds the point on the face for every landmark of the detector: lift.py <prefix> <landmarks.json> <out.json>."""
import json
import sys
sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from common import *
from mathutils.bvhtree import BVHTree

prefix, marks, target = args()
body = bpy.data.objects["body"]
mesh = body.data
group = body.vertex_groups["body"].index
inside = {v.index for v in mesh.vertices if any(g.group == group for g in v.groups)}
co = [Vector(p) for p in points(mesh)]
faces = [list(f.vertices) for f in mesh.polygons if all(i in inside for i in f.vertices)]
tree = BVHTree.FromPolygons(co, faces)
cams, marks = json.load(open(prefix + "cams.json")), json.load(open(marks))
best = {}
for name, cam in cams.items():
    if name not in marks:
        continue
    inverse, at = Matrix(cam["P"]).inverted(), Vector(cam["at"])
    for k, p in enumerate(marks[name]["p"][:468]):
        far = inverse @ Vector((p[0] / 400 - 1, 1 - p[1] / 400, 0.5, 1))
        way = (far.to_3d() / far.w - at).normalized()
        for shift in (0, 0.004, 0.008, 0.014, 0.022):
            middle = Vector((0, at.y * 0, 0))
            hit, normal, face, _ = tree.ray_cast(at + (Vector((-math.copysign(shift, p[0] - marks[name]["p"][1][0]), 0, 0))), way)
            if hit:
                break
        if not hit:
            continue
        score = abs(normal.dot(way)) * (1.15 if "_0." in name else 1) - shift * 20
        if k not in best or score > best[k][0]:
            best[k] = (score, list(hit), face)
print("LIFTED", len(best))
json.dump({k: v for k, v in best.items()}, open(target, "w"))
