"""Step 7: skeleton, face shapes, one mesh for each material, export.
blender -b build/dressed.blend --python finish.py -- <out.glb>   Also writes build/final.blend."""
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import clothes  # noqa: E402
import looks  # noqa: E402
from brushes import smooth  # noqa: E402

WORK = looks.WORK
OUT = sys.argv[sys.argv.index("--") + 1]
HEAD_SIZE = 1.05
D = bpy.data.objects
body, rig = D["body"], D["rig"]
names, weights = clothes.weights_of(body)
skin = clothes.points(body.data)
eyes = np.array(bpy.context.scene["eyes"])

# --- Face shapes from the expression units of MakeHuman -------------------------------
SHAPES = {
    "blink": {"eye-left-closure": 1.0, "eye-right-closure": 1.0},
    "mouth_open": {"mouth-open": 0.72, "mouth-corner-puller": -0.15},
    "smile": {"mouth-corner-puller": 0.55, "mouth-elevation": 0.25, "eye-left-slit": 0.45, "eye-right-slit": 0.45, "mouth-open": 0.12},
    "angry": {"eyebrows-left-down": 1.0, "eyebrows-right-down": 1.0, "eye-left-slit": 0.35, "eye-right-slit": 0.35, "nose-compression": 0.6,
              "mouth-corner-puller": -0.6, "mouth-compression": 0.5, "mouth-depression": 0.35},
    "pain": {"eye-left-closure": 0.75, "eye-right-closure": 0.75, "eyebrows-left-inner-up": 0.45, "eyebrows-right-inner-up": 0.45, "nose-compression": 0.5,
             "mouth-retraction": 0.6, "mouth-open": 0.45, "mouth-corner-puller": -0.5, "neck-platysma": 0.6},
}
keys = body.data.shape_keys.key_blocks


def key_points(block):
    a = np.empty(len(block.data) * 3)
    block.data.foreach_get("co", a)
    return a.reshape(-1, 3)


base = key_points(keys[0])
moves = {}
for name, parts_ in SHAPES.items():
    total = np.zeros_like(base)
    for unit, share in parts_.items():
        total += (key_points(keys["u:" + unit]) - base) * share
    # Only the face moves, not the scalp nor the neck behind the ears.
    face = (1 - smooth(0.050, 0.080, base[:, 2] - eyes[2])) * (1 - smooth(0.055, 0.085, base[:, 1] - eyes[1]))
    moves[name] = total * face[:, None]
body.shape_key_clear()
body.data.vertices.foreach_set("co", base.ravel())

# --- Teeth: an old mouth with gaps, light enough for a phone ----------------------------
teeth, tongue = D["teeth"], D["tongue"]
for part in (teeth, tongue):
    part.hide_render = False
    part.modifiers.clear()
    if part.data.shape_keys:
        part.shape_key_clear()
def tooth(form, a, wide, top, low, arch=(0.0265, 0.036), front=-0.1290):
    """One tooth on the bow of the jaw: a rounded front, sides and cutting edge."""
    c = Vector((arch[0] * np.sin(a), front + arch[1] * (1 - np.cos(a)), 0))
    out = Vector((np.sin(a) / arch[0], -np.cos(a) / arch[1], 0)).normalized()
    side = Vector((-out.y, out.x, 0))
    rows = []
    for t in (0, 0.45, 0.85, 1.0):
        row = []
        for s, deep in ((-1, 0.0050), (-0.92, 0.0012), (0, 0.0), (0.92, 0.0012), (1, 0.0050)):
            k = wide / 2 * s * (0.86 + 0.14 * np.sin(min(t * 1.3, 1) * np.pi / 2))
            row.append(form.verts.new(c + side * k - out * (deep + 0.0012 * t * t + (0.0012 if t == 1 else 0)) + Vector((0, 0, top + (low - top) * t))))
        rows.append(row)
    for r in range(3):
        for i in range(4):
            form.faces.new((rows[r][i], rows[r][i + 1], rows[r + 1][i + 1], rows[r + 1][i]))
    form.faces.new(rows[3])
    q = [f for f in form.faces if f.verts[0] in rows[0] or f.verts[0] in rows[1] or f.verts[0] in rows[2] or f.verts[0] in rows[3]]
    for f in q:
        f.normal_update()
    if sum(f.normal.dot(out) for f in q[:12]) < 0:
        bmesh.ops.reverse_faces(form, faces=q)


form = bmesh.new()
MOUTH = 1.4790
rng = np.random.default_rng(7)
for row, gaps, step in ((1, (2, 7), 0.285), (-1, (1, 4, 5, 8), 0.255)):
    if row < 0:
        UPPER = len(form.verts)
    for k in range(10):
        if k in gaps:
            continue
        a = (k - 4.5) * step
        edge = MOUTH + (-0.0018 if row > 0 else -0.0022) + rng.normal(0, 0.0005)
        tooth(form, a + rng.normal(0, 0.012), 0.0073 if row > 0 else 0.0062, edge + row * 0.0095, edge, front=-0.1290 if row > 0 else -0.1268)
