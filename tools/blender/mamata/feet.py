# Run inside cloth.py: bare feet and lower legs of the body, flat rubber slippers with a Y of straps, and a plain watch.
bm_ = body.data
uv_all = np.array([d.uv[:] for d in bm_.uv_layers[0].data])
body_set = set(BODY.tolist())
feet, sandals = Piece("feet"), Piece("sandals")
SANDAL = (0.64, 0.53, 0.99, 0.61)
FOOT_BOX = {"l": (0.01, 0.63, 0.40, 0.99), "r": (0.42, 0.63, 0.63, 0.99)}
old_loops = []
for side, s in (("l", 1), ("r", -1)):
    polys = [p for p in bm_.polygons if all(i in body_set for i in p.vertices) and max(CO[i][2] for i in p.vertices) < 0.50 and CO[p.vertices[0]][0] * s > 0.03]
    used = sorted({i for p in polys for i in p.vertices}); at = {i: k for k, i in enumerate(used)}
    V = CO[used]
    F = [[at[i] for i in p.vertices] for p in polys]
    old = [uv_all[list(p.loop_indices)] for p in polys]
    al = np.vstack(old); lo_, hi_ = al.min(0), al.max(0)
    print("FOOT", side, len(polys), lo_.round(3), hi_.round(3))
    b = FOOT_BOX[side]
    W = [{b_: a_ for b_, a_ in BW[i].items()} for i in used]
    feet.add(V, F, [[box(*((q - lo_) / (hi_ - lo_)), b) for q in o] for o in old], W)
    old_loops += [q for o in old for q in o]
    N = normals_of(V, F)
    # --- Slipper ---
    foot_ids = [k for k in range(len(V)) if V[k][2] < 0.12]
    fw = (bone(f"ball_{side}") - bone(f"foot_{side}")) * [1, 1, 0]; fw /= np.linalg.norm(fw)
    rt = np.array([-fw[1], fw[0], 0])
    base = bone(f"foot_{side}") * [1, 1, 0]
    q = V - base
    flat = V[:, 2] < 0.035
    lo, hi = (q[flat] @ fw).min() - 0.007, (q[flat] @ fw).max() + 0.008
    long_ = hi - lo
    st = 20
    rows, uvs = [], []
    for i in range(st + 1):
        u = 0.5 - 0.5 * math.cos(math.pi * i / st)
        x0 = lo + long_ * u
        near = flat & (np.abs(q @ fw - np.clip(x0, lo + 0.018, hi - 0.018)) < 0.018)
        e = q[near] @ rt
        mid_, half = (e.max() + e.min()) / 2, (e.max() - e.min()) / 2 + 0.005
        half *= max(0.05, math.sqrt(max(0.0, 1 - (max(0, 0.11 - u) / 0.11) ** 2.4)) * math.sqrt(max(0.0, 1 - (max(0, u - 0.86) / 0.14) ** 2.4)))
        sec = [(-1, -0.001), (-1, -0.006), (-0.98, -0.012), (0, -0.012), (0.98, -0.012), (1, -0.006), (1, -0.001), (0.94, 0.0020), (0, 0.0010), (-0.94, 0.0020)]
        rows.append([base + fw * x0 + rt * (mid_ + k * half) + [0, 0, z] for k, z in sec])
        uvs.append([box(u, v, SANDAL) for v in (0.30, 0.22, 0.12, 0.06, 0.12, 0.22, 0.30, 0.40, 0.48, 0.40, 0.30)])
    P_ = np.array(rows)
    ws = []
    for p in P_.reshape(-1, 3):
        k = float(step(0.0, 0.045, (p - bone(f"ball_{side}") * [1, 1, 0]) @ fw + 0.02))
        ws.append({f"foot_{side}": 1 - k, f"ball_{side}": k})
    n_ = np.cross(P_[9, 1] - P_[8, 1], P_[8, 2] - P_[8, 1])
    sandals.grid(P_, uvs, closed=True, weights=ws, flip=bool(n_ @ (P_[8, 1] - P_[8].mean(0)) > 0))
    from mathutils.bvhtree import BVHTree
    skin_tree = BVHTree.FromPolygons([Vector(p) for p in V], F)
    inner_side = -s  # the big toe is on the inner side
    toe = lo + long_ * 0.835
    gap_ = 0.0
    e = q[flat & (np.abs(q @ fw - toe) < 0.012)] @ rt
    big = e.min() if (rt * [s, 0, 0]).sum() > 0 else e.max()   # inner edge
    far_ = e.max() if big == e.min() else e.min()
    post = big + (far_ - big) * 0.34
    for end_, bend_ in ((e.min(), 1), (e.max(), 1)):
        path = []
        for t in np.linspace(0, 1, 9):
            along_ = toe - (toe - (lo + long_ * 0.42)) * t
            e2 = q[flat & (np.abs(q @ fw - along_) < 0.016)] @ rt
            edge_ = e2.min() if end_ == e.min() else e2.max()
            across_ = post + (edge_ - post) * t ** 0.9
            hit = skin_tree.ray_cast(Vector(base + fw * along_ + rt * across_ + [0, 0, 0.12]), Vector((0, 0, -1)))
            top_ = np.array(hit[0]) if hit[0] is not None else base + fw * along_ + rt * across_ + [0, 0, 0.012]
            if t == 1:
                top_ = base + fw * along_ + rt * edge_ * 1.0 + [0, 0, 0.001]
            path.append((top_, np.array(hit[1]) if hit[0] is not None else np.array([0, 0, 1.0])))
        path[0] = (base + fw * (toe + 0.002) + rt * post + [0, 0, 0.004], path[1][1])
        rows, ws = [], []
        for k, (p, n) in enumerate(path):
            d_ = path[min(k + 1, 8)][0] - path[max(k - 1, 0)][0]; d_ /= np.linalg.norm(d_)
            n = n - d_ * n.dot(d_); n /= np.linalg.norm(n)
            w_ = np.cross(d_, n)
            half = 0.0028 + 0.0042 * min(1.0, k / 4)
            lift_ = 0.0010 if k else 0.0
            rows.append([p + w_ * half * a_ + n * (h_ + lift_) for a_, h_ in ((-1, 0.0), (-0.75, 0.0036), (0.75, 0.0036), (1, 0.0), (0, -0.0015))])
            k_ = float(step(0.0, 0.045, (p - bone(f"ball_{side}") * [1, 1, 0]) @ fw + 0.02))
            near_v = int(np.argmin(np.linalg.norm(V - p, axis=1)))
            ws += [dict(BW[used[near_v]]) if 0 < k < 8 else {f"foot_{side}": 1 - k_, f"ball_{side}": k_}] * 5
        G = np.array(rows)
        n_ = np.cross(G[5, 1] - G[4, 1], G[4, 2] - G[4, 1])
        sandals.grid(G, [[box(0.05 + 0.1 * k, 0.70 + 0.04 * j, SANDAL) for j in range(6)] for k in range(9)], closed=True, weights=ws, flip=bool(n_ @ path[4][1] < 0))
