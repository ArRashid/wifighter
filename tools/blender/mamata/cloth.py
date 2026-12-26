"""Step 5: blouse, sari (skirt, the cloth over the breast, the end that comes over the right shoulder), slippers and legs, watch,
made from the body they cover.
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
        self.extra = []  # one number a point for the painter: metres to the border

    def add(self, verts, faces, uvs, weights, extra=None):
        s = len(self.v)
        self.v += [np.array(p, float) for p in verts]
        self.f += [[i + s for i in f] for f in faces]
        self.uv += [list(u) for u in uvs]
        self.w += weights
        self.extra += [1.0] * len(verts) if extra is None else [float(e) for e in extra]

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
        layer = mesh.attributes.new("extra", "FLOAT", "POINT")
        layer.data.foreach_set("value", np.array(self.extra, float))
        if thin:
            obj.vertex_groups.new(name="thin").add([i for i in range(thin) if i not in keep], 1.0, "REPLACE")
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


# Where the pieces are in the picture; the painter has the same table.
SKIRT, DRAPE, WRAP = (0.03, 0.015, 0.63, 0.46), (0.03, 0.50, 0.63, 0.985), (0.67, 0.50, 0.985, 0.985)
SLEEVE, FRONT, INSIDE, ROLL, FLAP = (0.70, 0.27, 0.97, 0.47), (0.67, 0.14, 0.82, 0.25), (0.93, 0.03, 0.97, 0.07), (0.67, 0.015, 0.90, 0.12), (0.84, 0.14, 0.985, 0.25)
INSIDE = (0.95, 0.05)
WAIST, HEM = 0.985, 0.118
NY = bone("neck_01")[1] - 0.012
APEX = np.array([0.012, 1.322])  # lowest point of the V, x and z
print("BONES", {n: bone(n).round(3).tolist() for n in ("neck_01", "upperarm_l", "pelvis", "thigh_l", "calf_l", "foot_l")}, "NY", NY)

# =============== The suit as cloth: how far along the arm, how deep below the V ===============
s_along = np.zeros(len(suit))
for side in "lr":
    s0, s1 = bone(f"upperarm_{side}"), bone(f"lowerarm_{side}")
    own = np.sign(suit[:, 0]) == (1 if side == "l" else -1)
    s_along[own] = ((suit - s0) @ (s1 - s0) / ((s1 - s0) @ (s1 - s0)))[own]
Ns = normals_of(smooth, suit_faces)


def neck_line(p):
    """Metres outside of the opening of the sari: a V in front, close to the neck at the back."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    v = (np.abs(x - APEX[0]) - (z - APEX[1]) * 0.66) * 0.83
    v = np.where(z < APEX[1], np.maximum(v, APEX[1] - z), v)
    behind = np.maximum(np.hypot(x, y - NY) - 0.073, 1.425 - z)
    k = step(NY + 0.010, NY - 0.045, y)
    return np.where(z < 1.30, 0.2, behind * (1 - k) + np.minimum(v, behind + 0.0 + (1 - k)) * k)


# =============== Blouse: sleeves to the elbow and what is seen in the V ===============
bl = smooth + Ns * 0.0045
for side in "lr":
    s0, s1 = bone(f"upperarm_{side}"), bone(f"lowerarm_{side}")
    axis = (s1 - s0) / np.linalg.norm(s1 - s0)
    own = np.sign(suit[:, 0]) == (1 if side == "l" else -1)
    d = suit - s0
    t = s_along
    radial = d - (d @ axis)[:, None] * axis
    rr_ = np.linalg.norm(radial, axis=1)
    ang_ = np.arctan2(radial[:, 1], radial[:, 2])
    grow = 0.0065 + 0.0035 * step(0.4, 0.9, t) + 0.0016 * np.sin(ang_ * 3 + t * 9) + 0.0018 * np.sin(t * 26 + ang_ * 2) * step(0.35, 0.8, t)
    rn = rr_ + (np.maximum(0.047, rr_) - rr_) * 0.35 + grow
    moved = s0 + (d @ axis)[:, None] * axis + radial / (rr_[:, None] + 1e-9) * rn[:, None]
    k_ = (own * step(0.0, 0.30, t) * step(0.35, 0.80, arm_w))[:, None]
    bl = bl * (1 - k_) + moved * k_
