"""Step 4: hair along the edge of the muffler, moustache and brows as cards of strands on the head, and the glasses.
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

# --- Volume under the hair, a round nose, broad wings ---
dens = Z.hair_density(can, ear) * (ear < 0.02)
shift = nor * (dens * (0.0010 + 0.0040 * Z.step(1.595, 1.635, can[:, 2])))[:, None]
front_ = (np.abs(co[:, 0]) < 0.006) & (co[:, 2] > 1.528) & (co[:, 2] < 1.562)
tip_ = co[front_][np.argmin(co[front_][:, 1])]
R_ = 0.0118
ball_ = tip_ + [0, R_ - 0.0004, 0.0008]
d_ = co - ball_
far_ = np.linalg.norm(d_, axis=1)
near_ = np.exp(-(np.linalg.norm(co - tip_, axis=1) / 0.0095) ** 2) * (nor[:, 1] < 0.2)
shift += ((ball_ + d_ / far_[:, None] * R_) - co) * (0.6 * near_)[:, None]
wing_ = np.exp(-((np.abs(co[:, 0]) - 0.017) / 0.010) ** 2 - ((co[:, 2] - tip_[2] - 0.001) / 0.011) ** 2) * Z.step(-0.125, -0.139, co[:, 1])
shift[:, 0] += np.sign(co[:, 0]) * wing_ * 0.0012
shift += 0.10 * fields["smile"] - 0.20 * fields["mouth_open"]  # the lips close, a friendly face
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


HEART = np.array([0, -0.045, 1.580])


def round_normal(p, n):
    """The light sees one soft head, not single strips."""
    if p[2] > 1.605 and p[1] > -0.158:  # hair in the shadow of the muffler: the lamp behind him must not reach it
        n = np.array(n) * 0.35 + np.array([0, -1.0, 0.0]) * float(np.clip((p[2] - 1.605) / 0.03, 0, 1))
        return n / np.linalg.norm(n)
    d = (np.array(p) - HEART) / np.array([0.078, 0.105, 0.100]) ** 2
    m = unit(np.array(n) * 0.55 + unit(d) * 0.45)
    m[2] = max(m[2], -0.35)  # below the chin it still takes some light, like real hair that lets light through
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
EDGE = 0.040  # deeper than this below the muffler nobody sees hair
dens_h = lambda p, e: Z.hair_density(p, e) * (p[:, 1] < np.interp(p[:, 2], Z.HAIR_Z, Z.HAIR_Y) + EDGE)
# --- Head: a low layer, then looser ones; combed over from the parting ---
for layer, count in enumerate((200, 150, 60)):
    for r in sample(lambda p, e: dens_h(p, e) * Z.step(1.610, 1.624, p[:, 2]), count, BOX):
        p = r[4]
        d = float(dens_h(p[None], np.zeros(1))[0])
        back = float(Z.step(-0.02, 0.04, p[1]))
        high = (0.0014, 0.0027, 0.0042)[layer] * (0.55 + 0.45 * back + 0.0) * (1 - 0.45 * back) * float(Z.step(0.078, 0.045, abs(p[0])) * 0.6 + 0.4) * rng.uniform(0.75, 1.15)
        col = pick_(4, 5) if d < 0.55 else pick_(5, 6) if layer == 2 else pick_(0, 1, 2, 3)
        card(r, flow(p) + jitter(0.09), rng.uniform(0.036, 0.054), 0.0125, col, 0, lambda t, h=high: 0.0005 + h * math.sin(math.pi * min(1, 0.04 + t * 0.90)) ** 0.8, 3, hug=0.97, both=layer == 1 and p[1] < -0.045)
for layer, count in enumerate((150, 60)):
    for r in sample(lambda p, e: dens_h(p, e) * Z.step(1.626, 1.610, p[:, 2]) * (p[:, 2] > 1.562), count, BOX):
        p = r[4]
        d = float(dens_h(p[None], np.zeros(1))[0])
        burn = float(Z.step(-0.040, -0.052, p[1]))
        low = float(Z.step(1.530, 1.500, p[2]))
        long = rng.uniform(0.020, 0.030) * (1 - 0.40 * burn) * (1 - 0.40 * low)
        high = (0.0018, 0.0048)[layer] * (1 + 0.6 * float(Z.step(1.565, 1.60, p[2]))) * (1 - 0.5 * low) * (1 - 0.5 * burn) * rng.uniform(0.7, 1.2)
        col = pick_(4, 5) if d < 0.55 or low > 0.6 else pick_(1, 2, 4) if layer else pick_(0, 1, 2, 3)
        card(r, flow(p) + jitter(0.12), long, 0.0115, col, 2, lambda t, h=high: 0.0004 + h * t ** 0.7, 2)
BOX = (np.array([-0.12, -0.18, 1.41]), np.array([0.12, 0.0, 1.60]))
# --- Moustache ---
for layer, count in enumerate((300, 210)):
    for r in sample(lambda p, e: np.sqrt(Z.moustache(p)), count, BOX):
        p = r[4]
        low = float(max(Z.step(1.507, 1.499, p[2]), Z.step(0.017, 0.026, abs(p[0]))))
        room = p[2] - float(np.interp(abs(p[0]), Z.STACHE_X, Z.STACHE_LOW)) + rng.uniform(0.0006, 0.0040)  # a soft, uneven edge above the lip
        card(r, flow(p) + jitter(0.13), min(rng.uniform(0.0062, 0.0090) * (1 - 0.30 * low), max(room, 0.0026) * 1.15), 0.0056, pick_(0, 1, 2, 3), 1,
                lambda t, h=rng.uniform(0.0006, 0.0014) * (1 + 0.7 * layer): 0.0004 + h * math.sin(0.35 + t * 1.9), 2, hug=0.92, fall=0.10)
# --- Single loose hairs: they make the outline soft ---
for r in sample(lambda p, e: dens_h(p, e) * (p[:, 2] > 1.55) * (dens_h(p, e) > 0.5), 26, (np.array([-0.12, -0.18, 1.41]), np.array([0.12, 0.07, 1.70]))):
    card(r, flow(r[4]) + jitter(0.30), rng.uniform(0.022, 0.036), 0.012, pick_(6, 7), 0, lambda t, h=rng.uniform(0.003, 0.006): 0.0005 + h * t ** 0.8, 2, hug=0.85, tilt=0.5, both=True)
# --- Brows: dark, lying flat ---
line = np.array(Z.brow_line(True))
for s in (1, -1):
    for k in range(80):
        t = (k + rng.random()) / 80
        q = t * (len(line) - 1); i = min(int(q), len(line) - 2)
        c = line[i] + (line[i + 1] - line[i]) * (q - i) + np.array([0, 0, rng.normal(0, 0.0014 * (1 - 0.4 * t)) - 0.0012])
        near, nn, f, _d = tree.find_nearest(Vector(c * [s, 1, 1]))
        tri = tris[f]
        w = 1 / (np.linalg.norm(co[tri] - np.array(near), axis=1) + 1e-6); w /= w.sum()
        along = unit(line[-1] - line[0])
        way = np.array([s * along[0], along[1], along[2] + 0.75 - 1.25 * t]) + jitter(0.13)
        card((np.array(near), np.array(nn), tri, w), way, rng.uniform(0.008, 0.0125), 0.0052, 7, 1, lambda x, h=rng.uniform(0.0008, 0.0022): 0.0003 + h * math.sin(0.3 + x * 2.0), 2, v1=(0.127, 0.248), tip=0.7)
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

# The skin below the moustache takes the light like the hair on it: else dark gaps show between the strands.
now_ = np.array([v.normal[:] for v in mesh.vertices])
p_ = points(mesh)
share_ = np.clip(1.6 * Z.moustache(can), 0, 1) * (now_[:, 1] < 0.4)
dark_ = np.clip(Z.hair_density(can, ear) * 1.5, 0, 1) * (can[:, 2] > 1.585)
share_ = np.maximum(share_, dark_)
soft_ = np.array([round_normal(a, b) for a, b in zip(p_, now_)])
mixed_ = now_ * (1 - share_[:, None]) + soft_ * share_[:, None]
mixed_ /= np.linalg.norm(mixed_, axis=1, keepdims=True)
# Inner lips and mouth look to the front: the lamps behind him would draw a white line on them.
in_ = Z.step(1.470, 1.480, can[:, 2]) * Z.step(1.514, 1.507, can[:, 2]) * (np.abs(can[:, 0]) < 0.036) * (can[:, 1] < -0.05) * Z.step(-0.95, -0.70, now_[:, 1])
mixed_ = mixed_ * (1 - in_[:, None]) + np.array([0, -0.97, -0.24]) * in_[:, None]
mixed_ /= np.linalg.norm(mixed_, axis=1, keepdims=True)
mesh.normals_split_custom_set_from_vertices([tuple(q) for q in mixed_])

# --- Glasses: rectangles with a very thin silver rim, bridge and temples that run below the muffler ---
E = json.load(open(WORK + "/fit/eyes.json"))["eyes"]["l"]
cx, cz = 0.0312, E[0][2] - 0.0035
HALF_W, HALF_H, NEAR = 0.0238, 0.0140, -0.1570


def lens_at(a, k=1.0):
    ca, sa = math.cos(a), math.sin(a)
    q = 2 / 5.5
    x = cx + HALF_W * k * math.copysign(abs(ca) ** q, ca)
    z = cz + HALF_H * k * math.copysign(abs(sa) ** q, sa) * (1.0 if sa > 0 else 0.98)
    y = NEAR + 0.0065 * ((x - 0.007) / 0.046) ** 2 + 0.05 * (cz - z)  # wrapped, leaning in at the bottom
    return np.array([x, y, z])


gv, gp, gu = [], [], []
METAL, DARK = ((0.89, 0.27), (0.985, 0.38)), ((0.89, 0.43), (0.985, 0.49))


def tube(line, radius, patch=METAL, closed=False, sides=4, flat=1.0):
    line = [np.array(p) for p in line]
    start, n = len(gv), len(line)
    for k, p in enumerate(line):
        a, b = line[(k - 1) % n] if closed or k else p, line[(k + 1) % n] if closed or k < n - 1 else p
        d = unit(b - a)
        up = unit(np.cross(d, [0.03, 1, 0.02]) if abs(d[1]) < 0.8 else np.cross(d, [1, 0, 0]))
        other = np.cross(d, up)
        for j in range(sides):
            t = math.tau * (j + 0.5) / sides
            gv.append(p + (up * math.cos(t) * flat + other * math.sin(t)) * radius)
    for k in range(n if closed else n - 1):
        for j in range(sides):
            q = [start + k * sides + j, start + k * sides + (j + 1) % sides, start + (k + 1) % n * sides + (j + 1) % sides, start + (k + 1) % n * sides + j]
            gp.append(q)
            u0, v0 = patch[0]; u1, v1 = patch[1]
            gu.extend([(u0, v0), (u1, v0), (u1, v1), (u0, v1)])


lv, lp, lu = [], [], []
AROUND = 32
for s in (1, -1):
    M = np.array([s, 1, 1])
    ring = [lens_at(math.tau * k / AROUND) * M for k in range(AROUND)]
    tube(ring, 0.00046, METAL, closed=True, sides=4)
    start = len(lv)
    lv.append(lens_at(0, 0) * M)
    lv[-1][1] -= 0.0012
    lv += ring
    for k in range(AROUND):
        f = (start, start + 1 + k, start + 1 + (k + 1) % AROUND)
        f = f if s < 0 else f[::-1]
        lp.append(f)
        lu += [(0.5 + (lv[i][0] * s - cx) / HALF_W * 0.48, 0.5 + (lv[i][2] - cz) / HALF_H * 0.48) for i in f]
    hinge = lens_at(0.42)

    def beside(y, z, away=0.0022):
        """A place on the side of the head."""
        hit, _n, _f, _d = tree.ray_cast(Vector((0.2, y, z)), Vector((-1, 0, 0)))
        return np.array([hit.x + away, y, z])
    ear_z = hinge[2] - 0.001
    a1, a2, a3 = beside(-0.098, hinge[2]), beside(-0.072, ear_z), beside(-0.050, ear_z - 0.001)
    corner_ = np.array([max(hinge[0] + 0.0045, a1[0] - 0.003), hinge[1] + 0.0010, hinge[2] + 0.0004])
    temple = [hinge + [-0.003, -0.0012, 0], hinge + [0.001, -0.0015, 0.0002], corner_, corner_ * 0.5 + a1 * 0.5 + [0.0008, 0, 0], a1, a2, a3]
    tube([p * M for p in temple], 0.00070, METAL, flat=1.35)
    inner = lens_at(math.pi - 0.40)
    tube([inner * M + [0, -0.001, 0], (inner + [-0.0035, 0.0035, -0.004]) * M, (inner + [-0.0030, 0.0075, -0.0085]) * M], 0.0004, METAL)
a = lens_at(math.pi - 0.40)
tube([a + [0.003, -0.0012, 0], a + [-0.0015, -0.0014, 0.0006], [0.0028, NEAR - 0.0030, a[2] + 0.0030], [-0.0028, NEAR - 0.0030, a[2] + 0.0030], (a + [-0.0015, -0.0014, 0.0006]) * [-1, 1, 1], (a + [0.003, -0.0012, 0]) * [-1, 1, 1]], 0.00065, METAL)
for name, v, p, u in (("frame", gv, gp, gu), ("lens", lv, lp, lu)):
    data = bpy.data.meshes.new(name)
    data.from_pydata([tuple(q) for q in v], [], p)
    data.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(u).ravel())
    for f in data.polygons:
        f.use_smooth = True
    o = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(o)
    o.vertex_groups.new(name="head").add(range(len(v)), 1.0, "REPLACE")
    print(name, len(p))
for n in ("hair", "frame", "lens"):
    o = bpy.data.objects[n]
    o.parent = rig
    m = o.modifiers.new("Armature", "ARMATURE"); m.object = rig
bpy.ops.wm.save_as_mainfile(filepath=out)
