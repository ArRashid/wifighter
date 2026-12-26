"""Step 5: shirt, trousers, muffler, sandals with the feet, and the pen, made from the body they cover.
Args: <out.blend>. Works on s4_hair.blend."""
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
    if CO[i][2] < 1.48:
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

    def finish(self, thin=0, ratio=0.5, keep=()):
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
            obj.vertex_groups.new(name="thin").add([i for i in range(thin) if i not in keep and abs(self.v[i][0]) > 0.05 and self.v[i][2] > WAIST + 0.02 and not (self.v[i][2] > 1.36 and math.hypot(self.v[i][0], self.v[i][1] - NY) < 0.155)], 1.0, "REPLACE")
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


TORSO, LEG, SLEEVE = (0.03, 0.55, 0.635, 0.99), (0.70, 0.36, 0.96, 0.99), (0.70, 0.10, 0.96, 0.34)
HOOD, COIL, END_1, END_2 = (0.01, 0.24, 0.65, 0.53), (0.01, 0.13, 0.65, 0.23), (0.01, 0.015, 0.30, 0.12), (0.32, 0.015, 0.61, 0.12)
BUTTON, PEN, INSIDE, IN_LEG, POCKET = (0.68, 0.02, 0.74, 0.08), (0.76, 0.02, 0.80, 0.08), (0.83, 0.04), (0.88, 0.04), (0.91, 0.015, 0.985, 0.088)
HEM, WAIST = 0.785, 0.955
NY = -0.022  # middle of the neck

# =============== Shirt: one piece with its sleeves ===============
Ns = normals_of(smooth, suit_faces)
jv = smooth + Ns * (0.0105 + 0.0060 * step(0.05, 0.40, arm_w))[:, None]
a, z = angle_of(jv), jv[:, 2]
r = np.hypot(jv[:, 0], jv[:, 1] - YC)
want = hang_at(a, z) + 0.0125
pull = step(1.27, 1.17, z) * step(0.45, 0.15, arm_w)
r = r + (np.maximum(want, r) - r) * pull
jv = np.where((pull > 0)[:, None], polar(a, r, z), jv)
jv = relax(jv, 6, 0.4, (torso & (arm_w < 0.6))[:, None].astype(float))
s_along = np.zeros(len(suit))
shirt_v = jv.copy()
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
    grow = (0.006 + 0.019 * q ** 1.3 + 0.012 * q * np.clip(down, 0, 1)) * step(-0.05, 0.25, t)
    ang_ = np.arctan2(radial[:, 1], radial[:, 2])
    grow += step(0.1, 0.5, t) * (0.0030 * np.sin(ang_ * 4 + t * 7) + 0.0030 * np.sin(t * 22 + ang_ * 2.0) * np.clip(down + 0.5, 0, 1))
    target_ = 0.050 + 0.006 * q  # an even tube, not the muscles
    even = np.where((t > 0.2) & (t < 1.3), 0.45, 0) * step(0.15, 0.45, t)
    rn = rr_ + (np.maximum(target_, rr_) - rr_) * even + grow + 0.004
    moved = s0 + (d @ axis)[:, None] * axis + radial / (rr_[:, None] + 1e-9) * rn[:, None]
    k_ = (own * step(0.0, 0.35, t) * step(0.35, 0.80, arm_w))[:, None]
    shirt_v = shirt_v * (1 - k_) + moved * k_
CUFF = 0.86
hyp = np.hypot(jv[:, 0], jv[:, 1] - NY)
over = np.where(jv[:, 2] < 1.36, 0.05, hyp - 0.066)
field = np.minimum(np.where(arm_w > 0.05, (CUFF - s_along) * 0.22, 1), np.minimum(over, np.where((np.abs(jv[:, 0]) < 0.32) & (arm_w < 0.6), jv[:, 2] - WAIST, 1)))
V, F, edges, X = clipped(shirt_v, suit_faces, field, np.c_[s_along, suit, arm_w])
arm_x = X[:, 4]
low_ids = [i for i in sorted({i for e in edges for i in e}) if V[i][2] < WAIST + 0.014 and arm_x[i] < 0.5]
LOW = set(low_ids)
for i in low_ids:
    V[i][2] = WAIST