o_ = feet.finish()
o_.data.uv_layers.new(name="old").data.foreach_set("uv", np.array(old_loops).ravel())

# --- Watch on the left wrist: a band and a round case ---
s0, s1 = bone("lowerarm_l"), bone("hand_l")
axis = (s1 - s0) / np.linalg.norm(s1 - s0)
C_ = s0 + (s1 - s0) * 0.93
arm_ids = [int(i) for i in BODY if abs((CO[i] - C_) @ axis) < 0.022 and np.linalg.norm(CO[i] - C_) < 0.07]
rel = CO[arm_ids] - C_
C_ = C_ + (rel - np.outer(rel @ axis, axis)).mean(0)
back_ = np.array([0.55, 0.25, 0.80]); back_ -= axis * back_.dot(axis); back_ /= np.linalg.norm(back_)  # back of the wrist
side_ = np.cross(axis, back_)
rel = CO[arm_ids] - C_
an_, rad_ = np.arctan2(rel @ side_, rel @ back_), np.linalg.norm(rel - np.outer(rel @ axis, axis), axis=1)
rows = []
for h_, o_r in ((-0.0085, 0.0006), (-0.0080, 0.0026), (0.0080, 0.0026), (0.0085, 0.0006)):
    ring = []
    for q_ in np.linspace(0, TAU, 25)[:-1]:
        d_ = np.abs((an_ - q_ + math.pi) % TAU - math.pi)
        r_ = rad_[np.argsort(d_)[:4]].mean() if d_.min() > 0.3 else rad_[d_ < 0.45].max()
        ring.append(C_ + axis * h_ + (back_ * math.cos(q_) + side_ * math.sin(q_)) * (r_ + o_r))
    rows.append(ring)
G = np.array(rows)
for k in range(4):
    c_ = G[k].mean(0); rr = np.linalg.norm(G[k] - c_, axis=1); rs = (np.roll(rr, 1) + rr * 2 + np.roll(rr, -1)) / 4
    G[k] = c_ + (G[k] - c_) * (rs / rr)[:, None]