CUFF = 0.84
V_DEEP = neck_line(suit)
hyp = np.hypot(suit[:, 0], suit[:, 1] - NY)
round_neck = 1.374 + 0.034 * (suit[:, 0] / 0.07) ** 2 - suit[:, 2]
in_v = np.minimum(0.030 - V_DEEP, round_neck)
sleeve_f = np.minimum((CUFF - s_along) * 0.22, (s_along - 0.02) * 0.22)
field = np.where(arm_w > 0.30, sleeve_f, np.where(suit[:, 1] < NY + 0.01, in_v, -0.1))
V, F, edges, X = clipped(bl, suit_faces, field, np.c_[s_along, suit, arm_w])
arm_x = X[:, 4]
cuff_ids = {i for e in edges for i in e if X[i][0] > CUFF - 0.09 and arm_x[i] > 0.5}
for i in cuff_ids:  # an even end
    side = "l" if V[i][0] > 0 else "r"
    V[i] = V[i] + (bone(f"lowerarm_{side}") - bone(f"upperarm_{side}")) * (CUFF - X[i][0])
N = normals_of(V, F)
W = [suit_weights(p) for p in X[:, 1:4]]


def sleeve_uvs(f, P_, bx=SLEEVE):
    c = P_[f].mean(0)
    M = np.array([1 if c[0] > 0 else -1, 1, 1])
    s0, s1 = bone("upperarm_l"), bone("lowerarm_l")
    axis = (s1 - s0) / np.linalg.norm(s1 - s0)
    d = P_[f] * M - s0
    rad = d - (d @ axis)[:, None] * axis
    e1 = np.array([0, -1.0, 0]); e1 -= axis * e1.dot(axis); e1 /= np.linalg.norm(e1); e2 = np.cross(axis, e1)
    an = np.arctan2(rad @ e2, rad @ e1) % TAU
    if an.max() - an.min() > math.pi:
        an = np.where(an < math.pi, an + TAU, an)
        if an.mean() > TAU:
            an = an - TAU
    t = d @ axis / np.linalg.norm(s1 - s0)
    return [box(q / TAU, (h + 0.05) / 0.95, bx) for q, h in zip(an, t)]


front_uv = lambda P_, f: [box((P_[i, 0] + 0.16) / 0.32, (P_[i, 2] - 1.27) / 0.19, FRONT) for i in f]
blouse = Piece("blouse_shirt")
blouse.add(V, F, [sleeve_uvs(f, V) if arm_x[f].mean() > 0.30 else front_uv(V, f) for f in F], W, extra=(CUFF - X[:, 0]) * 0.27)
UPPER = len(V)
cuff_edges = [(a_, b_) for a_, b_ in edges if a_ in cuff_ids and b_ in cuff_ids]
neck_edges = [(a_, b_) for a_, b_ in edges if arm_x[a_] < 0.3 and abs(X[a_][1]) < 0.06 and X[a_][3] > 1.37 and X[b_][3] > 1.37]
rim(blouse, V, N, cuff_edges + neck_edges, 0.0030, INSIDE, W)
deepV = V.copy()  # the inside of the sleeve can be seen from below
for side in "lr":
    s0, s1 = bone(f"upperarm_{side}"), bone(f"lowerarm_{side}")
    axis = (s1 - s0) / np.linalg.norm(s1 - s0)
    own = np.sign(V[:, 0]) == (1 if side == "l" else -1)
    rad = (V - s0) - ((V - s0) @ axis)[:, None] * axis
    deepV[own] = (s0 + ((V - s0) @ axis)[:, None] * axis + rad * 0.74 - axis * 0.06)[own]
