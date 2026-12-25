"""Step 5: kurta, sleeveless jacket, churidar and shoes, made from the body they cover.
Adds the bones of the swinging skirt. Args: <out.blend>. Works on s4_hair.blend."""
import sys
sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from common import *
import bmesh
from mathutils import kdtree
from zones import step

out, = args()
rig, body = bpy.data.objects["rig"], bpy.data.objects["body"]
data = np.load(WORK + "/fit/body_all.npz")
CO = data["co"]
TIGHT, BODY = set(data["tights"].tolist()), data["body"]
bone = lambda n: np.array(rig.data.bones[n].head_local)
rng = np.random.default_rng(3)
TAU = math.tau

# --- Weights of the body, to be copied to the cloth ---
names = {g.index: g.name for g in body.vertex_groups if g.name in rig.data.bones}
BW = {}
for i in BODY:
    BW[int(i)] = {names[g.group]: g.weight for g in body.data.vertices[int(i)].groups if g.group in names and g.weight > 0.002}
tree = kdtree.KDTree(len(BODY))
for i in BODY:
    if CO[i][2] < 1.46:
        tree.insert(Vector(CO[i]), int(i))
tree.balance()


def body_weights(p, near=8):
    total = {}
    for _c, i, d in tree.find_n(Vector(p), near):
        w = 1 / (d + 0.01) ** 2
        for b, a in BW[i].items():
            total[b] = total.get(b, 0) + a * w
    s = sum(total.values())
    return {b: a / s for b, a in total.items()}


ARM = ("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb")
arm_part = lambda w: sum(a for b, a in w.items() if b.startswith(ARM))

# --- The smooth suit of the MakeHuman body as a pattern ---
ids = sorted(TIGHT)
new = {i: k for k, i in enumerate(ids)}
suit_faces = [[new[i] for i in f] for f in data["faces"].tolist() if all(i in TIGHT for i in f)]
suit = CO[ids].copy()
links = [set() for _ in ids]
for f in suit_faces:
    for a, b in zip(f, f[1:] + f[:1]):
        links[a].add(b); links[b].add(a)
links = [list(s) for s in links]


def relax(field, times, amount=0.5, where=None):
    field = np.array(field, float)
    for _ in range(times):
        mean = np.array([field[l].mean(0) if l else field[k] for k, l in enumerate(links)])
        step_ = (mean - field) * amount
        field = field + (step_ if where is None else step_ * where)
    return field



def finer(v, faces):
    """One round of subdivision of the pattern."""
    m = bpy.data.meshes.new("tmp"); m.from_pydata([tuple(p) for p in v], [], faces)
    o = bpy.data.objects.new("tmp", m); bpy.context.scene.collection.objects.link(o)
    s = o.modifiers.new("s", "SUBSURF"); s.levels = 1
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    V, F = np.array([q.co[:] for q in e.vertices]), [list(f.vertices) for f in e.polygons]
    bpy.data.objects.remove(o)
    return V, F


COARSE = (suit, suit_faces, links)
suit, suit_faces = finer(suit, suit_faces)
links = [set() for _ in suit]
for f in suit_faces:
    for a, b in zip(f, f[1:] + f[:1]):
        links[a].add(b); links[b].add(a)
links = [list(s) for s in links]
torso = (np.abs(suit[:, 0]) < 0.30) & (suit[:, 2] > 0.85) & (suit[:, 2] < 1.43)
smooth = relax(suit, 20, 0.5, torso[:, None].astype(float))
weight = [body_weights(p) for p in suit]
arm_w = relax([arm_part(w) for w in weight], 10)
SOFT = sorted({b for w in weight for b in w})
soft_w = np.array([[w.get(b, 0) for b in SOFT] for w in weight])
near_arm = step(0.02, 0.10, arm_w) * step(0.995, 0.93, arm_w) * (suit[:, 2] > 1.05)
soft_w = relax(soft_w, 26, 0.6, near_arm[:, None])
suit_tree = kdtree.KDTree(len(suit))
for i, p in enumerate(suit):
    suit_tree.insert(Vector(p), i)
suit_tree.balance()


def suit_weights(p):
    total, s_ = np.zeros(len(SOFT)), 0
    for _c, i, d in suit_tree.find_n(Vector(p), 3):
        w = 1 / (d + 0.0004) ** 2
        total += soft_w[i] * w; s_ += w
    return {b: a / s_ for b, a in zip(SOFT, total) if a / s_ > 0.004}




def normals_of(v, faces):
    n = np.zeros_like(v)
    for f in faces:
        a = np.cross(v[f[2]] - v[f[0]], v[f[3 % len(f)]] - v[f[1]])
        n[f] += a
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)


YC = -0.02
angle_of = lambda p: np.arctan2(p[..., 0], -(p[..., 1] - YC)) % TAU
# --- How far things reach in every direction and height: the cloth hangs from the widest place ---
A_N, Z_N, Z0, Z1 = 72, 90, 0.40, 1.30
reach = np.zeros((Z_N, A_N))
torso_pts = np.vstack([smooth[(arm_w < 0.5) & (suit[:, 2] > 0.3)], CO[BODY][(np.abs(CO[BODY][:, 0]) < 0.24) & (CO[BODY][:, 2] < 0.95) & (CO[BODY][:, 2] > 0.35)]])
rr, aa = np.hypot(torso_pts[:, 0], torso_pts[:, 1] - YC), angle_of(torso_pts)
for p, r, a in zip(torso_pts, rr, aa):
    i, j = int((p[2] - Z0) / (Z1 - Z0) * Z_N), int(a / TAU * A_N)
    for di in range(-3, 4):
        for dj in range(-2, 3):
            if 0 <= i + di < Z_N:
                k = (j + dj) % A_N
                reach[i + di, k] = max(reach[i + di, k], r)
hang = reach.copy()
for i in range(Z_N - 2, -1, -1):
    hang[i] = np.maximum(reach[i], hang[i + 1] - 0.0010)  # falls in a little on the way down
