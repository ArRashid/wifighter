"""Step 4: long hair combed from the parting to a low bun, and the brows, as cards of strands on the head; the bun.
Args: <out.blend>. Works on s3_parts.blend."""
import json
import sys
sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from common import *
import zones as Z
from mathutils.bvhtree import BVHTree

out, = args()
rig, head = bpy.data.objects["rig"], bpy.data.objects["head"]
mesh = head.data
co = points(mesh)
mesh.calc_loop_triangles()
tris = np.array([t.vertices[:] for t in mesh.loop_triangles])
old = np.load(WORK + "/fit/head_paint.npz")["old"][np.array([t.loops[:] for t in mesh.loop_triangles])].mean(1)
IN_MOUTH = (old[:, 0] < 0.16) & (old[:, 1] < 0.64) | (old[:, 0] > 0.755) & (old[:, 0] < 0.93) & (old[:, 1] < 0.137)
nor = np.array([v.normal[:] for v in mesh.vertices])
ear = np.load(WORK + "/fit/head_paint.npz")["ear"]
can = np.load(WORK + "/fit/head_paint.npz")["can"]  # the same points on the head of Modi Ji, see zones.py
fields = {k.name: points(mesh, k) - co for k in mesh.shape_keys.key_blocks[1:]}

# --- Volume of the combed hair, a small round nose ---
dens = Z.hair_density(can, ear) * (ear < 0.02)
part_ = np.exp(-(can[:, 0] / 0.006) ** 2) * Z.step(0.03, -0.03, can[:, 1])  # the hair lies flat along the parting
deep_ = Z.step(0.0, 0.030, can[:, 1] - np.interp(can[:, 2], Z.HAIR_Z, Z.HAIR_Y))  # rises quickly behind the hairline
shift = nor * (dens * (0.0025 + 0.0045 * deep_ + (0.0045 + 0.0035 * deep_) * Z.step(1.560, 1.630, can[:, 2])) * (1 - 0.30 * part_))[:, None]
front_ = (np.abs(co[:, 0]) < 0.006) & (co[:, 2] > 1.530) & (co[:, 2] < 1.560)
tip_ = co[front_][np.argmin(co[front_][:, 1])]
R_ = 0.0135
ball_ = tip_ + [0, R_ - 0.0004, 0.0008]
d_ = co - ball_
far_ = np.linalg.norm(d_, axis=1)
near_ = np.exp(-(np.linalg.norm(co - tip_, axis=1) / 0.0095) ** 2) * (nor[:, 1] < 0.2)
shift += ((ball_ + d_ / far_[:, None] * R_) - co) * (0.65 * near_)[:, None]
shift += 0.14 * fields["smile"] - 0.12 * fields["mouth_open"]  # the lips close, a friendly face
print("NOSE TIP", tip_, "moved", np.abs(shift).max(0))
for k in mesh.shape_keys.key_blocks:
    k.data.foreach_set("co", (points(mesh, k) + shift).ravel())
co = co + shift
set_points(mesh, co)
mesh.update()
nor = np.array([v.normal[:] for v in mesh.vertices])
tree = BVHTree.FromPolygons([Vector(p) for p in co], tris.tolist())
rng = np.random.default_rng(12)
bones = {g.index: g.name for g in head.vertex_groups}
weight = [{bones[g.group]: g.weight for g in v.groups} for v in mesh.vertices]

BUN_Z = 1.532
verts, normals, polys, uvs, roots = [], [], [], [], []


