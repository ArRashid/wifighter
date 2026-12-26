"""Step 4: hair, beard, moustache and brows as cards of strands on the head, as he has none, no glasses.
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
fields = {k.name: points(mesh, k) - co for k in mesh.shape_keys.key_blocks[1:]}

# --- Last shaping after the photos: volume under the hair, a longer round chin beard, a round nose, lips closer ---
dens = Z.hair_density(co, ear) * (ear < 0.02)
shift = nor * (dens * (0.0020 + 0.0150 * Z.step(1.590, 1.645, co[:, 2]) + 0.0058 * Z.step(1.555, 1.595, co[:, 2]) * Z.step(-0.075, -0.045, co[:, 1])))[:, None]
full = Z.beard_density(co, ear)
chin_ = np.exp(-(co[:, 0] / 0.030) ** 2) * Z.step(1.480, 1.455, co[:, 2]) * Z.step(-0.075, -0.110, co[:, 1]) * full
shift += chin_[:, None] * np.array([0, -0.0014, -0.0070])
corner = Z.step(0.030, 0.055, np.abs(co[:, 0])) * Z.step(1.485, 1.460, co[:, 2]) * Z.step(-0.055, -0.085, co[:, 1]) * full
shift += corner[:, None] * np.c_[-np.sign(co[:, 0]) * 0.0090, 0 * ear, 0 * ear + 0.0030]
front_ = (np.abs(co[:, 0]) < 0.006) & (co[:, 2] > 1.512) & (co[:, 2] < 1.545)
tip_ = co[front_][np.argmin(co[front_][:, 1])]
R_ = 0.0118
ball_ = tip_ + [0, R_ - 0.0004, 0.0008]
d_ = co - ball_
far_ = np.linalg.norm(d_, axis=1)
near_ = np.exp(-(np.linalg.norm(co - tip_, axis=1) / 0.0095) ** 2) * (nor[:, 1] < 0.2)
shift += ((ball_ + d_ / far_[:, None] * R_) - co) * (0.35 * near_)[:, None]
wing_ = np.exp(-((np.abs(co[:, 0]) - 0.017) / 0.010) ** 2 - ((co[:, 2] - 1.5235) / 0.011) ** 2) * Z.step(-0.120, -0.134, co[:, 1])
shift[:, 0] += np.sign(co[:, 0]) * wing_ * 0.0006  # broad wings of the nose
shift -= 0.12 * fields["mouth_open"]
shift[:, 1] -= 0.08 * np.maximum(0, co[:, 1] + 0.015) * Z.step(1.490, 1.545, co[:, 2]) * (ear < 0.02)  # the back of the head was too deep
border_ = np.load(WORK + "/fit/head_fields.npz")["edge"]
far_b = np.linalg.norm(co[:, None] - co[border_][None], axis=2).min(1)
shift *= Z.step(0.0, 0.014, far_b)[:, None]  # the neck begins there and must meet the head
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

verts, normals, polys, uvs, roots = [], [], [], [], []


def sample(zone, count, box, keep=None):
    """Even random places on the skin where the zone says so."""
    a, b, c = co[tris[:, 0]], co[tris[:, 1]], co[tris[:, 2]]
    centre = (a + b + c) / 3
    ok = np.all((centre > box[0]) & (centre < box[1]), axis=1)
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) * ok * ~IN_MOUTH
    pick = rng.choice(len(tris), count * 30, p=area / area.sum())
    r = rng.random((len(pick), 2)); flip = r.sum(1) > 1; r[flip] = 1 - r[flip]
    w = np.c_[1 - r.sum(1), r]
    p = (co[tris[pick]] * w[:, :, None]).sum(1)
    e = (ear[tris[pick]] * w).sum(1)
    chance = zone(p, e)
    near_ear = (np.abs(p[:, 0]) > 0.062) & (p[:, 1] > -0.061) & (p[:, 1] < -0.020) & (p[:, 2] > 1.500) & (p[:, 2] < 1.592)
    chance = np.where((chance < 0.06) | (e > 0.02) | near_ear | ((p[:, 1] > -0.03) & (p[:, 2] < 1.494)), 0, chance)
    good = rng.random(len(p)) < chance
    p, w, pick = p[good], w[good], pick[good]
    # thin out: the farthest of some candidates each time
    chosen = [0]
    dist = np.linalg.norm(p - p[0], axis=1)
    while len(chosen) < min(count, len(p)):
        i = int(np.argmax(dist * rng.uniform(0.75, 1, len(p))))
        chosen.append(i)
        dist = np.minimum(dist, np.linalg.norm(p - p[i], axis=1))
    n = (nor[tris[pick]] * w[:, :, None]).sum(1)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return [(p[i], n[i], tris[pick[i]], w[i]) for i in chosen]


def unit(v):
    return v / (np.linalg.norm(v) + 1e-9)


HEART = np.array([0, -0.045, 1.560])


def round_normal(p, n):
    """The light sees one soft head, not single strips."""
    d = (np.array(p) - HEART) / np.array([0.078, 0.105, 0.100]) ** 2
    m = unit(np.array(n) * 0.55 + unit(d) * 0.45)
    m[2] = max(m[2], -0.35)  # below the chin it still takes some light, like real hair that lets light through
    return unit(m)


def card(root, way, length, wide, column, row, lift, segments=2, hug=1.0, fall=0.0, tip=0.85, v1=None, tilt=0.12, both=False):
    if row == 1 and v1 is None:  # white or dark strands
        v1 = (0.127, 0.248) if rng.random() < Z.grey(np.array(root[0])[None])[0] else (0.002, 0.123)
    """One strip from a root. `lift`(t): height above the skin; `hug`: how much it follows the skull."""
    p, n, tri, w = root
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
BOX = (np.array([-0.12, -0.16, 1.47]), np.array([0.12, 0.07, 1.70]))
dens_h = lambda p, e: Z.hair_density(p, e)
# --- Head: a low layer, then looser ones; combed back from the front edge ---
for layer, count in enumerate((290, 200, 30)):
    for r in sample(lambda p, e: dens_h(p, e) * Z.step(1.610, 1.624, p[:, 2]), count, BOX):
        p = r[0]
        d = float(dens_h(p[None], np.zeros(1))[0])
        back = float(Z.step(-0.02, 0.04, p[1]))
        high = (0.0025, 0.0058, 0.0080)[layer] * (0.8 + 0.2 * back) * (1 - 0.45 * back) * float(Z.step(0.078, 0.045, abs(p[0])) * 0.6 + 0.4) * rng.uniform(0.75, 1.15)
        col = pick_(4, 5) if d < 0.55 else pick_(5, 6) if layer == 2 else pick_(0, 1, 2, 3)
        card(r, flow(p) + jitter(0.09), rng.uniform(0.030, 0.046), 0.0125, col, 0, lambda t, h=high: 0.0005 + h * math.sin(math.pi * min(1, 0.04 + t * 0.90)) ** 0.8, 3, hug=0.97, both=layer == 1 and p[1] < -0.045)
for layer, count in enumerate((410, 290)):
    for r in sample(lambda p, e: dens_h(p, e) * Z.step(1.626, 1.610, p[:, 2]), count, BOX):
        p = r[0]
        d = float(dens_h(p[None], np.zeros(1))[0])
        burn = float(Z.step(-0.040, -0.052, p[1]))
        low = float(Z.step(1.530, 1.500, p[2]))
        long = rng.uniform(0.020, 0.030) * (1 - 0.40 * burn) * (1 - 0.40 * low)
        high = (0.0026, 0.0070)[layer] * (1 + 0.6 * float(Z.step(1.565, 1.60, p[2]))) * (1 - 0.5 * low) * (1 - 0.5 * burn) * rng.uniform(0.7, 1.2)
        col = pick_(4, 5) if d < 0.55 or low > 0.6 else pick_(1, 2, 4) if layer else pick_(0, 1, 2, 3)
        card(r, flow(p) + jitter(0.12), long, 0.0115, col, 2, lambda t, h=high: 0.0004 + h * t ** 0.7, 2)
# --- Beard: short and round; stubble on the cheeks ---
BOX = (np.array([-0.12, -0.18, 1.41]), np.array([0.12, 0.0, 1.60]))
no = np.zeros(1)
for layer, count in enumerate((585, 505)):
    for r in sample(lambda p, e: Z.beard_density(p, e) ** (1.0 + 0.8 * layer), count, BOX):
        p, n = r[0], r[1]
        d = float(Z.beard_density(p[None], no)[0])
        front = float(Z.step(-0.085, -0.128, p[1]))
        low = float(Z.step(1.492, 1.465, p[2]))
        way = flow(p) + jitter(0.20)
        if n[2] < -0.45:  # below the chin it curls forward and closes the round
            way = np.array([p[0] * 3, -0.75, -0.55]) + jitter(0.18)
        long = (0.0072 + 0.0030 * front + 0.0048 * front * low) * (0.62 + 0.38 * d) * rng.uniform(0.8, 1.2)
        high = (0.0011 + 0.0018 * front * low + 0.0010 * d) * (0.8 + 0.7 * layer) * rng.uniform(0.6, 1.25)
        col = pick_(5, 6) if d < 0.35 else pick_(4, 5, 3) if d < 0.62 else pick_(0, 1, 2) if layer == 0 else pick_(1, 2, 3)
        card(r, way, long, 0.0088 - 0.003 * float(Z.step(-0.075, -0.064, p[1])), col, 1, lambda t, h=high: 0.0003 + h * t ** 0.8, 2, hug=0.93 - 0.25 * front * low, fall=0.12 * low, both=n[2] < -0.15 or low > 0.8 and layer == 1)
# --- Moustache ---
for r in sample(lambda p, e: np.sqrt(Z.moustache(p)) * ((p[:, 2] > 1.5005) | (np.abs(p[:, 0]) > 0.0290)) * (0.45 + 0.55 * Z.step(1.514, 1.507, p[:, 2])), 250, BOX):
    p = r[0]
    card(r, flow(p) + jitter(0.16), rng.uniform(0.0050, 0.0074), 0.0062, pick_(0, 1, 2, 3), 1, lambda t, h=rng.uniform(0.0008, 0.0026): 0.0003 + h * math.sin(0.3 + t * 2.0), 2, hug=1.0)
# --- Single loose hairs: they make the outline soft ---
for r in sample(lambda p, e: np.maximum(dens_h(p, e) * (p[:, 2] > 1.53) * (dens_h(p, e) > 0.6), 0.8 * Z.beard_density(p, e) * (p[:, 2] < 1.475)), 24, (np.array([-0.12, -0.18, 1.41]), np.array([0.12, 0.07, 1.70]))):
    p = r[0]
    face = p[1] < -0.06 and p[2] < 1.55
    card(r, flow(p) + jitter(0.30), rng.uniform(0.010, 0.014) if face else rng.uniform(0.028, 0.046), 0.009 if face else 0.013, 6 if face else pick_(6, 7), 1 if face else 0,
            lambda t, h=rng.uniform(0.003, 0.006) if face else rng.uniform(0.004, 0.007): 0.0005 + h * t ** 0.8, 2, hug=0.8, tilt=0.5, both=True)
# --- Brows: white, lying flat, a little longer outside ---
line = np.array(Z.brow_line())
for s in (1, -1):
    for k in range(80):
        t = (k + rng.random()) / 80
        q = t * (len(line) - 1); i = min(int(q), len(line) - 2)
        c = line[i] + (line[i + 1] - line[i]) * (q - i) + np.array([0, 0, rng.normal(0, 0.0017 * (1 - 0.55 * t)) - 0.0006])
        near, nn, f, _d = tree.find_nearest(Vector(c * [s, 1, 1]))
        tri = tris[f]
        w = 1 / (np.linalg.norm(co[tri] - np.array(near), axis=1) + 1e-6); w /= w.sum()
        along = unit(line[-1] - line[0])
        way = np.array([s * along[0], along[1], along[2] + 0.75 - 1.25 * t]) + jitter(0.13)
        card((np.array(near), np.array(nn), tri, w), way, rng.uniform(0.0065, 0.0105), 0.0046, 7, 1, lambda x, h=rng.uniform(0.0008, 0.0022): 0.0003 + h * math.sin(0.3 + x * 2.0), 2, v1=(0.002, 0.123), tip=0.7)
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
sink = 0.0006 * np.clip(Z.hair(co, ear) * Z.step(-0.004, 0.010, co[:, 1] - np.interp(co[:, 2], Z.HAIR_Z, Z.HAIR_Y)), 0, 1) 
for k in mesh.shape_keys.key_blocks:
    sink = sink * ~border_
    k.data.foreach_set("co", (points(mesh, k) - nor * sink[:, None]).ravel())
set_points(mesh, co - nor * sink[:, None])

# The skin below a beard takes the light like the hair on it: else dark gaps show between the strands.
now_ = np.array([v.normal[:] for v in mesh.vertices])
seam_ = np.load(WORK + "/fit/head_fields.npz")
now_ = np.where(seam_["edge"][:, None], seam_["whole"], now_)  # the neck goes on without a line
p_ = points(mesh)
share_ = np.clip(1.6 * np.maximum(Z.beard_density(p_, ear), Z.moustache(p_)), 0, 1) * (now_[:, 1] < 0.4)
soft_ = np.array([round_normal(a, b) for a, b in zip(p_, now_)])
mixed_ = now_ * (1 - share_[:, None]) + soft_ * share_[:, None]
mixed_ /= np.linalg.norm(mixed_, axis=1, keepdims=True)
mesh.normals_split_custom_set_from_vertices([tuple(q) for q in mixed_])

for n in ("hair",):
    o = bpy.data.objects[n]
    o.parent = rig
    m = o.modifiers.new("Armature", "ARMATURE"); m.object = rig
bpy.ops.wm.save_as_mainfile(filepath=out)