hang = np.where(np.arange(Z_N)[:, None] * (Z1 - Z0) / Z_N + Z0 < 0.80, hang[int((0.80 - Z0) / (Z1 - Z0) * Z_N)][None], hang)
for _ in range(4):
    hang = (np.roll(hang, 1, 1) + np.roll(hang, -1, 1) + hang * 2) / 4
    hang[1:-1] = (hang[:-2] + hang[2:] + 2 * hang[1:-1]) / 4


def hang_at(a, z):
    i = np.clip((np.asarray(z) - Z0) / (Z1 - Z0) * Z_N - 0.5, 0, Z_N - 1.001)
    j = (np.asarray(a) / TAU * A_N - 0.5) % A_N
    i0, j0 = i.astype(int), j.astype(int)
    fi, fj = i - i0, j - j0
    g = lambda x, y: hang[x, y % A_N]
    return (g(i0, j0) * (1 - fi) + g(i0 + 1, j0) * fi) * (1 - fj) + (g(i0, j0 + 1) * (1 - fi) + g(i0 + 1, j0 + 1) * fi) * fj


def polar(a, r, z):
    return np.stack([np.sin(a) * r, YC - np.cos(a) * r, z + 0 * a], -1)


# --- Pieces ---
class Piece:
    def __init__(self, name):
        self.name, self.v, self.f, self.uv, self.w = name, [], [], [], []

    def add(self, verts, faces, uvs, weights):
        s = len(self.v)
        self.v += [np.array(p, float) for p in verts]
        self.f += [[i + s for i in f] for f in faces]
        self.uv += [list(u) for u in uvs]
        self.w += weights

    def grid(self, P, UV, closed=False, weights=None, flip=False):
        """P: rows x columns x 3."""
        rows, cols = P.shape[:2]
        faces, uvs = [], []
        for i in range(rows - 1):
            for j in range(cols - (0 if closed else 1)):
                k = (j + 1) % cols
                q = [(i, j), (i, k), (i + 1, k), (i + 1, j)]
                u = [UV[a][b if not (closed and b == 0 and j == cols - 1) else cols] for a, b in q]
                if flip:
                    q, u = q[::-1], u[::-1]
                faces.append([a * cols + b for a, b in q]); uvs.append(u)
        flat = P.reshape(-1, 3)
        self.add(flat, faces, uvs, weights or [body_weights(p) for p in flat])

    def finish(self, thin=0, ratio=0.5):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([tuple(p) for p in self.v], [], self.f)
        mesh.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([c for u in self.uv for c in u]).ravel())
        for f in mesh.polygons:
            f.use_smooth = True
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        for i, w in enumerate(self.w):
            best = sorted(w.items(), key=lambda t: -t[1])[:4]
            s = sum(a for _b, a in best)
            for b, a in best:
                if a / s > 0.004:
                    (obj.vertex_groups.get(b) or obj.vertex_groups.new(name=b)).add([i], a / s, "REPLACE")
        if thin:  # fewer triangles in the first `thin` points only
            obj.vertex_groups.new(name="thin").add([i for i in range(thin) if abs(self.v[i][0]) > 0.05 and self.v[i][2] > WAIST + 0.02 and not (self.v[i][2] > 1.36 and math.hypot(self.v[i][0], self.v[i][1] - NY) < 0.155)], 1.0, "REPLACE")
            d = obj.modifiers.new("d", "DECIMATE"); d.ratio = ratio; d.vertex_group = "thin"; d.vertex_group_factor = 10.0
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.modifier_apply(modifier="d")
            obj.vertex_groups.remove(obj.vertex_groups["thin"])
            print("THINNED to", sum(len(f.vertices) - 2 for f in mesh.polygons))
        obj.parent = rig
        m = obj.modifiers.new("Armature", "ARMATURE"); m.object = rig
        print("PIECE", self.name, sum(len(f) - 2 for f in self.f))
        return obj


def clipped(v, faces, field, extra=None):
    """Keeps the part of a mesh where `field` > 0, with a clean cut. Returns verts, faces, loops of the cut, extra."""
    form = bmesh.new()
    layer = form.verts.layers.float.new("f")
    more = [form.verts.layers.float.new(f"e{k}") for k in range(0 if extra is None else extra.shape[1])]
    vs = []
    for k, p in enumerate(v):
        q = form.verts.new(p); q[layer] = field[k]
        for m, l in enumerate(more):
            q[l] = extra[k][m]
        vs.append(q)
    for f in faces:
        form.faces.new([vs[i] for i in f])
    cut = []
    for e in list(form.edges):
        a, b = e.verts
        fa, fb = a[layer], b[layer]
        if fa * fb < 0:
            t = fa / (fa - fb)
            if t < 0.12:
                a[layer] = 0.0
            elif t > 0.88:
                b[layer] = 0.0
    for e in list(form.edges):
        a, b = e.verts
        fa, fb = a[layer], b[layer]
        if fa * fb < 0:
            t = fa / (fa - fb)
            mix = [a[l] * (1 - t) + b[l] * t for l in more]
            _e, q = bmesh.utils.edge_split(e, a, t)
            q[layer] = 0.0
            for l, m in zip(more, mix):
                q[l] = m
    zero = [q for q in form.verts if q[layer] == 0.0]
    bmesh.ops.connect_verts(form, verts=zero, check_degenerate=False)
    gone = [f for f in form.faces if min(q[layer] for q in f.verts) < 0 or max(q[layer] for q in f.verts) <= 0]
    bmesh.ops.delete(form, geom=gone, context="FACES")
    form.verts.index_update()
    V = np.array([q.co[:] for q in form.verts])
    F = [[q.index for q in f.verts] for f in form.faces]
    X = np.array([[q[l] for l in more] for q in form.verts]) if more else None
    edge = [(e.verts[0].index, e.verts[1].index) for e in form.edges if e.is_boundary]
    form.free()
    return V, F, edge, X


def rim(piece, V, N, edges, away, inside_uv, W, keep=lambda p: True):
    """Turns the open edges inward, so that the cloth shows a thickness."""
    around = {}
    for a, b in edges:
        if keep(V[a]) and keep(V[b]):
            around.setdefault(a, []).append(b); around.setdefault(b, []).append(a)
    ids_ = sorted(around)
    at = {i: k for k, i in enumerate(ids_)}
    top = [V[i] for i in ids_]
    low = [V[i] - N[i] * away for i in ids_]
    faces, uvs = [], []
    for a, b in edges:
        if a in at and b in at:
            faces.append([at[a], at[b], at[b] + len(ids_), at[a] + len(ids_)]); uvs.append([inside_uv] * 4)
    piece.add(top + low, faces, uvs, [W[i] for i in ids_] * 2)