cuff_ids = {i for e in edges for i in e if X[i][0] > CUFF - 0.09 and arm_x[i] > 0.5}
for i in cuff_ids:  # an even end
    side = "l" if V[i][0] > 0 else "r"
    V[i] = V[i] + (bone(f"lowerarm_{side}") - bone(f"upperarm_{side}")) * (CUFF - X[i][0])
N = normals_of(V, F)
W = [suit_weights(p) for p in X[:, 1:4]]


def torso_uv(p, a=None):
    a = angle_of(p) if a is None else a
    top = np.maximum(0, p[2] - 1.33)  # shoulders are flat: height grows with the way to the neck there
    return box(a / TAU, (p[2] - HEM + top * 0.35) / 0.765, TORSO)


def face_uv(f, V, fn):
    an = angle_of(V[f])
    if an.max() - an.min() > math.pi:
        an = np.where(an < math.pi, an + TAU, an)
        if an.mean() > TAU:
            an = an - TAU
    return [fn(V[i], q) for i, q in zip(f, an)]


def sleeve_uvs(f):
    c = V[f].mean(0)
    M = np.array([1 if c[0] > 0 else -1, 1, 1])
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


shirt = Piece("shirt")
UPPER = len(V)
shirt.add(V, F, [sleeve_uvs(f) if arm_x[f].mean() > 0.42 else face_uv(f, V, torso_uv) for f in F], W)
cuff_edges = [(a_, b_) for a_, b_ in edges if a_ in cuff_ids and b_ in cuff_ids]
rim(shirt, V, N, cuff_edges, 0.0035, INSIDE, W)
# the inside of the sleeve can be seen from below
deepV = V.copy()
for side in "lr":
    s0, s1 = bone(f"upperarm_{side}"), bone(f"lowerarm_{side}")
    axis = (s1 - s0) / np.linalg.norm(s1 - s0)
    own = np.sign(V[:, 0]) == (1 if side == "l" else -1)
    rad = (V - s0) - ((V - s0) @ axis)[:, None] * axis
    deepV[own] = (s0 + ((V - s0) @ axis)[:, None] * axis + rad * 0.74 - axis * 0.06)[own]
sid = sorted({i for e in cuff_edges for i in e}); at = {i: k for k, i in enumerate(sid)}
shirt.add([V[i] - N[i] * 0.0035 for i in sid] + [deepV[i] for i in sid], [[at[a_], at[b_], at[b_] + len(sid), at[a_] + len(sid)] for a_, b_ in cuff_edges], [[INSIDE] * 4] * len(cuff_edges), [W[i] for i in sid] + [suit_weights(deepV[i]) for i in sid])
# below the waist: rings that hang free; a small V opens under the last button
loop = sorted([i for i in range(len(V)) if i in LOW], key=lambda i: angle_of(V[i]))
la = angle_of(V[loop])
la0 = np.r_[0.0, la[(la > 0.03) & (la < TAU - 0.03)], TAU]
RINGS = 6
rows = []
for k in range(RINGS + 1):
    t = k / RINGS
    zz = WAIST + (HEM - WAIST) * t
    base = np.interp(la0, np.r_[la - TAU, la, la + TAU], np.tile(np.hypot(V[loop][:, 0], V[loop][:, 1] - YC), 3))
    rad = base * (1 - step(0, 0.5, t)) + np.maximum(hang_at(la0 % TAU, np.full_like(la0, zz)) + 0.0125, base - 0.004 * t) * step(0, 0.5, t)
    rad = rad + 0.012 * t ** 1.3 + 0.0022 * t * np.sin(la0 * 5 + 0.6)
    ring = polar(la0, rad, zz + 0 * la0)
    gap = 0.016 * step(0.45, 1.0, t)
    ring[0, 0] += gap; ring[-1, 0] -= gap
    ring[1, 0] += gap * 0.35; ring[-2, 0] -= gap * 0.35
    rows.append(ring)
P = np.array(rows)
UV = [[box(q / TAU, (P[i, j, 2] - HEM) / 0.765, TORSO) for j, q in enumerate(la0)] for i in range(RINGS + 1)]
low_w = [body_weights(p) for p in P.reshape(-1, 3)]