sid = sorted({i for e in cuff_edges for i in e}); at = {i: k for k, i in enumerate(sid)}
blouse.add([V[i] - N[i] * 0.003 for i in sid] + [deepV[i] for i in sid], [[at[a_], at[b_], at[b_] + len(sid), at[a_] + len(sid)] for a_, b_ in cuff_edges], [[INSIDE] * 4] * len(cuff_edges), [W[i] for i in sid] + [suit_weights(deepV[i]) for i in sid])
blouse.finish(UPPER, 0.55, {i for i in range(UPPER) if arm_x[i] < 0.66} | cuff_ids)

# =============== The sari over breast, back and shoulders ===============
LINE_A, LINE_B = np.array([-0.078, 1.440]), np.array([0.128, 1.000])  # front edge of the end that comes over the right shoulder
line_d = (LINE_B - LINE_A) / np.linalg.norm(LINE_B - LINE_A)
beside = lambda p: (p[:, 0] - LINE_A[0]) * line_d[1] - (p[:, 1 if p.shape[1] == 2 else 2] - LINE_A[1]) * line_d[0]  # metres to her right of it


def draped(p, high):
    """Folds that run from the shoulders to the waist."""
    along_ = p[:, 0] * line_d[0] + p[:, 2] * line_d[1]
    across_ = beside(p)
    front_ = step(0.02, -0.05, p[:, 1])
    fan = across_ * (62 + 40 * (p[:, 2] - 1.2))
    a_ = np.sin(fan + 1.3 * np.sin(along_ * 9)) + 0.5 * np.sin(fan * 2.1 + 2 + along_ * 7)
    mirror = p[:, 0] * 48 + p[:, 2] * 26
    b_ = np.sin(mirror + 1.1 * np.sin(p[:, 2] * 8))
    return high * (a_ * front_ + b_ * (1 - front_))


REACH = np.where(suit[:, 0] > 0, 0.56, 0.31)  # how far the cloth lies over the upper arms: far on her left, only the shoulder on her right
dr = smooth + Ns * (0.0125 + 0.0055 * step(0.05, 0.4, arm_w))[:, None]
a, z = angle_of(dr), dr[:, 2]
r = np.hypot(dr[:, 0], dr[:, 1] - YC)
want = hang_at(a, z) + 0.013
pull_ = step(1.26, 1.16, z) * step(0.45, 0.15, arm_w)
dr = np.where((pull_ > 0)[:, None], polar(a, r + (np.maximum(want, r) - r) * pull_ * 0.55 * step(0.93, 1.05, z), z), dr)
dr = relax(dr, 8, 0.45, ((np.abs(suit[:, 0]) < 0.34) & (suit[:, 2] > 0.85) & (arm_w < 0.7))[:, None].astype(float))
flare = step(0.10, 0.45, s_along) * (arm_w > 0.25)
for side in "lr":
    s0, s1 = bone(f"upperarm_{side}"), bone(f"lowerarm_{side}")
    axis = (s1 - s0) / np.linalg.norm(s1 - s0)
    own = np.sign(suit[:, 0]) == (1 if side == "l" else -1)
    radial = (dr - s0) - ((dr - s0) @ axis)[:, None] * axis
    dr = np.where((own * flare > 0)[:, None], dr + radial / (np.linalg.norm(radial, axis=1, keepdims=True) + 1e-9) * (0.010 * flare)[:, None], dr)
dr = dr + normals_of(dr, suit_faces) * draped(suit, 0.0030)[:, None]
LOW_Z = WAIST - 0.012
reach_line = REACH + 0.012 * np.sin(np.arctan2(suit[:, 1] - bone("upperarm_l")[1], suit[:, 2] - bone("upperarm_l")[2]) * 2)
field = np.minimum(np.where(arm_w > 0.05, (reach_line - s_along) * 0.25, 1), np.minimum(V_DEEP, np.where(np.abs(suit[:, 0]) < 0.34, suit[:, 2] - LOW_Z, 1)))
side_seam = step(0.4, 0.6, arm_w)
V, F, edges, X = clipped(dr, suit_faces, field, np.c_[s_along, suit, arm_w, V_DEEP])
N = normals_of(V, F)
W = [suit_weights(p) for p in X[:, 1:4]]