def box(u, v, b):
    return (b[0] + (b[2] - b[0]) * u, b[1] + (b[3] - b[1]) * v)


JACKET, LEG, SKIRT, SLEEVE = (0.03, 0.55, 0.635, 0.99), (0.70, 0.36, 0.96, 0.99), (0.01, 0.21, 0.66, 0.53), (0.70, 0.10, 0.96, 0.34)
COLLAR, COLLAR_2, BUTTON, SQUARE = (0.01, 0.15, 0.40, 0.19), (0.01, 0.10, 0.40, 0.14), (0.42, 0.10, 0.50, 0.18), (0.52, 0.08, 0.66, 0.20)
IN_JACKET, IN_KURTA = (0.05, 0.04), (0.16, 0.04)
HEM, WAIST = 0.795, 0.955
noise = lambda a, z, s: (np.sin(a * 3 + s) * np.sin(z * 21 + s * 2) + 0.6 * np.sin(a * 7 + z * 13 + s * 3)) / 1.6

# neck: where the collars stand
neck_zone = CO[BODY][(CO[BODY][:, 2] > 1.38) & (CO[BODY][:, 2] < 1.47) & (np.abs(CO[BODY][:, 0]) < 0.11)]
NY = -0.022


BASE = None


def neck_base(a):
    """Height of the seam of the collar: where the jacket meets the neck."""
    return np.interp(np.asarray(a) % TAU, np.linspace(0, TAU, 49), BASE)


def neck_radius(a, z):
    d = neck_zone - [0, NY, 0]
    b = np.arctan2(d[:, 0], -d[:, 1])
    near = (np.abs((b - a + math.pi) % TAU - math.pi) < 0.22) & (np.abs(d[:, 2] - z) < 0.009)
    r = np.hypot(d[near, 0], d[near, 1])
    return np.median(r) if len(r) else 0.075


def collar_radius(q, away, lift=0.0):
    zb = float(np.clip(1.4205 - 0.0195 * np.cos(q), 1.40, 1.44))
    around_ = [max(neck_radius(q + d, zb), 0.052) for d in (-0.35, -0.17, 0, 0.17, 0.35)]
    return float(np.mean(around_)) + away


# =============== Jacket ===============
Ns = normals_of(smooth, suit_faces)
jv = smooth + Ns * (0.0135 + 0.0060 * step(0.05, 0.40, arm_w))[:, None]
a, z = angle_of(jv), jv[:, 2]
r = np.hypot(jv[:, 0], jv[:, 1] - YC)
want = hang_at(a, z) + 0.0135
pull = step(1.27, 1.17, z) * step(0.45, 0.15, arm_w)
r = r + (np.maximum(want, r) - r) * pull
jv = np.where((pull > 0)[:, None], polar(a, r, z), jv)
jv = relax(jv, 6, 0.4, (torso & (arm_w < 0.6))[:, None].astype(float))
ang_n = np.arctan2(jv[:, 0], -(jv[:, 1] - NY))
hyp = np.hypot(jv[:, 0], jv[:, 1] - NY)


def surface(more):
    """Height of the jacket round the neck, `more` metres outside the collar."""
    out_ = []
    for q in np.linspace(0, TAU, 49):
        rc = collar_radius(q, 0.0125) + more
        d_ = np.hypot(np.abs((ang_n - q + math.pi) % TAU - math.pi) * rc, hyp - rc) + (jv[:, 2] < 1.36)
        w_ = np.exp(-(d_ / 0.009) ** 2) + 1e-12
        out_.append((jv[:, 2] * w_).sum() / w_.sum())
    for _ in range(3):
        out_ = [(out_[(k - 1) % 48] + 2 * out_[k] + out_[(k + 1) % 48]) / 4 for k in range(48)]; out_.append(out_[0])
    return out_


BASE, BASE_2 = surface(0.0), surface(0.026)
print("collar base", np.round(BASE[::6], 3))
over = np.hypot(jv[:, 0], jv[:, 1] - NY) - np.array([collar_radius(q, 0.0125) - 0.011 for q in ang_n])
over = np.where(jv[:, 2] < 1.36, 0.05, over)
field = np.minimum(np.minimum((0.42 - arm_w) * 0.12, over), np.where(np.abs(jv[:, 0]) < 0.32, jv[:, 2] - WAIST, -1))
V, F, edges, SRC = clipped(jv, suit_faces, field, suit)
rim_ids = sorted({i for e in edges for i in e})
for i in rim_ids:
    if V[i][2] < WAIST + 0.014:
        V[i][2] = WAIST
def even_rim(V, edges, keep, times=4):
    """Smooths a cut edge along itself."""
    side_of = {}
    for a, b in edges:
        side_of.setdefault(a, []).append(b); side_of.setdefault(b, []).append(a)
    for _ in range(times):
        old = V.copy()
        for i, l in side_of.items():
            if len(l) == 2 and keep(V[i]):
                V[i] = old[i] * 0.5 + (old[l[0]] + old[l[1]]) * 0.25


even_rim(V, edges, lambda p: p[2] > WAIST + 0.01)
near_ = [set() for _ in V]
for f in F:
    for a_, b_ in zip(f, f[1:] + f[:1]):
        near_[a_].add(b_); near_[b_].add(a_)
neck_w = 0.5 * step(0.170, 0.130, np.hypot(V[:, 0], V[:, 1] - NY)) * step(1.33, 1.37, V[:, 2])
for _ in range(10):  # a calm surface round the collar
    V = V + (np.array([V[list(l)].mean(0) if l else V[i] for i, l in enumerate(near_)]) - V) * neck_w[:, None]
N = normals_of(V, F)
W = [suit_weights(p) for p in SRC]  # the same place of the pattern gives sleeve and jacket the same weights


def jacket_uv(p, a=None):
    a = angle_of(p) if a is None else a
    # shoulders are flat: height grows with the way to the neck there
    top = np.maximum(0, p[2] - 1.33)
    return box(a / TAU, (p[2] - HEM + top * 0.35) / 0.765, JACKET)


