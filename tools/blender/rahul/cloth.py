"""Step 5: polo shirt, cargo trousers and running shoes, made from the body they cover. Args: <out.blend>. Works on s4_hair.blend."""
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
        weld = bmesh.new(); weld.from_mesh(mesh)
        bmesh.ops.remove_doubles(weld, verts=weld.verts[:], dist=0.00004)
        weld.to_mesh(mesh); weld.free()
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


SHIRT, LEG, SLEEVE = (0.03, 0.50, 0.66, 0.99), (0.70, 0.02, 0.97, 0.99), (0.03, 0.20, 0.36, 0.46)
COLLAR, POCKET, BUTTON = (0.40, 0.36, 0.66, 0.46), (0.40, 0.20, 0.52, 0.34), (0.55, 0.22, 0.61, 0.28)
IN_SHIRT, IN_PANTS = (0.05, 0.10), (0.16, 0.10)
HEM, WAIST, TALL = 0.835, 0.955, 0.70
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


# =============== Shirt: body and sleeves in one, so nothing opens at the shoulder ===============
Ns = normals_of(smooth, suit_faces)
tv = smooth + Ns * (0.0085 + 0.002 * step(0.05, 0.40, arm_w))[:, None]
a, z = angle_of(tv), tv[:, 2]
r = np.hypot(tv[:, 0], tv[:, 1] - YC)
want = hang_at(a, z) + 0.006
pull = 0.85 * step(1.27, 1.12, z) * step(0.45, 0.15, arm_w)
r = r + (np.maximum(want, r) - r) * pull
tv = np.where((pull > 0)[:, None], polar(a, r, z), tv)
s_along, radius_ = np.full(len(suit), -1.0), np.zeros(len(suit))
for side in "lr":
    s0, s1 = bone(f"upperarm_{side}"), bone(f"lowerarm_{side}")
    axis = (s1 - s0) / np.linalg.norm(s1 - s0); length = np.linalg.norm(s1 - s0)
    own = np.sign(suit[:, 0]) == (1 if side == "l" else -1)
    d = suit - s0
    t = d @ axis / length
    s_along[own] = np.where(arm_w[own] > 0.05, t[own], -1)
    radial = d - (d @ axis)[:, None] * axis
    rr_ = np.linalg.norm(radial, axis=1)
    q = np.clip(t, 0, 1.2)
    down = np.clip(-radial[:, 2] / (rr_ + 1e-6), -1, 1)
    ang_ = np.arctan2(radial[:, 1], radial[:, 2])
    grow = 0.0075 + 0.013 * q ** 1.2 + 0.010 * q * np.clip(down, 0, 1)
    grow = grow + step(0.1, 0.5, t) * (0.0022 * np.sin(ang_ * 4 + t * 7) + 0.0022 * np.sin(t * 24 + ang_ * 2.0) * np.clip(down + 0.5, 0, 1))
    moved = s0 + (d @ axis)[:, None] * axis + radial / (rr_[:, None] + 1e-9) * (rr_ + grow)[:, None]
    k_ = (step(0.05, 0.35, t) * step(0.45, 0.90, arm_w) * own)[:, None]
    tv = tv * (1 - k_) + moved * k_
