# Run inside cloth.py: bare feet of the body and black leather sandals.
bm_ = body.data
uv_all = np.array([d.uv[:] for d in bm_.uv_layers[0].data])
body_set = set(BODY.tolist())
feet, sandals = Piece("feet"), Piece("sandals")
SANDAL = (0.64, 0.53, 0.99, 0.61)
FOOT_BOX = {"l": (0.01, 0.63, 0.49, 0.99), "r": (0.51, 0.63, 0.99, 0.99)}
old_loops = []
for side, s in (("l", 1), ("r", -1)):
    polys = [p for p in bm_.polygons if all(i in body_set for i in p.vertices) and max(CO[i][2] for i in p.vertices) < 0.135 and CO[p.vertices[0]][0] * s > 0.03]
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
    # --- Sandal ---
    fw = (bone(f"ball_{side}") - bone(f"foot_{side}")) * [1, 1, 0]; fw /= np.linalg.norm(fw)
    rt = np.array([-fw[1], fw[0], 0])
    base = bone(f"foot_{side}") * [1, 1, 0]
    q = V - base
    flat = V[:, 2] < 0.035
    lo, hi = (q[flat] @ fw).min() - 0.006, (q[flat] @ fw).max() + 0.007
    long_ = hi - lo
    st = 18
    rows, uvs = [], []
    for i in range(st + 1):
        u = 0.5 - 0.5 * math.cos(math.pi * i / st)
        x0 = lo + long_ * u
        near = flat & (np.abs(q @ fw - np.clip(x0, lo + 0.018, hi - 0.018)) < 0.018)
        e = q[near] @ rt
        mid_, half = (e.max() + e.min()) / 2, (e.max() - e.min()) / 2 + 0.004
        half *= max(0.05, math.sqrt(max(0.0, 1 - (max(0, 0.11 - u) / 0.11) ** 2.4)) * math.sqrt(max(0.0, 1 - (max(0, u - 0.86) / 0.14) ** 2.4)))
        sec = [(-1, 0.0), (-1, -0.004), (-0.97, -0.012), (0, -0.012), (0.97, -0.012), (1, -0.004), (1, 0.0), (0.93, 0.0022), (0, 0.0012), (-0.93, 0.0022)]
        rows.append([base + fw * x0 + rt * (mid_ + k * half) + [0, 0, z] for k, z in sec])
        uvs.append([box(u, v, SANDAL) for v in (0.30, 0.22, 0.12, 0.06, 0.12, 0.22, 0.30, 0.40, 0.48, 0.40, 0.30)])
    P_ = np.array(rows)
    ws = []
    for p in P_.reshape(-1, 3):
        k = float(step(0.0, 0.045, (p - bone(f"ball_{side}") * [1, 1, 0]) @ fw + 0.02))
        ws.append({f"foot_{side}": 1 - k, f"ball_{side}": k})
    n_ = np.cross(P_[9, 1] - P_[8, 1], P_[8, 2] - P_[8, 1])
    sandals.grid(P_, uvs, closed=True, weights=ws, flip=bool(n_ @ (P_[8, 1] - P_[8].mean(0)) > 0))
    u_ = (q @ fw - lo) / long_
    slant = (q @ rt) * s
    for field in (0.0145 - np.abs((u_ - 0.655 - 0.25 * slant) * long_), 0.0135 - np.abs((u_ - 0.455 + 0.35 * slant) * long_),
                  np.minimum(0.0075 - np.abs(V[:, 2] - 0.058 - 0.10 * (u_ - 0.1) * 0.25), (0.44 - u_) * long_)):
        field = np.minimum(field, np.minimum(V[:, 2] - 0.004, 0.080 - V[:, 2]))
        sv, sf, se, _e = clipped(V, F, field)
        if not sf:
            print("NO STRAP"); continue
        sn = normals_of(sv, sf)
        top_ = sv + sn * 0.0042
        wt = [body_weights_foot for body_weights_foot in ({b_: a_ for b_, a_ in BW[used[int(np.argmin(np.linalg.norm(V - p, axis=1)))]].items()} for p in sv)]
        al = (sv - base) @ rt
        sandals.add(top_, sf, [[box(0.1 + 6 * (al[i] - al.min()), 0.60 + 0.35 * np.clip((field.max() and 0.5), 0, 1), SANDAL) for i in f] for f in sf], wt)
        rim(sandals, top_, sn, se, 0.0044, box(0.5, 0.56, SANDAL), wt)
o_ = feet.finish()
o_.data.uv_layers.new(name="old").data.foreach_set("uv", np.array(old_loops).ravel())
sandals.finish()