def face_uv(f, V, fn):
    an = angle_of(V[f])
    if an.max() - an.min() > math.pi:
        an = np.where(an < math.pi, an + TAU, an)
        if an.mean() > TAU:
            an = an - TAU
    return [fn(V[i], q) for i, q in zip(f, an)]


jacket = Piece("jacket")
W_UP = W  # below, the seam with the free hem gets the weights of the hem
UPPER = len(V)
jacket.add(V, F, [face_uv(f, V, jacket_uv) for f in F], W)
rim(jacket, V, N, edges, 0.0065, IN_JACKET, W, keep=lambda p: p[2] > WAIST + 0.001 and np.hypot(p[0], p[1] - NY) > 0.118)
# below the waist: rings that hang free; a small V opens under the last button
loop = sorted([i for i in range(len(V)) if abs(V[i][2] - WAIST) < 1e-4], key=lambda i: angle_of(V[i]))
la = angle_of(V[loop])
la0 = np.r_[0.0, la[(la > 0.03) & (la < TAU - 0.03)], TAU]
RINGS = 6
rows = []
for k in range(RINGS + 1):
    t = k / RINGS
    zz = WAIST + (HEM - WAIST) * t
    base = np.interp(la0, np.r_[la - TAU, la, la + TAU], np.tile(np.hypot(V[loop][:, 0], V[loop][:, 1] - YC), 3))
    rad = base * (1 - step(0, 0.5, t)) + np.maximum(hang_at(la0 % TAU, np.full_like(la0, zz)) + 0.0135, base - 0.004 * t) * step(0, 0.5, t)
    rad = rad + 0.013 * t ** 1.3 + 0.0022 * t * np.sin(la0 * 5 + 0.6)
    ring = polar(la0, rad, zz + 0 * la0)
    gap = 0.016 * step(0.45, 1.0, t)
    ring[0, 0] += gap; ring[-1, 0] -= gap
    ring[1, 0] += gap * 0.35; ring[-2, 0] -= gap * 0.35
    rows.append(ring)
P = np.array(rows)
UV = [[box(q / TAU, (P[i, j, 2] - HEM) / 0.765, JACKET) for j, q in enumerate(la0)] for i in range(RINGS + 1)]
low_w = [body_weights(p) for p in P.reshape(-1, 3)]


def carried(p):
    """How much the thighs carry the cloth here, and the left share. At the sides it goes with the leg like
    the trousers below it, so the leg can never come through; in the middle it hangs between both."""
    q = float(angle_of(p))
    side_ = float(step(0.05, 0.38, abs(math.sin(q)))) if math.cos(q) > 0 else float(step(0.0, 0.95, abs(math.sin(q))))
    wide_ = 0.050 + 0.085 * float(step(0.3, -0.6, math.cos(q)))
    middle = 0.72 if math.cos(q) > 0 else 0.72
    behind = float(step(0.1, -0.5, math.cos(q)))  # the back hangs from the hips; nothing is below it that could show
    down = float(step(0.95, 0.80, p[2])) * (1 - behind) + float(step(0.90, 0.62, p[2])) * behind
    return down * (middle + (1.0 - middle) * side_), float(step(-wide_, wide_, p[0]))


def hip_weights(p):
    """Jacket and kurta below the waist: pelvis, spine and a part of the thighs, the same for both."""
    w = {}
    for b, a_ in body_weights([p[0], p[1], max(p[2], 0.93)]).items():
        w["pelvis" if b.startswith(("thigh", "calf", "foot")) else b] = w.get("pelvis" if b.startswith(("thigh", "calf", "foot")) else b, 0) + a_
    k, left = carried(p)
    w = {b: a_ * (1 - k) for b, a_ in w.items()}
    w["thigh_l"], w["thigh_r"] = k * left, k * (1 - left)
    return w


low_w = [hip_weights(p) for p in P.reshape(-1, 3)]
for i in range(len(V)):
    k = float(step(WAIST + 0.07, WAIST + 0.001, V[i][2]))
    if k > 0:
        a_, b_ = W[i], hip_weights(V[i])
        jacket.w[i] = {b: a_.get(b, 0) * (1 - k) + b_.get(b, 0) * k for b in {*a_, *b_}}
jacket.grid(P, UV, weights=low_w, flip=True)
inner = P[-1] * 1.0; inner[:, :2] = (inner[:, :2] - [0, YC]) * 0.965 + [0, YC]
edge_w = [hip_weights(p) for p in P[-1]]
jacket.grid(np.array([P[-1], inner, inner + [0, 0, 0.018]]), [[IN_JACKET] * len(la0)] * 3, weights=edge_w * 2 + [hip_weights(p) for p in P[-1] + [0, 0, 0.018]], flip=True)  # the hem turned in
front_edge = lambda j, s: np.array([[P[i, j], P[i, j] + [0.0 * s, 0.007, 0]] for i in range(RINGS + 1)])
for j, s in ((0, 1), (-1, -1)):
    g = front_edge(j, s)
    jacket.grid(g, [[IN_JACKET] * 2] * len(g), weights=[hip_weights(p) for p in g.reshape(-1, 3)], flip=s > 0)


# --- Standing collars: outside, top, inside ---
JACKET_CONE = []