CUFF = 0.70
tv = relax(tv, 5, 0.4, ((suit[:, 2] > 0.85) & (suit[:, 2] < 1.43) & (s_along < CUFF - 0.1))[:, None].astype(float))
ang_n = np.arctan2(tv[:, 0], -(tv[:, 1] - NY))
hyp = np.hypot(tv[:, 0], tv[:, 1] - NY)
AWAY = 0.0100
over = np.hypot(tv[:, 0], tv[:, 1] - NY) - np.array([collar_radius(q, AWAY) for q in ang_n])
over = np.where(tv[:, 2] < 1.36, 0.05, over)
V_LOW = 1.352  # where the open collar ends
opening = np.where((tv[:, 1] < -0.03) & (tv[:, 2] > V_LOW - 0.03), np.abs(tv[:, 0]) - 0.034 * np.clip((tv[:, 2] - V_LOW) / 0.055, -1, 1.2), 0.05)
torso_f = np.where((np.abs(suit[:, 0]) < 0.32) & (arm_w < 0.5), tv[:, 2] - WAIST, 0.05)
torso_f = np.where((arm_w < 0.5) & (suit[:, 2] < WAIST), tv[:, 2] - WAIST, torso_f)
top_ = np.where(hyp < 0.115, 1.411 - 0.016 * np.cos(ang_n) - tv[:, 2], 0.05)  # nothing climbs the neck inside the collar
over = np.minimum(over, top_)
field = np.minimum(np.minimum(np.minimum(over, opening), torso_f), np.where(s_along > 0.2, (CUFF - s_along) * 0.25, 0.05))
V, F, edges, X = clipped(tv, suit_faces, field, np.c_[suit, s_along])
for i in {i for e in edges for i in e}:
    if abs(V[i][2] - WAIST) < 0.014 and X[i][3] < 0.2:
        V[i][2] = WAIST
    if X[i][3] > CUFF - 0.09:
        side = "l" if V[i][0] > 0 else "r"
        V[i] = V[i] + (bone(f"lowerarm_{side}") - bone(f"upperarm_{side}")) * (CUFF - X[i][3])
        X[i][3] = CUFF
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
N = normals_of(V, F)
W = [suit_weights(p) for p in X[:, :3]]


def shirt_uv(p, a=None):
    a = angle_of(p) if a is None else a
    top = np.maximum(0, p[2] - 1.33)
    return box(a / TAU, max(0.0, p[2] - HEM + 0.013 + top * 0.35) / 0.738, SHIRT)


def face_uv(f, V, fn):
    an = angle_of(V[f])
    if an.max() - an.min() > math.pi:
        an = np.where(an < math.pi, an + TAU, an)
        if an.mean() > TAU:
            an = an - TAU
    return [fn(V[i], q) for i, q in zip(f, an)]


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
    return [box(q / TAU, 1 - (h + 0.30) / 1.02, SLEEVE) for q, h in zip(an, t)]


shirt = Piece("tshirt")
on_sleeve = lambda f: X[f][:, 3].mean() > 0.12
shirt.add(V, F, [sleeve_uvs(f) if on_sleeve(f) else face_uv(f, V, shirt_uv) for f in F], W)
UPPER = len(V)
at_cuff = {i for i in range(len(V)) if X[i][3] > CUFF - 0.02}
cuffs = [(a_, b_) for a_, b_ in edges if a_ in at_cuff and b_ in at_cuff]
rim(shirt, V, N, [(a_, b_) for a_, b_ in edges if V[a_][2] > WAIST + 0.001 and not (a_ in at_cuff and b_ in at_cuff)], 0.0035, IN_SHIRT, W)
rim(shirt, V, N, cuffs, 0.0035, IN_SHIRT, W)
deepV = V.copy()
for side in "lr":  # the inside of the sleeve can be seen from below
    s0, s1 = bone(f"upperarm_{side}"), bone(f"lowerarm_{side}")
    axis = (s1 - s0) / np.linalg.norm(s1 - s0)
    own = np.sign(V[:, 0]) == (1 if side == "l" else -1)
    rad = (V - s0) - ((V - s0) @ axis)[:, None] * axis
    deepV[own] = (s0 + ((V - s0) @ axis)[:, None] * axis + rad * 0.72 - axis * 0.06)[own]
sid = sorted({i for e in cuffs for i in e}); at = {i: k for k, i in enumerate(sid)}
shirt.add([V[i] - N[i] * 0.0035 for i in sid] + [deepV[i] for i in sid], [[at[a_], at[b_], at[b_] + len(sid), at[a_] + len(sid)] for a_, b_ in cuffs], [[IN_SHIRT] * 4] * len(cuffs), [W[i] for i in sid] + [suit_weights(deepV[i]) for i in sid])

# below the waist: rings that hang loose over the trousers
loop = sorted([i for i in range(len(V)) if abs(V[i][2] - WAIST) < 1e-4], key=lambda i: angle_of(V[i]))
la = angle_of(V[loop])
RINGS = 5
rows = []
for k in range(RINGS + 1):
    t = k / RINGS
    zz = WAIST + (HEM - WAIST) * t
    base = np.hypot(V[loop][:, 0], V[loop][:, 1] - YC)
    rad = base * (1 - step(0, 0.5, t)) + np.maximum(hang_at(la, np.full_like(la, zz)) + 0.0105, base - 0.006 * t) * step(0, 0.5, t)
    rad = rad + 0.004 * t ** 1.3 + 0.0030 * t * np.sin(la * 5 + 0.6) + 0.0018 * t * np.sin(la * 9 + 2)
    rows.append(polar(la, rad, zz - 0.010 * t * np.cos(la * 2) + 0 * la))
