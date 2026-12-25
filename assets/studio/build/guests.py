"""Renders the six arguing guests into one picture: 8 x 8 cells of 256 x 192.

blender -b --python guests.py -- <out folder> [guest] [frame step]
Each guest has 8 frames of a loop while arguing and 2 silent ones.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import people as p  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
ONLY = int(ARGS[1]) if len(ARGS) > 1 else -1
STEP = int(ARGS[2]) if len(ARGS) > 2 else 1
BROWN, WHEAT, DARK, FAIR = (0.62, 0.42, 0.3), (0.74, 0.54, 0.41), (0.46, 0.29, 0.2), (0.84, 0.65, 0.52)
BASE = {"eyes": "low-poly", "eyebrows": "eyebrow001", "teeth": "teeth_base"}
S, C = math.sin, math.cos


def cloth(who, color):
    """Plain cloth instead of the printed one."""
    who.parts["clothes"].data.materials.clear()
    who.parts["clothes"].data.materials.append(p.plain("cloth", color, 0.85))


def neta():
    who = p.Person({"gender": 1, "age": 0.72, "weight": 0.85, "muscle": 0.4}, "old_caucasian_male", WHEAT,
            BASE | {"clothes": "male_casualsuit03", "hair": "short02"})
    cloth(who, (0.78, 0.76, 0.69))
    p.tint(who.parts["hair"], (0.8, 0.8, 0.8), 0.0, 4.0)
    who.moustache((0.35, 0.34, 0.33), 0.03, 0.006)
    wide = who.rest["upperarm_l"].translation.x
    low = who.rest["spine_01"].translation.z
    who.shell("clothes", "vest", lambda c: abs(c.x) < wide * 0.93 and c.z > low, 0.012, p.plain("vest", (0.16, 0.09, 0.05), 0.8))
    return who


def neta_pose(who, t, on):
    who.lean(0.1 + 0.05 * S(t) * on, 0.03 * S(t), 0.12 * S(t) * on)
    who.look(0.12 * S(t), 0.02 - 0.06 * S(2 * t) * on, 0.05 * S(t))
    if on:
        who.arm("r", (0.12 + 0.1 * S(t * 2), -0.6, 0.28 + 0.05 * C(t)), fingers=(-0.35 * S(t * 2), -0.3, 1), palm=(0, -1, -0.2), curl=p.POINT)
        who.arm("l", (0.15, -0.55, -0.32), fingers=(-0.6, -1, 0.3), palm=(0, 0.2, 1), curl=p.SOFT)


def general():
    who = p.Person({"gender": 1, "age": 0.7, "weight": 0.6, "muscle": 0.7}, "old_caucasian_male", BROWN,
            BASE | {"clothes": "male_casualsuit01", "hair": "short04"})
    p.tint(who.parts["clothes"], (0.36, 0.33, 0.16), 0.0, 2.2)
    p.tint(who.parts["hair"], (0.5, 0.5, 0.5), 0.0, 2.0)
    who.moustache((0.16, 0.15, 0.145), 0.052, 0.0078, 0.07, 0.006)
    eyes = who.head()
    who.shape("beret", "ball", (0.022, eyes.y + 0.085, eyes.z + 0.102), (0.128, 0.128, 0.042), p.plain("beret", (0.25, 0.015, 0.03), 0.9), turn=(0.12, 0.3, 0))
    who.shape("band", "can", (0, eyes.y + 0.088, eyes.z + 0.068), (0.088, 0.104, 0.013), p.plain("band", (0.02, 0.02, 0.02), 0.5), turn=(-0.08, 0.05, 0))
    who.shape("badge", "ball", (0.045, eyes.y - 0.014, eyes.z + 0.092), (0.013, 0.006, 0.016), p.plain("gold", (0.9, 0.6, 0.15), 0.3, 1.0))
    chest = who.rest["spine_03"].translation.z + 0.1
    colors = [(0.6, 0.05, 0.05), (0.05, 0.15, 0.5), (0.8, 0.5, 0.05), (0.05, 0.35, 0.12), (0.7, 0.7, 0.7), (0.4, 0.05, 0.4)]
    for row in range(3):
        for k in range(4):
            x, z = 0.055 + k * 0.026, chest + 0.03 - row * 0.014
            y = who.touch(x, z, who.parts["clothes"]).y
            who.shape(f"ribbon{row}{k}", "box", (x, y - 0.003, z), (0.012, 0.003, 0.006), p.plain("r", colors[(row * 4 + k * 5) % 6]), "spine_03")
    for k in range(3):
        x, z = 0.065 + k * 0.034, chest - 0.035
        y = who.touch(x, z, who.parts["clothes"]).y
        who.shape(f"medal{k}", "can", (x, y - 0.006, z), (0.013, 0.013, 0.003), p.plain("gold", (0.9, 0.6, 0.15), 0.3, 1.0), "spine_03", turn=(math.pi / 2, 0, 0))
    return who


def general_pose(who, t, on):
    who.lean(-0.03 + 0.12 * max(0.0, S(t)) * on, 0, -0.1 * on)
    who.look(-0.1 * on, -0.03 + 0.1 * S(t) * on, 0)
    if on:
        up = 0.5 + 0.5 * C(t)
        who.arm("r", (0.1, -0.6, -0.3 + 0.6 * up), fingers=(-0.3, -0.5, 0.4 + up), palm=(-1, 0, 0), curl=p.FIST)
        who.arm("l", (0.35, -0.42, -0.45), fingers=(-0.7, -1, 0), palm=(0, 0, -1), curl=p.SOFT)


def professor():
    who = p.Person({"gender": 1, "age": 0.62, "weight": 0.35, "muscle": 0.3}, "middleage_caucasian_male", BROWN,
            BASE | {"clothes": "male_elegantsuit01", "hair": "short02"})
    p.tint(who.parts["clothes"], (0.62, 0.38, 0.2), 0.3, 3.4)
    p.tint(who.parts["hair"], (0.75, 0.75, 0.75), 0.0, 3.0)
    who.glasses((0.02, 0.02, 0.02), None, 0.024)
    who.moustache((0.5, 0.5, 0.5), 0.024, 0.005)
    return who


def professor_pose(who, t, on):
    who.lean(0.06, 0.06 * S(t) * on, 0)
    who.look(0.1 * S(t) * on, 0.03, 0.12 * S(t) * on)
    if on:
        for side, k in (("l", 1), ("r", -1)):
            who.arm(side, (0.2, -0.6, -0.12 + 0.2 * k * S(t)), fingers=(0.4, -1, 0.45), palm=(-0.2, 0.3, 1), curl=p.SOFT)


def aunty():
    who = p.Person({"gender": 0, "age": 0.6, "weight": 0.75, "muscle": 0.3, "cupsize": 0.5}, "middleage_caucasian_female", WHEAT,
            BASE | {"clothes": "female_elegantsuit01", "hair": "braid01"})
    cloth(who, (0.62, 0.33, 0.03))
    p.tint(who.parts["hair"], (0.25, 0.22, 0.2), 0.2, 1.0)
    high = who.rest["upperarm_l"].translation
    low = who.rest["spine_01"].translation.z
    slope = lambda c: (c.x / high.x) * 0.5 + (c.z - low) / (high.z - low)
    pink = p.plain("sari", (0.5, 0.02, 0.16), 0.55)
    gold = p.plain("gold", (0.8, 0.5, 0.1), 0.35, 0.6)
    who.shell("clothes", "sari", lambda c: c.z > low - 0.1 and c.x > -0.75 * high.x and c.x < high.x * 1.1 and
            (c.x / high.x) * 1.1 - (c.z - low) / (high.z - low) > -0.75, 0.012, pink)
    who.shell("clothes", "edge", lambda c: c.z > low - 0.1 and c.x > -0.75 * high.x and c.x < high.x * 1.1 and
            -0.86 < (c.x / high.x) * 1.1 - (c.z - low) / (high.z - low) <= -0.68, 0.016, gold)
    eyes = who.head()
    who.shape("bindi", "ball", who.touch(0, eyes.z + 0.022), (0.006, 0.0025, 0.006), p.plain("bindi", (0.6, 0.0, 0.03)))
    for side in (-1, 1):
        who.shape(f"ring{side}", "ball", (side * 0.08, eyes.y + 0.085, eyes.z - 0.06), (0.009, 0.009, 0.016), gold)
    neck = who.rest["neck_01"].translation
    loop = []
    for k in range(-6, 7):
        x = k * 0.011
        z = neck.z - 0.045 + 0.00055 * k * k
        loop.append(who.touch(x, z) + Vector((0, -0.004, 0)))
    who.tube("chain", loop, [0.004] * 13, gold, "spine_03")
    return who


def aunty_pose(who, t, on):
    who.lean(0.12 * on, 0.05 * S(t) * on, 0.15 * S(t) * on)
    who.look(-0.15 * on, 0.02, 0.1 * S(2 * t) * on)
    if on:
        who.arm("l", (0.12 + 0.08 * S(t), -0.78, 0.12 + 0.08 * S(2 * t)), fingers=(-0.1, -1, 0.5), palm=(0, -0.3, -1), curl=p.POINT)
        who.arm("r", (0.24 + 0.12 * S(t), -0.5, 0.1), fingers=(0.5, -0.4, 1), palm=(0, -1, 0), curl=p.OPEN)


def star():
    who = p.Person({"gender": 1, "age": 0.42, "weight": 0.45, "muscle": 0.8}, "young_caucasian_male", WHEAT,
            BASE | {"clothes": "male_casualsuit05", "hair": "short04"})
    p.tint(who.parts["clothes"], (0.2, 0.06, 0.24), 0.0, 2.6)
    p.tint(who.parts["hair"], (0.12, 0.1, 0.09), 0.0, 1.0)
    who.glasses((0.02, 0.02, 0.02), (0.012, 0.012, 0.02), 0.026, 0.82)
    return who


def star_pose(who, t, on):
    who.lean(-0.1, 0.05, 0.12 * on)
    who.look(0.22 * on, -0.1, 0.08 * S(t) * on)
    if on:
        who.arm("r", (0.2 + 0.2 * S(t), -0.55, 0.12 + 0.06 * C(t)), fingers=(0.5 * S(t), -0.35, 1), palm=(0.2, -1, 0), curl=p.OPEN)
        who.arm("l", (0.2, -0.45, -0.45), fingers=(-1, -0.5, 0), palm=(0, 0, -1), curl=p.SOFT)


def youth():
    who = p.Person({"gender": 1, "age": 0.36, "weight": 0.5, "muscle": 0.35}, "young_caucasian_male2", BROWN,
            BASE | {"clothes": "male_casualsuit02", "hair": "short01"})
    cloth(who, (0.55, 0.27, 0.02))
    p.tint(who.parts["hair"], (0.12, 0.1, 0.09), 0.0, 1.0)
    who.glasses((0.02, 0.02, 0.02), None, 0.022, 0.75)
    eyes = who.head()
    black = p.plain("phones", (0.03, 0.03, 0.035), 0.35)
    arc = [Vector((0.098 * C(a), eyes.y + 0.09, eyes.z - 0.01 + 0.145 * S(a))) for a in [math.pi * k / 14 for k in range(15)]]
    who.tube("arc", arc, [0.009] * 15, black)
    for side in (-1, 1):
        who.shape(f"pad{side}", "can", (side * 0.09, eyes.y + 0.09, eyes.z - 0.02), (0.036, 0.036, 0.015), black, turn=(0, math.pi / 2, 0))
    hand = who.rest["hand_r"]
    grip = who.place("middle_01_r")
    who.phone = who.shape("phone", "box", grip, (0.036, 0.005, 0.075), p.plain("phone", (0.02, 0.02, 0.02), 0.2), "hand_r")
    who.phone.parent = None
    return who


def youth_pose(who, t, on):
    who.lean(0.1 * on, 0, -0.1 * S(t) * on)
    who.look(0.08 * S(t), 0.02, 0.06 * S(2 * t) * on)
    who.phone.hide_render = not on
    if on:
        who.arm("r", (0.1, -0.66, 0.2 + 0.05 * S(2 * t)), fingers=(-0.3, 0.1, 1), palm=(0.1, -1, 0), curl=(0.5, 0.7, 0.8, 0.8, 0.8))
        who.arm("l", (0.05 + 0.08 * S(2 * t), -0.6, 0.1), fingers=(-1, -0.1, 0.35), palm=(0, 0, -1), curl=p.POINT)
        palm = (who.place("middle_01_r") + who.place("hand_r")) / 2
        who.phone.matrix_world = p.Matrix.Translation(palm + Vector((-0.005, -0.028, 0.055))) @ p.Matrix.Diagonal((0.036, 0.005, 0.075, 1))


GUESTS = [(neta, neta_pose, (0.55, 0.2, 0.08)), (general, general_pose, (0.1, 0.22, 0.16)), (professor, professor_pose, (0.3, 0.17, 0.08)),
          (aunty, aunty_pose, (0.12, 0.28, 0.4)), (star, star_pose, (0.35, 0.06, 0.3)), (youth, youth_pose, (0.06, 0.2, 0.5))]


def back_wall(color, at, kind):
    """A softly blurred room behind the guest: shelf, window or curtain."""
    import random
    rnd = random.Random(kind)
    wall = p.plain("wall", color, 1.0)
    items = [((0, 0, 0), (2.5, 0.02, 2), wall)]
    if kind in (0, 2, 5):
        for row in range(4):
            z = -0.55 + row * 0.36
            items.append(((0, -0.12, z), (2, 0.12, 0.012), p.plain("shelf", [c * 0.5 for c in color], 0.8)))
            x = -1.3
            while x < 1.3:
                w, h = rnd.uniform(0.015, 0.035), rnd.uniform(0.08, 0.14)
                tone = rnd.choice([(0.5, 0.08, 0.05), (0.08, 0.15, 0.35), (0.55, 0.4, 0.2), (0.1, 0.28, 0.15), (0.6, 0.55, 0.45)])
                if rnd.random() < 0.8:
                    items.append(((x, -0.12, z + 0.012 + h), (w, 0.08, h), p.plain("book", tone, 0.8)))
                x += w * 2 + 0.004
    else:
        for k in range(24):
            items.append(((-1.4 + k * 0.12, -0.05, 0), (0.05, 0.04, 2), p.plain("fold", [c * (1.3 if k % 2 else 0.8) for c in color], 0.9)))
        glow = p.plain("pane", (0.34, 0.38, 0.45))
        items.append(((0.62 if kind % 2 else -0.62, -0.1, 0.25), (0.3, 0.02, 0.4), glow))
    for place, size, material in items:
        mesh = bpy.data.meshes.new("b")
        import bmesh
        form = bmesh.new()
        bmesh.ops.create_cube(form, size=2)
        form.to_mesh(mesh)
        form.free()
        mesh.materials.append(material)
        obj = p.link(bpy.data.objects.new("b", mesh))
        obj.location = Vector(at) + Vector(place)
        obj.scale = size


def lamp(at, to, size, power, color):
    light = bpy.data.lights.new("lamp", "AREA")
    light.size, light.energy, light.color = size, power, color
    obj = p.link(bpy.data.objects.new("lamp", light))
    obj.location = at
    obj.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()


def main():
    for number, (build, pose, color) in enumerate(GUESTS):
        if ONLY not in (-1, number):
            continue
        for old in list(bpy.data.objects):
            bpy.data.objects.remove(old)
        who = build()
        eyes = who.head()
        middle = Vector((0, eyes.y, eyes.z - 0.085))
        back_wall(color, (0, eyes.y + 1.5, eyes.z), number)
        lamp(middle + Vector((-0.9, -1.4, 0.8)), middle, 0.7, 26, (1.0, 0.93, 0.85))
        lamp(middle + Vector((1.2, -1.0, 0.1)), middle, 1.0, 8, (0.8, 0.88, 1.0))
        lamp(middle + Vector((0.8, 1.0, 0.9)), middle, 0.5, 35, (1.0, 1.0, 1.0))
        lamp(middle + Vector((0, 0.6, 1.4)), middle + Vector((0, 1.5, 0)), 1.0, 14, (1.0, 0.95, 0.9))
        camera = p.link(bpy.data.objects.new("camera", bpy.data.cameras.new("camera")))
        camera.location = middle + Vector((0, -2.2, 0.03))
        camera.rotation_euler = (math.pi / 2, 0, 0)
        camera.data.sensor_width = 36
        camera.data.lens = 36 * 2.2 / 0.86
        camera.data.dof.use_dof = True
        camera.data.dof.focus_distance = 2.15
        camera.data.dof.aperture_fstop = 0.45
        scene = bpy.context.scene
        scene.camera = camera
        engines = [e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items]
        scene.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_EEVEE_NEXT"
        scene.eevee.taa_render_samples = 32
        scene.render.resolution_x, scene.render.resolution_y = 256, 192
        scene.view_settings.view_transform = "Standard"
        scene.render.image_settings.file_format = "PNG"
        for frame in range(0, 10, STEP):
            on = 1 if frame < 8 else 0
            t = math.tau * frame / 8.0
            who.clear()
            for side in "lr":
                who.arm(side, (0.12, -0.12, -0.97), (0.3, 1, 0), (0, -0.1, -1), (-1, 0, 0), p.SOFT)
            hang = {b.name: b.matrix_basis.copy() for b in who.rig.pose.bones}
            who.clear()
            if not on:
                for bone in who.rig.pose.bones:
                    bone.matrix_basis = hang[bone.name]
            pose(who, t, on)
            if on:
                loud = [0.5, 0.95, 0.35, 0.1, 0.75, 1.0, 0.6, 0.2][(frame + number * 3) % 8]
                who.face(mouth_open=loud, mouth_retraction=0.3 * loud, eye_left_opened_up=0.6 * loud, eye_right_opened_up=0.6 * loud)
            else:
                shut = 1.0 if frame == 9 else 0.0
                who.look(0.0, 0.1 * shut, 0.0)
                who.face(mouth_depression=0.8, eye_left_closure=shut, eye_right_closure=shut)
            scene.render.filepath = f"{OUT}/guest_{number}_{frame}.png"
            bpy.ops.render.render(write_still=True)


main()