w_ = {"lowerarm_l": 0.75, "hand_l": 0.25}
WATCH = (0.64, 0.62, 0.99, 0.70)
n_ = np.cross(G[2, 0] - G[1, 0], G[1, 1] - G[1, 0])
sandals.grid(G, [[box(j / 24, 0.1 + 0.25 * i / 3, WATCH) for j in range(25)] for i in range(4)], closed=True, weights=[w_] * 96, flip=bool(n_ @ back_ > 0))
top_ = G[1:3, 0].mean(0)
rows, uvs = [], []
for r_, h_, v_ in ((0.0135, -0.002, 0.98), (0.0142, 0.0040, 0.94), (0.0128, 0.0062, 0.86), (0.0118, 0.0052, 0.80), (0.0001, 0.0054, 0.0)):
    rows.append([top_ + back_ * h_ + (axis * math.cos(q_) + side_ * math.sin(q_)) * r_ for q_ in np.linspace(0, TAU, 19)[:-1]])
    uvs.append([(0.80 + 0.075 * v_ * math.cos(q_), 0.755 + 0.045 * v_ * math.sin(q_)) for q_ in np.linspace(0, TAU, 19)])
G2 = np.array(rows)
n_ = np.cross(G2[4, 0] - G2[3, 0], G2[3, 1] - G2[3, 0])
sandals.grid(G2, uvs, closed=True, weights=[w_] * 90, flip=bool(n_ @ back_ > 0))
# --- Small gold studs and a thin chain, as she wears them ---
from mathutils.bvhtree import BVHTree
head_ = bpy.data.objects["head"]
HV = points(head_.data)
skin_ = BVHTree.FromPolygons([Vector(p) for p in HV], [list(p.vertices) for p in head_.data.polygons])
hg_ = {g.index: g.name for g in head_.vertex_groups}
GOLD = (0.90, 0.90, 0.985, 0.985)
for s in (1, -1):
    spot_, n_, _f, _d = skin_.ray_cast(Vector((s * 0.13, -0.0665, 1.5415)), Vector((-s, 0, 0)))
    spot_, out_ = np.array(spot_), np.array([s * 0.93, -0.36, 0.0])
    up_ = np.array([0, 0, 1.0]); ac_ = np.cross(up_, out_)
    G3 = np.array([[spot_ + out_ * (0.0006 + 0.0036 * math.cos(q_)) + (up_ * math.sin(k_) + ac_ * math.cos(k_)) * 0.0037 * math.sin(q_) for k_ in np.linspace(0, TAU, 9)[:-1]] for q_ in (0.02, 0.55, 1.1, 1.7)])
    n_ = np.cross(G3[2, 0] - G3[1, 0], G3[1, 1] - G3[1, 0])
    sandals.grid(G3, [[box(j / 8, 0.1 + 0.25 * i, GOLD) for j in range(9)] for i in range(4)], closed=True, weights=[{"head": 1.0}] * 32, flip=bool(n_ @ (G3[1, 0] - spot_) > 0))
    print("STUD", spot_.round(4))
ring, hw_ = [], []
for a_ in np.linspace(0, TAU, 45)[:-1]:
    way_ = np.array([math.sin(a_), -math.cos(a_), 0.0])
    z_ = 1.424 - 0.024 * math.cos(a_)
    from_ = np.array([0, -0.028, z_])
    hit = skin_.ray_cast(Vector(from_ + way_ * 0.16), Vector(-way_))
    ring.append(np.linalg.norm(np.array(hit[0]) - from_) if hit[0] is not None else np.nan)
ring = np.array(ring); ring = np.where(np.isnan(ring), np.nanmedian(ring), ring)
soft_r = np.maximum(ring, (np.roll(ring, 1) + ring + np.roll(ring, -1)) / 3)
mids = np.array([[math.sin(a_) * r_, -0.028 - math.cos(a_) * r_, 1.424 - 0.024 * math.cos(a_)] for a_, r_ in zip(np.linspace(0, TAU, 45)[:-1], soft_r)])
G4 = []
for k, p in enumerate(mids):
    d_ = mids[(k + 1) % 44] - mids[k - 1]; d_ /= np.linalg.norm(d_)
    n_ = (p - [0, -0.028, p[2]]); n_ -= d_ * n_.dot(d_); n_ /= np.linalg.norm(n_)
    w_ = np.cross(d_, n_)
    G4.append([p + n_ * (0.0006 + 0.0012 * math.cos(q_)) + w_ * 0.0012 * math.sin(q_) for q_ in (0, TAU / 3, TAU * 2 / 3)])
    v_ = head_.data.vertices[int(np.argmin(np.linalg.norm(HV - p, axis=1)))]
    hw_ += [{hg_[g.group]: g.weight for g in v_.groups if g.weight > 0.002}] * 3
G4 = np.array(G4); G4 = np.concatenate([G4, G4[:1]]); hw_ += hw_[:3]
n_ = np.cross(G4[1, 0] - G4[0, 0], G4[0, 1] - G4[0, 0])
sandals.grid(G4, [[box((k % 2), j / 3, GOLD) for j in range(4)] for k in range(45)], closed=True, weights=hw_, flip=bool(n_ @ (mids[0] - [0, -0.028, 0]) * 1 < 0))
print("CHAIN", ring.min().round(4), ring.max().round(4))
sandals.finish()