def sample(zone, count, box, keep=None):
    """Even random places on the skin where the zone says so."""
    a, b, c = co[tris[:, 0]], co[tris[:, 1]], co[tris[:, 2]]
    centre = can[tris].mean(1)
    ok = np.all((centre > box[0]) & (centre < box[1]), axis=1)
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) * ok * ~IN_MOUTH
    pick = rng.choice(len(tris), count * 30, p=area / area.sum())
    r = rng.random((len(pick), 2)); flip = r.sum(1) > 1; r[flip] = 1 - r[flip]
    w = np.c_[1 - r.sum(1), r]
    p = (co[tris[pick]] * w[:, :, None]).sum(1)
    e = (ear[tris[pick]] * w).sum(1)
    real, p = p, (can[tris[pick]] * w[:, :, None]).sum(1)
    chance = zone(p, e)
    near_ear = (np.abs(p[:, 0]) > 0.062) & (p[:, 1] > -0.061) & (p[:, 1] < -0.020) & (p[:, 2] > 1.500) & (p[:, 2] < 1.592)
    near_ear |= (np.abs(p[:, 0]) > 0.055) & (p[:, 1] > -0.066) & (p[:, 1] < -0.008) & (p[:, 2] > 1.470) & (p[:, 2] < 1.512)  # nor under the lobes
    chance = np.where((chance < 0.06) | (e > 0.02) | near_ear | ((p[:, 1] > -0.03) & (p[:, 2] < 1.494)), 0, chance)
    good = rng.random(len(p)) < chance
    p, real, w, pick = p[good], real[good], w[good], pick[good]
    # thin out: the farthest of some candidates each time
    chosen = [0]
    dist = np.linalg.norm(p - p[0], axis=1)
    while len(chosen) < min(count, len(p)):
        i = int(np.argmax(dist * rng.uniform(0.75, 1, len(p))))
        chosen.append(i)
        dist = np.minimum(dist, np.linalg.norm(p - p[i], axis=1))
    n = (nor[tris[pick]] * w[:, :, None]).sum(1)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return [(real[i], n[i], tris[pick[i]], w[i], p[i]) for i in chosen]


def unit(v):
    return v / (np.linalg.norm(v) + 1e-9)


HEART = np.array([0, -0.050, 1.575])


def crest(p):
    return float(Z.step(0.070, -0.050, p[1]) * Z.step(1.590, 1.665, p[2]))


def round_normal(p, n):
    """The light sees one soft head, not single strips."""
    d = (np.array(p) - HEART) / np.array([0.078, 0.105, 0.100]) ** 2
    m = unit(np.array(n) * 0.65 + unit(d) * 0.35)
    m[2] = max(m[2], -0.35)
    front = Z.step(-0.055, -0.115, p[1]) * Z.step(1.605, 1.640, p[2])  # the lamps behind her must not turn the hair over the forehead white
    # On the crown, strips that turn away from the camera got a white edge from the same lamps, however rough they are.
    turn_ = max(0.40 * front, 0.26 * crest(p))
    m = m * (1 - turn_) + np.array([0, -1.0, 0.25]) * turn_
    return unit(m)


def card(root, way, length, wide, column, row, lift, segments=2, hug=1.0, fall=0.0, tip=0.85, v1=None, tilt=0.12, both=False):
    """One strip from a root. `lift`(t): height above the skin; `hug`: how much it follows the skull."""
    p, n, tri, w = root[:4]
    start = len(verts)
    place, normal = np.array(p), np.array(n)
    way = unit(way - normal * np.dot(way, normal))
    turn = rng.uniform(-tilt, tilt)
    line, ups = [], []
    for k in range(segments + 1):
        t = k / segments
        line.append(place + normal * lift(t)); ups.append(normal)
        step_ = way * length / segments
        near, nn, _f, _d = tree.find_nearest(Vector(place + step_))
        free = place + step_ + np.array([0, 0, -fall * length * t / segments])
        place = np.array(near) * hug + free * (1 - hug)
        normal = unit(normal * (1 - hug) + np.array(nn) * hug)
        way = unit(way - normal * np.dot(way, normal) * hug + np.array([0, 0, -fall]) / segments)
    if row != 1:  # hair never lies on the ears
        for q in line[1:]:
            _p, _n, f_, _d = tree.find_nearest(Vector(q))
            if ear[tris[f_]].max() > 0.02:
                return
    c0, c1 = column / 8 + 0.003, (column + 1) / 8 - 0.003
    if rng.random() < 0.5:
        c0, c1 = c1, c0
    r0, r1 = v1 or ((0.502, 0.998), ((0.002, 0.123), (0.127, 0.248))[rng.integers(2)], (0.252, 0.498))[row]
    for k in range(segments + 1):
        t = k / segments
        along = unit(line[min(k + 1, segments)] - line[max(k - 1, 0)])
        side = unit(np.cross(along, ups[k]))
        side = unit(side * math.cos(turn) + ups[k] * math.sin(turn))
        half = wide / 2 * (1 - (1 - tip) * t)
        for s, u in ((-1, c0), (1, c1)):
            q = line[k] + side * half * s
            near, nn, _f, _d = tree.find_nearest(Vector(q))
            sunk = lift(t) * 0.75 + 0.0003 - np.dot(q - np.array(near), np.array(nn))
            if sunk > 0:  # the edges lie on the skin too
                q = q + np.array(nn) * sunk
            verts.append(q)
            normals.append(round_normal(q, ups[k]))
            uvs.append((u, r0 + (r1 - r0) * t))
            roots.append((tri, w))
        if k:
            i = start + 2 * k
            f = (i - 2, i - 1, i + 1, i)
            a_, b_, c_ = (verts[j] for j in f[:3])
            polys.append(f if np.dot(np.cross(b_ - a_, c_ - a_), ups[k]) > 0 else f[::-1])
    if both:  # a back of its own with the light of the front: a flipped back would be black
        n_ = len(verts) - start
        for part in (verts, normals, uvs, roots):
            part.extend(part[start:start + n_])
        polys.extend([tuple(i + n_ for i in f[::-1]) for f in polys[-segments:]])


