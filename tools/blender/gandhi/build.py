"""Step 3: puts the man together: one skin with two pictures (head, body), eyes, glasses, hair, later clothes.
blender -b build/sculpt.blend --python build.py   Writes build/built.blend and build/skin.npz for paint.py."""
import json
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import parts  # noqa: E402
from brushes import Head  # noqa: E402

WORK = os.environ.get("GANDHI_WORK", os.path.abspath(__file__ + "/../../../../art_source/work/gandhi").replace("\\", "/"))
# Places in the head picture: u0, v0, u1, v1.
BOX = {"eye_l": (0.54, 0.78, 0.76, 1.0), "eye_r": (0.77, 0.78, 0.99, 1.0), "teeth": (0.54, 0.55, 0.74, 0.75),
       "tongue": (0.77, 0.55, 0.97, 0.75), "wire": (0.56, 0.31, 0.98, 0.33), "mouth": (0.54, 0.02)}
HAIR = [(k / 8 + 0.002, 0.01, (k + 1) / 8 - 0.002, 0.99) for k in range(8)]


def material(name):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    return m


head_mat, body_mat = material("skin_head"), material("skin_body")
hair_mat, lens_mat, cloth_mat = material("hair"), material("lens"), material("cloth_khadi")

body = bpy.data.objects["body"]
mesh = body.data
head = Head(bpy.context.scene["eyes"], 0)

# --- Only the skin stays; its two parts get their own picture -------------------
k = body.vertex_groups["body"].index
is_body = np.array([any(g.group == k for g in v.groups) for v in mesh.vertices])
uv = np.empty(len(mesh.loops) * 2)
mesh.uv_layers.active.data.foreach_get("uv", uv)
uv = uv.reshape(-1, 2)
mesh.materials.clear()
mesh.materials.append(head_mat)
mesh.materials.append(body_mat)
raw = mesh.uv_layers.new(name="raw")
raw.data.foreach_set("uv", uv.ravel())
mesh.uv_layers.active_index = 0
layer = mesh.uv_layers[0]
gone = np.zeros(len(mesh.polygons), bool)
new = uv.copy()
for p in mesh.polygons:
    l = list(p.loop_indices)
    c = uv[l].mean(0)
    high = np.mean([mesh.vertices[i].co.z for i in p.vertices]) > 1.42
    if not all(is_body[i] for i in p.vertices) or (high and c[0] < 0.16 and 0.54 < c[1] < 0.64):
        gone[p.index] = True
    elif high and c[0] > 0.64 and 0.145 < c[1] < 0.82:
        p.material_index = 0
        new[l] = (uv[l] - (0.641, 0.149)) * 1.465 + (0.004, 0.01)
    elif high and c[0] > 0.757 and c[1] < 0.14:
        p.material_index = 0
        new[l] = (uv[l] - (0.758, 0.012)) * 1.2 + BOX["mouth"]
    else:
        p.material_index = 1
layer.data.foreach_set("uv", new.ravel())
import bmesh  # noqa: E402
form = bmesh.new()
form.from_mesh(mesh)
form.faces.ensure_lookup_table()
bmesh.ops.delete(form, geom=[form.faces[i] for i in np.nonzero(gone)[0]], context="FACES")
form.to_mesh(mesh)
form.free()
mesh.shade_smooth()
for m in list(body.modifiers):
    if m.type == "MASK":
        body.modifiers.remove(m)
for name in ("teeth", "tongue"):
    bpy.data.objects[name].hide_render = True

v = np.array([p.co[:] for p in mesh.vertices])
faces = [tuple(p.vertices) for p in mesh.polygons]
skin = parts.Skin(head, v, faces)
# Where the arm of the glasses lies: the notch above the front of the ear.
h = head.to(v)
s = (h[:, 0] > 7.0) & (h[:, 2] > -10.5) & (h[:, 1] > 0.2) & (h[:, 1] < 3)
hit, _ = skin.close((8.0, 0.9, -7.6))
skin.ear = (hit[0] + 0.15, 1.45, -7.7)
skin.lip = skin.at(0.0, -5.9)[0][2]
print('LIP', skin.lip)

old = bpy.data.objects["eyes"]
e = head.to(np.array([p.co[:] for p in old.data.vertices]))
bpy.data.objects.remove(old)
soup = parts.Soup()
for side, box in ((1, "eye_l"), (-1, "eye_r")):
    q = e[e[:, 0] * side > 0]
    c, r = (q.max(0) + q.min(0)) / 2, (q[:, 1].max() - q[:, 1].min()) / 2
    c[2] = q[:, 2].max() - r
    parts.eye(soup, c, r * 0.965, BOX[box])
    eye_at, eye_r = np.array([abs(c[0]), c[1], c[2]]), r
    print("EYE", c.round(2), round(r, 3))
soup.make("eyes", head, head_mat)
wire, lens = parts.Soup(), parts.Soup()
# Wire and glass share a picture (lens.png): metal below, glass above.
parts.glasses(skin, wire, lens, (0.05, 0.05, 0.95, 0.2), (0.05, 0.35, 0.65, 0.95))
wire.make("glasses", head, lens_mat)
lens.make("lens", head, lens_mat)
hair = parts.Soup()
parts.moustache(skin, hair, HAIR[:5])
parts.brows(skin, hair, HAIR[5:])
hair.make("hair", head, hair_mat, True)
np.save(WORK + "/build/hair_roots.npy", head.back(np.array(hair.root)))

# --- How much light reaches each point, and which points belong to the limbs ---------
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
rng = np.random.default_rng(1)
rays = rng.normal(size=(40, 3))
rays /= np.linalg.norm(rays, axis=1, keepdims=True)
tree = BVHTree.FromPolygons([p.co for p in mesh.vertices], faces)
ao = np.ones(len(mesh.vertices))
for p in mesh.vertices:
    up = np.array(p.normal[:])
    way = rays * np.sign(rays @ up)[:, None] + up * 0.15
    start = p.co + p.normal * 0.0015
    seen = sum(1.0 if tree.ray_cast(start, Vector(d), 0.10)[0] is None else 0.0 for d in way)
    ao[p.index] = seen / len(rays)
limb = {}
for word in ("arm", "hand_", "leg", "foot"):
    names = {"arm": ("upperarm", "lowerarm"), "hand_": ("hand", "index", "middle", "ring", "pinky", "thumb"), "leg": ("thigh", "calf"), "foot": ("foot", "ball")}[word]
    ids = {g.index for g in body.vertex_groups if g.name.startswith(names) and g.name[-2:] in ("_l", "_r")}
    limb[word] = np.array([sum(g.weight for g in p.groups if g.group in ids) for p in mesh.vertices])

# --- For paint.py -----------------------------------------------------------------
mesh.calc_loop_triangles()
n = np.array([p.normal[:] for p in mesh.vertices])
tri = np.array([t.vertices[:] for t in mesh.loop_triangles])
loops = np.array([t.loops[:] for t in mesh.loop_triangles])
mat = np.array([t.material_index for t in mesh.loop_triangles])
get = lambda name: np.array([d.uv[:] for d in mesh.uv_layers[name].data])  # noqa: E731
np.savez(WORK + "/build/skin.npz", v=v, n=n, tri=tri, mat=mat, uv=get(mesh.uv_layers[0].name)[loops], raw=get("raw")[loops],
         eyes=head.c, box=json.dumps(BOX), eye_at=eye_at, eye_r=eye_r, ao=ao, **{'limb_' + k.strip('_'): w for k, w in limb.items()})
tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH"}
print("TRIS", tris)
bpy.ops.wm.save_as_mainfile(filepath=WORK + "/build/built.blend")
