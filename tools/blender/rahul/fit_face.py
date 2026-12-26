"""Measures the face: finds one 3D set of landmarks that explains all reference pictures at once.

venv python: fit_face.py <lift.json> <ref_lm.json> <out.json>. Only positions of eyes, nose, mouth... are
used, no picture ends up on the model.
"""
import json
import sys
import numpy as np
from scipy.optimize import least_squares
from scipy.sparse import coo_matrix, vstack, identity, csr_matrix
from scipy.sparse.linalg import spsolve
from scipy.spatial.transform import Rotation

lift, ref = json.load(open(sys.argv[1])), json.load(open(sys.argv[2]))
n = 468
X0 = np.zeros((n, 3)); have = np.zeros(n, bool)
for k, v in lift.items():
    X0[int(k)] = v[1]; have[int(k)] = True
# How much each picture counts: neutral faces most; the mouth of smiling ones not at all.
# Left out: pictures where the detector takes another person.
use = {"r01": 1.2, "r02": .4, "r03": 1.2, "r04": .4, "r05": .7, "r06": .8, "r11": .5}
use.update({k: v for k, v in {"r16": .6, "r17": 1.1}.items() if k + ".jpg" in ref})
smile = {"r05", "r16"}
oval = [10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109]
low = oval[9:28]  # hidden by the beard
centre = X0[have].mean(0)
mouth = [k for k in range(n) if have[k] and X0[k, 2] < X0[2, 2] - 0.004]
Y0 = X0 - centre
# neighbours for smoothness
D = np.linalg.norm(Y0[:, None] - Y0[None], axis=2); D[~have] = 9; D[:, ~have] = 9
nb = np.argsort(D, 1)[:, 1:9]
rows, cols, vals = [], [], []
for i in np.where(have)[0]:
    w = 1 / (D[i, nb[i]] + 0.003); w /= w.sum()
    rows += [i] * 9; cols += [i] + list(nb[i]); vals += [1] + list(-w)
L = csr_matrix((vals, (rows, cols)), shape=(n, n))
# mirror pairs
flip = Y0 * [-1, 1, 1]
twin = np.array([np.argmin(np.linalg.norm(Y0 - flip[i], axis=1) + (~have) * 9) for i in range(n)])
views = []
for name, w in use.items():
    r = ref[name + ".jpg"]; p = np.array(r["p"])[:n, :2]
    size = np.ptp(p[:, 1]); p = (p - p.mean(0)) / size
    W = np.where(have, w, 0.0); W[low] *= 0.03
    if name in smile: W[mouth] *= 0.05
    views.append((name, p, W))
F = 14.0  # distance in face heights: portraits are taken from about 2.5 m
S = 1 / np.ptp(Y0[have][:, 2])
def project(cam, Y):
    q = Rotation.from_rotvec(cam[:3]).apply(Y) * S * np.exp(cam[5])
    depth = 1 + q[:, 1] / F
    return np.c_[q[:, 0] / depth + cam[3], -q[:, 2] / depth + cam[4]]
Y = Y0.copy(); cams = {v[0]: None for v in views}
for turn in range(40):
    for name, p, W in views:
        x0 = cams[name]
        starts = [x0] if x0 is not None else [np.array([0, 0, a, 0, 0, 0.]) for a in (0, .6, -.6)]
        f = lambda c: ((project(c, Y) - p) * W[:, None] ** .5)[have].ravel()
        best = min((least_squares(f, s, loss="soft_l1", f_scale=.02) for s in starts), key=lambda r: r.cost)
        cams[name] = best.x
    # linear step for the shape
    A, b = [], []
    for name, p, W in views:
        c = cams[name]; R = Rotation.from_rotvec(c[:3]).as_matrix() * S * np.exp(c[5])
        q = Y @ R.T; depth = 1 + q[:, 1] / F
        err = np.linalg.norm(project(c, Y) - p, axis=1)
        w = np.sqrt(W / (1 + (err / .02) ** 2))
        for axis, row, sign in ((0, R[0], 1), (1, R[2], -1)):
            goal = (p[:, axis] - c[3 + axis]) * depth * sign
            i = np.arange(n)
            A.append(coo_matrix(((w[:, None] * row).ravel(), (np.repeat(i, 3), (i[:, None] * 3 + np.arange(3)).ravel())), shape=(n, 3 * n)))
            b.append(w * goal)
    from scipy.sparse import kron, eye
    smooth, stay, sym = 1.3, 0.16, 0.7
    A.append(kron(L, eye(3)) * smooth * S); b.append(np.zeros(3 * n) + (kron(L, eye(3)) @ Y0.ravel()) * smooth * S)
    A.append(eye(3 * n) * stay * S); b.append(Y0.ravel() * stay * S)
    i = np.where(have)[0]; M = []
    m = np.array([-1, 1, 1])
    for ax in range(3):
        r_ = np.arange(len(i))
        A.append(coo_matrix((np.r_[np.ones(len(i)), -np.ones(len(i)) * m[ax]] * sym * S, (np.r_[r_, r_], np.r_[i * 3 + ax, twin[i] * 3 + ax])), shape=(len(i), 3 * n)))
        b.append(((Y0[i, ax] - m[ax] * Y0[twin[i], ax])) * sym * S)
    A = vstack(A).tocsr(); b = np.concatenate(b)
    new = spsolve((A.T @ A).tocsc(), A.T @ b).reshape(n, 3)
    # keep size and place: gauge
    a0, a1 = Y0[have], new[have]
    s = np.sqrt(((a0 - a0.mean(0)) ** 2).sum() / ((a1 - a1.mean(0)) ** 2).sum()); new = new * s
    R, _ = Rotation.align_vectors(a0 - a0.mean(0), new[have] - new[have].mean(0)); new = R.apply(new - new[have].mean(0)) + a0.mean(0)
    step = np.abs(new - Y)[have].max(); Y = new
    if turn % 8 == 0 or turn == 39:
        print(turn, "step mm %.2f" % (step * 1000), {v[0]: round(float(np.median(np.linalg.norm(project(cams[v[0]], Y) - v[1], axis=1)[have]) * 100), 2) for v in views})
for v in views: print(v[0], np.round(np.degrees(cams[v[0]][:3])), np.round(cams[v[0]][5], 2))
d = (Y - Y0) * 1000
for title, k in dict(nosetip=1, bridge=168, chin=152, forehead=10, lipup=0, liplow=17, mouthL=291, mouthR=61, eyeinL=362, eyeoutL=263, eyeinR=133, browL=334, cheekL=280, alaL=358, nosebase=2).items():
    print(title, np.round(Y0[k] * 1000), "->", np.round(d[k], 1))
json.dump({"X0": X0.tolist(), "X": (Y + centre).tolist(), "have": have.tolist()}, open(sys.argv[3], "w"))