P = np.array(rows)
UV = [[box(q / TAU, max(0.0, P[i, min(j, len(la) - 1) if j < len(la) else 0, 2] - HEM + 0.013) / 0.738, SHIRT) for j, q in enumerate(np.r_[la, la[0] + TAU])] for i in range(RINGS + 1)]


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


for i in range(len(V)):
    k = float(step(WAIST + 0.07, WAIST + 0.001, V[i][2])) * (X[i][3] < 0.1)
    if k > 0:
        a_, b_ = W[i], hip_weights(V[i])
        shirt.w[i] = {b: a_.get(b, 0) * (1 - k) + b_.get(b, 0) * k for b in {*a_, *b_}}
shirt.grid(P, UV, closed=True, weights=[hip_weights(p) for p in P.reshape(-1, 3)], flip=True)
inner = P[-1] * 1.0; inner[:, :2] = (inner[:, :2] - [0, YC]) * 0.975 + [0, YC]
inner_2 = P[-2] * 1.0; inner_2[:, :2] = (inner_2[:, :2] - [0, YC]) * 0.970 + [0, YC]
edge_w = [hip_weights(p) for p in P[-1]]
shirt.grid(np.array([P[-1], inner, inner_2]), [[IN_SHIRT] * (len(la) + 1)] * 3, closed=True, weights=edge_w * 2 + [hip_weights(p) for p in P[-2]], flip=True)

# --- Collar: a low stand, folded over, its points lying open on the chest ---
from mathutils.bvhtree import BVHTree
skin_of = BVHTree.FromPolygons([Vector(p) for p in V], F)
HIGH, GAP, COLS = 0.030, 0.40, 40
an = np.linspace(GAP, TAU - GAP, COLS + 1)
prof = []
for q in an:
    front_ = float(step(0.95, 0.40, min(q, TAU - q)))
    d = np.array([math.sin(q), -math.cos(q), 0])
    rc = collar_radius(q, AWAY)
    hit = skin_of.find_nearest(Vector(np.array([0, NY, 1.405 - 0.016 * math.cos(q)]) + d * (rc + 0.004)))
    foot = np.array(hit[0])
    high = HIGH * (1 - 0.35 * front_)
    top = foot + [0, 0, high] + d * (0.004 + 0.004 * front_)
    zt = min(top[2], 1.462)
    r_in = max(neck_radius(q, zt), 0.050) + 0.0065
    top = np.array([0, NY, zt]) + d * max(r_in, np.hypot(top[0], top[1] - NY) - 0.006)
    # walk over the shirt to the edge of the leaf
    long = 0.036 + 0.026 * front_
    way = np.array([math.sin(q) * (1 + 0.5 * front_), -math.cos(q), -0.4 * front_])
    p_, walk = foot + d * 0.004, []
    for _ in range(12):
        near, nn, _f, _d = skin_of.find_nearest(Vector(p_)); near, nn = np.array(near), np.array(nn)
        walk.append((near, nn))
        w_ = way - nn * way.dot(nn); p_ = near + w_ / (np.linalg.norm(w_) + 1e-9) * long / 11
    line = [foot - d * 0.002 - [0, 0, 0.012], foot * 0.5 + top * 0.5 - d * 0.0015, top - d * 0.0012 - [0, 0, 0.002], top + d * 0.0014 + [0, 0, 0.0006], top + d * 0.0042 - [0, 0, 0.0015]]
    for s_ in (0.25, 0.5, 0.75, 1.0):
        near, nn = walk[int(round(s_ * 11))]
        lift_ = 0.0045 + (high - 0.006) * (1 - s_) ** 1.7
        line.append(near + nn * lift_ * 0.55 + np.array([0, 0, 1.0]) * lift_ * 0.45)
    line.append(walk[11][0] + walk[11][1] * 0.0010)
    line.append(walk[9][0] + walk[9][1] * 0.0008)
    prof.append(line)