def face_uv(f, P_, fn):
    an = angle_of(P_[f])
    if an.max() - an.min() > math.pi:
        an = np.where(an < math.pi, an + TAU, an)
        if an.mean() > TAU:
            an = an - TAU
    return [fn(P_[i], q) for i, q in zip(f, an)]


def drape_uv(p, a_):
    top = max(0.0, p[2] - 1.30)  # shoulders are flat: height grows with the way to the neck there
    out = max(0.0, abs(p[0]) - 0.17) if p[2] > 1.2 else 0.0
    return box(a_ / TAU, (p[2] - 0.96 + top * 0.35 + 0.0 * out) / 0.54, DRAPE)


arm_x_d = X[:, 4]
drape = Piece("sari_drape")
to_edge = np.minimum(X[:, 5], 1)  # the upper edge
drape.add(V, F, [face_uv(f, V, drape_uv) for f in F], W, extra=np.where((X[:, 4] > 0.30) & (X[:, 0] > 0.1), np.minimum(to_edge, (np.where(X[:, 1] > 0, 0.56, 0.31) - X[:, 0]) * 0.27 + 0.004), to_edge))
UPPER_D = len(V)
free = [(a_, b_) for a_, b_ in edges if X[a_][3] > 1.08 and X[b_][3] > 1.08]
rim(drape, V, N, free, 0.0045, INSIDE, W)
sid = sorted({i for e in free for i in e if X[i][0] > 0.10 and arm_x_d[i] > 0.4}); at = {i: k for k, i in enumerate(sid)}  # a turned-in hem over the arms
inner_e = [(a_, b_) for a_, b_ in free if a_ in at and b_ in at]
def back_in(i):
    side = "l" if V[i][0] > 0 else "r"
    ax_ = bone(f"lowerarm_{side}") - bone(f"upperarm_{side}")
    return V[i] - N[i] * 0.011 - ax_ * 0.13
drape.add([V[i] - N[i] * 0.0045 for i in sid] + [back_in(i) for i in sid], [[at[a_], at[b_], at[b_] + len(sid), at[a_] + len(sid)] for a_, b_ in inner_e], [[INSIDE] * 4] * len(inner_e), [W[i] for i in sid] * 2)
edge_keep = {i for e in edges for i in e}
drape.finish(UPPER_D, 0.60, edge_keep | {i for i in range(UPPER_D) if 0.2 < X[i][4] < 0.7})

# =============== The end: from the back over the right shoulder, down across the breast, tucked in at the left of the waist ===============
wr = dr + normals_of(dr, suit_faces) * (0.0052 + 0.0030 * np.sin(beside(suit) * 95 + 0.8 * np.sin(suit[:, 2] * 14)) * step(0.02, 0.06, beside(suit)))[:, None]
right = beside(suit)
over_arm = np.where(arm_w > 0.05, (0.27 - s_along) * 0.25, 1)
field = np.minimum(np.minimum(right, over_arm), np.minimum(np.where(np.abs(suit[:, 0]) < 0.34, suit[:, 2] - LOW_Z, 1), (NY + 0.012 - suit[:, 1])))
field = np.minimum(field, np.where(suit[:, 2] > 1.30, V_DEEP + 0.004, 1))
V, F, edges, X = clipped(wr, suit_faces, field, np.c_[s_along, suit, arm_w, right])
N = normals_of(V, F)
W = [suit_weights(p) for p in X[:, 1:4]]
wrap_uv = lambda i: box((V[i][0] + 0.26) / 0.40, (V[i][2] - 0.96) / 0.54, WRAP)
wrap = Piece("sari_wrap")
wrap.add(V, F, [[wrap_uv(i) for i in f] for f in F], W, extra=X[:, 5])
UPPER_W = len(V)
rim(wrap, V, N, edges, 0.0062, INSIDE, W)
wrap.finish(UPPER_W, 0.60, {i for e in edges for i in e})

