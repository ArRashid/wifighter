"""The small dog of the press: a friendly mongrel with a collar and a microphone in the mouth. Same words as marchers.py,
but eleven bones of its own in the places of the first eleven human ones."""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

S, C = math.sin, math.cos
#: A little bigger than a real one, to be seen between all the legs.
BIG = 1.45
BODY, HEAD, TAIL = 0, 1, 2
LEGS = ((0.060, -0.125, 0.215), (-0.060, -0.125, 0.215), (0.058, 0.150, 0.225), (-0.058, 0.150, 0.225))
KNEE = 0.115
FAWN, WHITE, DARK = (0.50, 0.29, 0.13), (0.80, 0.76, 0.68), (0.030, 0.022, 0.018)


def far(q, at):
    return (q - Vector(at)).length


def bone_of(q):
    """Weights of a point: [(bone, weight)]."""
    if q.y > 0.215 and q.z > 0.27:
        t = min(1.0, (q.y - 0.215) / 0.04)
        return [(TAIL, t), (BODY, 1 - t)]
    for k, leg in enumerate(LEGS):
        if (q.x > 0) == (leg[0] > 0) and abs(q.y - leg[1]) < 0.075 and q.z < 0.23:
            t = min(1.0, max(0.0, (0.235 - q.z) / 0.06))
            low = min(1.0, max(0.0, (KNEE + 0.02 - q.z) / 0.04))
            return [(BODY, 1 - t), (3 + k, t * (1 - low)), (7 + k, t * low)]
    up = min(1.0, max(0.0, ((q.z - 0.30) * 0.7 - (q.y + 0.17) * 0.9) / 0.10))
    return [(HEAD, up), (BODY, 1 - up)]


def ellipsoid(form, at, size, turn=0.0):
    made = bmesh.ops.create_uvsphere(form, u_segments=20, v_segments=14, radius=1)
    move = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "X") @ Matrix.Diagonal((*size, 1))
    bmesh.ops.transform(form, matrix=move, verts=made["verts"])


def limb(form, points, widths):
    for (a, b), (r, s) in zip(zip(points, points[1:]), zip(widths, widths[1:])):
        a, b = Vector(a), Vector(b)
        for k in range(6):
            t = k / 5
            w = r + (s - r) * t
            ellipsoid(form, a.lerp(b, t), (w, w, w))