C = np.array(prof).transpose(1, 0, 2)
for _ in range(3):
    C[:, 1:-1] = (C[:, :-2] + C[:, 2:] + 2 * C[:, 1:-1]) / 4
vv = [0.0, 0.10, 0.20, 0.25, 0.32, 0.48, 0.65, 0.82, 0.98, 1.0, 1.0]
cw = []
for p in C.reshape(-1, 3):
    w = suit_weights(p); w.pop("head", 0)
    n_ = w.pop("neck_01", 0); w["neck_01"] = n_ * 0.5; w["spine_03"] = w.get("spine_03", 0) + 0.25 + n_ * 0.5
    cw.append(w)
test = np.cross(C[7, 21] - C[7, 20], C[8, 20] - C[7, 20])
shirt.grid(C, [[box(j / COLS, v, COLLAR) for j in range(COLS + 1)] for v in vv], weights=cw, flip=bool(test[2] < 0))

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


for zb in (1.338, 1.290):
    hit = on_shirt(0.0, zb)
    if hit is None:
        print("no place for a button", zb); continue
    p, n = hit
    up = np.array([0, 0, 1.0]); up -= n * up.dot(n); up /= np.linalg.norm(up); rt = np.cross(up, n)
    ring = lambda r_, h_: [p + n * h_ + (rt * math.cos(q) + up * math.sin(q)) * r_ for q in np.linspace(0, TAU, 10, endpoint=False)]
    P_ = np.array([ring(0.0052, 0.0002), ring(0.0053, 0.0018), ring(0.0040, 0.0024), ring(0.0001, 0.0018)])
    UV_ = [[box(0.5 + k * math.cos(q) * 0.5, 0.5 + k * math.sin(q) * 0.5, BUTTON) for q in np.linspace(0, TAU, 11)] for k in (0.98, 0.95, 0.75, 0.0)]
    n_ = np.cross(P_[1, 0] - P_[0, 0], P_[0, 1] - P_[0, 0])
    shirt.grid(P_, UV_, closed=True, weights=[suit_weights(p)] * 40, flip=bool(np.dot(n_, P_[0, 0] - p) > 0))
shirt.finish(UPPER, 0.62)

# =============== Cargo trousers ===============
pants = Piece("pants")
suit, suit_faces, links = COARSE
lv = suit + normals_of(suit, suit_faces) * (0.0050 - 0.0045 * step(0.80, 0.86, suit[:, 2]))[:, None]
for s in (1, -1):
    own = np.sign(suit[:, 0]) == s
    th, kn, fo = (bone(n) * [s, 1, 1] for n in ("thigh_l", "calf_l", "foot_l"))
    zz = suit[:, 2]
    cx = np.interp(zz, [fo[2], kn[2], th[2]], [fo[0], kn[0], th[0]]); cy = np.interp(zz, [fo[2], kn[2], th[2]], [fo[1] - 0.004, kn[1], th[1]])
    d = np.c_[suit[:, 0] - cx, suit[:, 1] - cy]
    rr_ = np.hypot(d[:, 0], d[:, 1]) + 1e-9
    an = np.arctan2(d[:, 0] * s, -d[:, 1])
    tube = np.interp(zz, [0.03, 0.12, 0.30, 0.50, 0.70, 0.80], [0.078, 0.076, 0.080, 0.083, 0.090, 0.092])  # a straight leg
    tube = tube + 0.016 * step(0.15, 0.05, zz) * np.maximum(0, np.cos(an))  # it breaks on the shoe
    free = step(0.80, 0.66, zz)
    fold = 0.0045 * np.sin(zz * 70 + an * 1.3) * step(0.20, 0.08, zz) + 0.0035 * np.sin(zz * 55 + 1.7 * np.sin(an)) * np.exp(-((zz - 0.50) / 0.07) ** 2) + 0.002 * np.sin(an * 4 + zz * 9)
    side_out = 0.010 * np.exp(-((zz - 0.60) / 0.075) ** 4) * step(0.4, 0.95, np.sin(an))  # the cargo pocket stands out
    rn = np.maximum(rr_ + 0.007, tube + 0.4 * np.maximum(rr_ - tube, 0)) + fold + side_out
    rn = rn * free + (rr_ + 0.005 - 0.0045 * step(0.80, 0.86, zz)) * (1 - free)
    lv = np.where(own[:, None], np.c_[cx + d[:, 0] / rr_ * rn, cy + d[:, 1] / rr_ * rn, lv[:, 2]], lv)
    lv[:, 0] = np.where(own & (zz < 0.80) & (lv[:, 0] * s < 0.004), 0.004 * s, lv[:, 0])  # the legs do not touch
