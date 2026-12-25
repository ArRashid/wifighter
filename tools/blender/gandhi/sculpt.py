"""Step 2: turns the raw body into the man of the photographs. blender -b build/base.blend --python sculpt.py
All numbers are measured on the pictures in work/gandhi/ref (cm, see brushes.py). Writes build/sculpt.blend."""
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brushes import Brush, Head, fall, polyline, smooth  # noqa: E402

WORK = os.environ.get("GANDHI_WORK", os.path.abspath(__file__ + "/../../../../art_source/work/gandhi").replace("\\", "/"))
body, eyes = bpy.data.objects["body"], bpy.data.objects["eyes"]


def points(obj):
    data = obj.data.shape_keys.key_blocks[0].data if obj.data.shape_keys else obj.data.vertices
    a = np.empty(len(data) * 3)
    data.foreach_get("co", a)
    return a.reshape(-1, 3)


def write(obj, new):
    keys = obj.data.shape_keys
    if keys:
        by = new - points(obj)
        for block in keys.key_blocks:
            a = np.empty(len(new) * 3)
            block.data.foreach_get("co", a)
            block.data.foreach_set("co", (a.reshape(-1, 3) + by).ravel())
    obj.data.vertices.foreach_set("co", new.ravel())
    obj.data.update()


def group(obj, name):
    k = obj.vertex_groups[name].index
    w = np.zeros(len(obj.data.vertices))
    for v in obj.data.vertices:
        for g in v.groups:
            if g.group == k:
                w[v.index] = g.weight
    return w


def neighbours(obj):
    e = np.empty(len(obj.data.edges) * 2, int)
    obj.data.edges.foreach_get("vertices", e)
    return e.reshape(-1, 2)


def relax(p, edges, weight, times=1):
    """Smooths where weight says."""
    for _ in range(times):
        total, count = np.zeros_like(p), np.zeros(len(p))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(total, edges[:, a], p[edges[:, b]])
            np.add.at(count, edges[:, a], 1)
        p = p + (total / np.maximum(count, 1)[:, None] - p) * weight[:, None]
    return p


p = points(body)
e = points(eyes)
head = Head(e.mean(0), 0)
# His gentle smile belongs to the resting face.
keys = body.data.shape_keys.key_blocks
for name, weight in (("mouth-corner-puller", 1.15), ("mouth-elevation", 0.12), ("mouth-open", 0.025), ("eye-left-slit", 0.10), ("eye-right-slit", 0.10), ("eye-left-opened-up", 0.32), ("eye-right-opened-up", 0.32),
                     ("eyebrows-left-inner-up", 0.25), ("eyebrows-right-inner-up", 0.25), ("eyebrows-left-up", 0.30), ("eyebrows-right-up", 0.30)):
    a = np.empty(len(p) * 3)
    keys["u:" + name].data.foreach_get("co", a)
    p = p + (a.reshape(-1, 3) - points(body)) * weight
h, he = head.to(p), head.to(e)
masks = {"ears": np.clip(group(body, "ears"), 0, 1)}
edges = neighbours(body)
masks["ears"] = np.clip(relax(masks["ears"][:, None].repeat(3, 1), edges, np.full(len(p), 0.5), 3)[:, 0] * 1.3, 0, 1) * (np.abs(h[:, 0]) > 5.5)
masks["skin"] = 1 - masks["ears"]
masks["front"] = (h[:, 2] > -9).astype(float)
masks["upper"] = 1.0 - smooth(-6.9, -7.05, h[:, 1])  # upper lip side of the mouth

