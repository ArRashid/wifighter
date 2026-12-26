"""Step 6: joins the parts, makes the head 5 % larger and the whole 3 % smaller, stands him on the floor, bakes the shadows of
nearby parts, sets up the materials for Godot and writes the model. Args: <out.glb> [ao samples, 0: keep the old]."""
import sys
sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from common import *

out, samples = args()[0], int(args()[1]) if len(args()) > 1 else 24
rig = bpy.data.objects["rig"]
for n in ("body", "eyes"):
    bpy.data.objects.remove(bpy.data.objects[n])
for k in list(bpy.data.objects):
    if k.type not in ("MESH", "ARMATURE"):
        bpy.data.objects.remove(k)
SOLE, BIG, TALL = 0.012, 1.05, 0.970  # built 1.70 m tall, he is 1.65 m
pivot = np.array(rig.data.bones["head"].head_local) + [0, 0, -0.03]


def thin(obj, ratio):
    bpy.context.view_layer.objects.active = obj
    d = obj.modifiers.new("d", "DECIMATE"); d.ratio = ratio; d.use_symmetry = True; d.symmetry_axis = "X"
    bpy.ops.object.modifier_move_to_index(modifier="d", index=0)
    bpy.ops.object.modifier_apply(modifier="d")


thin(bpy.data.objects["arms"], 0.56)
thin(bpy.data.objects["feet"], 0.45)
GROUPS = {"face": ["head", "eyeballs", "teeth"], "hair": ["hair", "frame"], "lens": ["lens"], "skin": ["arms", "feet", "sandals"],
        "shirt_muffler_cloth": ["shirt", "trousers_pants", "muffler"]}
normals = {}
for name, members in GROUPS.items():
    for o in bpy.data.objects:
        o.select_set(o.name in members)
    objs = [bpy.data.objects[m] for m in members]
    keys = [k.name for o in objs if o.data.shape_keys for k in o.data.shape_keys.key_blocks[1:]]
    if keys:
        for o in objs:
            if not o.data.shape_keys:
                o.shape_key_add(name="Basis")
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    o = objs[0]
    o.name = o.data.name = name + "_part"
    head = np.zeros(len(o.data.vertices))
    if "head" in o.vertex_groups:
        g = o.vertex_groups["head"].index
        for v in o.data.vertices:
            for q in v.groups:
                if q.group == g:
                    head[v.index] = q.weight
    grow = 1 + (BIG - 1) * head[:, None]
    blocks = [o.data] if not o.data.shape_keys else [*o.data.shape_keys.key_blocks]
    custom = [tuple(c.vector) for c in o.data.corner_normals] if name in ("hair", "face") else None
    for b in blocks:
        co = points(o.data, None if b is o.data else b)
        co = (pivot + (co - pivot) * grow + [0, 0, SOLE]) * TALL
        (b.vertices if b is o.data else b.data).foreach_set("co", co.ravel())
    o.data.vertices.foreach_set("co", points(o.data, blocks[0] if b is not o.data else None).ravel())
    o.data.update()
    if custom:
        o.data.normals_split_custom_set(custom)
    bpy.ops.object.vertex_group_limit_total(limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for b in rig.data.edit_bones:
    if b.name == "head":
        b.tail = Vector(pivot) + (b.tail - Vector(pivot)) * BIG
        b.head = Vector(pivot) + (b.head - Vector(pivot)) * BIG
for b in rig.data.edit_bones:
    if not (b.use_connect and b.parent):
        b.head.z += SOLE
    b.tail.z += SOLE
for b in rig.data.edit_bones:
    if not (b.use_connect and b.parent):
        b.head *= TALL
    b.tail *= TALL
rig.data.edit_bones["Root"].head = (0, 0, 0)
bpy.ops.object.mode_set(mode="OBJECT")
parts = {n: bpy.data.objects[n + "_part"] for n in GROUPS}

for o in parts.values():  # new keys start at 1 since Blender 5: the shadows would be those of all grimaces at once
    for k in (o.data.shape_keys.key_blocks[1:] if o.data.shape_keys else []):
        k.value = 0.0
bpy.context.view_layer.update()
# --- Shadows where parts touch, baked once and multiplied into the pictures ---
if samples:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.world = scene.world or bpy.data.worlds.new("w")
    scene.world.light_settings.distance = 0.09
    scene.render.bake.margin = 6
    for o in parts.values():
        o.data.materials.clear()
    parts["hair"].hide_render = parts["lens"].hide_render = True
    for n in ("face", "skin", "shirt_muffler_cloth"):
        o = parts[n]
        m = bpy.data.materials.new("bake"); m.use_nodes = True
        image = bpy.data.images.new("ao_" + n, 1024, 1024)
        node = m.node_tree.nodes.new("ShaderNodeTexImage"); node.image = image
        m.node_tree.nodes.active = node
        o.data.materials.append(m)
        for q in bpy.data.objects:
            q.select_set(q is o)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.bake(type="AO")
        image.filepath_raw = f"{TEX}/ao_{n.split('_')[-1]}.png"; image.file_format = "PNG"; image.save()
        o.data.materials.clear()
        print("BAKED", n)
    parts["hair"].hide_render = parts["lens"].hide_render = False
for o in parts.values():
    for k in (o.data.shape_keys.key_blocks[1:] if o.data.shape_keys else []):
        k.value = 0.0
count = 0
for n, o in parts.items():
    o.data.calc_loop_triangles()
    count += len(o.data.loop_triangles)
    print("TRIS", n, len(o.data.loop_triangles), "keys", [k.name for k in o.data.shape_keys.key_blocks] if o.data.shape_keys else "-")
print("TRIS all", count)
bpy.ops.wm.save_as_mainfile(filepath=WORK + "/s6_joined.blend")
