"""Picture of the hair cards: eight strips of grey-white strands, roots at the bottom (v = 0). python hair.py"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import uniform_filter

WORK = os.environ.get("GANDHI_WORK", os.path.abspath(__file__ + "/../../../../art_source/work/gandhi").replace("\\", "/"))
W, H, K = 2048, 512, 3
rng = np.random.default_rng(3)


def strip(count, dark, thick):
    w, h = W // 8 * K, H * K
    alpha, tone = Image.new("L", (w, h), 0), Image.new("L", (w, h), 0)
    da, dt = ImageDraw.Draw(alpha), ImageDraw.Draw(tone)
    order = rng.random(count)
    clumps = rng.uniform(0.2, 0.8, 4)
    for k in np.argsort(order):
        x0 = rng.uniform(0.14, 0.86)
        tip = clumps[np.argmin(abs(clumps - x0))] * 0.65 + x0 * 0.35 + rng.normal(0, 0.05)
        long = rng.uniform(0.5, 0.99)
        bend = rng.normal(0, 0.05)
        t = np.linspace(0, 1, 14)
        x = (x0 + (tip - x0) * t ** 1.4 + bend * np.sin(t * np.pi)) * w
        y = h - t * long * h
        g = np.clip(rng.normal(0.40 if rng.random() < dark else 0.97, 0.06), 0.1, 1.0)
        for i in range(13):
            wide = max(1, int(thick * K * (1 - 0.75 * t[i] ** 1.5) * rng.uniform(0.9, 1.1)))
            line = (x[i], y[i], x[i + 1], y[i + 1])
            da.line(line, fill=255, width=wide)
            dt.line(line, fill=int(255 * g * (0.72 + 0.28 * t[i])), width=wide)
    size = (W // 8, H)
    a = np.asarray(alpha.resize(size, Image.BOX), float) / 255
    s = np.asarray(tone.resize(size, Image.BOX), float) / 255 / np.maximum(a, 1e-3)
    return a, s


A, S = [], []
for k in range(8):
    # Five for the moustache, three darker ones for the brows.
    a, s = strip(125, 0.24, 2.1) if k < 5 else strip(24, 0.55, 2.6)
    A.append(a)
    S.append(s)
a, s = np.hstack(A), np.hstack(S)
grey = Image.fromarray((np.clip(s, 0, 1) * 255).astype(np.uint8))
# Colour also beside the hairs, so that no dark rim shows when the picture gets small.
known = a > 0.05
fill = np.where(known, s, 0)
for r in (2, 6, 16, 40):
    f = uniform_filter(np.where(known, fill, 0), 2 * r + 1)
    w = uniform_filter(known.astype(float), 2 * r + 1)
    new = ~known & (w > 1e-3)
    fill[new] = (f / np.maximum(w, 1e-6))[new]
    known |= new
rgb = fill[..., None] * np.array([1.0, 0.955, 0.87])
out = np.dstack([rgb, np.clip(a * 1.5, 0, 1)])
os.makedirs(WORK + "/build/tex", exist_ok=True)
Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA").save(WORK + "/build/tex/hair.png")

# Glasses: the lower quarter is solid metal, the rest glass with a soft gleam across it.
n = 256
yy, xx = np.mgrid[0:n, 0:n] / n
gleam = np.exp(-(((xx + yy * 0.6) - 0.72) / 0.05) ** 2) + 0.6 * np.exp(-(((xx + yy * 0.6) - 0.86) / 0.02) ** 2)
metal = yy > 0.72
rgba = np.zeros((n, n, 4))
rgba[..., :3] = np.where(metal[..., None], np.array([0.62, 0.55, 0.40]), np.array([0.86, 0.92, 0.95]))
rgba[..., 3] = np.where(metal, 1.0, 0.020 + 0.055 * gleam)
Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), "RGBA").save(WORK + "/build/tex/lens.png")
orm = np.stack([np.ones((n, n)), np.where(metal, 0.5, 0.06), np.where(metal, 0.35, 0.0)], -1)
Image.fromarray((orm * 255).astype(np.uint8)).save(WORK + "/build/tex/lens_orm.png")
