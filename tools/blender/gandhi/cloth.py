"""Step 6: picture of the khadi. python cloth.py [size]   Reads build/cloth.npz, writes build/tex/cloth_*.png."""
import os
import sys

import numpy as np
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brushes import smooth  # noqa: E402
from texels import Atlas, noise, rgb, to8  # noqa: E402

WORK = os.environ.get("GANDHI_WORK", os.path.abspath(__file__ + "/../../../../art_source/work/gandhi").replace("\\", "/"))
size = int(sys.argv[1]) if len(sys.argv) > 1 else 2048
d = np.load(WORK + "/build/cloth.npz")
a = Atlas(size, d["v"] * 100, d["n"], d["tri"], d["uv"])
t, w = a.tri[a.mask], a.bary[a.mask]
m = np.einsum("ij,ijk->ik", w, d["metric"][t]) * 100  # cm along and across the cloth
kind = d["kind"][t]
ao = np.clip(np.einsum("ij,ij->i", w, d["ao"][d["tri"]][t]), 0, 1)
P = a.P
flat = lambda x, y, k=0: np.stack([x, y, np.full(len(x), k * 7.3)], 1)  # noqa: E731

# Hand-spun thread: uneven, thick and thin, in both directions.
warp = noise(flat(m[:, 0] / 0.11, m[:, 1] / 3.5, 1), 1.0, 1, 2)
weft = noise(flat(m[:, 0] / 3.5, m[:, 1] / 0.11, 2), 1.0, 2, 2)
slub = np.clip(noise(flat(m[:, 0] / 6, m[:, 1] / 0.16, 3), 1.0, 3, 1) - 0.62, 0, 1) + np.clip(noise(flat(m[:, 0] / 0.16, m[:, 1] / 6, 4), 1.0, 4, 1) - 0.62, 0, 1)
height = 0.010 * (warp + weft) + 0.030 * slub
# Fine creases: long along the fall of the cloth, a few across from being folded and sat on.
down = np.isin(kind, (0, 1, 4, 5))
u, v = np.where(down, m[:, 0], m[:, 1]), np.where(down, m[:, 1], m[:, 0])
bend = noise(P, 12, 5, 2)
for step, long, tall, seed in ((2.6, 22, 0.15, 6), (1.2, 12, 0.055, 7)):
    n = noise(flat(u / step + bend * 0.8, v / long, seed), 1.0, seed, 2)
    height += tall * (1 - np.abs(n) * 2.2)
crinkle = noise(P + 0.6 * noise(P, 3, 8, 2)[:, None], 3.2, 9, 3)
height += 0.055 * (1 - np.abs(crinkle) * 2) * smooth(-0.1, 0.5, noise(P, 11, 10, 1))
# The dhoti: many small creases beside the big folds, rays from the tucks in front and behind.
on = kind == 0
q = P[on] / 100
turn = np.clip((np.arctan2(q[:, 1] + 0.045, np.abs(q[:, 0])) + np.pi / 2) / np.pi, 0, 1)
along = 0.60 * np.minimum(turn, 1 - turn)
ray = np.arctan2(along + 0.012, 1.025 - q[:, 2])
far = np.hypot(along, 0.99 - q[:, 2])
wild = noise(P[on], 9, 61, 2)
for many, tall, seed in ((52, 0.16, 62), (95, 0.07, 63)):
    k = ray * many + wild * 2.2 + (turn > 0.5) * 2.0
    crease = 1 - np.abs(np.sin(k / 2)) ** 0.7
    height[on] -= tall * crease * smooth(0.02, 0.10, far) * smooth(-0.5, 0.4, noise(np.c_[ray * 60, far * 14, turn * 3], 1.0, seed, 2))
# Pressed fold lines of a cloth that lay in a chest.
for at in np.arange(9, 140, 22.0):
    height -= 0.05 * np.exp(-((m[:, 0] - at) / 0.16) ** 2) * (kind != 2)

tone = np.tile(rgb("b9ae98"), (len(P), 1))
tone *= (1 + 0.035 * (warp + weft) * 0.5 + 0.05 * slub + 0.025 * noise(P, 9, 11, 3))[:, None]
low = smooth(72, 54, P[:, 2]) * smooth(-0.3, 0.6, noise(P, 5, 12, 3))
tone *= 1 - low[:, None] * np.array([0.09, 0.13, 0.20])
# Darker threads near the edges: the only ornament.
edge = np.minimum(m[:, 1], np.where(kind == 3, 36, 50) - m[:, 1])
line = np.exp(-((edge - 1.6) / 0.10) ** 2) + np.exp(-((edge - 2.1) / 0.10) ** 2)
tone *= 1 - (line * 0.16 * np.isin(kind, (0, 3)))[:, None]
shade = 0.70 + 0.30 * smooth(0.0, 0.85, ao)
tone *= np.stack([shade, shade ** 1.08, shade ** 1.20], 1)
img = a.full(height)
hollow = (img - ndimage.gaussian_filter(img, size / 300))[a.mask]
tone *= np.clip(1 + hollow * 1.1, 0.86, 1.06)[:, None]
to8(a.full(tone)).save(WORK + "/build/tex/cloth_albedo.png")
a.normal_map(height).save(WORK + "/build/tex/cloth_normal.png")
# The rim light of the engine covers everything that is very rough; at 0.76 it stays at the edge.
rough = np.clip(0.76 + 0.04 * warp - 0.05 * slub, 0.66, 0.86)
to8(np.stack([a.full(0.55 + 0.45 * ao), a.full(rough), np.zeros((size, size))], -1)).save(WORK + "/build/tex/cloth_orm.png")