for f in form.faces:
    f.smooth = True
layer = form.loops.layers.uv.new(teeth.data.uv_layers[0].name)
new = bpy.data.meshes.new("teeth")
form.to_mesh(new)
form.free()
teeth.data = new
for part, share in ((tongue, 0.3),):
    m = part.modifiers.new("less", "DECIMATE")
    m.ratio = share
    bpy.context.view_layer.objects.active = part
    bpy.ops.object.modifier_apply(modifier="less")
BOX = {"teeth": (0.54, 0.55, 0.74, 0.75), "tongue": (0.77, 0.55, 0.97, 0.75)}
head_mat = bpy.data.materials["skin_head"]
for part in (teeth, tongue):
    b = BOX[part.name]
    for d in part.data.uv_layers[0].data:
        d.uv = ((b[0] + b[2]) / 2, (b[1] + b[3]) / 2)
    part.data.materials.clear()
    part.data.materials.append(head_mat)
# A dark bag behind the teeth, seen from inside: without it one looks through the open mouth.
form = bmesh.new()
bmesh.ops.create_uvsphere(form, u_segments=14, v_segments=8, radius=1)
for v in form.verts:
    v.co = Vector((v.co.x * 0.038, -0.095 + v.co.y * 0.048, 1.477 + v.co.z * 0.030))
bmesh.ops.delete(form, geom=[f for f in form.faces if f.calc_center_median().y < -0.110], context="FACES")
bmesh.ops.recalc_face_normals(form, faces=form.faces)
middle = Vector((0, -0.095, 1.477))
if sum((f.calc_center_median() - middle).dot(f.normal) for f in form.faces) > 0:
    bmesh.ops.reverse_faces(form, faces=form.faces)
layer = form.loops.layers.uv.new(teeth.data.uv_layers[0].name)
for f in form.faces:
    f.smooth = True
    for l in f.loops:
        l[layer].uv = (0.80, 0.58)
bag_mesh = bpy.data.meshes.new("bag")
form.to_mesh(bag_mesh)
form.free()
bag_mesh.materials.append(head_mat)
bag = bpy.data.objects.new("bag", bag_mesh)
bpy.context.scene.collection.objects.link(bag)
jaw = moves["mouth_open"][(np.linalg.norm(base - (0, base[:, 1].min(), eyes[2] - 0.098), axis=1)).argsort()[:40]]
chin_point = np.nonzero((np.abs(base[:, 0]) < 0.012) & (np.abs(base[:, 2] - (eyes[2] - 0.097)) < 0.006) & (base[:, 1] < eyes[1]))[0]
jaw_move = moves["mouth_open"][chin_point].mean(0)
print("JAW", jaw_move.round(4))

# --- Hidden skin goes: hips and thighs under the dhoti -------------------------------------
arm_like = sum(weights[:, k] for k, n in enumerate(names) if n.startswith(("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky")))
hidden = (base[:, 2] < 0.955) & (base[:, 2] > 0.515) & (arm_like < 0.05)

# ... and what lies well under the shawl, and the undersides of the feet in the sandals.
shawl_tree = clothes.tree_of(D["shawl"])
for q in body.data.vertices:
    if 1.05 < q.co.z < 1.40 and arm_like[q.index] < 0.02:
        side = q.normal.cross(Vector((0.3, 0.1, 0.9))).normalized() * 0.032
        up = q.normal.cross(side).normalized() * 0.032
        if all(shawl_tree.ray_cast(q.co + d - q.normal * 0.004, q.normal, 0.06)[0] is not None for d in (side, -side, up, -up, side * 0)):
            hidden[q.index] = True
    if q.co.z < 0.009 and q.normal.z < -0.75:
        hidden[q.index] = True


def set_group(obj, name, value=1.0):
    obj.vertex_groups.clear()
    g = obj.vertex_groups.new(name=name)
    g.add(list(range(len(obj.data.vertices))), value, "REPLACE")


for name in ("eyes", "glasses", "lens", "hair", "teeth", "tongue", "bag"):
    set_group(D[name], "head")

# --- Four bones at most, only real ones ---------------------------------------------------
bones = {b.name for b in rig.data.bones}
w = weights.copy()
w[:, [k for k, n in enumerate(names) if n not in bones]] = 0
# Softer shoulders: the thin arm must not break off when it swings to the front.
edges = clothes.edges_of(body.data)
joint = np.zeros(len(base))
for side in ("l", "r"):
    b = rig.data.bones["upperarm_" + side]
    joint = np.maximum(joint, 1 - smooth(0.07, 0.19, np.linalg.norm(base - np.array(b.head_local), axis=1)))
    b = rig.data.bones["thigh_" + side]
w = clothes.relax(w, edges, 0.6 * joint, 22)
body.vertex_groups.clear()
clothes.give_weights(body, names, w, bones)