b = Brush()
# Skull: broad high dome, narrower face below.
b.move((6.6, 5.5, -7.0), (0.35, 0.2, 0), (5, 5, 7), mask="skin")
b.move((0, 9.5, -2.0), (0, 0.1, 0.35), (6, 4, 5))
b.move((4.8, 7.0, 0.5), (0.25, 0.1, 0.1), (3, 4, 5))
b.move((5.6, -7.4, -4.5), (-0.25, 0.1, 0), (3, 4, 5), mask="skin")
# Hollow temples and cheeks, high cheek bones.
b.move((6.6, 1.2, -3.0), (-0.35, 0, 0), (2.2, 2.4, 3), mask="skin")
b.move((5.2, -2.0, -1.0), (0.3, 0.1, 0.35), (2.2, 1.6, 2.6), mask="skin")
b.move((4.7, -5.2, -1.2), (-0.42, 0, -0.62), (1.9, 2.3, 2.8), mask="skin")
# Eyes further apart, set deep below the brow.
b.move((3.05, -0.1, 0), (0.30, 0.0, -0.12), (2.6, 2.0, 3))
b.move((3.2, 1.55, 0.9), (0.15, -0.16, 0.34), (3.0, 1.2, 2.2))
b.move((0, 1.5, 1.4), (0, 0, 0.25), (1.6, 1.6, 2))
# Nose: long, broad, with a heavy tip that hangs over the lip.
b.move((0, -2.0, 2.4), (0, 0, 0.50), (1.5, 2.0, 2.5))
b.move((0.9, -2.4, 2.0), (0.22, 0, 0.1), (1.0, 2.2, 1.6))
b.move((0, -4.1, 3.4), (0, -0.86, 0.02), (1.5, 1.4, 2.0))
b.move((0, -3.0, 3.2), (0, 0.1, 0.30), (1.4, 1.3, 1.8))
b.move((0, -4.9, 2.4), (0, -0.30, 0.10), (1.0, 0.8, 1.4))
b.scale((0, -4.2, 3.4), (1.34, 1.0, 1.0), (2.1, 1.7, 2.4))
b.move((1.5, -4.2, 1.7), (0.50, 0.22, 0.12), (0.9, 1.1, 1.5))
# The cheek hangs over the fold that runs from the nose round the mouth.
b.move((3.9, -4.0, 1.0), (0.05, 0.0, 0.42), (1.7, 1.6, 2.2))
# The smile lifts the cheeks towards the eyes.
b.move((4.2, -2.7, 0.8), (0.15, 0.38, 0.42), (1.9, 1.5, 2.4))
b.move((0.75, -5.0, 3.1), (0.24, 0.10, 0.0), (0.9, 0.9, 1.4))  # a blunt tip
# The wings stand off from the tip.
b.move((1.15, -4.35, 3.0), (-0.05, 0.0, -0.20), (0.55, 1.0, 1.0))
# The crown is flat, the temples broad (outline laid over the photograph of 1944).
b.move((0, 11.0, -4.0), (0, -1.0, 0), (12, 9.5, 16))
b.move((0, 4.0, -18.5), (0, 0.0, 1.7), (11, 11, 9), mask="skin")
b.move((0, 9.0, -13.5), (0, -1.5, 0.9), (11, 6.5, 8.5))
b.move((6.2, 5.4, -4.0), (0.62, 0, 0.1), (4.5, 4.0, 6.5), mask="skin")
b.move((6.3, 1.0, -1.6), (-0.28, 0, -0.1), (1.8, 1.7, 2.4), mask="skin")
b.move((2.95, -5.7, 1.4), (0, 0, -0.22), (0.9, 1.5, 1.6))
# Few teeth: the upper lip falls in, the lower lip and the chin come forward.
b.move((0, -6.4, 1.8), (0, 0.32, -0.42), (2.8, 1.6, 2.2))
b.move((0, -7.7, 1.4), (0, 0.10, 0.10), (2.3, 0.9, 1.8))
b.move((2.4, -7.0, 0.6), (0.42, 0.36, -0.10), (1.5, 1.3, 1.8))
b.move((0, -9.8, 0.9), (0, -0.20, 0.85), (2.6, 1.5, 2.4))
b.move((2.8, -9.6, 0.0), (0.12, -0.10, 0.2), (2.0, 1.5, 2.6))
b.move((0, -8.7, 0.9), (0, 0.05, -0.15), (2.4, 0.6, 1.6))
# --- The trunk of a thin old man: flat chest, hollow belly, narrow hips, bent upper back. ---
b.move((9.0, -34.5, 0), (0, -0.5, -0.9), (6.5, 6, 6))
b.move((0, -51, 0), (0, 0, -1.7), (11, 10, 9))
b.move((13.5, -51, -10), (-1.5, 0, 0), (5, 8, 12))
b.move((16.5, -66, -10), (-2.6, 0, 0), (6, 11, 13))
b.move((7, -66, -20), (0, 0, 2.2), (8, 9, 7))
b.move((0, -21, -21), (0, 0.4, -1.3), (13, 11, 9))
b.move((14, -38, -10), (-0.6, 0, 0), (4, 9, 12))
b.move((4.4, -18.8, -4), (0, 0.1, -0.8), (3.0, 1.6, 4))
b.move((13.5, -19.6, -5), (-0.2, 0, -1.0), (4.0, 2.4, 4))
b.move((10, -17.3, -5), (0, 0.35, 0.8), (8.0, 1.3, 3))
# Neck: thin, with an Adam's apple.
b.move((5.0, -10.5, -9), (-0.45, 0, 0), (2.4, 4.5, 6), mask="skin")
b.move((0, -13.2, -4.5), (0, 0, 0.65), (1.5, 1.5, 3))
b.move((2.6, -13.5, -5), (0, 0, -0.55), (1.6, 3.5, 3))
h = b.run(h, masks)
# The eye balls move as a whole.
for side in (1, -1):
    s = he[:, 0] * side > 0
    c = he[s].mean(0, keepdims=True)
    he[s] += b.run(c)[0] - c[0]
