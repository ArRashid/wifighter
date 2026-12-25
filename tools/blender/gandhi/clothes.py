"""Khadi: the dhoti (wound round the hips and between the legs), the shawl over the left shoulder, the loose
ends that swing, the watch and the sandals. Everything is laid over the finished body, metres, z up."""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from brushes import polyline, smooth

# Places in the cloth picture (u0, v0, u1, v1).
PLACE = {"wrap": (0.004, 0.62, 0.996, 0.996), "shawl": (0.004, 0.34, 0.996, 0.612), "end": (0.004, 0.006, 0.30, 0.332),
         "tail": (0.31, 0.006, 0.45, 0.332), "dhoti": (0.46, 0.006, 0.78, 0.332), "belt": (0.79, 0.006, 0.996, 0.332)}


def new_object(name, v, f, uv, material, smooth_shade=True):
    """uv: one for each corner of each face, in order."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(p) for p in v], [], f)
    layer = mesh.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv", np.asarray(uv, float).ravel())
    if smooth_shade:
        mesh.shade_smooth()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def weights_of(body):
    names = [g.name for g in body.vertex_groups]
    w = np.zeros((len(body.data.vertices), len(names)))
    for v in body.data.vertices:
        for g in v.groups:
            w[v.index, g.group] = g.weight
    return names, w


def give_weights(obj, names, w, bones):
    """Keeps the four strongest."""
    w = w.copy()
    order = np.argsort(-w, axis=1)
    for k in range(len(w)):
        w[k, order[k, 4:]] = 0
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    for i, name in enumerate(names):
        if name not in bones or w[:, i].max() <= 0:
            continue
        g = obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name)
        for k in np.nonzero(w[:, i] > 0.004)[0]:
            g.add([int(k)], float(w[k, i]), "REPLACE")


def relax(p, edges, weight, times):
    for _ in range(times):
        total, count = np.zeros_like(p), np.zeros(len(p))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(total, edges[:, a], p[edges[:, b]])
            np.add.at(count, edges[:, a], 1)
        p = p + (total / np.maximum(count, 1)[:, None] - p) * weight[:, None]
    return p


def edges_of(mesh):
    e = np.empty(len(mesh.edges) * 2, int)
    mesh.edges.foreach_get("vertices", e)
    return e.reshape(-1, 2)


def points(mesh):
    a = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def swing_bones(rig, chains):
    """chains: {name: (parent, [points])}; one bone between two points."""
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, line) in chains.items():
        above = rig.data.edit_bones[parent]
        for k in range(len(line) - 1):
            bone = rig.data.edit_bones.new(f"{name}_{k + 1}")
            bone.head, bone.tail = Vector(line[k]), Vector(line[k + 1])
            bone.parent = above
            bone.use_connect = False
            above = bone
    bpy.ops.object.mode_set(mode="OBJECT")


def drape(cloth, pin, body, frames=36, grow=0.06, stiff=6.0):
    """Lets the cloth fall on the body and keeps what comes out."""
    scene = bpy.context.scene
    g = cloth.vertex_groups.new(name="pin")
    for k, w in enumerate(pin):
        if w > 0.01:
            g.add([k], float(w), "REPLACE")
    hit = body.modifiers.new("hit", "COLLISION")
    body.collision.thickness_outer = 0.006
    body.collision.cloth_friction = 12
    m = cloth.modifiers.new("fall", "CLOTH")
    s = m.settings
    s.quality = 6
    s.mass = 0.25
    s.tension_stiffness = s.compression_stiffness = 12
    s.shear_stiffness = 4
    s.bending_stiffness = 0.35 * stiff
    s.air_damping = 2.5
    s.vertex_group_mass = "pin"
    s.pin_stiffness = 1.0
    s.shrink_min = -grow
    m.collision_settings.distance_min = 0.006
    m.collision_settings.use_self_collision = True
    m.collision_settings.self_distance_min = 0.004
    m.point_cache.frame_start, m.point_cache.frame_end = 1, frames
    for f in range(1, frames + 1):
        scene.frame_set(f)
    done = cloth.evaluated_get(bpy.context.evaluated_depsgraph_get())
    out = points(done.data)
    cloth.modifiers.remove(m)
    body.modifiers.remove(hit)
    cloth.vertex_groups.remove(g)
    scene.frame_set(1)
    return out


def dhoti(body, rig, material, top=0.99, fork=0.735, hem=0.468):
    """The wound dhoti: closed round the hips, below the fork one loose tube for each leg, so the cloth passes between
    the legs; its folds radiate from the tuck in front and from the one behind."""
    OUTER, INNER, DOWN = 44, 10, 24
    p = points(body.data)
    names, w = weights_of(body)
    leg = {s: w[:, names.index("thigh_" + s)] + w[:, names.index("calf_" + s)] for s in "lr"}
    whole = tree_of(body)
    trees = {}
    for s in "lr":
        f = [tuple(q.vertices) for q in body.data.polygons if min(leg[s][i] for i in q.vertices) > 0.35]
        trees[s] = BVHTree.FromPolygons([tuple(q) for q in p], f)
    axis = {s: np.array([[rig.data.bones[b + s].head_local[k] for k in range(3)] for b in ("thigh_", "calf_", "foot_")]) for s in "lr"}
    mid_y = -0.045
    zs = top + (hem - top) * np.linspace(0, 1, DOWN)

    def hull_at(z):
        ang = np.linspace(0, math.tau, 96, endpoint=False)
        r = []
        for a in ang:
            d = Vector((math.cos(a), math.sin(a), 0))
            c = Vector((0, mid_y, z))
            far = 0.0
            for lift in (-0.01, 0.01):
                hit = whole.ray_cast(c + d * 0.6 + Vector((0, 0, lift)), -d, 0.6)[0]
                far = max(far, (hit - c).xy.length if hit else 0)
            r.append(far)
        q = np.stack([np.cos(ang), np.sin(ang)], 1) * np.array(r)[:, None]
        support = (q @ np.stack([np.cos(ang), np.sin(ang)])).max(0)
        return ang, np.array([min(support[k] / math.cos(ang[k] - x) for k in range(96) if math.cos(ang[k] - x) > 0.05) for x in ang])

    hulls = [hull_at(z) for z in zs]
    v, f, uv, metric, weight = [], [], [], [], []
    number = {}
    box = PLACE["wrap"]
    bones = ["pelvis", "thigh_l", "thigh_r", "calf_l", "calf_r"]

    def add(key, q, wt):
        if key not in number:
            number[key] = len(v)
            v.append(q)
            weight.append(wt)
        return number[key]

    split = next(k for k in range(DOWN) if zs[k] <= fork)
    zs[split] = fork
    for side, sign in (("l", 1), ("r", -1)):
        ids = {}
        for r, z in enumerate(zs):
            ang, hull = hulls[r]
            low_edge = hem + (0.022 if sign > 0 else -0.004)  # one side hangs lower
            z = z if r <= split else fork + (low_edge - fork) * (r - split) / (DOWN - 1 - split)
            down = (top - z) / (top - hem)
            ax_, tree = axis[side], trees[side]
            c = np.array([np.interp(-z, -ax_[:, 2], ax_[:, k]) for k in range(2)]) * (sign, 1)  # both legs are made as a left one
            apart = smooth(fork, fork - 0.15, z)
            for col in range(OUTER + INNER):
                inner = col > OUTER
                if inner and r < split:
                    continue
                if not inner:
                    t = col / OUTER
                    a = -math.pi / 2 + math.pi * t  # in front, outside, behind
                    turn = -2.62 + 5.24 * t
                else:
                    t = (col - OUTER) / INNER
                    turn = 2.62 + (math.tau - 5.24) * t
                # Round both legs
                if not inner:
                    rad = np.interp(a % math.tau, np.r_[ang, math.tau], np.r_[hull, hull[0]]) + 0.010 + 0.022 * down
                    both = np.array([math.cos(a) * rad, mid_y + math.sin(a) * rad])
                else:
                    ya = mid_y + np.interp(math.pi / 2, ang, hull) + 0.010 + 0.022 * down
                    yb = mid_y - np.interp(3 * math.pi / 2, ang, hull) - 0.010 - 0.022 * down
                    both = np.array([0.0, ya + (yb - ya) * t])
                # Round one leg
                d = np.array([math.cos(turn), math.sin(turn)])
                o = c + d * 0.13
                hit = tree.ray_cast(Vector((o[0] * sign, o[1], z)), Vector((-d[0] * sign, -d[1], 0)), 0.13)[0]
                near_leg = np.linalg.norm(np.array(hit[:2]) * (sign, 1) - c) if hit else 0.06
                loose = 0.034 + 0.012 * smooth(fork, hem, z) + 0.010 * math.cos(turn) + 0.014 * max(0, -math.sin(turn)) * smooth(0.62, 0.53, z)
                one = c + d * (max(near_leg, 0.052) + loose)
                one[0] = max(one[0], 0.012)
                q = both * (1 - apart) + one * apart
                # Folds: rays from the tuck in front (and behind), growing with the way; they run slanting over the thigh.
                if not inner:
                    along = 0.30 * t * 2 if t < 0.5 else 0.30 * (1 - t) * 2
                    from_tuck = math.atan2(along + 0.012, top + 0.035 - z)
                    far = math.hypot(along, top - z)
                    shift = 0.7 * sign + (0 if t < 0.5 else 2.1)
                    k = from_tuck * 25 + shift + 0.55 * math.sin(far * 16 + shift)
                    saw = (k / math.tau) % 1.0
                    ridge = (saw / 0.72 if saw < 0.72 else (1 - saw) / 0.28) - 0.5
                    fine = math.sin(from_tuck * 34 + 3 * shift + 1.2 * math.sin(far * 21))
                    amount = smooth(0.02, 0.16, far) * (0.0185 + 0.006 * down) * (1 - 0.35 * smooth(0.38, 0.5, t) * smooth(0.62, 0.5, t))
                    push = (ridge + 0.12 * fine) * amount
                    ends = min(1.0, min(col, OUTER - col) / 2.5) if r >= split else 1.0
                    way = both / max(np.linalg.norm(both), 1e-6) * (1 - apart) + d * apart
                    q = q + way * push * (0.4 + 0.6 * ends)
                else:
                    q = q + d * apart * 0.006 * math.sin(t * 17 + z * 25)
                zz = z
                if inner or r >= split:
                    # The cloth sags between the legs.
                    if r == split and inner:
                        zz -= 0.030 * math.sin(math.pi * t)
                hang = smooth(0.7, 1.0, (r / (DOWN - 1)))
                zz += hang * (0.012 * math.sin(turn * 2 + 0.6 + sign) + 0.030 * smooth(-0.5, -1.5, turn) * smooth(-2.6, -1.9, turn) * (1 if sign > 0 else 0.3))
                # Weights
                thigh = 0.93 * smooth(0.93, 0.74, z)
                other = 0.5 * (1 - smooth(0.0, 0.10, q[0])) * (1 - apart)
                shin = (0.44 + 0.36 * math.sin(turn)) * smooth(0.56, 0.475, z)  # before the knee the cloth stays on the thigh, behind it goes with the calf
                own = thigh * (1 - other)
                wt = [1 - thigh, 0, 0, 0, 0]
                wt[1 if sign > 0 else 2] = own * (1 - shin)
                wt[2 if sign > 0 else 1] = thigh * other
                wt[3 if sign > 0 else 4] = own * shin
                # Both sides share the seams before and behind, and the line of the fork.
                key = (side, r, col)
                if r <= split:
                    if col == 0:
                        key = ("front", r)
                    elif col == OUTER:
                        key = ("back", r)
                    elif inner:
                        key = ("fork", col)
                    if key[0] != side:
                        q[0] = 0.0
                        wt = [1 - thigh, thigh / 2, thigh / 2, 0, 0]
                ids[r, col] = add(key, np.array([q[0] * sign, q[1], zz]), wt)
            ids[r, OUTER + INNER] = ids[r, 0]
        for r in range(DOWN - 1):
            for col in range(OUTER + INNER):
                if col >= OUTER and r < split:
                    continue
                quad = [(r, col), (r + 1, col), (r + 1, col + 1), (r, col + 1)]
                if sign < 0:
                    quad.reverse()
                f.append(tuple(ids[x] for x in quad))
                for rr, cc in quad:
                    u = (0.5 + sign * cc / (OUTER + INNER) * 0.5) if True else 0
                    down = rr / (DOWN - 1)
                    uv.append((box[0] + u * (box[2] - box[0]), box[1] + (1 - down) * (box[3] - box[1])))
                    metric.append((u * 1.55, (1 - down) * 0.50))
    obj = new_object("dhoti", v, f, uv, material)
    layer = obj.data.uv_layers.new(name="metric")
    layer.data.foreach_set("uv", np.asarray(metric, float).ravel())
    v, wt = np.array(v), np.array(weight)
    e = edges_of(obj.data)
    v = relax(v, e, np.full(len(v), 0.22) * smooth(top, top - 0.03, v[:, 2]) * (v[:, 2] > hem + 0.03), 1)
    obj.data.vertices.foreach_set("co", v.ravel())
    for _ in range(3):
        wt = relax(wt, e, np.full(len(v), 0.5), 1)
    fold_rim(obj, lambda q: ((Vector((math.copysign(0.15, q.x), -0.02, q.z)) if q.z < fork else Vector((0, mid_y, q.z))) - q).normalized(), 0.008, 0.005)
    old = v
    new = points(obj.data)
    from mathutils.kdtree import KDTree
    tree = KDTree(len(old))
    for k, q in enumerate(old):
        tree.insert(q, k)
    tree.balance()
    wt = wt[[tree.find(Vector(q))[1] for q in new]]
    give_weights(obj, bones, wt, set(bones))
    return obj


def grid(name, rows, material, box, size, closed=False, rim=0.0):
    """rows[i][j] = point; i along u, j along v. size: metres along u and v, kept as a second UV map."""
    rows = np.asarray(rows, float)
    a, b = rows.shape[:2]
    at = lambda i, j: (i % a) * b + j  # noqa: E731
    faces, uv, metric = [], [], []
    for i in range(a if closed else a - 1):
        for j in range(b - 1):
            faces.append((at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)))
            for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1)):
                u, v = (i + di) / (a if closed else a - 1), (j + dj) / (b - 1)
                uv.append((box[0] + u * (box[2] - box[0]), box[1] + v * (box[3] - box[1])))
                metric.append((u * size[0], v * size[1]))
    obj = new_object(name, rows.reshape(-1, 3), faces, uv, material)
    layer = obj.data.uv_layers.new(name="metric")
    layer.data.foreach_set("uv", np.asarray(metric, float).ravel())
    return obj


def fold_rim(obj, inward, deep=0.010, thick=0.004):
    """Gives the free edges a turned-in hem, so that the cloth has thickness. inward: function point -> way to the body."""
    form = bmesh.new()
    form.from_mesh(obj.data)
    form.normal_update()
    edges = [e for e in form.edges if e.is_boundary]
    middle = {}
    for e in edges:
        f = e.link_faces[0]
        c = f.calc_center_median()
        for v in e.verts:
            middle.setdefault(v, []).append(c)
    base = {v: (v.co.copy(), (sum(c, Vector()) / len(c) - v.co).normalized()) for v, c in middle.items()}
    out = bmesh.ops.extrude_edge_only(form, edges=edges)["geom"]
    new = [v for v in out if isinstance(v, bmesh.types.BMVert)]
    from mathutils.kdtree import KDTree
    keys = list(base)
    tree = KDTree(len(keys))
    for k, v in enumerate(keys):
        tree.insert(base[v][0], k)
    tree.balance()
    for v in new:
        k = tree.find(v.co)[1]
        co, way = base[keys[k]]
        v.co = co + way * deep + Vector(inward(co)) * thick
    form.to_mesh(obj.data)
    form.free()
    obj.data.shade_smooth()


def belt(body, wrap_obj, material, z=0.985):
    """The twisted roll that holds the dhoti."""
    tree = tree_of(body, wrap_obj)
    n, sides = 44, 7
    rows = []
    line = []
    for i in range(n):
        a = math.tau * i / n
        d = Vector((math.cos(a), math.sin(a), 0))
        zz = z - 0.012 * max(0, -math.sin(a)) + 0.004 * math.sin(a * 3)
        hit = tree.ray_cast(Vector((0, -0.045, zz)) + d * 0.5, -d, 0.5)[0]
        line.append((hit - Vector((0, -0.045, zz))).length if hit else np.nan)
    line = np.array(line)
    line = np.where(np.isnan(line), np.nanmean(line), line)
    line = np.max([np.roll(line, k) for k in (-1, 0, 1)], 0)
    line = (np.roll(line, 1) + line * 2 + np.roll(line, -1)) / 4
    for i in range(n):
        a = math.tau * i / n
        d = np.array([math.cos(a), math.sin(a), 0])
        zz = z - 0.012 * max(0, -math.sin(a)) + 0.004 * math.sin(a * 3)
        c = np.array([0, -0.045, zz]) + d * (line[i] + 0.003)
        row = []
        for s in range(sides + 1):
            w = math.tau * s / sides
            r = 0.0125 * (1 + 0.20 * math.sin(3 * w + a * 9) + 0.12 * math.sin(a * 5))
            row.append(c + d * math.cos(w) * r * 0.85 + np.array([0, 0, 1]) * math.sin(w) * r * 1.35)
        rows.append(row)
    obj = grid("belt", rows, material, PLACE["belt"], (1.0, 0.10), closed=True)
    g = obj.vertex_groups.new(name="pelvis")
    g.add(list(range(len(obj.data.vertices))), 0.7, "REPLACE")
    g = obj.vertex_groups.new(name="spine_01")
    g.add(list(range(len(obj.data.vertices))), 0.3, "REPLACE")
    return obj


SHOULDER, WAIST = np.array([0.118, 0, 1.40]), np.array([-0.135, 0, 1.055])


def shawl(body, lower, material):
    """A wide cloth over the left shoulder, across chest and back, down to the right hip, laid in long folds."""
    AROUND, ACROSS = 74, 19
    names, w = weights_of(body)
    arm = sum(w[:, k] for k, n in enumerate(names) if n.startswith(("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky")))
    head_part = w[:, names.index("head")] + 0.0
    v, f = [q.co.copy() for q in body.data.vertices], [tuple(q.vertices) for q in body.data.polygons if max(arm[i] for i in q.vertices) < 0.85 and max(head_part[i] for i in q.vertices) < 0.3 and not (q.center.z > 1.415 and abs(q.center.x) < 0.075)]
    for o in lower:
        k = len(v)
        v += [q.co.copy() for q in o.data.vertices]
        f += [tuple(k + i for i in q.vertices) for q in o.data.polygons]
    tree = BVHTree.FromPolygons(v, f)
    along = SHOULDER - WAIST
    along /= np.linalg.norm(along)
    across = np.array([along[2], 0, -along[0]])  # to the lower left of the body
    center = (SHOULDER + WAIST) / 2 + np.array([0, -0.03, 0])
    ang = np.linspace(0, math.tau, AROUND, endpoint=False)  # 0: shoulder, quarter: front, half: right hip
    way = np.cos(ang)[:, None] * along + np.sin(ang)[:, None] * np.array([0, -1.0, 0])
    top = np.exp(-(np.array([math.remainder(a, math.tau) for a in ang]) / 0.62) ** 2)
    hip = np.exp(-(np.array([math.remainder(a - math.pi, math.tau) for a in ang]) / 0.7) ** 2)
    wide = 0.225 - 0.075 * top - 0.03 * hip
    shift = 0.022 * (1 - top) * (1 - hip)
    rad = np.zeros((AROUND, ACROSS))
    ts = np.linspace(-0.5, 0.5, ACROSS)
    for j, t in enumerate(ts):
        for i in range(AROUND):
            o = center + across * (t * wide[i] + shift[i])
            hit = tree.ray_cast(Vector(o + way[i] * 0.7), Vector(-way[i]), 0.7)[0]
            rad[i, j] = (np.array(hit) - o) @ way[i] if hit else np.nan
        r = rad[:, j]
        bad = np.isnan(r) | (r < 0.05)
        r[bad] = np.interp(np.nonzero(bad)[0], np.nonzero(~bad)[0], r[~bad], period=AROUND)
        p = np.stack([np.cos(ang), np.sin(ang)], 1) * r[:, None]
        support = (p @ np.stack([np.cos(ang), np.sin(ang)])).max(0)
        hull = np.array([min(support[k] / math.cos(ang[k] - x) for k in range(AROUND) if math.cos(ang[k] - x) > 0.05) for x in ang])
        rad[:, j] = np.maximum(r, r * 0.35 + hull * 0.65)
    for _ in range(3):
        rad = np.maximum(rad, (np.roll(rad, 1, 0) + np.roll(rad, -1, 0) + 2 * rad) / 4)
        rad[:, 1:-1] = np.maximum(rad[:, 1:-1], (rad[:, 2:] + rad[:, :-2] + 2 * rad[:, 1:-1]) / 4)
    rows = []
    for i in range(AROUND):
        a = ang[i]
        row = []
        for j, t in enumerate(ts):
            q = t * 4.6 + 0.32 * math.sin(a + 0.6) + 0.18 * math.sin(2 * a + t * 3) + 0.10 * math.sin(3 * a + 1)
            saw = (q % 1.0)
            fold = (saw ** 0.7 if saw < 0.82 else (1 - saw) / 0.18 * 0.87) - 0.45
            fine = 0.35 * math.sin(q * 15 + 2 * math.sin(a * 2)) * 0.5
            tall = 0.014 - 0.004 * top[i] + 0.003 * hip[i]
            fold = fold * (1 - top[i]) + (0.5 * math.sin(math.tau * q)) * top[i]
            fine *= 1 - top[i]
            edge = 1 - smooth(0.36, 0.5, abs(t))
            low = (center + across * (t * wide[i] + shift[i]) + way[i] * rad[i, j])[2]
            r = rad[i, j] + 0.012 + 0.020 * (1 - smooth(1.0, 1.06, low)) + (fold + fine) * tall * edge
            row.append(center + across * (t * wide[i] + shift[i]) + way[i] * r)
        rows.append(row)
    rows = np.array(rows)
    # The free edges run in one long line.
    for _ in range(12):
        soft = (np.roll(rows, 1, 0) + np.roll(rows, -1, 0)) / 2
        share = smooth(0.34, 0.5, np.abs(ts))[None, :, None] * 0.6
        rows = rows + (soft - rows) * share
    obj = grid("shawl", rows, material, PLACE["shawl"], (1.55, 0.36), closed=True)
    fold_rim(obj, lambda p: (Vector(center + along * ((np.array(p) - center) @ along) * 0.5) - p).normalized(), 0.012, 0.007)
    names, w = weights_of(body)
    for k, n in enumerate(names):
        if n.startswith(("lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky", "thigh", "calf", "upperarm_r", "head")):
            w[:, k] = 0
        if n == "upperarm_l":
            w[:, k] *= 0.35
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    bt = BVHTree.FromPolygons([q.co for q in body.data.vertices], [tuple(q.vertices) for q in body.data.polygons])
    ww = nearest_weights(obj, body, bt, w)
    e = edges_of(obj.data)
    ww = relax(ww, e, np.full(len(ww), 0.6), 40)
    # Mostly by height: a bent back then folds the whole band softly, not single folds of its edge.
    z = points(obj.data)[:, 2]
    level = np.exp(-((z[:, None] - z[None]) / 0.025) ** 2)
    level = level @ ww / level.sum(1, keepdims=True)
    share = (1 - smooth(1.20, 1.34, z))[:, None] * 0.85
    ww = ww * (1 - share) + level * share
    bones = {"pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "clavicle_l", "clavicle_r", "upperarm_l"}
    give_weights(obj, names, ww, bones)
    return obj, rows, ang


def nearest_weights(obj, body, tree, w):
    out = np.zeros((len(obj.data.vertices), w.shape[1]))
    for q in obj.data.vertices:
        hit, _, face, _ = tree.find_nearest(q.co)
        ids = list(body.data.polygons[face].vertices)
        d = np.array([(body.data.vertices[i].co - hit).length for i in ids])
        s = 1 / (d + 1e-4)
        out[q.index] = (w[ids] * (s / s.sum())[:, None]).sum(0)
    return out


def loose_end(rig, body, shawl_rows, ang, material, length=0.43):
    """The end of the shawl that hangs down behind the left shoulder, on bones that swing."""
    ACROSS, DOWN = 11, 13
    k = int(np.argmin(np.abs(ang - (math.tau - 0.22))))
    top = shawl_rows[k]
    pick = np.linspace(4, len(top) - 5, ACROSS)
    first = np.stack([np.interp(pick, np.arange(len(top)), top[:, i]) for i in range(3)], 1)
    tree = BVHTree.FromPolygons([tuple(p) for p in shawl_rows.reshape(-1, 3)] + [tuple(q.co) for q in body.data.vertices],
                                [tuple(shawl_rows[0].shape[0] * shawl_rows.shape[0] + i for i in q.vertices) for q in body.data.polygons])
    for _ in range(4):
        first[1:-1] = (first[:-2] + first[2:] + 2 * first[1:-1]) / 4
    center = first.mean(0)
    rows = []
    for j in range(DOWN):
        t = j / (DOWN - 1)
        row = []
        for i in range(ACROSS):
            s = i / (ACROSS - 1) - 0.5
            wide = 0.17 + 0.05 * t
            hang = np.array([center[0] - 0.040 * smooth(0, 0.5, t) + s * wide, 0, center[2] + 0.012 - length * t - 0.02 * math.sin(s * 5) * t])
            hit = tree.ray_cast(Vector((hang[0], 0.6, min(hang[2], 1.385))), Vector((0, -1, 0)), 0.8)[0]
            hang[1] = (hit.y if hit else 0.05) + 0.030 + 0.012 * math.sin(s * 19 + 0.6) * (0.55 + 0.6 * t) + 0.008 * math.sin(s * 33 + 2) * t
            mix = smooth(0.0, 0.16, t)
            lift = first[i] + np.array([0, 0.014, 0.003])
            row.append(lift * (1 - mix) + hang * mix)
        rows.append(row)
    rows = np.array(rows)
    # Nothing falls inwards again.
    for j in range(3, DOWN):
        rows[j, :, 1] = np.maximum(rows[j, :, 1], rows[j - 1, :, 1] * 0.7 + rows[j, :, 1] * 0.3 - 0.004)
    obj = grid("shawl_end", rows.transpose(1, 0, 2)[:, ::-1], material, PLACE["end"], (0.21, length))
    fold_rim(obj, lambda p: Vector((0, -1, 0)), 0.010, 0.004)
    mid = rows[:, ACROSS // 2 - 1:ACROSS // 2 + 2].mean(1)
    line = [mid[1], mid[4], mid[8], mid[12]]
    swing_bones(rig, {"shawl": ("spine_03", line)})
    v = points(obj.data)
    z = np.array([p[2] for p in line])
    t = np.interp(-v[:, 2], -z, np.arange(4))
    # The springs of the engine know no back to lie on: the end follows the spine and only its lower part swings a little.
    bones = ["clavicle_l", "spine_03", "spine_02", "spine_01", "shawl_1", "shawl_2", "shawl_3"]
    heights = [np.mean([rig.data.bones[n].head_local.z, rig.data.bones[n].tail_local.z]) for n in ("spine_01", "spine_02", "spine_03")]
    level = np.interp(v[:, 2], heights, [0, 1, 2])
    w = np.zeros((len(v), 7))
    for b in range(3):
        w[:, 3 - b] = np.clip(1 - np.abs(level - b), 0, 1)
    swing = 0.24 * smooth(0.6, 3.0, t)
    w *= (1 - swing)[:, None]
    w[:, 5] = swing * (t < 2)
    w[:, 6] = swing * (t >= 2)
    top_part = 0.35 * (1 - smooth(0.0, 0.6, t))
    w *= (1 - top_part)[:, None]
    w[:, 0] = top_part
    give_weights(obj, bones, w, set(bones))
    return obj


def front_tail(rig, wrap_obj, material, x=0.012, z=0.985, length=0.40):
    """The bunch of pleats that is tucked in at the waist and falls in front, with its knot on the belt."""
    ACROSS, DOWN = 19, 12
    tree = tree_of(wrap_obj)
    rows = []
    for j in range(DOWN):
        t = j / (DOWN - 1)
        row = []
        for i in range(ACROSS):
            s = i / (ACROSS - 1) - 0.5
            open_ = 0.050 + 0.115 * t ** 0.8 - 0.022 * math.exp(-((t - 0.10) / 0.07) ** 2)
            px = x + s * open_ + 0.02 * t
            pz = z + 0.012 - length * t * (1 - 0.10 * (s + 0.5)) + 0.012 * math.sin(s * 9) * t
            hits = [tree.ray_cast(Vector((px + dx, -0.7, min(pz, 0.972))), Vector((0, 1, 0)), 1.0)[0] for dx in (-0.03, 0, 0.03)]
            back = min([h.y for h in hits if h] or [-0.15])
            fold = (1 if i % 2 else -1) * (0.0075 + 0.0045 * t)
            row.append((px, back - 0.016 - 0.012 * smooth(0, 0.1, t) - fold - 0.012 * math.cos(s * 3), pz))
        rows.append(row)
    rows = np.array(rows)
    for j in range(1, DOWN):
        rows[j, :, 1] = np.minimum(rows[j, :, 1], rows[j - 1, :, 1] + 0.012)
    obj = grid("dhoti_tail", rows.transpose(1, 0, 2)[:, ::-1], material, PLACE["tail"], (0.24, length))
    mid = rows[:, ACROSS // 2 - 1:ACROSS // 2 + 2].mean(1)
    line = [mid[0], mid[3], mid[7], mid[11]]
    swing_bones(rig, {"dhoti_front": ("pelvis", line)})
    v = points(obj.data)
    zz = np.array([p[2] for p in line])
    t = np.interp(-v[:, 2], -zz, np.arange(4))
    w = np.zeros((len(v), 6))
    swing = 0.45 * smooth(0.2, 1.2, t)
    for b in range(3):
        w[:, 1 + b] = (np.clip(1 - np.abs(t - (b + 0.5)), 0, 1) if b < 2 else np.clip(t - 1.5, 0, 1)) * swing
    rest = 1 - w[:, 1:4].sum(1)
    legs = 0.80 * smooth(0.92, 0.72, v[:, 2])  # it lies on the cloth, which goes with the thighs
    w[:, 0], w[:, 4], w[:, 5] = rest * (1 - legs), rest * legs / 2, rest * legs / 2
    bones = ["pelvis", "dhoti_front_1", "dhoti_front_2", "dhoti_front_3", "thigh_l", "thigh_r"]
    give_weights(obj, bones, w, set(bones))
    return obj


def lumps(body, wrap_obj, material):
    """The knot in front, and the gathered cloth that comes up between the legs and is tucked in behind."""
    tree = tree_of(body, wrap_obj)
    made = []
    # Behind: a bunch that is narrow at the waist and opens downwards to the fork.
    ACROSS, DOWN = 15, 9
    rows = []
    for j in range(DOWN):
        t = j / (DOWN - 1)
        row = []
        for i in range(ACROSS):
            s = i / (ACROSS - 1) - 0.5
            px = s * (0.050 + 0.10 * t)
            pz = 1.004 - 0.245 * t
            hits = [tree.ray_cast(Vector((px + dx, 0.6, min(pz, 0.972))), Vector((0, -1, 0)), 1.0)[0] for dx in (-0.025, 0, 0.025)]
            y = max([h.y for h in hits if h] or [0.1])
            out = (0.017 if t < 0.05 else 0.013) * (1 - 0.75 * smooth(0.75, 1.0, t))
            edge = 1 - smooth(0.36, 0.5, abs(s)) * 0.9
            row.append((px, y + out * edge + (1 if i % 2 else -1) * 0.0055 * (1 - 0.3 * t) * edge - 0.004, pz))
        rows.append(row)
    obj = grid("tuck", np.array(rows).transpose(1, 0, 2), material, PLACE["dhoti"], (0.16, 0.25))
    v = points(obj.data)
    legs = 0.93 * smooth(0.93, 0.74, v[:, 2]) / 2
    give_weights(obj, ["pelvis", "thigh_l", "thigh_r"], np.stack([1 - 2 * legs, legs, legs], 1), {"pelvis", "thigh_l", "thigh_r"})
    made.append(obj)
    # The knot: a small roll across the bunch.
    hit = tree.ray_cast(Vector((0.012, -0.7, 0.972)), Vector((0, 1, 0)), 1.0)[0]
    n, sides = 11, 8
    rows = []
    for i in range(n):
        t = i / (n - 1) * 2 - 1
        r = 0.017 * math.sqrt(max(0.02, 1 - abs(t) ** 3))
        c = np.array([0.012 + t * 0.040, hit.y - 0.030 + 0.012 * t * t, 0.985 - 0.012 * t])
        rows.append([c + np.array([0.15 * math.sin(s / sides * math.tau) * r, math.cos(s / sides * math.tau) * r * (1 + 0.15 * math.sin(3 * s + i)), math.sin(s / sides * math.tau) * r * 1.15]) for s in range(sides + 1)])
    obj = grid("knot", np.array(rows), material, PLACE["belt"], (0.10, 0.10))
    g = obj.vertex_groups.new(name="pelvis")
    g.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    made.append(obj)
    return made


def tree_of(*objects):
    """For rays: the things without arms."""
    v, f = [], []
    for o in objects:
        k = len(v)
        v += [q.co.copy() for q in o.data.vertices]
        ids = {g.index for g in o.vertex_groups if g.name.startswith(("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky"))}
        arm = [sum(g.weight for g in q.groups if g.group in ids) > 0.5 for q in o.data.vertices] if ids else [False] * len(o.data.vertices)
        f += [tuple(k + i for i in q.vertices) for q in o.data.polygons if not any(arm[i] for i in q.vertices)]
    return BVHTree.FromPolygons(v, f)


def sandals(body, material, box, thick=0.012):
    """Flat leather soles cut after the foot, a broad strap over the instep and a loop for the big toe."""
    v = points(body.data)
    names, w = weights_of(body)
    foot = {s: sum(w[:, names.index(n + s)] for n in ("foot_", "ball_")) for s in ("l", "r")}
    all_v, all_f, all_uv = [], [], []
    u0, v0, u1, v1 = box

    def add(vv, ff, uu):
        k = len(all_v)
        all_v.extend(vv)
        for q, c in zip(ff, uu):
            all_f.append(tuple(k + i for i in q))
            all_uv.extend(c)

    bt = BVHTree.FromPolygons([q.co for q in body.data.vertices], [tuple(q.vertices) for q in body.data.polygons])
    for side in ("l", "r"):
        q = v[(foot[side] > 0.5) & (v[:, 2] < 0.035)]
        lo, hi = q[:, 1].min(), q[:, 1].max()
        ys = np.linspace(lo - 0.006, hi + 0.007, 17)
        left, right = [], []
        for y in ys:
            near_ = q[np.abs(q[:, 1] - np.clip(y, lo + 0.012, hi - 0.012)) < 0.018]
            left.append(near_[:, 0].min())
            right.append(near_[:, 0].max())
        for _ in range(2):
            left = np.convolve(np.r_[left[0], left, left[-1]], [0.25, 0.5, 0.25], "valid")
            right = np.convolve(np.r_[right[0], right, right[-1]], [0.25, 0.5, 0.25], "valid")
        t = np.linspace(-1, 1, 17)
        cap = np.sqrt(np.clip(1 - np.abs(t) ** 7, 0, 1)) * 0.96 + 0.04
        mid, half = (left + right) / 2, (right - left) / 2 * cap + 0.005
        outline = [(m + h, y) for m, h, y in zip(mid, half, ys)] + [(m - h, y) for m, h, y in list(zip(mid, half, ys))[::-1]]
        n = len(outline)
        rings = [(1.0, 0.0005), (1.02, -0.003), (1.02, -thick + 0.002), (0.98, -thick)]
        c = np.mean(outline, 0)
        vv = []
        for s, z in rings:
            vv += [(c[0] + (x - c[0]) * s, c[1] + (y - c[1]) * (s * 0.3 + 0.7), z) for x, y in outline]
        ff, uu = [], []
        place = lambda i, r: (u0 + (u1 - u0) * (0.02 + 0.2 * r / 3), v0 + (v1 - v0) * i / n)  # noqa: E731
        for r in range(3):
            for i in range(n):
                j = (i + 1) % n
                ff.append((r * n + i, (r + 1) * n + i, (r + 1) * n + j, r * n + j))
                uu.append([place(i, r), place(i, r + 1), place(i + 1, r + 1), place(i + 1, r)])
        flat = lambda x, y: (u0 + (u1 - u0) * (0.62 + (x - c[0]) * 3.0), v0 + (v1 - v0) * (0.5 + (y - c[1]) * 3.0))  # noqa: E731
        half_n = n // 2
        for i in range(half_n - 1):
            quad = (i, i + 1, n - 2 - i, n - 1 - i)
            ff.append(quad)
            uu.append([flat(*vv[k][:2]) for k in quad])
            low = tuple(3 * n + k for k in quad[::-1])
            ff.append(low)
            uu.append([flat(*vv[k][:2]) for k in low])
        add(vv, ff, uu)
        # Straps follow the skin of the foot.
        inner = 1 if side == "r" else -1
        for y0, y1, broad in ((lo + 0.088, lo + 0.100, 0.026), (lo + 0.118, lo + 0.108, 0.020)):
            N = 12
            strip = []
            for i in range(N + 1):
                s = i / N
                a = math.pi * (1 - s)
                ym = y0 + (y1 - y0) * s
                k = int(np.clip(np.searchsorted(ys, ym), 1, 16))
                cx, hx = mid[k], (right[k] - left[k]) / 2 + 0.004
                row = []
                for e in (-0.5, 0.5):
                    p = Vector((cx, ym + e * broad, 0.018))
                    d = Vector((math.cos(a), 0, math.sin(a)))
                    if i in (0, N):
                        row.append((cx + math.copysign(hx, d.x), ym + e * broad, -0.004))
                        continue
                    hit = bt.ray_cast(p + d * 0.12, -d, 0.12)[0]
                    row.append(tuple((hit if hit else p + d * hx) + d * 0.0035))
                strip.append(row)
            vv, ff, uu = [], [], []
            for lift in (0, 1):
                for i, row in enumerate(strip):
                    for r in row:
                        d = (Vector(r) - Vector((mid[8], r[1], 0.018))).normalized()
                        vv.append(tuple(Vector(r) + d * 0.0028 * lift))
            m = (N + 1) * 2
            for i in range(N):
                a, b, c2, d2 = i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2
                for quad in ((m + a, m + b, m + c2, m + d2), (a, m + a, m + d2, d2), (b, c2, m + c2, m + b)):
                    ff.append(quad)
                    uu.append([(u0 + (u1 - u0) * (0.27 + 0.12 * (k % 2)), v0 + (v1 - v0) * ((k % m) // 2) / N) for k in quad])
            add(vv, ff, uu)
    obj = new_object("sandals", all_v, all_f, all_uv, material)
    form = bmesh.new()
    form.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(form, faces=form.faces)
    form.to_mesh(obj.data)
    form.free()
    obj.data.shade_smooth()
    for q in obj.data.polygons:
        pass
    keep = {"foot_l", "ball_l", "foot_r", "ball_r"}
    for k, name in enumerate(names):
        if name not in keep:
            w[:, k] = 0
    # A sole bends only at the ball of the foot.
    ww = np.zeros((len(all_v), len(names)))
    for i, q in enumerate(all_v):
        s = "l" if q[0] > 0 else "r"
        ball = bpy.data.objects["rig"].data.bones["ball_" + s].head_local.y
        b = 1 - smooth(ball - 0.018, ball + 0.018, q[1])
        ww[i, names.index("ball_" + s)] = b
        ww[i, names.index("foot_" + s)] = 1 - b
    give_weights(obj, names, ww, keep)
    return obj


def watch(cloth, material, gold, dial, x=0.105, z=0.905):
    """His pocket watch, hanging from the roll at the waist."""
    tree = tree_of(*cloth)
    hit, normal, _, _ = tree.ray_cast(Vector((x, -0.7, z)), Vector((0, 1, 0)), 1.0)
    # Flat on the hips, before the highest fold near it.
    normal = Vector((x, hit.y + 0.045, 0)).normalized()
    front = [tree.ray_cast(Vector((x + dx, -0.7, z + dz)), Vector((0, 1, 0)), 1.0)[0] for dx in (-0.02, 0, 0.02) for dz in (-0.02, 0, 0.02)]
    far = max((q - hit) @ normal for q in front if q)
    c = Vector(hit) + normal * (far + 0.010)
    right = Vector((0, 0, 1)).cross(normal)
    vv, ff, uu = [], [], []
    R, N = 0.024, 20
    rings = [(0.0, 0.0065, "d"), (0.80, 0.0060, "d"), (0.88, 0.0075, "g"), (1.0, 0.004, "g"), (1.0, -0.004, "g"), (0.7, -0.008, "g")]
    for r, h, _k in rings:
        for i in range(N):
            a = math.tau * i / N
            vv.append(tuple(c + (right * math.cos(a) + Vector((0, 0, 1)) * math.sin(a)) * R * r + normal * h))
    for r in range(len(rings) - 1):
        for i in range(N):
            j = (i + 1) % N
            ff.append((r * N + i, (r + 1) * N + i, (r + 1) * N + j, r * N + j))
            if r == 0:
                f = lambda k, q: (dial[0] + (dial[2] - dial[0]) * (0.5 + 0.48 * q * math.cos(math.tau * k / N)), dial[1] + (dial[3] - dial[1]) * (0.5 + 0.48 * q * math.sin(math.tau * k / N)))  # noqa: E731
                uu += [f(i, 0), f(i, 1), f(i + 1, 1), f(i + 1, 0)]
            else:
                uu += [((gold[0] + gold[2]) / 2, (gold[1] + gold[3]) / 2)] * 4
    # Crown, ring and a cord up to the waist.
    line = [c + Vector((0, 0, R)), c + Vector((0, 0, R + 0.012))]
    for zz in np.linspace(z + R + 0.02, 0.99, 6):
        h2 = tree.ray_cast(Vector((x - (zz - z) * 0.25, -0.7, zz)), Vector((0, 1, 0)), 1.0)[0]
        line.append((h2 if h2 else c) + normal * 0.004)
    S = 5
    base = len(vv)
    for k, p in enumerate(line):
        r = 0.0035 if k < 2 else 0.0013
        for i in range(S):
            a = math.tau * i / S
            vv.append(tuple(p + (right * math.cos(a) + normal * math.sin(a)) * r))
    for k in range(len(line) - 1):
        for i in range(S):
            j = (i + 1) % S
            ff.append((base + k * S + i, base + k * S + j, base + (k + 1) * S + j, base + (k + 1) * S + i))
            uu += [((gold[0] + gold[2]) / 2, (gold[1] + gold[3]) / 2)] * 4
    obj = new_object("watch", vv, ff, uu, material)
    form = bmesh.new()
    form.from_mesh(obj.data)
    bmesh.ops.remove_doubles(form, verts=form.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(form, faces=form.faces)
    form.to_mesh(obj.data)
    form.free()
    obj.data.shade_smooth()
    vv = obj.data.vertices
    # It rides on the cloth below it, as one stiff piece.
    names, w = weights_of(cloth[0])
    p = points(cloth[0].data)
    for q in vv:
        at = np.array(c) if q.co.z < z + R + 0.013 else np.array(q.co)
        near = np.argsort(np.linalg.norm(p - at, axis=1))[:12]
        for k, value in enumerate(w[near].mean(0)):
            if value > 0.004:
                (obj.vertex_groups.get(names[k]) or obj.vertex_groups.new(name=names[k])).add([q.index], float(value), "REPLACE")
    return obj