def build(m, WHO):
    """`m` is the module marchers: its tools make pieces and pictures."""
    p = m.p

    class Dog:
        pass
    me = Dog()
    me.high, me.low, me.size, me.white = [], [], 1.0, None
    form = bmesh.new()
    ellipsoid(form, (0, -0.105, 0.275), (0.088, 0.110, 0.100))
    ellipsoid(form, (0, 0.03, 0.268), (0.075, 0.150, 0.078))
    ellipsoid(form, (0, 0.145, 0.275), (0.080, 0.090, 0.088))
    limb(form, [(0, -0.15, 0.32), (0, -0.215, 0.405)], [0.070, 0.056])
    ellipsoid(form, (0, -0.245, 0.445), (0.076, 0.080, 0.072))
    ellipsoid(form, (0, -0.325, 0.420), (0.038, 0.060, 0.034))
    for x, y, z in LEGS:
        back = 0.02 if y > 0 else 0.0
        limb(form, [(x, y, z), (x * 1.02, y - back, KNEE), (x * 1.02, y + back * 0.6, 0.028)], [0.052 if y > 0 else 0.042, 0.024, 0.020])
        ellipsoid(form, (x * 1.02, y + back * 0.6 - 0.014, 0.018), (0.024, 0.034, 0.018))
    limb(form, [(0, 0.205, 0.32), (0, 0.262, 0.385), (0, 0.255, 0.455), (0, 0.205, 0.480)], [0.026, 0.024, 0.021, 0.012])
    mesh = bpy.data.meshes.new("dog")
    form.to_mesh(mesh)
    form.free()
    skin = p.link(bpy.data.objects.new("dog", mesh))
    for name, kind, values in (("whole", "REMESH", dict(mode="VOXEL", voxel_size=0.007)), ("soft", "SMOOTH", dict(factor=0.6, iterations=5))):
        mod = skin.modifiers.new(name, kind)
        for k, v in values.items():
            setattr(mod, k, v)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(skin.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(skin)
    skin = p.link(bpy.data.objects.new("dog", mesh))
    mesh.materials.clear()
    for name, color in (("fawn", FAWN), ("white", WHITE), ("dark", DARK)):
        mesh.materials.append(m.cloth(name, color))
    for face in mesh.polygons:
        face.use_smooth = True
        q = face.center
        chest = q.z < 0.245 + 0.03 * S(q.y * 24) or (q.y < -0.16 and q.z < 0.37 and abs(q.x) < 0.045)
        muzzle = (q.y < -0.285) or (abs(q.x) < 0.012 and q.y < -0.25)
        tip = q.z > 0.462 and q.y > 0.1
        nose = far(q, (0, -0.384, 0.432)) < 0.0175
        face.material_index = 2 if nose else 1 if chest or muzzle or tip or q.z < 0.09 else 0
    add(me, m, skin, "dog", None)
    dark = p.plain("ear", (0.24, 0.12, 0.05), 0.95)
    for side in (-1, 1):
        form = bmesh.new()
        ellipsoid(form, (side * 0.074, -0.228, 0.462), (0.013, 0.034, 0.050), 0.25)
        piece(me, m, form, "ear", dark, HEAD)
        form = bmesh.new()
        ellipsoid(form, (side * 0.034, -0.312, 0.462), (0.0125, 0.010, 0.0135))
        piece(me, m, form, "eye", p.plain("eye", (0.012, 0.009, 0.008), 0.2), HEAD, True)
        form = bmesh.new()
        ellipsoid(form, (side * 0.034 - 0.004, -0.3215, 0.467), (0.004, 0.003, 0.004))
        piece(me, m, form, "shine", p.plain("shine", (1, 1, 1)), HEAD, True)
    ring = [Vector((C(a) * 0.064, -0.178 + S(a) * 0.050, 0.352 + S(a) * 0.036)) for a in [math.tau * k / 16 for k in range(17)]]
    add(me, m, m.tube("collar", ring, [0.0105] * 17, p.plain("collar", (0.55, 0.04, 0.04), 0.6), 1), "collar", HEAD)
    # The microphone, held by its handle.
    a, b = Vector((0.0, -0.335, 0.398)), Vector((0.0, -0.455, 0.430))
    add(me, m, m.tube("mic", [a, b], [0.012, 0.015], p.plain("handle", (0.03, 0.03, 0.035), 0.5), 1), "mic", HEAD)
    add(me, m, m.box("mic box", a.lerp(b, 0.92), (0.026, 0.017, 0.026), p.plain("mic box", (0.9, 0.9, 0.88), 0.7)), "mic box", HEAD)
    form = bmesh.new()
    ellipsoid(form, b + Vector((0, -0.036, 0.010)), (0.034, 0.038, 0.034))
    piece(me, m, form, "foam", p.plain("foam", (0.90, 0.42, 0.03), 0.95), HEAD)
    return me


def piece(me, m, form, name, material, bone, only_high=False):
    mesh = bpy.data.meshes.new(name)
    form.to_mesh(mesh)
    form.free()
    mesh.materials.append(material)
    add(me, m, m.p.link(bpy.data.objects.new(name, mesh)), name, bone, only_high)


def add(me, m, obj, name, bone, only_high=False):
    bpy.context.view_layer.update()
    obj.data.transform(obj.matrix_world)
    obj.matrix_world = Matrix()
    obj["part"] = name
    groups = [obj.vertex_groups.new(name=f"b{k}") for k in range(11)]
    for v in obj.data.vertices:
        for k, share in ([(bone, 1.0)] if bone is not None else bone_of(v.co)):
            if share > 0:
                groups[k].add([v.index], share, "REPLACE")
    for face in obj.data.polygons:
        face.use_smooth = name != "mic box"
    if not only_high:
        low = m.p.link(obj.copy())
        low.data = obj.data.copy()
        me.low.append(low)
    me.high.append(obj)


def around(at, turn):
    return Matrix.Translation(at) @ turn @ Matrix.Translation(-Vector(at))


def pose(run, t):
    """All bones at a part of the cycle: a quick trot, or a gallop with flying ears."""
    turns = 3 if run else 2
    a = math.tau * turns * t
    up = 0.030 * max(0.0, S(a)) if run else 0.008 * S(2 * a)
    pitch = 0.16 * S(a + 0.9) if run else 0.02 * S(2 * a)
    body = Matrix.Translation((0, 0, up)) @ around((0, 0.02, 0.24), Matrix.Rotation(pitch, 4, "X"))
    now = [body]
    now.append(body @ around((0, -0.18, 0.35), Matrix.Rotation(-pitch * 0.9 + 0.07 * S(a + 0.4), 4, "X")))
    now.append(body @ around((0, 0.21, 0.32), Matrix.Rotation(0.75 * S(math.tau * 5 * t), 4, "Y")))
    upper, lower = [], []
    for k, leg in enumerate(LEGS):
        front = k < 2
        late = (0.0 if front else 2.6) + (0.5 if k % 2 else 0.0) if run else (0.0 if k in (0, 3) else math.pi)
        swing = (0.85 if run else 0.48) * S(a - late)
        bend = (1.0 if run else 0.75) * max(0.0, C(a - late))
        hip = body @ around(leg, Matrix.Rotation(-swing, 4, "X"))
        upper.append(hip)
        lower.append(hip @ around((leg[0], leg[1], KNEE), Matrix.Rotation(bend if front else -bend, 4, "X")))
    return now + upper + lower


def write(me, low, path, frames, bones):
    mesh = low.data
    mesh.calc_loop_triangles()
    turn = lambda v: (-v[1], v[2], -v[0])
    weights = np.zeros((len(mesh.vertices), bones), np.float32)
    names = {g.index: int(g.name[1:]) for g in low.vertex_groups}
    for v in mesh.vertices:
        for g in v.groups:
            weights[v.index, names[g.group]] += g.weight
    change = Matrix(((0, -1, 0, 0), (0, 0, 1, 0), (-1, 0, 0, 0), (0, 0, 0, 1)))
    moves = np.zeros((2, frames, bones, 3, 4), np.float32)
    for run in (0, 1):
        for f in range(frames):
            for b, now in enumerate(pose(run, f / frames)):
                moves[run, f, b] = np.array(change @ now @ change.inverted())[:3]
    moves[..., 3] *= BIG
    uv = mesh.uv_layers[0].data
    np.savez(path, points=np.array([turn(v.co * BIG) for v in mesh.vertices], np.float32), normals=np.array([turn(v.normal) for v in mesh.vertices], np.float32),
             weights=weights, kinds=np.zeros(len(mesh.vertices), int), corners=np.array([t.vertices for t in mesh.loop_triangles]),
             uv=np.array([[uv[k].uv[:] for k in t.loops] for t in mesh.loop_triangles], np.float32), moves=moves, pole=np.zeros(3, np.float32), line=np.array([0, 1, 0], np.float32), size=1.0)