# =============== Skirt: one wide tube round both legs, pleats in front ===============
from mathutils.geometry import convex_hull_2d
legs_pts = CO[BODY][(CO[BODY][:, 2] < 1.06) & (np.abs(CO[BODY][:, 0]) < 0.30) & (CO[BODY][:, 2] > 0.05)]
hips_ok = np.array([arm_part(BW[int(i)]) < 0.2 for i in BODY])[(CO[BODY][:, 2] < 1.06) & (np.abs(CO[BODY][:, 0]) < 0.30) & (CO[BODY][:, 2] > 0.05)]
legs_pts = legs_pts[hips_ok]
front_a = np.linspace(-0.62, 0.62, 45)
rest_a = np.linspace(0.62, TAU - 0.62, 53)[1:-1]
ANG = np.r_[front_a, rest_a]
LEVELS = np.r_[np.linspace(WAIST + 0.012, 0.80, 8), np.linspace(0.76, 0.56, 6), np.linspace(0.525, 0.38, 6), np.linspace(0.33, HEM, 6)]
CY = lambda z: np.interp(z, [0.1, 0.45, 0.9], [bone("foot_l")[1] - 0.005, bone("calf_l")[1] + 0.012, YC])


def around_legs(z):
    """Radius of the hull of both legs at a height, by angle."""
    s_ = legs_pts[np.abs(legs_pts[:, 2] - max(z, 0.16)) < 0.022][:, :2]
    hull = s_[convex_hull_2d([Vector(q) for q in s_])]
    q0, q1 = hull - [0, CY(z)], np.roll(hull, -1, 0) - [0, CY(z)]
    out_ = np.zeros(len(ANG))
    for k, a_ in enumerate(ANG):
        d_ = np.array([math.sin(a_), -math.cos(a_)])
        for a0, a1 in zip(q0, q1):
            m = np.array([d_, a0 - a1]).T
            if abs(np.linalg.det(m)) > 1e-12:
                r_, t_ = np.linalg.solve(m, a0)
                if r_ > 0 and -1e-6 <= t_ <= 1 + 1e-6:
                    out_[k] = max(out_[k], r_)
    return out_


R = np.array([around_legs(z) for z in LEVELS])
for k in range(1, len(LEVELS)):  # falls from the widest place and never clings
    R[k] = np.maximum(R[k], R[k - 1] - (LEVELS[k - 1] - LEVELS[k]) * (0.06 + 0.10 * np.clip(-np.cos(ANG), 0, 1)))
for _ in range(3):
    R[1:-1] = (R[:-2] + 2 * R[1:-1] + R[2:]) / 4
    R = (np.roll(R, 1, 1) + 2 * R + np.roll(R, -1, 1)) / 4
rows, uv_rows = [], []
for k, z in enumerate(LEVELS):
    t = (LEVELS[0] - z) / (LEVELS[0] - HEM)
    fr = np.where(ANG > math.pi, ANG - TAU, ANG)
    pleat = np.exp(-(fr / 0.42) ** 4)
    folds = pleat * 0.0075 * step(0.0, 0.25, t) * np.abs(np.sin(fr * 15.0 + 0.4)) ** 0.8 * (1 + 0.5 * t) + (1 - pleat) * 0.0055 * step(0.1, 0.9, t) * np.sin(ANG * 11 + 0.8 * np.sin(t * 5) + 1.0)
    rad = R[k] + 0.012 + folds + 0.040 * t ** 1.5
    rows.append(np.stack([np.sin(ANG) * rad, CY(z) - np.cos(ANG) * rad, z - 0.006 * t * pleat * 0 + 0 * ANG], -1))
P = np.array(rows)
U_ = np.r_[(ANG + 0.62) / TAU, 1.0]
UV = [[box(U_[j], (z - HEM) / (LEVELS[0] - HEM), SKIRT) for j in range(len(ANG) + 1)] for z in LEVELS]
KNEE = bone("calf_l")[2]


