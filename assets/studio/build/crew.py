"""Builds the people in the studio: the anchor with his moves, and two camera operators.

blender -b --python crew.py -- <assets/studio folder>
Writes crew.glb (anchor with skeleton, operators in a fixed pose) and crew.png (one picture for all).
"""
import math
import os
import sys

import bpy
from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import people as p  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
S, C = math.sin, math.cos
RATE = 30
BASE = {"eyes": "low-poly", "eyebrows": "eyebrow001"}
## Triangles each part may keep.
KEEP = {"body": 3000, "clothes": 2300, "hair": 1000, "shoes": 300}


def add_jaw(who):
    """A bone that opens the mouth, with weights taken from the MakeHuman expression."""
    keys = who.body.data.shape_keys.key_blocks
    rest, wide = keys["Basis"].data, keys["mouth-open"].data
    move = [(b.co - a.co).length for a, b in zip(rest, wide)]
    most = max(move)
    head = who.rest["head"].translation
    bpy.context.view_layer.objects.active = who.rig
    bpy.ops.object.mode_set(mode="EDIT")
    bone = who.rig.data.edit_bones.new("jaw")
    bone.head = head + Vector((0, 0.0, 0.035))
    bone.tail = head + Vector((0, -0.1, -0.01))
    bone.parent = who.rig.data.edit_bones["head"]
    bpy.ops.object.mode_set(mode="OBJECT")
    group = who.body.vertex_groups.new(name="jaw")
    top = who.body.vertex_groups["head"]
    for k, amount in enumerate(move):
        share = min(1.0, amount / most * 1.25)
        if share > 0.03:
            group.add([k], share, "REPLACE")
            top.add([k], 1.0 - share, "REPLACE")
    who.rest["jaw"] = who.rig.data.bones["jaw"].matrix_local.copy()