def carried(p):
    """How much the thighs carry the cloth here, and the left share. At the sides it goes with the leg like
    the trousers below it, so the leg can never come through; in the middle it hangs between both."""
    q = float(angle_of(p))
    side_ = float(step(0.05, 0.38, abs(math.sin(q)))) if math.cos(q) > 0 else float(step(0.0, 0.95, abs(math.sin(q))))
    wide_ = 0.050 + 0.085 * float(step(0.3, -0.6, math.cos(q)))
    middle = 0.72 if math.cos(q) > 0 else 0.72
    behind = float(step(0.1, -0.5, math.cos(q)))  # the back hangs from the hips; nothing is below it that could show
    down = float(step(0.95, 0.80, p[2])) * (1 - behind) + float(step(0.92, 0.68, p[2])) * behind
    return down * (middle + (1.0 - middle) * side_), float(step(-wide_, wide_, p[0]))


def hip_weights(p):
    """Shirt below the waist: pelvis, spine and a part of the thighs."""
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
        shirt.w[i] = {b: a_.get(b, 0) * (1 - k) + b_.get(b, 0) * k for b in {*a_, *b_}}
shirt.grid(P, UV, weights=low_w, flip=True)
inner = P[-1] * 1.0; inner[:, :2] = (inner[:, :2] - [0, YC]) * 0.965 + [0, YC]
edge_w = [hip_weights(p) for p in P[-1]]
shirt.grid(np.array([P[-1], inner, inner + [0, 0, 0.018]]), [[INSIDE] * len(la0)] * 3, weights=edge_w * 2 + [hip_weights(p) for p in P[-1] + [0, 0, 0.018]], flip=True)  # the hem turned in
front_edge = lambda j, s: np.array([[P[i, j], P[i, j] + [0.0 * s, 0.007, 0]] for i in range(RINGS + 1)])
for j, s in ((0, 1), (-1, -1)):
    g = front_edge(j, s)
    shirt.grid(g, [[INSIDE] * 2] * len(g), weights=[hip_weights(p) for p in g.reshape(-1, 3)], flip=s > 0)




# --- Buttons, the pocket on his left and the pen in it ---
def on_shirt(x, z):
    """Front surface of the shirt and its normal."""
    best = None
    for i, f in enumerate(shirt.f):
        q = np.array([shirt.v[k] for k in f])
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


BUTTONS = (1.270, 1.185, 1.100, 1.015, 0.930)
for zb in BUTTONS:
    hit = on_shirt(0.0065, zb)
    if hit is None:
        print("no place for a button", zb); continue
    p, n = hit
    up = np.array([0, 0, 1.0]); up -= n * up.dot(n); up /= np.linalg.norm(up); rt = np.cross(up, n)
    ring = lambda r_, h_: [p + n * h_ + (rt * math.cos(q) + up * math.sin(q)) * r_ for q in np.linspace(0, TAU, 12, endpoint=False)]
    P_ = np.array([ring(0.0062, 0.0002), ring(0.0064, 0.0020), ring(0.0052, 0.0027), ring(0.0040, 0.0020), ring(0.0001, 0.0020)])
    UV_ = [[box(0.5 + k * math.cos(q) * 0.5, 0.5 + k * math.sin(q) * 0.5, BUTTON) for q in np.linspace(0, TAU, 13)] for k in (0.98, 0.95, 0.78, 0.62, 0.0)]
    w = body_weights(p)
    n_ = np.cross(P_[1, 0] - P_[0, 0], P_[0, 1] - P_[0, 0])
    shirt.grid(P_, UV_, closed=True, weights=[w] * 60, flip=bool(np.dot(n_, P_[0, 0] - p) > 0))
PX, PZ, PW, PH = 0.092, 1.262, 0.098, 0.115  # upper edge of the pocket
pocket = []
for i in range(8):
    v_ = i / 7
    row = []
    for j in range(9):
        u_ = j / 8 - 0.5
        x_, z_ = PX + u_ * PW, PZ - v_ * PH - (0.010 * (1 - abs(u_) * 2) * step(0.7, 1, v_))
        p, n = on_shirt(x_, z_)
        edge_ = min(1.0, (0.5 - abs(u_)) * 8, (1 - v_) * 7)
        row.append(p + n * (0.0006 + 0.0026 * edge_ + 0.0030 * step(0.5, 0.0, v_) * (1 - (2 * u_) ** 2)))
    pocket.append(row)