jitter = lambda s: rng.normal(0, s, 3)
flow = lambda p: Z.flow(np.array(p)[None])[0]
pick_ = lambda *c: int(rng.choice(c))
BOX = (np.array([-0.12, -0.17, 1.455]), np.array([0.12, 0.09, 1.72]))
dens_h = Z.hair_density
# --- Three layers, long and close to the skull, all on their way to the bun ---
for layer, count in enumerate((330, 260, 90)):
    for r in sample(dens_h, count, BOX):
        p = r[4]
        d = float(dens_h(p[None], np.zeros(1))[0])
        near_bun = float(Z.step(0.030, 0.090, np.linalg.norm(p - Z.BUN)))
        long = rng.uniform(0.048, 0.068) * (0.45 + 0.55 * near_bun)
        high = (0.0010, 0.0020, 0.0034)[layer] * rng.uniform(0.75, 1.2) * (0.6 + 0.4 * near_bun) * (1 - 0.75 * crest(r[0]))
        col = pick_(4, 0, 1) if d < 0.55 else pick_(5, 6) if layer == 2 else pick_(0, 1, 2, 3)
        card(r, flow(p) + jitter(0.06), long, 0.0135, col, 0, lambda t, h=high: 0.0005 + h * math.sin(math.pi * min(1, 0.04 + t * 0.90)) ** 0.8, 4, hug=0.98)
# --- Single loose hairs: they make the outline soft ---
for r in sample(lambda p, e: dens_h(p, e) * (dens_h(p, e) > 0.5), 44, BOX):
    card(r, flow(r[4]) + jitter(0.30), rng.uniform(0.024, 0.040), 0.012, pick_(6, 7), 0, lambda t, h=rng.uniform(0.003, 0.007): 0.0005 + h * t ** 0.8, 2, hug=0.85, tilt=0.5, both=True)
# The brows are painted, see paint_face.py: strips cut out hard had ragged ends.
print("CARD TRIS", len(polys) * 2)
cards = bpy.data.meshes.new("hair")
cards.from_pydata(verts, [], polys)
flat = [i for f in polys for i in f]
cards.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([uvs[i] for i in flat]).ravel())
for f in cards.polygons:
    f.use_smooth = True
hair = bpy.data.objects.new("hair", cards)
bpy.context.scene.collection.objects.link(hair)
for i, (tri, w) in enumerate(roots):
    total = {}
    for v, a in zip(tri, w):
        for bone, b in weight[v].items():
            total[bone] = total.get(bone, 0) + a * b
    for bone, b in total.items():
        if b > 0.01:
            (hair.vertex_groups.get(bone) or hair.vertex_groups.new(name=bone)).add([i], b, "REPLACE")
hair.shape_key_add(name="Basis")
allv = np.array(verts)
for key, field in fields.items():
    shift = np.array([(field[tri] * w[:, None]).sum(0) for tri, w in roots])
    hair.shape_key_add(name=key, from_mix=False).data.foreach_set("co", (allv + shift).ravel())
cards.normals_split_custom_set_from_vertices([tuple(n) for n in normals])

# The scalp sinks a little below the cards
sink = 0.0006 * np.clip(Z.hair(can, ear) * Z.step(-0.004, 0.010, can[:, 1] - np.interp(can[:, 2], Z.HAIR_Z, Z.HAIR_Y)), 0, 1) 
for k in mesh.shape_keys.key_blocks:
    k.data.foreach_set("co", (points(mesh, k) - nor * sink[:, None]).ravel())
