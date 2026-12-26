# Run inside cloth.py: the muffler. A hood over the head, two rolls round the neck, two short ends in front.
from mathutils.bvhtree import BVHTree

head_obj = bpy.data.objects["head"]
hv = points(head_obj.data)
head_tree = BVHTree.FromPolygons([Vector(p) for p in hv], [list(f.vertices) for f in head_obj.data.polygons])
HC = np.array([0, -0.045, 1.600])
POLE = np.array([0, 0.96, 0.28]); POLE /= np.linalg.norm(POLE)
unit = lambda v: v / (np.linalg.norm(v) + 1e-12)
muffler = Piece("muffler")

# --- Hood: rings from the edge round the face to the back of the head ---
EDGE = [(0, -0.128, 1.672), (0.030, -0.120, 1.668), (0.055, -0.100, 1.652), (0.070, -0.080, 1.625), (0.077, -0.070, 1.590), (0.078, -0.066, 1.555),
        (0.072, -0.066, 1.520), (0.060, -0.073, 1.490), (0.036, -0.092, 1.468), (0, -0.104, 1.458)]
way_ = np.array([unit(np.array(p) - HC) for p in EDGE])
key = np.linspace(0, math.pi, len(EDGE))
AR, RG = 60, 20
phi = np.linspace(0, TAU, AR, endpoint=False)
start_ = []
for q in phi:
    m = q if q <= math.pi else TAU - q
    w = unit(np.array([np.interp(m, key, way_[:, c]) for c in range(3)]))
    start_.append(w * [1 if q <= math.pi else -1, 1, 1])
start_ = np.array(start_)
for _ in range(3):
    start_ = np.roll(start_, 1, 0) * 0.25 + start_ * 0.5 + np.roll(start_, -1, 0) * 0.25
start_ /= np.linalg.norm(start_, axis=1, keepdims=True)


def slerp(a, b, t):
    g = math.acos(float(np.clip(a @ b, -1, 1)))
    return (a * math.sin((1 - t) * g) + b * math.sin(t * g)) / math.sin(g)


def skin_far(d):
    """How far the head reaches from its middle in this direction."""
    hit = head_tree.ray_cast(Vector(HC + d * 0.4), Vector(-d), 0.399)[0]
    far = np.linalg.norm(np.array(hit) - HC) if hit else 0.130
    return min(far, 0.132)


ts = np.linspace(0, 1, RG + 1)[:-1]
dirs = np.array([[slerp(a, POLE, t) for a in start_] for t in ts])
far = np.array([[skin_far(d) for d in row] for row in dirs])
soft_far = far.copy()
for _ in range(5):  # the cloth spans the hollows round the ears
    up_ = np.vstack([soft_far[:1], soft_far[:-1]]); dn_ = np.vstack([soft_far[1:], soft_far[-1:].mean(1, keepdims=True).repeat(AR, 1)])
    mean_ = (np.roll(soft_far, 1, 1) + np.roll(soft_far, -1, 1) + up_ + dn_) / 4
    soft_far = np.maximum(soft_far * 0.4 + mean_ * 0.6, far - 0.001)
T_, F_ = np.meshgrid(ts, phi, indexing="ij")
side_ = np.sin(F_)
fold = 0.0036 * np.sin(T_ * 30 + 1.6 * np.sin(F_ * 2 + 0.6) + 0.8 * np.cos(F_)) + 0.0022 * np.sin(T_ * 52 + 3 * np.sin(F_ + 1.0))
fold *= step(0.0, 0.12, T_) * step(1.0, 0.75, T_)
# the second layer of the wrap: its edge runs slanting over the head
line_ = 0.30 + 0.13 * np.sin(F_ + 0.7) + 0.03 * np.sin(3 * F_)
second = step(line_ - 0.018, line_ + 0.018, T_) * 0.0050
hem_ = np.exp(-(T_ / 0.055) ** 2) * 0.0035
rad = np.maximum(soft_far + 0.0085 + fold + second + hem_, far + 0.0050)
P_ = HC + dirs * rad[..., None]
edge_far = np.array([skin_far(d) for d in start_])
inner1 = HC + start_ * (edge_far + 0.0025)[:, None]
d2 = np.array([slerp(a, POLE, 0.045) for a in start_]); inner2 = HC + d2 * (np.array([skin_far(d) for d in d2]) - 0.0010)[:, None]
G = np.vstack([inner2[None], inner1[None], P_])
vs = np.r_[0.0, 0.015, 0.03 + 0.97 * ts]
UV_ = [[box(j / AR, v, HOOD) for j in range(AR + 1)] for v in vs]