def skirt_weights(p):
    """At each side it goes with that leg, in the middle with both, so that a high kick lifts it like a tent."""
    x, y, z = p
    q = math.atan2(x, -(y - CY(z)))
    front_ = math.cos(q)
    hip_z = float(step(0.955, 0.79, z)) if front_ > 0 else 0.0
    back_z = float(step(0.93, 0.68, z))
    k_ = float(step(-0.35, 0.35, front_))
    down = back_z * (1 - k_) + float(step(0.955, 0.79, z)) * k_
    wide_ = 0.055 + 0.03 * float(step(0.9, 0.4, z))
    left = float(step(-wide_, wide_, x))
    shin = float(step(KNEE + 0.055, KNEE - 0.055, z))
    w = {}
    for b_, a_ in body_weights([p[0], p[1], max(z, 0.95)]).items():
        n_ = "pelvis" if b_.startswith(("thigh", "calf", "foot")) else b_
        w[n_] = w.get(n_, 0) + a_ * (1 - down)
    for s_, share in (("l", left), ("r", 1 - left)):
        w[f"thigh_{s_}"] = down * share * (1 - shin)
        w[f"calf_{s_}"] = down * share * shin
    return w


skirt = Piece("sari_skirt")
skirt.grid(P, UV, closed=True, weights=[skirt_weights(p) for p in P.reshape(-1, 3)], flip=True)
skirt.extra = [float(p[2] - HEM) for p in P.reshape(-1, 3)]
hem_in = P[-1] * 1.0; hem_in[:, :2] = (hem_in[:, :2] - [0, CY(HEM)]) * 0.975 + [0, CY(HEM)]
g = np.array([P[-1], hem_in + [0, 0, 0.001], hem_in + [0, 0, 0.022]])
skirt.grid(g, [[INSIDE] * (len(ANG) + 1)] * 3, closed=True, weights=[skirt_weights(p) for p in P[-1]] * 3, flip=True)
skirt.finish()

# =============== The roll at the waist, and the tucked end that hangs from it ===============
roll = Piece("sari_roll")
ra = np.linspace(0, TAU, 57)[:-1]
base = np.maximum(np.interp(ra, np.r_[ANG % TAU, ANG % TAU + TAU][np.argsort(np.r_[ANG % TAU, ANG % TAU + TAU])], np.tile(np.hypot(P[1, :, 0], P[1, :, 1] - CY(LEVELS[1])), 2)[np.argsort(np.r_[ANG % TAU, ANG % TAU + TAU])]), hang_at(ra, np.full_like(ra, WAIST)) + 0.014)
rows = []
for t in np.linspace(-1, 1, 9):
    h = WAIST - 0.006 + 0.024 * t
    out_ = 0.0130 * math.sqrt(max(0.0, 1 - t ** 2)) + 0.0014 * np.sin(ra * 3 + t * 7) - 0.004
    slope = 0.012 * np.cos(ra)
    rows.append(polar(ra, base + out_, h - slope))
g = np.array(rows)
UV_ = [[box(j / 56, i / 8, ROLL) for j in range(57)] for i in range(9)]
roll.grid(g, UV_, closed=True, weights=[body_weights([p[0], p[1], max(p[2], 0.96)]) for p in g.reshape(-1, 3)], flip=False)
roll_out = g
roll.finish()

exec(open(__file__.replace("\\", "/").rsplit("/", 1)[0] + "/feet.py", encoding="utf8").read())

for n in ("blouse_shirt", "sari_drape", "sari_wrap", "sari_skirt", "sari_roll", "feet", "sandals"):
    m = bpy.data.objects[n].data
    m.calc_loop_triangles()
    old_ = {"old": np.array([d.uv[:] for d in m.uv_layers["old"].data])} if "old" in m.uv_layers else {}
    np.savez(f"{WORK}/fit/{n}_paint.npz", tri=np.array([t.loops[:] for t in m.loop_triangles]), vi=np.array([l.vertex_index for l in m.loops]),
            co=points(m), nor=np.array([v.normal[:] for v in m.vertices]), uv=np.array([d.uv[:] for d in m.uv_layers[0].data]),
            extra=np.array([d.value for d in m.attributes["extra"].data]), **old_)
    m.attributes.remove(m.attributes["extra"])
    if old_:
        m.uv_layers.remove(m.uv_layers["old"])
bpy.ops.wm.save_as_mainfile(filepath=out)