field = np.minimum(0.975 - suit[:, 2], suit[:, 2] - 0.040)
field = np.where(np.abs(suit[:, 0]) > 0.30, -1, field)
V, F, edges, _x = clipped(lv, suit_faces, field, suit)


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
    return [box(q / TAU, (h - 0.03) / 0.97, LEG) for q, h in zip(a_, p[:, 2])]


N = normals_of(V, F)
SW = {}
def leg_weights(p):
    w = body_weights(p, 14)
    w = {b: a_ for b, a_ in w.items() if not b.startswith(("ball",))}
    k = float(step(0.77, 0.85, p[2]))  # below the shirt it moves like the shirt
    if k > 0:
        h_ = hip_weights(p)
        w = {b: w.get(b, 0) * (1 - k) + h_.get(b, 0) * k for b in {*w, *h_}}
    return w


pants.add(V, F, [leg_uv(f) for f in F], [leg_weights(p) for p in _x])
low_ = [(a_, b_) for a_, b_ in edges if V[a_][2] < 0.12 and V[b_][2] < 0.12]
rim(pants, V, N, low_, 0.012, IN_PANTS, [leg_weights(p) for p in _x])
pants.finish()

# =============== Running shoes ===============
shoes = Piece("shoes")
SHOE = (0.01, 0.735, 0.99, 0.99)
for side, s in (("l", 1), ("r", -1)):
    foot = CO[BODY][(CO[BODY][:, 2] < 0.105) & (CO[BODY][:, 0] * s > 0.05)]
    heel_ = foot[foot[:, 1].argmax()]
    toe = foot[foot[:, 1].argmin()]
    fw = np.array([bone(f"ball_{side}")[0] - bone(f"foot_{side}")[0], bone(f"ball_{side}")[1] - bone(f"foot_{side}")[1], 0]); fw /= np.linalg.norm(fw)
    rt = np.array([-fw[1], fw[0], 0]) * 1.0
    base = bone(f"foot_{side}") * [1, 1, 0]
    q = foot - base
    lo, hi = (q @ fw).min() - 0.010, (q @ fw).max() + 0.016
    SL, RD = 18, 16
    rows, uvr, ws = [], [], []
    for i in range(SL + 1):
        u = 0.5 - 0.5 * math.cos(math.pi * i / SL)
        x0 = lo + (hi - lo) * u
        near = np.abs(q @ fw - np.clip(x0, lo + 0.016, hi - 0.022)) < 0.016
        side_ = q[near] @ rt
        middle, half = (side_.max() + side_.min()) / 2, (side_.max() - side_.min()) / 2 + 0.0075
        top = q[near][:, 2].max() + 0.0045
        openness = step(0.38, 0.30, u)
        top = min(top + 0.006, 0.080) * (1 - openness) + (0.074 + 0.014 * step(0.18, 0.0, u)) * openness
        round_ = math.sqrt(max(0.0, 1 - ((max(0, 0.13 - u)) / 0.13) ** 2.4)) * math.sqrt(max(0.0, 1 - (max(0, u - 0.80) / 0.20) ** 2.3))
        half *= max(0.002, round_); top = 0.018 + (top - 0.018) * max(0.12, round_ ** 0.8)
        row, ur = [], []
        # sole, side, top: from the middle of the sole round the outside
        for j in range(RD + 1):
            v = j / RD
            a_ = v * math.pi
            prof_x = [0, 0.86, 1.03, 1.06, 0.99, 0.92, 0.70, 0.36, 0]
            prof_z = [-0.022, -0.022, -0.020, 0.010, 0.34, 0.64, 0.88, 0.98, 1.0]
            jj = abs(j - RD / 2) ; w_ = 8 - jj * 1.0
            sx = np.interp(8 - jj, range(9), prof_x[::-1]) if False else np.interp(jj, range(9), prof_x[::-1])
            hz = np.interp(jj, range(9), prof_z[::-1])
            sg = 1 if j > RD / 2 else -1
            rock = 0.012 * step(0.72, 1.0, u) ** 1.3 + 0.004 * step(0.12, 0.0, u)
            z_ = hz + rock if hz <= 0.011 else hz * top + rock * 0.5
            p = base + fw * x0 + rt * (middle + sg * half * sx) + np.array([0, 0, z_])
            row.append(p); ur.append(box(u, v, SHOE))
        rows.append(row); uvr.append(ur)
    P_ = np.array(rows)
    # the opening for the foot: the upper middle sinks in
    for i in range(SL + 1):
        u = 0.5 - 0.5 * math.cos(math.pi * i / SL)
        o = step(0.35, 0.29, u) * step(0.03, 0.10, u)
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
# the band he wears on the left wrist
a0, a1 = bone("lowerarm_l"), bone("hand_l")
axis = (a1 - a0) / np.linalg.norm(a1 - a0)
mid = a0 + (a1 - a0) * 0.90
near_ = CO[BODY][np.abs((CO[BODY] - mid) @ axis) < 0.012]
near_ = near_[np.linalg.norm(near_ - mid, axis=1) < 0.06]
mid = mid + ((near_ - mid) - ((near_ - mid) @ axis)[:, None] * axis).mean(0)
e1 = np.cross(axis, [0, 1, 0]); e1 /= np.linalg.norm(e1); e2 = np.cross(axis, e1)
rad = near_ - mid
ang_ = np.arctan2(rad @ e2, rad @ e1); dist = np.hypot(rad @ e2, rad @ e1)
band = []
for h_, up_ in ((-0.0095, 0.0005), (-0.0085, 0.0040), (0.0085, 0.0040), (0.0095, 0.0005)):
    row = []
    for q in np.linspace(0, TAU, 16, endpoint=False):
        close = np.abs((ang_ - q + math.pi) % TAU - math.pi) < 0.5
        row.append(mid + axis * h_ + (e1 * math.cos(q) + e2 * math.sin(q)) * (np.percentile(dist[close], 75) + up_ if close.any() else 0.03))
    band.append(row)