P_ = np.array(pocket)
shirt.grid(P_, [[box(j / 8, 1 - i / 7, POCKET) for j in range(9)] for i in range(8)], flip=True)  # own place: shadows are baked
lip_ = np.array([P_[0], P_[0] + [0, 0.004, -0.004]])
shirt.grid(lip_, [[INSIDE] * 9] * 2, flip=True)
p, n = on_shirt(PX - 0.018, PZ)
up = np.array([0.05, 0, 1.0]); up -= n * up.dot(n); up /= np.linalg.norm(up); rt = np.cross(up, n)
rows = []
for h_, r_ in ((-0.055, 0.0036), (0.018, 0.0036), (0.022, 0.0040), (0.030, 0.0040), (0.034, 0.0030), (0.035, 0.0002)):
    rows.append([p + n * 0.0042 + up * h_ + (rt * math.cos(q) + n * math.sin(q)) * r_ for q in np.linspace(0, TAU, 8, endpoint=False)])
UV_ = [[box(j / 8, v_, PEN) for j in range(9)] for v_ in (0.0, 0.60, 0.64, 0.9, 0.97, 1.0)]
w = body_weights(p)
shirt.grid(np.array(rows), UV_, closed=True, weights=[w] * 48, flip=True)
c_ = p + n * 0.0090
clip_ = np.array([[c_ + up * h_ + rt * s_ + n * d_ for s_ in (-0.0014, 0.0014)] for h_, d_ in ((0.031, -0.002), (0.029, 0.0010), (0.0, 0.0010), (-0.012, -0.001))])
shirt.grid(clip_, [[box(0.5, 0.95, PEN)] * 2] * 4, weights=[w] * 8, flip=False)
shirt.finish(UPPER, 0.62, {i for i in range(UPPER) if 0.22 < arm_x[i] < 0.66})

# =============== Trousers ===============
legs = Piece("trousers_pants")
suit, suit_faces, links = COARSE
lv = suit + normals_of(suit, suit_faces) * (0.0050 + 0.0060 * step(0.80, 0.55, suit[:, 2]))[:, None]
for s in (1, -1):  # from the thigh down a straight tube round the leg
    own = np.sign(suit[:, 0]) == s
    h, k_, f_ = (bone(n) * [s, 1, 1] for n in ("thigh_l", "calf_l", "foot_l"))
    zz = suit[:, 2]
    axis_p = np.stack([np.interp(zz, [f_[2], k_[2], h[2]], [f_[c], k_[c], h[c]]) for c in range(3)], -1); axis_p[:, 2] = zz
    axis_p[:, 1] += np.interp(zz, [0.05, 0.25, 0.5], [0.004, 0.012, 0.0])
    d = lv - axis_p; d[:, 2] = 0
    rr_ = np.linalg.norm(d, axis=1)
    an = np.arctan2(d[:, 0] * s, -d[:, 1])
    tube_ = np.interp(zz, [0.03, 0.12, 0.30, 0.48, 0.62], [0.076, 0.069, 0.069, 0.074, 0.080])
    k = step(0.66, 0.46, zz) * own
    folds_ = 0.0036 * np.sin(zz * 85 + 1.5 * np.sin(an)) * step(0.24, 0.06, zz) + 0.0030 * np.sin(zz * 70 + 2 * an) * np.exp(-((zz - 0.50) / 0.07) ** 2) + 0.0022 * np.sin(an * 3 + zz * 9)
    want = np.maximum(rr_, tube_) + folds_
    lv = np.where((k > 0)[:, None], lv + d / (rr_[:, None] + 1e-9) * ((want - rr_) * k)[:, None], lv)
for s in (1, -1):  # below the shirt the trousers keep away from it
    own = np.sign(suit[:, 0]) == s
    h = bone("thigh_l") * [s, 1, 1]
    lv = np.where(own[:, None], lv + (h - lv) * [1, 1, 0] * 0.32 * step(HEM - 0.005, HEM + 0.07, suit[:, 2])[:, None], lv)
field = np.minimum(0.915 - suit[:, 2], suit[:, 2] - 0.150)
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
LW = [body_weights(p * [1, 1, 1] if p[2] > 0.13 else np.array([p[0], bone("foot_l")[1], 0.13])) for p in V]
for i, p in enumerate(V):  # and move with it
    k = float(step(HEM - 0.03, HEM + 0.04, p[2]))
    if k > 0:
        b_ = hip_weights(p)
        LW[i] = {n_: LW[i].get(n_, 0) * (1 - k) + b_.get(n_, 0) * k for n_ in {*LW[i], *b_}}