def collar(piece, away, high, uvbox, gap, thick, lift=0.0):
    AR = 36
    an = np.linspace(gap, TAU - gap, AR + 1)
    prof = []
    for q in an:
        zb = float(neck_base(q)) + lift
        end = min(1.0, min(q - gap, TAU - gap - q) / 0.10)
        h = high * (0.62 + 0.38 * math.sin(end * math.pi / 2))  # rounded at the front
        r0 = collar_radius(q, away, lift)
        r1 = max(neck_radius(q, min(zb + high, 1.468)), 0.050) + away * 0.80
        r1 = min(r1, r0 + 0.004)
        d = np.array([math.sin(q), -math.cos(q)])
        if away > 0.01:
            JACKET_CONE.append((r0, r1, h))
        else:  # the shirt stays inside the collar of the jacket
            j0, j1, jh = (float(np.interp(q, np.linspace(0.10, TAU - 0.10, len(JACKET_CONE)), c)) for c in zip(*JACKET_CONE))
            r1 = min(r1, j1 - 0.0062)
            cone = lambda t: min(r0 + (r1 - r0) * t, j0 + (j1 - j0) * min(1, t * h / jh) - 0.0062)
            pt = lambda r_, z_: np.array([d[0] * r_, NY + d[1] * r_, z_])
            prof.append([pt(cone(t), zb + h * t) for t in (0.40, 0.45, 0.52, 0.76)] + [pt(cone(1), zb + h - 0.0015), pt(cone(1) - thick / 2, zb + h), pt(cone(1) - thick, zb + h - 0.002), pt(cone(0.4) - thick, zb + h * 0.4)])
            continue
        pt = lambda r_, z_: np.array([d[0] * r_, NY + d[1] * r_, z_])
        fl = float(step(0.75, 0.2, math.cos(q)))  # behind and at the sides it runs out into a yoke
        z2 = zb + (float(np.interp(q, np.linspace(0, TAU, 49), BASE_2)) - zb) * fl
        prof.append([pt(r0 + 0.002 + 0.028 * fl, z2 - 0.009 - 0.013 * (1 - fl)) if away > 0.01 else pt(r0 + 0.002, zb - 0.02), pt(r0 + 0.001 + 0.011 * fl, zb * 0.62 + z2 * 0.38 - 0.008 * (1 - fl)) if away > 0.01 else pt(r0 + 0.001, zb - 0.01), pt(r0, zb + h * 0.12), pt((r0 + r1) / 2 + 0.0008, zb + h * 0.6), pt(r1, zb + h - 0.0015), pt(r1 - thick / 2, zb + h), pt(r1 - thick, zb + h - 0.002), pt(r0 - thick, zb)])
    P_ = np.array(prof).transpose(1, 0, 2)
    # smooth around, so that muscles of the neck do not show
    for _ in range(4):
        P_[:, 1:-1, :2] = (P_[:, :-2, :2] + P_[:, 2:, :2] + 2 * P_[:, 1:-1, :2]) / 4
    vv = [0.0, 0.08, 0.15, 0.5, 0.86, 0.92, 0.96, 1.0]
    UV_ = [[box(j / AR, v, uvbox) for j in range(AR + 1)] for v in vv]
    w_ = []
    for p in P_.reshape(-1, 3):
        w = body_weights(p)
        head = w.pop("head", 0)
        w["neck_01"] = w.get("neck_01", 0) * 0.6 + head * 0.3; w["spine_03"] = w.get("spine_03", 0) + 0.5
        w_.append(w)
    if away > 0.01:
        n_ = AR + 1
        piece.grid(P_[2:], UV_[2:], weights=w_[2 * n_:], flip=False)
        faces = [[i * n_ + j, i * n_ + j + 1, (i + 1) * n_ + j + 1, (i + 1) * n_ + j] for i in range(2) for j in range(AR)]
        flat = P_[:3].reshape(-1, 3)
        piece.add(flat, faces, [face_uv(f, flat, jacket_uv) for f in faces], w_[:3 * n_])
    else:
        piece.grid(P_, UV_, weights=w_, flip=False)
    for j, fl in ((0, False), (-1, True)):  # close the ends
        s_ = P_[:, j]
        g = np.array([[s_[2], s_[3], s_[4]], [s_[7], (s_[6] + s_[7]) / 2, s_[6]]])
        piece.grid(g, [[box(0.02, 0.5, uvbox)] * 3] * 2, weights=[body_weights(p) for p in g.reshape(-1, 3)], flip=fl)
    return P_


outer = collar(jacket, 0.0125, 0.030, COLLAR, 0.10, 0.0050)


# --- Buttons and the pocket with its square ---
def on_jacket(x, z):
    """Front surface of the jacket and its normal."""
    best = None
    for i, f in enumerate(jacket.f):
        q = np.array([jacket.v[k] for k in f])
        if q[:, 1].min() > 0.0 or not (q[:, 0].min() - 1e-6 <= x <= q[:, 0].max() + 1e-6 and q[:, 2].min() - 1e-6 <= z <= q[:, 2].max() + 1e-6):
            continue
        for tri in ([0, 1, 2], [0, 2, 3]) if len(f) == 4 else ([0, 1, 2],):
            t = q[tri]
            m = np.array([[t[1, 0] - t[0, 0], t[2, 0] - t[0, 0]], [t[1, 2] - t[0, 2], t[2, 2] - t[0, 2]]])
            if abs(np.linalg.det(m)) < 1e-12:
                continue
            u, v = np.linalg.solve(m, [x - t[0, 0], z - t[0, 2]])
            if u >= -1e-4 and v >= -1e-4 and u + v <= 1.0001:
                p = t[0] + (t[1] - t[0]) * u + (t[2] - t[0]) * v
                if best is None or p[1] < best[0][1]:
                    n = np.cross(t[1] - t[0], t[2] - t[0]); n /= np.linalg.norm(n)
                    best = (p, n if n[1] < 0 else -n)
    return best


for zb in (1.375, 1.285, 1.195, 1.105, 1.015, 0.925):
    hit = on_jacket(0.0065, zb)
    if hit is None:
        print("no place for a button", zb); continue
    p, n = hit
    up = np.array([0, 0, 1.0]); up -= n * up.dot(n); up /= np.linalg.norm(up); rt = np.cross(up, n)
    ring = lambda r_, h_: [p + n * h_ + (rt * math.cos(q) + up * math.sin(q)) * r_ for q in np.linspace(0, TAU, 12, endpoint=False)]
    P_ = np.array([ring(0.0093, 0.0002), ring(0.0095, 0.0030), ring(0.0078, 0.0042), ring(0.0062, 0.0032), ring(0.0001, 0.0032)])
    UV_ = [[box(0.5 + k * math.cos(q) * 0.5, 0.5 + k * math.sin(q) * 0.5, BUTTON) for q in np.linspace(0, TAU, 13)] for k in (0.98, 0.95, 0.78, 0.62, 0.0)]
    w = body_weights(p)
    n_ = np.cross(P_[1, 0] - P_[0, 0], P_[0, 1] - P_[0, 0])
    jacket.grid(P_, UV_, closed=True, weights=[w] * 60, flip=bool(np.dot(n_, P_[0, 0] - p) > 0))
