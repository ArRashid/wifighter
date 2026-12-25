"""Step 5: dresses the painted man. blender -b build/built.blend --python dress.py
Writes build/dressed.blend and build/cloth.npz (for cloth.py)."""
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import clothes  # noqa: E402

WORK = os.environ.get("GANDHI_WORK", os.path.abspath(__file__ + "/../../../../art_source/work/gandhi").replace("\\", "/"))
body, rig = bpy.data.objects["body"], bpy.data.objects["rig"]
cloth_mat = bpy.data.materials.new("cloth_khadi")
cloth_mat.use_nodes = True
cloth_mat.use_fake_user = True
wrap = clothes.dhoti(body, rig, cloth_mat)
belt = clothes.belt(body, wrap, cloth_mat)
shawl, rows, ang = clothes.shawl(body, [wrap, belt], cloth_mat)
end = clothes.loose_end(rig, body, rows, ang, cloth_mat)
tail = clothes.front_tail(rig, wrap, cloth_mat)
tuck, knot = clothes.lumps(body, wrap, cloth_mat)
# --- Which way is out, how dark is it under the cloth ------------------------------
import bmesh  # noqa: E402
import json  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

BOX = {"dial": (0.55, 0.36, 0.65, 0.46), "leather": (0.77, 0.36, 0.97, 0.52), "wire": (0.56, 0.31, 0.98, 0.33)}
head_mat = bpy.data.materials["skin_head"]
sandals = clothes.sandals(body, head_mat, BOX["leather"])
watch = clothes.watch([wrap, belt], head_mat, BOX["wire"], BOX["dial"])
cloth = [wrap, tuck, belt, shawl, end, tail, knot]
for obj in cloth:
    p, m = clothes.points(obj.data), obj.data
    c = np.array([q.center[:] for q in m.polygons])
    n = np.array([q.normal[:] for q in m.polygons])
    out = c - np.array([0, -0.045, 0])
    out[:, 2] = 0
    if obj is wrap:
        continue
    if obj is tuck:
        out[:] = (0, 1, 0)
    if obj is knot:
        out = c - c.mean(0)
    if obj is end:
        out[:] = (0, 1, 0)
    if obj is tail:
        out[:] = (0, -1, 0)
    if obj is belt:
        ring = np.stack([np.arctan2(c[:, 1] + 0.045, c[:, 0])], 1)
        far = np.hypot(c[:, 0], c[:, 1] + 0.045)
        out = np.where((far > np.median(far))[:, None], out, 0)
    if (n * out).sum() < 0:
        m.flip_normals()
v, f = [], []
for obj in [body] + [o for o in cloth if o is not end and o is not tail]:  # those two swing
    k = len(v)
    v += [q.co.copy() for q in obj.data.vertices]
    f += [tuple(k + i for i in q.vertices) for q in obj.data.polygons]
tree = BVHTree.FromPolygons(v, f)
still = clothes.tree_of(body, *[o for o in cloth if o is not end and o is not tail])  # cloth: without the arms of the rest pose
rays = np.random.default_rng(2).normal(size=(36, 3))
rays /= np.linalg.norm(rays, axis=1, keepdims=True)


def light(obj, tree, reach=0.12, start=0.003):
    ao = np.ones(len(obj.data.vertices))
    for q in obj.data.vertices:
        up = np.array(q.normal[:])
        way = rays * np.sign(rays @ up)[:, None] + up * 0.2
        o = q.co + q.normal * start
        ao[q.index] = np.mean([tree.ray_cast(o, Vector(d), reach)[0] is None for d in way])
    return ao


data = dict(v=[], n=[], tri=[], uv=[], metric=[], ao=[], kind=[])
count = 0
for kind, obj in enumerate(cloth):
    m = obj.data
    m.calc_loop_triangles()
    loops = np.array([t.loops[:] for t in m.loop_triangles])
    data["v"].append(clothes.points(m))
    data["n"].append(np.array([q.normal[:] for q in m.vertices]))
    data["tri"].append(np.array([t.vertices[:] for t in m.loop_triangles]) + count)
    for key, layer in (("uv", m.uv_layers[0]), ("metric", m.uv_layers["metric"])):
        data[key].append(np.array([d.uv[:] for d in layer.data])[loops])
    data["ao"].append(light(obj, still))
    data["kind"].append(np.full(len(loops), kind))
    count += len(m.vertices)
np.savez(WORK + "/build/cloth.npz", **{k: np.concatenate(a) for k, a in data.items()})
np.save(WORK + "/build/skin_ao.npy", light(body, tree))
tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH"}
print("TRIS", tris)
bpy.ops.wm.save_as_mainfile(filepath=WORK + "/build/dressed.blend")