# Ears: large, standing out, opened to the front, with long lobes.
s = Brush()
s.scale((7.6, -2, -8.5), (1.05, 1.10, 1.10), 9, mask="ears")
s.turn((7.4, -1.5, -8.2), (0, 1, 0), -32, 8, mask="ears")
s.move((8.0, -1.5, -8.5), (0.1, 0.35, 0), 9, mask="ears")
s.move((8.2, 1.0, -9), (0.35, 0.05, 0), (3, 3, 5), mask="ears")
s.move((8.2, -5.2, -8.6), (0.1, -0.35, 0.1), (3, 1.8, 3), mask="ears")
h = s.run(h, masks)
# No crease or thorn where the ear grows out of the head.
seam = np.clip(4 * masks["ears"] * (1 - masks["ears"]), 0, 1) * smooth(-0.5, 0.8, h[:, 1])
h = relax(h, edges, 0.5 * seam, 8)

# Thin limbs: every slice shrinks to its bone, the joints stay thick.
rig = bpy.data.objects["rig"]
for side in ("l", "r"):
    for bone, thin, joint in (("upperarm", 0.84, 0.98), ("lowerarm", 0.85, 0.98), ("thigh", 0.80, 0.94), ("calf", 0.82, 0.96)):
        rest = rig.data.bones[f"{bone}_{side}"]
        a, z = head.to([rest.head_local, rest.tail_local])
        way, long = (z - a) / np.linalg.norm(z - a), np.linalg.norm(z - a)
        w = group(body, f"{bone}_{side}")
        t = (h - a) @ way
        k = np.clip(t / long, 0, 1)
        near_end = 1 - np.minimum(smooth(0.02, 0.28, k), 1 - smooth(0.80, 0.99, k)) if bone != "upperarm" else 1 - np.minimum(smooth(-0.1, 0.22, k), 1 - smooth(0.80, 0.99, k))
        factor = thin + (joint - thin) * near_end
        axis = a + t[:, None] * way
        # Muscles hang on the bone: keep the middle of the slice, not the bone line.
        middle = np.array([np.average((h - axis)[(w > 0.5) & (abs(k - x) < 0.12)], axis=0) for x in np.linspace(0, 1, 9)])
        shift = np.stack([np.interp(k, np.linspace(0, 1, 9), middle[:, i]) for i in range(3)], 1)
        core = axis + shift * 0.8
        h = h + (core - h) * ((1 - factor) * w)[:, None]

p = head.back(h)
write(body, p)
write(eyes, head.back(he))
# The bald head is what stands against the light: twice as fine there.
import bmesh  # noqa: E402
form = bmesh.new()
form.from_mesh(body.data)
inside = lambda f: (lambda q: abs(q[0]) < 8.6 and (q[1] > 2.6 or (q[2] < -9.5 and q[1] > -4.5)))(head.to([f.calc_center_median()])[0])  # noqa: E731
skull = body.vertex_groups["body"].index
deform = form.verts.layers.deform.active
fine = [f for f in form.faces if inside(f) and all(skull in v[deform] for v in f.verts)]
cut = {x for f in fine for x in f.edges}
bmesh.ops.subdivide_edges(form, edges=list(cut), cuts=1, use_grid_fill=True, smooth=0.9)
form.to_mesh(body.data)
form.free()
q = points(body)
g = head.to(q)
soft = smooth(2.6, 4.2, g[:, 1] + 1.6 * np.clip(-g[:, 2] - 9, 0, 3)) * group(body, "body") * (np.abs(g[:, 0]) < 8.4) * (g[:, 1] > -5)
fine_edges = neighbours(body)
for _ in range(6):
    q = relax(q, fine_edges, 0.5 * soft)
    q = relax(q, fine_edges, -0.52 * soft)
write(body, q)
bpy.context.scene["eyes"] = list(head.c)
# Teeth and tongue go where the mouth went.
for name in ("teeth", "tongue"):
    part = bpy.data.objects[name]
    q = head.to(points(part)) + (0, 0.25, -0.35)
    write(part, head.back(q))
bpy.ops.wm.save_as_mainfile(filepath=WORK + "/build/sculpt.blend")