# pocket square: three soft peaks
px, pz = 0.098, 1.262
pts, uvs_ = [], []
COLS, ROWS = 12, 4
for i in range(ROWS + 1):
    row, urow = [], []
    for j in range(COLS + 1):
        s = j / COLS
        peak = 0.012 + 0.036 * max(0.0, 1 - abs(s - 0.30) / 0.30) ** 0.8 + 0.028 * max(0.0, 1 - abs(s - 0.68) / 0.26) + 0.018 * max(0.0, 1 - abs(s - 0.95) / 0.2)
        x_, z_ = px + (s - 0.5) * 0.056 + 0.006 * (i / ROWS) * math.sin(s * 9), pz - 0.004 + peak * i / ROWS + (s - 0.5) * 0.004
        hit = on_jacket(x_, z_)
        bulge = 0.0035 + 0.0045 * math.sin(i / ROWS * 2.6) + 0.0022 * math.sin(s * 19 + i)
        row.append(hit[0] + hit[1] * bulge); urow.append(box(s, i / ROWS, SQUARE))
    pts.append(row); uvs_.append(urow)
jacket.grid(np.array(pts), uvs_, flip=False)
welt = []
for h_ in (-0.013, -0.012, 0.0, 0.001):
    row = []
    for j in range(5):
        hit = on_jacket(px + (j / 4 - 0.5) * 0.070, pz + h_ + (j / 4 - 0.5) * 0.004)
        row.append(hit[0] + hit[1] * (0.0008 if h_ in (-0.013, 0.001) else 0.0042 if h_ == 0.0 else 0.0030))
    welt.append(row)
jacket.grid(np.array(welt), [[jacket_uv(p) for p in row] for row in welt], flip=False)
jacket.finish(UPPER, 0.5)

# =============== Kurta: sleeves, collar, skirt ===============
kurta = Piece("kurta")
Nsuit = normals_of(suit, suit_faces)
late = step(-0.2, 0.4, Nsuit[:, 1])  # behind, the sleeve comes out of the armhole later: an arm drawn back pushes it into the back
sleeve_v = suit + Nsuit * (-0.016 - 0.006 * late + (0.0245 + 0.006 * late) * step(0.40, 0.60, arm_w - 0.14 * late))[:, None]
s_along = np.zeros(len(suit))
for side in "lr":
    s0, s1 = bone(f"upperarm_{side}"), bone(f"lowerarm_{side}")
    axis = (s1 - s0) / np.linalg.norm(s1 - s0); length = np.linalg.norm(s1 - s0)
    own = np.sign(suit[:, 0]) == (1 if side == "l" else -1)
    d = suit - s0
    t = d @ axis / length
    s_along[own] = t[own]
    radial = d - (d @ axis)[:, None] * axis
    rr_ = np.linalg.norm(radial, axis=1)
    q = np.clip(t, 0, 1.2)
    down = np.clip(-radial[:, 2] / (rr_ + 1e-6), -1, 1)
    grow = (0.004 + 0.017 * q ** 1.3 + 0.010 * q * np.clip(down, 0, 1)) * step(-0.05, 0.25, t)
    ang_ = np.arctan2(radial[:, 1], radial[:, 2])
    grow += step(0.1, 0.5, t) * (0.0028 * np.sin(ang_ * 4 + t * 7) + 0.0030 * np.sin(t * 24 + ang_ * 2.0) * np.clip(down + 0.5, 0, 1))
    target_ = 0.052 + 0.006 * q  # an even tube, not the muscles
    even = np.where((t > 0.2) & (t < 1.3), 0.45, 0) * step(0.15, 0.45, t)
    rn = rr_ + (np.maximum(target_, rr_) - rr_) * even + grow + 0.004
    moved = s0 + (d @ axis)[:, None] * axis + radial / (rr_[:, None] + 1e-9) * rn[:, None]
    use = own & (t > -0.05) & (arm_w > 0.3)
    k_ = step(-0.05, 0.25, t)[:, None] * step(0.42, 0.75, arm_w - 0.14 * late)[:, None]
    sleeve_v = np.where(use[:, None], sleeve_v * (1 - k_) + moved * k_, sleeve_v)
CUFF = 0.93
field = np.minimum(np.where(np.abs(suit[:, 0]) > 0.10, (arm_w - 0.412) * 0.12, -1), np.where(arm_w > 0.05, (CUFF - s_along) * 0.22, 1))
V, F, edges, X = clipped(sleeve_v, suit_faces, field, np.c_[s_along, suit])
for i in {i for e in edges for i in e}:
    if X[i][0] > CUFF - 0.09:  # an even end
        side = "l" if V[i][0] > 0 else "r"
        V[i] = V[i] + (bone(f"lowerarm_{side}") - bone(f"upperarm_{side}")) * (CUFF - X[i][0])
        X[i][0] = CUFF
N = normals_of(V, F)
W = [suit_weights(p) for p in X[:, 1:]]


def sleeve_uvs(f):
    c = V[f].mean(0)
    side = "l" if c[0] > 0 else "r"
    M = np.array([1 if side == "l" else -1, 1, 1])
    s0, s1 = bone("upperarm_l"), bone("lowerarm_l")
    axis = (s1 - s0) / np.linalg.norm(s1 - s0)
    d = V[f] * M - s0
    rad = d - (d @ axis)[:, None] * axis
    e1 = np.array([0, -1.0, 0]); e1 -= axis * e1.dot(axis); e1 /= np.linalg.norm(e1); e2 = np.cross(axis, e1)
    an = np.arctan2(rad @ e2, rad @ e1) % TAU
    if an.max() - an.min() > math.pi:
        an = np.where(an < math.pi, an + TAU, an)
        if an.mean() > TAU:
            an = an - TAU
    t = d @ axis / np.linalg.norm(s1 - s0)
    return [box(q / TAU, 1 - (h + 0.45) / 1.45, SLEEVE) for q, h in zip(an, t)]