for name, move in moves.items():
    if not body.data.shape_keys:
        body.shape_key_add(name="Basis")
    block = body.shape_key_add(name=name)
    block.data.foreach_set("co", (base + move).ravel())

# Hairs follow the skin below their root; teeth and tongue the jaw.
from mathutils.kdtree import KDTree  # noqa: E402
tree = KDTree(len(base))
for k, q in enumerate(base):
    tree.insert(q, k)
tree.balance()
roots = np.load(WORK + "/build/hair_roots.npy")
near = [[(k, 1 / (far + 1e-4)) for _, k, far in tree.find_n(Vector(r), 4)] for r in roots]


def shapes_of(obj, move_of):
    p = clothes.points(obj.data)
    obj.shape_key_add(name="Basis")
    for name in moves:
        obj.shape_key_add(name=name).data.foreach_set("co", (p + move_of(name, p)).ravel())


shapes_of(D["hair"], lambda name, p: np.array([sum(moves[name][k] * f for k, f in n) / sum(f for _, f in n) for n in near]))
OPEN = {"mouth_open": 1.0, "smile": 0.16, "pain": 0.62}
is_low = (np.arange(len(teeth.data.vertices)) >= UPPER).astype(float)[:, None]
shapes_of(teeth, lambda name, p: is_low * jaw_move * OPEN.get(name, 0))
shapes_of(tongue, lambda name, p: np.tile(jaw_move * 0.8 * OPEN.get(name, 0), (len(p), 1)))

shapes_of(bag, lambda name, p: smooth(1.482, 1.460, p[:, 2])[:, None] * jaw_move * OPEN.get(name, 0))

form = bmesh.new()
form.from_mesh(body.data)
form.verts.ensure_lookup_table()
bmesh.ops.delete(form, geom=[f for f in form.faces if all(hidden[v.index] for v in f.verts)], context="FACES")
form.to_mesh(body.data)
form.free()

# --- One object for each material ------------------------------------------------------------
for obj in D:
    if obj.type == "MESH":
        for layer in list(obj.data.uv_layers)[1:]:
            obj.data.uv_layers.remove(layer)
        obj.data.uv_layers[0].name = "UVMap"


def join(target, others):
    bpy.ops.object.select_all(action="DESELECT")
    for o in [target] + others:
        o.select_set(True)
        o.hide_set(False)
    bpy.context.view_layer.objects.active = target
    bpy.ops.object.join()


join(teeth, [tongue, bag, D["eyes"], D["sandals"], D["watch"]])
teeth.name = "details"
D["dhoti"].name = "wrap"
join(D["wrap"], [D["tuck"], D["knot"], D["belt"], D["shawl"], D["shawl_end"], D["dhoti_tail"]])
D["wrap"].name = "clothes_khadi"
join(D["lens"], [D["glasses"]])
meshes = [body, D["details"], D["hair"], D["lens"], D["clothes_khadi"]]

# --- Head a little larger, everything up by the thickness of the soles ------------------------
pivot = np.array([0, eyes[1] + 0.085, eyes[2] - 0.125])


def grow(p):
    k = smooth(-0.135, -0.085, p[:, 2] - eyes[2]) * (np.abs(p[:, 0]) < 0.13)
    return p + (p - pivot) * (HEAD_SIZE - 1) * k[:, None] + (0, 0, 0.012)


for obj in meshes:
    if obj.data.shape_keys:
        for block in obj.data.shape_keys.key_blocks:
            block.data.foreach_set("co", grow(key_points(block)).ravel())
    obj.data.vertices.foreach_set("co", grow(clothes.points(obj.data)).ravel())
    obj.data.update()
    obj.matrix_world.identity()
    for m in list(obj.modifiers):
        obj.modifiers.remove(m)
    m = obj.modifiers.new("Armature", "ARMATURE")
    m.object = rig
    obj.parent = rig
    obj.matrix_parent_inverse.identity()
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for b in rig.data.edit_bones:
    b.head.z += 0.012 if b.name != "Root" else 0
    b.tail.z += 0.012
    if b.name == "head":
        b.tail = b.head + (b.tail - b.head) * HEAD_SIZE
bpy.ops.object.mode_set(mode="OBJECT")
rig.name = "gandhi"

looks.dress_all(jpeg=True)
tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes}
print("FINAL", tris, sum(tris.values()), "materials", len({m.name for o in meshes for m in o.data.materials}))
bpy.ops.wm.save_as_mainfile(filepath=WORK + "/build/final.blend")
bpy.ops.object.select_all(action="DESELECT")
for o in meshes + [rig]:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_skins=True,
                          export_morph=True, export_morph_normal=True, export_tangents=False, export_influence_nb=4, export_image_format="AUTO",
                          export_def_bones=False, export_apply=False)
print("SIZE", round(os.path.getsize(OUT) / 1e6, 2), "MB")