def head_weights(p):
    k = 0.75 * float(step(1.500, 1.450, p[2]))
    return {"head": 1 - k, "neck_01": k}


muffler.grid(G, UV_, closed=True, weights=[head_weights(p) for p in G.reshape(-1, 3)], flip=False)
s_ = len(muffler.v)
last = s_ - AR
muffler.v.append(HC + POLE * (skin_far(POLE) + 0.0135)); muffler.w.append({"head": 1.0})
for j in range(AR):
    muffler.f.append([last + j, last + (j + 1) % AR, s_]); muffler.uv.append([box(j / AR, 0.985, HOOD), box((j + 1) / AR, 0.985, HOOD), box((j + 0.5) / AR, 1.0, HOOD)])

# --- Two rolls round the neck ---
shirt_tree = BVHTree.FromPolygons([Vector(p) for p in shirt.v], shirt.f)


def roll(front, side, back, wide, high, thick, turns, uvrow, seed, weight):
    """A closed roll; front, side and back: (y or None, z) of its middle."""
    A, S = 60, 14
    P_, C_ = np.zeros((A, S, 3)), []
    for i in range(A):
        q = TAU * i / A
        c, s = math.cos(q), math.sin(q)
        y = front[0] * c if c > 0 else -back[0] * c
        z = (front[1] * c * c + side * s * s) if c > 0 else (back[1] * c * c + side * s * s)
        m = np.array([wide * s, NY + y if False else (y + NY * s * s), z])
        down = shirt_tree.ray_cast(Vector((m[0], m[1], 1.60)), Vector((0, 0, -1)))[0]
        if down and down.z > 1.38:
            m[2] = max(m[2], down.z + high * 0.55)
        C_.append(m)
    C_ = np.array(C_)
    for _ in range(4):
        C_ = np.roll(C_, 1, 0) * 0.25 + C_ * 0.5 + np.roll(C_, -1, 0) * 0.25
    for i in range(A):
        along = unit(C_[(i + 1) % A] - C_[i - 1])
        out_ = unit(np.cross(along, [0, 0, 1.0])); q = TAU * i / A
        if out_ @ (C_[i] - [0, NY, C_[i][2]]) < 0:
            out_ = -out_
        up_ = unit(np.array([0, 0, 1.0]) + out_ * -0.25)
        for j in range(S):
            b = TAU * j / S
            fat = 1 + 0.13 * math.sin(3 * b + turns * q + seed) + 0.09 * math.sin(2 * b - 2 * q + seed * 2) + 0.05 * math.sin(5 * q + seed)
            P_[i, j] = C_[i] + (out_ * math.cos(b) * thick + up_ * math.sin(b) * high) * fat
    start = len(muffler.v)
    muffler.v += [p for p in P_.reshape(-1, 3)]
    muffler.w += [weight(p) for p in P_.reshape(-1, 3)]
    centre = C_.mean(0)
    for i in range(A):
        for j in range(S):
            ids_ = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            f = [start + (a_ % A) * S + b_ % S for a_, b_ in ids_]
            u = [box(a_ / A, uvrow + 0.5 * b_ / S, COIL) for a_, b_ in ids_]
            muffler.f.append(f); muffler.uv.append(u)
    f = muffler.f[start and -1]
    v0, v1, v2 = (muffler.v[k] for k in f[:3])
    i0 = (f[0] - start) // S
    if np.cross(v1 - v0, v2 - v0) @ (v0 - C_[i0]) < 0:
        for k in range(len(muffler.f) - A * S, len(muffler.f)):
            muffler.f[k] = muffler.f[k][::-1]; muffler.uv[k] = muffler.uv[k][::-1]
    return C_