SLEEVES = len(V)
kurta.add(V, F, [sleeve_uvs(f) for f in F], W)
at_cuff = {i for i in range(len(V)) if X[i][0] > CUFF - 0.02}
rim(kurta, V, N, [(a, b) for a, b in edges if a in at_cuff and b in at_cuff], 0.0035, IN_KURTA, W)
inside_edges = [(a, b) for a, b in edges if a in at_cuff and b in at_cuff]
# the inside of the sleeve can be seen from below
deepV = V.copy()
for side in "lr":
    s0, s1 = bone(f"upperarm_{side}"), bone(f"lowerarm_{side}")
    axis = (s1 - s0) / np.linalg.norm(s1 - s0)
    own = np.sign(V[:, 0]) == (1 if side == "l" else -1)
    rad = (V - s0) - ((V - s0) @ axis)[:, None] * axis
    deepV[own] = (s0 + ((V - s0) @ axis)[:, None] * axis + rad * 0.70 - axis * 0.06)[own]
sid = sorted({i for e in inside_edges for i in e}); at = {i: k for k, i in enumerate(sid)}
kurta.add([V[i] - N[i] * 0.0035 for i in sid] + [deepV[i] for i in sid], [[at[a], at[b], at[b] + len(sid), at[a] + len(sid)] for a, b in inside_edges], [[IN_KURTA] * 4] * len(inside_edges), [W[i] for i in sid] + [suit_weights(deepV[i]) for i in sid])
collar(kurta, 0.0062, 0.0425, COLLAR_2, 0.045, 0.0028)

# --- Skirt ---
TOP, END, SLIT = 0.93, 0.455, 0.70
CHAINS = 8
AR = 48  # a vertex row at both slits
sa = np.linspace(0, TAU, AR, endpoint=False)
slit_l, slit_r = AR // 4, 3 * AR // 4
heights = np.r_[np.linspace(TOP, SLIT, 5), np.linspace(SLIT, END, 7)[1:]]


def skirt_point(q, zz, panel=0):
    t = max(0.0, (HEM + 0.02 - zz) / (HEM + 0.02 - END))
    r_ = float(hang_at(np.array([q % TAU]), np.array([max(zz, 0.80)]))[0]) + 0.004
    front_, back_ = max(0.0, math.cos(q)), max(0.0, -math.cos(q))
    r_ += t * (0.016 + 0.012 * front_ + 0.036 * math.sin(q) ** 2 + 0.010 * back_)
    fold = step(0.15, 0.9, t) * (0.0075 * math.sin(q * 9 + 0.7) + 0.0048 * math.sin(q * 14 + 2.1) + 0.003 * math.sin(q * 5 - 1))
    r_ += fold + panel * 0.0025 * step(SLIT + 0.03, SLIT - 0.05, zz)
    return np.array([math.sin(q) * r_, YC - math.cos(q) * r_ * 0.97, zz + 0.004 * math.sin(q * 3 + 1) * step(0.8, 1, t)])


bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
JOINTS = [0.80, 0.69, 0.575, 0.465]
for k in range(CHAINS):
    q = TAU * k / CHAINS
    side = "l" if k < 4 else "r"
    parent = f"thigh_{side}" if k % 4 else "pelvis"
    last = rig.data.edit_bones[parent]
    for j in range(3):
        b = rig.data.edit_bones.new(f"kurta_cloth_{k}_{j + 1}")
        b.head, b.tail = skirt_point(q, JOINTS[j]), skirt_point(q, JOINTS[j + 1])
        b.parent = last
        b.use_deform = True
        last = b
bpy.ops.object.mode_set(mode="OBJECT")


def skirt_weights(p):
    """The lower part hangs a little on the swinging chains."""
    swing = 0.22 * float(step(0.70, 0.47, p[2]))
    hips = {b: a_ * (1 - swing) for b, a_ in hip_weights(p).items() if a_ > 0.012}
    q = angle_of(p) / TAU * CHAINS
    k0, f_ = int(q) % CHAINS, q - int(q)
    f_ = float(step(0.0, 1.0, f_))
    for c, wk in ((k0, 1 - f_), ((k0 + 1) % CHAINS, f_)):
        if swing * wk > 0.004:
            hips[f"kurta_cloth_{c}_3"] = swing * wk
    return hips


def panel(first, last, which, tag):
    cols = list(range(first, last + 1))
    P_ = np.array([[skirt_point(TAU * c / AR, zz, tag) for c in cols] for zz in heights])
    UV_ = [[box((c - first) / AR + (0.5 if tag == 0 else 0), (zz - END) / (TOP - END), SKIRT) for c in cols] for zz in heights]
    kurta.grid(P_, UV_, weights=[skirt_weights(p) for p in P_.reshape(-1, 3)], flip=True)


panel(slit_r - AR, slit_l, "front", 1)
panel(slit_l, slit_r, "back", 0)
kurta.finish(SLEEVES, 0.68)

# =============== Churidar ===============
legs = Piece("churidar_pants")
suit, suit_faces, links = COARSE
lv = suit + normals_of(suit, suit_faces) * 0.0040
wr = step(0.36, 0.12, suit[:, 2])
for s in (1, -1):
    own = np.sign(suit[:, 0]) == s
    c0, c1 = bone("calf_l") * [s, 1, 1], bone("foot_l") * [s, 1, 1]
    t = (suit[:, 2] - c0[2]) / (c1[2] - c0[2])
    axis_p = c0 + (c1 - c0) * t[:, None]
    d = suit - axis_p; d[:, 2] = 0
    an = np.arctan2(d[:, 0] * s, -d[:, 1])
    lv += np.where((own & (suit[:, 2] < 0.42))[:, None], d / (np.linalg.norm(d, axis=1, keepdims=True) + 1e-9) * (wr * (0.0035 + 0.0030 * np.sin(suit[:, 2] * 210 + an * 1.4)))[:, None], 0)
for s in (1, -1):  # the thighs keep away from the skirt
    own = np.sign(suit[:, 0]) == s
    h, k_ = bone("thigh_l") * [s, 1, 1], bone("calf_l") * [s, 1, 1]
    t = np.clip((suit[:, 2] - k_[2]) / (h[2] - k_[2]), 0, 1.2)[:, None]
    lv = np.where(own[:, None], lv + (k_ + (h - k_) * t - lv) * [1, 1, 0] * 0.30 * step(0.43, 0.54, suit[:, 2])[:, None], lv)