for w in LW:  # the ends hang from the shin, not from the foot
    for side in "lr":
        for b_ in (f"foot_{side}", f"ball_{side}"):
            if b_ in w:
                w[f"calf_{side}"] = w.get(f"calf_{side}", 0) + w.pop(b_)
legs.add(V, F, [leg_uv(f) for f in F], LW)
# the lower ends: own rings, because the pattern runs out over the foot there
UPPER_V = V
for s in (1, -1):
    V = UPPER_V
    loop = sorted({i for e in edges for i in e if V[i][2] < 0.2 and V[i][0] * s > 0})
    f_ = bone("foot_l") * [s, 1, 1]
    mid_ = np.array([V[loop][:, 0].mean(), V[loop][:, 1].mean()])
    an = np.arctan2(V[loop][:, 0] - mid_[0], -(V[loop][:, 1] - mid_[1])) % TAU
    loop = [loop[k] for k in np.argsort(an)]; an = np.sort(an)
    first = V[loop]
    r0 = np.hypot(first[:, 0] - mid_[0], first[:, 1] - mid_[1])
    rows = []
    for t in (0.0, 0.2, 0.4, 0.6, 0.8, 1.0, 1.0, 0.75):
        low_ = 0.036 + 0.020 * np.clip(np.cos(an), 0, 1) ** 1.5  # higher over the instep
        z_ = first[:, 2] * (1 - t) + low_ * t
        want = 0.074 + 0.007 * np.clip(np.cos(an), 0, 1) - 0.002 * np.cos(an) + 0.0030 * np.sin(an * 3 + t * 5 + s) * t + 0.0035 * np.sin(t * 9 + 1.5 * np.sin(an))
        rr_ = r0 * (1 - step(0, 0.7, t)) + want * step(0, 0.7, t) - (0.0045 if len(rows) == 6 else 0.007 if len(rows) == 7 else 0)
        centre_ = mid_ + (np.array([f_[0], f_[1] - 0.002]) - mid_) * t * 0.5
        rows.append(np.stack([centre_[0] + np.sin(an) * rr_, centre_[1] - np.cos(an) * rr_, z_], -1))
    P_ = np.array(rows)
    n_ = np.cross(P_[1, 0] - P_[0, 0], P_[0, 1] - P_[0, 0])
    side = "l" if s > 0 else "r"
    turn_ = bool(n_ @ (P_[0, 0] - np.r_[mid_, P_[0, 0, 2]]) > 0)
    R_, C_ = P_.shape[:2]
    V = P_.reshape(-1, 3)
    faces_ = [[i * C_ + j, i * C_ + (j + 1) % C_, (i + 1) * C_ + (j + 1) % C_, (i + 1) * C_ + j][::-1 if turn_ else 1] for i in range(R_ - 1) for j in range(C_)]
    legs.add(V, faces_, [leg_uv(f) if max(f) < 6 * C_ else [IN_LEG] * 4 for f in faces_], [{f"calf_{side}": 1.0}] * len(V))
legs.finish()

exec(open(__file__.replace("\\", "/").rsplit("/", 1)[0] + "/muffler.py", encoding="utf8").read())
exec(open(__file__.replace("\\", "/").rsplit("/", 1)[0] + "/feet.py", encoding="utf8").read())

for n in ("shirt", "trousers_pants", "muffler", "feet", "sandals"):
    m = bpy.data.objects[n].data
    m.calc_loop_triangles()
    old_ = {"old": np.array([d.uv[:] for d in m.uv_layers["old"].data])} if "old" in m.uv_layers else {}
    np.savez(f"{WORK}/fit/{n}_paint.npz", tri=np.array([t.loops[:] for t in m.loop_triangles]), vi=np.array([l.vertex_index for l in m.loops]),
            co=points(m), nor=np.array([v.normal[:] for v in m.vertices]), uv=np.array([d.uv[:] for d in m.uv_layers[0].data]), **old_)
    if old_:
        m.uv_layers.remove(m.uv_layers["old"])
bpy.ops.wm.save_as_mainfile(filepath=out)