def make_solid(who, cut=None, posed=False):
    """Joins all parts into one light mesh. Parts held by a bone get its weight."""
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    done = []
    for kind, obj in [("body", who.body)] + list(who.parts.items()):
        if obj.type != "MESH":
            continue
        skin = [m for m in obj.modifiers if m.type == "ARMATURE"]
        for m in skin:
            m.show_viewport = posed
        graph.update()
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(graph), preserve_all_data_layers=True, depsgraph=graph)
        new = p.link(bpy.data.objects.new(kind, mesh))
        new.matrix_world = obj.matrix_world.copy()
        for g in obj.vertex_groups:
            new.vertex_groups.new(name=g.name)
        if obj.parent_type == "BONE":
            new.vertex_groups.clear()
            new.vertex_groups.new(name=obj.parent_bone).add(range(len(mesh.vertices)), 1.0, "REPLACE")
        if cut is not None:
            import bmesh
            form = bmesh.new()
            form.from_mesh(mesh)
            bmesh.ops.delete(form, geom=[f for f in form.faces if (new.matrix_world @ f.calc_center_median()).z < cut], context="FACES")
            form.to_mesh(mesh)
            form.free()
        mesh.calc_loop_triangles()
        count = len(mesh.loop_triangles)
        if count > KEEP.get(kind, 260):
            fewer = new.modifiers.new("fewer", "DECIMATE")
            fewer.ratio = KEEP.get(kind, 260) / count
            fewer.use_collapse_triangulate = True
            bpy.context.view_layer.objects.active = new
            bpy.ops.object.modifier_apply(modifier="fewer")
        for face in new.data.polygons:
            face.use_smooth = True
        done.append(new)
    for obj in [who.body] + list(who.parts.values()):
        bpy.data.objects.remove(obj)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in done:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = done[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    solid = bpy.context.view_layer.objects.active
    if posed:
        solid.vertex_groups.clear()
        bpy.data.objects.remove(who.rig)
    else:
        bones = {b.name for b in who.rig.data.bones}
        for g in list(solid.vertex_groups):
            if g.name not in bones:
                solid.vertex_groups.remove(g)
        bpy.ops.object.vertex_group_limit_total(limit=4)
        bpy.ops.object.vertex_group_normalize_all(lock_active=False)
        solid.parent = who.rig
        solid.modifiers.new("Armature", "ARMATURE").object = who.rig
    solid.data.calc_loop_triangles()
    print("TRIANGLES", len(solid.data.loop_triangles))
    return solid


# --- Anchor -----------------------------------------------------------------

def anchor():
    who = p.Person({"gender": 1, "age": 0.55, "weight": 0.62, "muscle": 0.55}, "middleage_caucasian_male", (0.78, 0.57, 0.44),
            BASE | {"clothes": "male_elegantsuit01", "hair": "short04"})
    p.tint(who.parts["clothes"], (0.42, 0.6, 1.25), 0.25, 3.0)
    p.tint(who.parts["hair"], (0.16, 0.14, 0.13), 0.0, 1.0)
    who.glasses((0.02, 0.02, 0.02), None, 0.023, 0.8)
    add_jaw(who)
    return who


def stand(who, t):
    who.clear()
    who.lean(0.05, 0, 0.03 * S(t))


REST_L = dict(target=(0.18, -0.6, -0.5), elbow=(0.8, 0.5, -0.6), fingers=(-0.5, -1, 0), palm=(0, 0, -1), curl=p.SOFT)


def jaw(who, wide):
    who.turn("jaw", Quaternion((1, 0, 0), 0.42 * wide))


def talk(who, t, k):
    who.clear()
    who.lean(0.06 + 0.04 * S(2 * t), 0.04 * S(t), 0.12 * S(t))
    who.look(0.3 * S(t), 0.03 - 0.05 * S(3 * t), 0.06 * C(t))
    who.arm("r", (0.18 + 0.14 * S(2 * t), -0.6, -0.08 + 0.16 * S(3 * t)), fingers=(-0.1 + 0.4 * S(2 * t), -0.9, 0.5), palm=(-0.8, 0.2, 0.3), curl=p.SOFT)
    lift = 0.5 - 0.5 * C(t)
    who.arm("l", (0.18, -0.6, -0.5 + 0.38 * lift), fingers=(-0.4, -1, 0.5 * lift), palm=(-0.6 * lift, 0, -1 + 0.8 * lift), curl=p.SOFT)
    jaw(who, abs(S(k * 0.9)) * (0.4 + 0.5 * abs(S(t * 2))))


def shout(who, x, k):
    up = min(1.0, x * 6.0, (1.0 - x) * 5.0)
    up = up * up * (3 - 2 * up)
    beat = S(x * math.tau * 4.0)
    who.clear()
    who.lean(0.05 + (0.3 + 0.05 * beat) * up, 0, -0.1 * up)
    who.look(0, 0.03 - 0.16 * up, 0.05 * beat * up)
    who.arm("r", (0.18, -0.6 - 0.05 * up, -0.08 + (0.75 + 0.12 * beat) * up), fingers=(-0.1, -0.9 + 0.8 * up, 0.5 + 0.5 * up), palm=(-0.8, 0.2 - 0.6 * up, 0.3), curl=p.POINT)
    who.arm("l", (0.18, -0.65, -0.5 + 0.3 * up * max(0.0, beat)), fingers=(-0.4, -1, 0), palm=(0, 0, -1), curl=p.FIST if up > 0.5 else p.SOFT)
    jaw(who, up * (0.75 + 0.25 * abs(beat)))


def duck(who, x, k):
    down = min(1.0, x * 7.0, (1.0 - x) * 3.2)
    down = down * down * (3 - 2 * down)
    shiver = S(k * 2.1) * down
    who.clear()
    who.rig.pose.bones["pelvis"].matrix = p.Matrix.Translation((0, 0, -0.44 * down)) @ who.rest["pelvis"]
    bpy.context.view_layer.update()
    who.lean(0.05 + 0.45 * down, 0, 0.02 * shiver)
    who.look(0.05 * shiver, 0.03 + 0.1 * down, 0)
    for side in "lr":
        low = (0.18, -0.6, -0.5)
        high = (-0.18, -0.3, 0.62)
        who.arm(side, [a + (b - a) * down for a, b in zip(low, high)], (1, -0.3, -0.5 + 0.5 * down), (-0.5 - 0.3 * down, -1 + 1.3 * down, 0.4 * down), (0, 0, -1), p.SOFT)
    jaw(who, 0.5 * down)


def shock(who, x, k):
    up = min(1.0, x * 6.0, (1.0 - x) * 4.0)
    up = up * up * (3 - 2 * up)
    who.clear()
    who.lean(0.05 - 0.18 * up, 0, 0)
    who.look(0.1 * S(x * 12) * up, 0.03 - 0.1 * up, 0.04 * S(x * 15) * up)
    for side in "lr":
        low = (0.18, -0.6, -0.5)
        high = (-0.08, -0.22, 0.52)
        who.arm(side, [a + (b - a) * up for a, b in zip(low, high)], (1, -0.2, -0.6), (-0.5, -1 + 1.1 * up, 0.9 * up), (-0.9 * up, 0.2 * up, -1 + up), p.OPEN if up > 0.5 else p.SOFT)
    jaw(who, 0.9 * up)


def listen(who, t, k):
    """Quiet during a Super: leans to the fight, a hand on the earpiece."""
    who.clear()
    who.lean(0.16 + 0.01 * S(t), 0.05, 0.05)
    who.look(0.12 * S(t), 0.02, 0.06)
    who.arm("r", (-0.1, -0.24, 0.31), (1, -0.4, -0.8), (-0.35, 0.6, 1), (-1, 0, 0), p.SOFT)
    who.arm("l", (0.18, -0.6, -0.5), REST_L["elbow"], REST_L["fingers"], REST_L["palm"], p.SOFT)
    jaw(who, 0.12)


MOVES = [("talk-loop", talk, 150, True), ("shout", shout, 48, False), ("duck", duck, 54, False),
         ("shock", shock, 45, False), ("listen-loop", listen, 60, True)]


def animate(who):
    data = who.rig.animation_data_create()
    for name, pose, frames, loops in MOVES:
        action = bpy.data.actions.new(name)
        data.action = action
        for k in range(0, frames + 1, 3):
            pose(who, math.tau * k / frames if loops else k / frames, k % frames if loops else k)
            who.key(k)
        track = data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, 0, action)
        strip.name = name
        track.mute = True
        data.action = None
    who.clear()