ROLL_A = roll((-0.098, 1.440), 1.476, (0.052, 1.502), 0.079, 0.0270, 0.0170, 2, 0.0, 0.4, lambda p: {"head": 0.30, "neck_01": 0.45, "spine_03": 0.25})
ROLL_B = roll((-0.112, 1.404), 1.440, (0.066, 1.470), 0.096, 0.0270, 0.0190, -3, 0.5, 2.1, lambda p: {"neck_01": 0.22, "spine_03": 0.78})


# --- The two ends, lying on the shirt ---
def end(top, foot, wide, uvbox, over_roll, seed):
    ROWS, COLS = 16, 9
    back_, front_ = np.zeros((ROWS, COLS, 3)), np.zeros((ROWS, COLS, 3))
    ws = []
    for i in range(ROWS):
        t = i / (ROWS - 1)
        for j in range(COLS):
            u = j / (COLS - 1) - 0.5
            spread_ = 0.62 + 0.38 * step(0.0, 0.45, t)
            x = top[0] + (foot[0] - top[0]) * t + u * wide * spread_ + 0.004 * math.sin(t * 5 + seed)
            z = top[1] + (foot[1] - top[1]) * t + 0.004 * u
            hit = on_shirt(x, min(z, 1.375))
            y = hit[0][1] if hit else -0.105
            y = y + max(0.0, z - 1.375) * 0.45
            n = hit[1] if hit else np.array([0, -1.0, 0])
            gather = 1.0 - 0.45 * t
            away = (0.0105 if over_roll else 0.0055) + 0.0042 * gather * math.sin(u * 15 + 1.5 * math.sin(t * 3 + seed) + seed) + 0.0015 * math.sin(t * 9 + u * 4)
            p = np.array([x, y, z]) + n * away
            if over_roll:  # comes out from between the rolls and falls over the lower one
                near = ROLL_B[np.argmin(np.linalg.norm(ROLL_B[:, [0]] - x, axis=1) + (ROLL_B[:, 1] > -0.05) * 9)]
                dz = (z - near[2]) / 0.036
                if abs(dz) < 1:
                    p[1] = min(p[1], near[1] - (0.0215 * math.sqrt(1 - dz * dz) + 0.0105 + 0.003 * math.sin(u * 15 + seed)))
            else:
                p[1] = min(p[1], -0.112 - 0.004) if z > 1.40 else p[1]
            front_[i, j] = p
            back_[i, j] = p - n * 0.0050
    for _ in range(5):  # a calm fall
        front_[1:-1, :, 1] = front_[1:-1, :, 1] * 0.5 + (front_[:-2, :, 1] + front_[2:, :, 1]) * 0.25
        back_[1:-1, :, 1] = back_[1:-1, :, 1] * 0.5 + (back_[:-2, :, 1] + back_[2:, :, 1]) * 0.25

    def w(p):
        k = float(step(1.36, 1.42, p[2])) * 0.8
        out_ = {b: a_ * (1 - k) for b, a_ in body_weights(p).items() if not b.startswith(ARM + ("clavicle",))}
        s = sum(out_.values()) or 1
        out_ = {b: a_ * (1 - k) / s for b, a_ in out_.items()}
        for b, a_ in (("neck_01", 0.22), ("spine_03", 0.78)):
            out_[b] = out_.get(b, 0) + a_ * k
        return out_
    # front, turned round the side edges
    full = np.concatenate([back_[:, :1], front_, back_[:, -1:]], 1)
    full[:, 0] += [0.0015, 0, 0]; full[:, -1] -= [0.0015, 0, 0]
    UV_ = [[box(1 - i / (ROWS - 1), np.clip((j - 1) / (COLS - 1), 0, 1) * 0.94 + 0.03, uvbox) for j in range(COLS + 2)] for i in range(ROWS)]
    ww = [w(p) for p in full.reshape(-1, 3)]
    muffler.grid(full, UV_, weights=ww, flip=True)
    low = np.array([full[-1], np.concatenate([back_[-1, :1], back_[-1], back_[-1, -1:]])])
    muffler.grid(low, [UV_[-1]] * 2, weights=[w(p) for p in low.reshape(-1, 3)], flip=True)
    # fringe: thin twisted cords
    CORDS = 11
    for k in range(CORDS):
        s = (k + 0.5) / CORDS * (COLS - 1); j = min(int(s), COLS - 2); f_ = s - j
        a_ = (front_[-1, j] * (1 - f_) + front_[-1, j + 1] * f_) * 0.5 + (back_[-1, j] * (1 - f_) + back_[-1, j + 1] * f_) * 0.5
        long_ = rng.uniform(0.024, 0.032); lean = rng.normal(0, 0.004)
        rows = []
        for tt, rr in ((-0.08, 0.0022), (0.25, 0.0026), (0.7, 0.0022), (1.0, 0.0010)):
            z_ = a_[2] - long_ * tt
            hit = on_shirt(a_[0] + lean * tt, z_)
            m = np.array([a_[0] + lean * tt, min(a_[1] + 0.001, (hit[0][1] if hit else a_[1]) - 0.0035), z_])
            rows.append([m + np.array([math.cos(b), math.sin(b), 0]) * rr for b in np.linspace(0, TAU, 4, endpoint=False)])
        rows = np.array(rows)
        muffler.grid(rows, [[box(0.02, 0.1 + 0.8 * s / COLS, uvbox)] * 5] * 4, closed=True, weights=[w(a_)] * 16, flip=True)