field = np.minimum(0.70 - suit[:, 2], suit[:, 2] - 0.050 - 0.7 * np.maximum(0, bone("foot_l")[1] - 0.045 - suit[:, 1]))
field = np.where(np.abs(suit[:, 0]) > 0.30, -1, field)
V, F, edges, _x = clipped(lv, suit_faces, field)


def leg_uv(f):
    s = 1 if V[f][:, 0].mean() > 0 else -1
    p = V[f] * [s, 1, 1]
    th, kn, an_ = bone("thigh_l"), bone("calf_l"), bone("foot_l")
    cx = np.interp(p[:, 2], [an_[2], kn[2], th[2]], [an_[0], kn[0], th[0]]); cy = np.interp(p[:, 2], [an_[2], kn[2], th[2]], [an_[1], kn[1], th[1]])
    a_ = (np.arctan2(p[:, 0] - cx, -(p[:, 1] - cy)) + math.pi / 2) % TAU
    if a_.max() - a_.min() > math.pi:
        a_ = np.where(a_ < math.pi, a_ + TAU, a_)
        if a_.mean() > TAU:
            a_ = a_ - TAU
    return [box(q / TAU, (h - 0.05) / 0.86, LEG) for q, h in zip(a_, p[:, 2])]


N = normals_of(V, F)
legs.add(V, F, [leg_uv(f) for f in F], [body_weights(p) for p in V])
legs.finish()

# =============== Shoes: black loafers ===============
shoes = Piece("shoes")
SHOE = (0.01, 0.63, 0.99, 0.99)
for side, s in (("l", 1), ("r", -1)):
    foot = CO[BODY][(CO[BODY][:, 2] < 0.105) & (CO[BODY][:, 0] * s > 0.05)]
    heel_ = foot[foot[:, 1].argmax()]
    toe = foot[foot[:, 1].argmin()]
    fw = np.array([bone(f"ball_{side}")[0] - bone(f"foot_{side}")[0], bone(f"ball_{side}")[1] - bone(f"foot_{side}")[1], 0]); fw /= np.linalg.norm(fw)
    rt = np.array([-fw[1], fw[0], 0]) * 1.0
    base = bone(f"foot_{side}") * [1, 1, 0]
    q = foot - base
    lo, hi = (q @ fw).min() - 0.007, (q @ fw).max() + 0.014
    SL, RD = 18, 16
    rows, uvr, ws = [], [], []
    for i in range(SL + 1):
        u = 0.5 - 0.5 * math.cos(math.pi * i / SL)
        x0 = lo + (hi - lo) * u
        near = np.abs(q @ fw - np.clip(x0, lo + 0.016, hi - 0.022)) < 0.016
        side_ = q[near] @ rt
        middle, half = (side_.max() + side_.min()) / 2, (side_.max() - side_.min()) / 2 + 0.0055
        top = q[near][:, 2].max() + 0.0045
        openness = step(0.42, 0.34, u)
        top = min(top, 0.066) * (1 - openness) + (0.064 + 0.012 * step(0.18, 0.0, u)) * openness
        round_ = math.sqrt(max(0.0, 1 - ((max(0, 0.13 - u)) / 0.13) ** 2.4)) * math.sqrt(max(0.0, 1 - (max(0, u - 0.80) / 0.20) ** 2.3))
        half *= max(0.03, round_); top = 0.018 + (top - 0.018) * max(0.12, round_ ** 0.8)
        row, ur = [], []
        # sole, side, top: from the middle of the sole round the outside
        for j in range(RD + 1):
            v = j / RD
            a_ = v * math.pi
            prof_x = [0, 0.80, 1.0, 1.02, 0.985, 0.90, 0.66, 0.34, 0]
            prof_z = [-0.012, -0.012, -0.012, -0.001, 0.30, 0.62, 0.88, 0.98, 1.0]
            jj = abs(j - RD / 2) ; w_ = 8 - jj * 1.0
            sx = np.interp(8 - jj, range(9), prof_x[::-1]) if False else np.interp(jj, range(9), prof_x[::-1])
            hz = np.interp(jj, range(9), prof_z[::-1])
            sg = 1 if j > RD / 2 else -1
            z_ = hz if hz <= 0 else 0.0 + hz * top
            p = base + fw * x0 + rt * (middle + sg * half * sx) + np.array([0, 0, z_])
            row.append(p); ur.append(box(u, v, SHOE))
        rows.append(row); uvr.append(ur)
    P_ = np.array(rows)
    # the opening for the foot: the upper middle sinks in
    for i in range(SL + 1):
        u = 0.5 - 0.5 * math.cos(math.pi * i / SL)
        o = step(0.40, 0.34, u) * step(0.03, 0.10, u)
        for j in range(RD + 1):
            jj = abs(j - RD / 2)
            if jj <= 2:
                P_[i, j, 2] -= o * (0.034, 0.031, 0.022)[int(jj)]
    ws = []
    for p in P_.reshape(-1, 3):
        k = step(0.0, 0.045, (p - bone(f"ball_{side}") * [1, 1, 0]) @ fw + 0.02)
        ws.append({f"foot_{side}": 1 - k, f"ball_{side}": k})
    n_ = np.cross(P_[9, 9] - P_[8, 9], P_[8, 10] - P_[8, 9])
    shoes.grid(P_, uvr, weights=ws, flip=bool(n_ @ (P_[8, 9] - P_[8, 8:9].mean(0) + [0, 0, 1]) > 0))
shoes.finish()

for n in ("jacket", "kurta", "churidar_pants", "shoes"):
    m = bpy.data.objects[n].data
    m.calc_loop_triangles()
    np.savez(f"{WORK}/fit/{n}_paint.npz", tri=np.array([t.loops[:] for t in m.loop_triangles]), vi=np.array([l.vertex_index for l in m.loops]),
            co=points(m), nor=np.array([v.normal[:] for v in m.vertices]), uv=np.array([d.uv[:] for d in m.uv_layers[0].data]))
bpy.ops.wm.save_as_mainfile(filepath=out)