# --- Camera operators -------------------------------------------------------

def operator(woman):
    looks = {"gender": 0 if woman else 1, "age": 0.42, "weight": 0.5, "muscle": 0.5}
    who = p.Person(looks, "young_caucasian_female" if woman else "young_caucasian_male", (0.7, 0.5, 0.37) if woman else (0.55, 0.37, 0.26),
            BASE | {"clothes": "female_casualsuit01" if woman else "male_casualsuit04", "hair": "ponytail01" if woman else "short02",
            "shoes": "shoes05"})
    p.tint(who.parts["clothes"], (0.42, 0.45, 0.55) if woman else (0.5, 0.42, 0.42), 0.12, 0.8)
    p.tint(who.parts["hair"], (0.12, 0.1, 0.09), 0.0, 1.0)
    eyes = who.head()
    black = p.plain("headset", (0.02, 0.02, 0.022), 0.4)
    arc = [Vector((0.096 * C(a), eyes.y + 0.09, eyes.z - 0.01 + 0.142 * S(a))) for a in [math.pi * k / 10 for k in range(11)]]
    who.tube("arc", arc, [0.009] * 11, black)
    for side in (-1, 1):
        who.shape(f"pad{side}", "can", (side * 0.09, eyes.y + 0.09, eyes.z - 0.02), (0.036, 0.036, 0.016), black, turn=(0, math.pi / 2, 0))
    who.tube("boom", [Vector((0.09, eyes.y + 0.07, eyes.z - 0.04)), Vector((0.06, eyes.y - 0.03, eyes.z - 0.075))], [0.004, 0.006], black)
    who.clear()
    for side, k in (("l", 1), ("r", -1)):
        who.turn(f"thigh_{side}", Quaternion((1, 0, 0), -0.16 * k - 0.04) @ Quaternion((0, 1, 0), -0.05 * k))
        who.turn(f"calf_{side}", Quaternion((1, 0, 0), 0.12))
    who.lean(0.16, 0, 0.1)
    who.look(-0.05, -0.08, -0.08)
    who.arm("r", (0.05, -0.66, -0.3), fingers=(-0.2, -1, 0.1), palm=(-0.6, 0, -1), curl=(0.5, 1, 1, 1, 1))
    who.arm("l", (0.0, -0.8, 0.0), fingers=(-0.5, -1, 0.3), palm=(-1, 0, 0), curl=(0.4, 0.7, 0.7, 0.7, 0.7))
    return who


def bake(objects, size=1024):
    """One picture with colour and soft shade for all people."""
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.hide_render = False
        obj.select_set(True)
        layer = obj.data.uv_layers.new(name="atlas")
        obj.data.uv_layers.active = layer
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.003)
    # Faces get more room than trousers.
    bpy.ops.object.mode_set(mode="OBJECT")
    image = bpy.data.images.new("crew", size, size)
    for obj in objects:
        for material in obj.data.materials:
            nodes = material.node_tree.nodes
            node = nodes.new("ShaderNodeTexImage")
            node.image = image
            nodes.active = node
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.world = scene.world or bpy.data.worlds.new("w")
    scene.world.use_nodes = True
    next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (1, 1, 1, 1)
    scene.view_settings.view_transform = "Standard"
    for k, obj in enumerate(objects):
        # Far apart, so they do not shade each other.
        obj.select_set(False)
    for k, obj in enumerate(objects):
        others = [o for o in objects if o != obj]
        for o in others:
            o.hide_render = True
        obj.hide_render = False
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR", "DIRECT", "INDIRECT"}, margin=4, use_clear=k == 0)
        obj.select_set(False)
    image.filepath_raw = OUT + "/crew.png"
    image.file_format = "PNG"
    image.save()
    for obj in objects:
        obj.hide_render = False
        for layer in [l for l in obj.data.uv_layers if l.name != "atlas"]:
            obj.data.uv_layers.remove(layer)
        obj.data.materials.clear()
        for name in [a.name for a in obj.data.color_attributes]:
            obj.data.color_attributes.remove(obj.data.color_attributes[name])


def main():
    for old in list(bpy.data.objects):
        bpy.data.objects.remove(old)
    bpy.context.scene.render.fps = RATE
    boss = anchor()
    solid = make_solid(boss, cut=0.82)
    solid.name = "anchor"
    boss.rig.name = "anchor_rig"
    crew = []
    for woman, name in ((False, "cameraman"), (True, "camerawoman")):
        obj = make_solid(operator(woman), posed=True)
        obj.name = name
        crew.append(obj)
    bake([solid] + crew)
    animate(boss)
    bpy.ops.wm.save_as_mainfile(filepath=os.environ.get("CREW_BLEND", OUT + "/build/crew.blend"))
    bpy.ops.export_scene.gltf(filepath=OUT + "/crew.glb", export_format="GLB", export_materials="NONE", export_animations=True,
            export_animation_mode="NLA_TRACKS", export_yup=True, export_morph=False, export_def_bones=False, export_tangents=False)


main()