end((0.026, 1.415), (0.018, 1.292), 0.072, END_2, False, 1.3)
end((-0.034, 1.436), (-0.062, 1.205), 0.088, END_1, True, 0.2)
for k, f in enumerate(muffler.f):  # hood: outside must look outwards
    pass
muffler.finish()

# --- What lies deep below the muffler goes: scalp, ears, the back of the neck ---
def azimuth(d):
    e1 = unit(np.array([1.0, 0, 0])); e2 = np.cross(POLE, e1)
    return np.arctan2(d @ e2, d @ e1)


edge_az = azimuth(start_); edge_ang = np.arccos(np.clip(start_ @ POLE, -1, 1))
order = np.argsort(edge_az)
dv = hv - HC; dv /= np.linalg.norm(dv, axis=1, keepdims=True)
limit = np.interp(azimuth(dv), np.r_[edge_az[order][-1] - TAU, edge_az[order], edge_az[order][0] + TAU], np.r_[edge_ang[order][-1], edge_ang[order], edge_ang[order][0]])
hidden = (np.arccos(np.clip(dv @ POLE, -1, 1)) < limit - 0.20) & (hv[:, 2] > 1.47)
for o in bpy.data.objects:
    o.select_set(o is head_obj)
bpy.context.view_layer.objects.active = head_obj
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="DESELECT"); bpy.ops.object.mode_set(mode="OBJECT")
for p in head_obj.data.polygons:
    p.select = all(hidden[i] for i in p.vertices)
bpy.context.tool_settings.mesh_select_mode = (False, False, True)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.delete(type="FACE"); bpy.ops.object.mode_set(mode="OBJECT")
print("HEAD left", len(head_obj.data.polygons) * 2)