set_points(mesh, co - nor * sink[:, None])

# The skin below the hair takes the light like the hair on it: else gaps show between the strands.
now_ = np.array([v.normal[:] for v in mesh.vertices])
p_ = points(mesh)
share_ = np.clip(Z.hair_density(can, ear) * 1.5, 0, 1)
soft_ = np.array([round_normal(a, b) for a, b in zip(p_, now_)])
mixed_ = now_ * (1 - share_[:, None]) + soft_ * share_[:, None]
mixed_ /= np.linalg.norm(mixed_, axis=1, keepdims=True)
# Inner lips and mouth look to the front: the lamps behind him would draw a white line on them.
in_ = Z.step(1.470, 1.480, can[:, 2]) * Z.step(1.514, 1.507, can[:, 2]) * (np.abs(can[:, 0]) < 0.036) * (can[:, 1] < -0.05) * Z.step(-0.95, -0.70, now_[:, 1])
mixed_ = mixed_ * (1 - in_[:, None]) + np.array([0, -0.97, -0.24]) * in_[:, None]
mixed_ /= np.linalg.norm(mixed_, axis=1, keepdims=True)
mesh.normals_split_custom_set_from_vertices([tuple(q) for q in mixed_])

# --- The bun: a flat ball wound like a rope, low at the back of the head ---
hit, hn, _f, _d = tree.ray_cast(Vector((0, 0.3, BUN_Z)), Vector((0, -1, 0)))
AXIS = unit(np.array([0, 1.0, -0.18]))
E1 = np.array([1.0, 0, 0]); E2 = np.cross(AXIS, E1)
MID = np.array(hit) + AXIS * 0.010
WIDE, HIGH, DEEP = 0.044, 0.041, 0.033
PATCH = (0.880, 0.255, 0.995, 0.495)  # strands without gaps in the hair picture, running along u
bv, bp, bu = [], [], []
R_N, A_N = 16, 40
for i in range(R_N + 1):
    q = i / R_N * 2.05  # from the pole at the back to where it meets the head
    for k in range(A_N + 1):
        a = math.tau * k / A_N
        coil = q * 4.6 + a * 1.0  # the rope runs to the middle in a spiral
        swell = 1 + 0.050 * abs(math.sin(coil / 2 * 1.5)) ** 0.7 - 0.05 + 0.012 * math.sin(a * 3 + q * 5)
        r = math.sin(q) * swell
        bv.append(MID + E1 * math.cos(a) * r * WIDE + E2 * math.sin(a) * r * HIGH + AXIS * math.cos(q) * DEEP * swell)
for i in range(R_N):
    for k in range(A_N):
        f = (i * (A_N + 1) + k, i * (A_N + 1) + k + 1, (i + 1) * (A_N + 1) + k + 1, (i + 1) * (A_N + 1) + k)
        bp.append(f)
        for j in f:
            row_, at_ = divmod(j, A_N + 1)
            u_ = abs((at_ / A_N * 4) % 2 - 1)
            v_ = (row_ / R_N + at_ / A_N * 0.18) / 1.18
            bu.append((PATCH[0] + (PATCH[2] - PATCH[0]) * u_, PATCH[1] + (PATCH[3] - PATCH[1]) * v_))
a_, b_, c_ = (np.array(bv[j]) for j in bp[A_N * 8][:3])
if np.dot(np.cross(b_ - a_, c_ - a_), a_ - MID) < 0:
    bp = [f[::-1] for f in bp]
    bu = [q for k in range(0, len(bu), 4) for q in bu[k:k + 4][::-1]]
data = bpy.data.meshes.new("bun")
data.from_pydata([tuple(q) for q in bv], [], bp)
data.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(bu).ravel())
for f in data.polygons:
    f.use_smooth = True
o = bpy.data.objects.new("bun", data)
bpy.context.scene.collection.objects.link(o)
o.vertex_groups.new(name="head").add(range(len(bv)), 1.0, "REPLACE")
print("BUN", MID, "TRIS", len(bp) * 2)
for n in ("hair", "bun"):
    o = bpy.data.objects[n]
    o.parent = rig
    m = o.modifiers.new("Armature", "ARMATURE"); m.object = rig
bpy.ops.wm.save_as_mainfile(filepath=out)