band = np.array(band)
for _ in range(2):
    band = (np.roll(band, 1, 1) + np.roll(band, -1, 1) + 2 * band) / 4
band += (band - mid - ((band - mid) @ axis)[..., None] * axis) * 0.05
n_ = np.cross(band[2, 0] - band[1, 0], band[1, 1] - band[1, 0])
shoes.grid(band, [[(0.66 + 0.3 * j / 16, 0.545 + 0.04 * i / 3) for j in range(17)] for i in range(4)], closed=True, weights=[{"lowerarm_l": 0.85, "hand_l": 0.15}] * 64, flip=bool(n_ @ (band[1, 0] - mid) > 0))
shoes.finish()

for n in ("tshirt", "pants", "shoes"):
    m = bpy.data.objects[n].data
    m.calc_loop_triangles()
    np.savez(f"{WORK}/fit/{n}_paint.npz", tri=np.array([t.loops[:] for t in m.loop_triangles]), vi=np.array([l.vertex_index for l in m.loops]),
            co=points(m), nor=np.array([v.normal[:] for v in m.vertices]), uv=np.array([d.uv[:] for d in m.uv_layers[0].data]))
arms = bpy.data.objects["arms"].data  # the arm stays well inside the sleeve
ac, an_ = points(arms), np.array([v.normal[:] for v in arms.vertices])
for side in "lr":
    s0, s1 = bone(f"upperarm_{side}"), bone(f"lowerarm_{side}")
    t = (ac - s0) @ (s1 - s0) / ((s1 - s0) @ (s1 - s0))
    own = np.sign(ac[:, 0]) == (1 if side == "l" else -1)
    ac = ac - an_ * (own * 0.007 * step(CUFF - 0.02, CUFF - 0.14, t))[:, None]
set_points(arms, ac)
bpy.ops.wm.save_as_mainfile(filepath=out)
