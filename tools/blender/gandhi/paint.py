"""Step 4: pictures of the skin. python paint.py head|body [size]
Reads build/skin.npz, writes build/tex/skin_<part>_{albedo,normal,orm}.png. Everything is painted by place on
the body (cm, see brushes.Head); the only picture used is a CC0 skin of MakeHuman for the pores of the body."""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brushes import Head, fall, polyline, smooth  # noqa: E402
from texels import Atlas, cells, near, noise, rgb, to8  # noqa: E402

WORK = os.environ.get("GANDHI_WORK", os.path.abspath(__file__ + "/../../../../art_source/work/gandhi").replace("\\", "/"))
OUT = WORK + "/build/tex"
os.makedirs(OUT, exist_ok=True)
MINDFRONT = WORK + "/blender_user/extensions/.user/user_default/mpfb/data/skins/mindfront_skin_male_african_middleage/skin_male_african_middleage"
SKIN = rgb("a07a5e")
data = np.load(WORK + "/build/skin.npz")
head = Head(data["eyes"], 0)
rng = np.random.default_rng(7)


def mix(a, b, w):
    w = np.asarray(w)
    return a * (1 - w[:, None]) + b * w[:, None]


def atlas(part, size):
    use = data["mat"] == part
    n = data["n"]
    a = Atlas(size, head.to(data["v"]), np.stack([n[:, 0], n[:, 2], -n[:, 1]], 1), data["tri"][use], data["uv"][use])
    t, w = a.tri[a.mask], a.bary[a.mask]
    a.raw = np.einsum("ij,ijk->ik", w, data["raw"][use][t])
    a.limb = {k: np.einsum("ij,ij->i", w, data["limb_" + k][data["tri"][use]][t]) for k in ("arm", "hand", "leg", "foot")}
    a.ao = np.einsum("ij,ij->i", w, dressed_ao()[data["tri"][use]][t])
    return a


def sample(path, uv, grey=False):
    img = np.asarray(Image.open(path).convert("L" if grey else "RGB"), np.float32) / 255
    y, x = (1 - uv[:, 1]) * img.shape[0] - 0.5, uv[:, 0] * img.shape[1] - 0.5
    if grey:
        return ndimage.map_coordinates(img, (y, x), order=1, mode="nearest")
    return np.stack([ndimage.map_coordinates(img[..., k], (y, x), order=1, mode="nearest") for k in range(3)], 1)


def _mean():
    img = np.asarray(Image.open(MINDFRONT + ".png").convert("RGB"), np.float32) / 255
    return img[int(0.12 * len(img)):int(0.42 * len(img)), int(0.16 * len(img)):int(0.58 * len(img))].reshape(-1, 3).mean(0) * 0.96


MEAN = _mean()


def dressed_ao():
    """Light with the clothes on, if dress.py ran for this very body."""
    file = WORK + "/build/skin_ao.npy"
    if os.path.exists(file):
        ao = np.load(file)
        if len(ao) == len(data["ao"]):
            return np.minimum(ao, data["ao"])
    return data["ao"]


def ratio(a, h):
    """The CC0 skin divided by its own mean colour: pores, veins, knuckles, light palms."""
    c = sample(MINDFRONT + ".png", a.raw)
    mean = MEAN
    r = np.clip(c / mean, 0.30, 2.0) ** 0.55
    grey = r.mean(1, keepdims=True)
    r = grey + (r - grey) * 0.6
    return mix(np.ones_like(r), r, 1 - smooth(-17.0, -11.5, h[:, 1]))


def base_color(a, h):
    """What head and body share, so that no seam shows at the neck."""
    c = np.tile(SKIN, (len(h), 1))
    blotch, fine = noise(h, 5.0, 1, 3), noise(h, 0.9, 2, 3)
    c *= (1 + 0.11 * blotch + 0.06 * fine)[:, None]
    c = mix(c, c * np.array([1.03, 0.95, 0.92]), np.clip(noise(h, 3.0, 3, 2), 0, 1) * 0.6)
    c *= ratio(a, h)
    # Sun and age: reddish and yellowish clouds, freckles, a few big soft spots.
    cloud = noise(h, 2.0, 51, 3)
    c *= np.stack([1 + 0.03 * cloud, 1 - 0.015 * cloud, 1 - 0.06 * cloud], 1)
    c *= (1 + 0.055 * noise(h, 0.35, 52, 2) + 0.05 * noise(h, 0.14, 53, 2))[:, None]
    for step, seed, big, limit, power in ((1.9, 6, 0.15, 0.42, 0.34), (0.8, 16, 0.12, 0.40, 0.22), (3.6, 26, 0.12, 0.40, 0.30)):
        d, _ = cells(h + 0.25 * noise(h, 0.6, 5, 2)[:, None], step, seed)
        keep = smooth(limit, limit + 0.25, noise(h, 2.4, seed + 2, 1))
        c = mix(c, c * np.array([0.66, 0.58, 0.54]), (1 - smooth(big * 0.45, big, d / step)) * keep * power)
    return c


def pores(h, small=0.085, seed=11):
    d1, d2 = cells(h, small, seed)
    return np.clip(d1 / small, 0, 1), np.clip((d2 - d1) / small, 0, 1)


# --- The wrinkles: (X, Y) in cm from the front, width, depth, both sides --------------------------------
B = True
LINES = [
    # forehead: see below
    # frown
    ([(0.62, 0.55), (0.78, 1.4), (0.70, 2.3)], 0.13, 0.012, B),
    ([(0.15, 1.1), (0.10, 1.9), (0.22, 2.6)], 0.09, 0.014, False),
    ([(-0.95, 0.10), (0, 0.28), (0.95, 0.10)], 0.12, 0.045, False),
    # from the nose round the mouth: his deepest folds
    ([(1.95, -3.55), (2.65, -4.35), (3.45, -5.5), (3.95, -6.8), (3.85, -7.9)], 0.30, 0.17, B),
    ([(2.95, -7.35), (3.15, -8.2), (3.05, -9.1), (2.75, -9.9)], 0.22, 0.085, B),
    ([(4.5, -3.9), (5.1, -5.2), (5.2, -6.7), (4.7, -8.2)], 0.5, 0.055, B),
    ([(5.6, -4.3), (6.0, -5.7), (5.8, -7.2)], 0.4, 0.02, B),
    # under the eyes
    ([(1.55, -0.55), (2.5, -1.12), (3.6, -1.12), (4.6, -0.55)], 0.10, 0.045, B),
    ([(1.6, -0.95), (2.6, -1.75), (3.9, -1.80), (5.1, -1.00)], 0.17, 0.085, B),
    ([(2.0, -1.6), (3.0, -2.45), (4.4, -2.55), (5.7, -1.7)], 0.17, 0.045, B),
    ([(1.75, -0.75), (2.9, -1.42), (4.2, -1.30)], 0.07, 0.022, B),
    # corners of the eyes
    ([(4.65, 0.25), (5.5, 0.75), (6.4, 1.5)], 0.10, 0.075, B),
    ([(4.75, 0.02), (5.7, 0.22), (6.75, 0.55)], 0.10, 0.075, B),
    ([(4.75, -0.20), (5.7, -0.40), (6.7, -0.55)], 0.10, 0.075, B),
    ([(4.65, -0.42), (5.5, -1.00), (6.4, -1.70)], 0.11, 0.075, B),
    ([(5.2, -1.2), (5.9, -1.9), (6.4, -2.9)], 0.12, 0.035, B),
    # lid
    ([(1.75, 0.42), (2.6, 0.86), (3.6, 0.88), (4.6, 0.42)], 0.10, 0.075, B),
    # chin and lips
    ([(-2.1, -9.05), (-1.0, -8.72), (0, -8.65), (1.0, -8.72), (2.1, -9.05)], 0.22, 0.085, False),
    ([(1.2, -9.5), (1.6, -10.2)], 0.14, 0.035, B),
    ([(0.55, -5.0), (0.62, -5.8)], 0.12, 0.030, B),
]
for k, x in enumerate(np.linspace(-1.9, 1.9, 13)):
    LINES.append(([(x, -7.35 - 0.05 * (k % 3)), (x * 1.05, -8.15 + 0.1 * (k % 2))], 0.045, 0.016, False))
# Forehead: no line runs through; pieces of different depth start and end where they like, some fork.
_r = np.random.default_rng(12)
for level, deep in ((2.75, 0.040), (3.30, 0.058), (3.95, 0.030), (4.45, 0.052), (5.15, 0.026), (5.75, 0.034), (6.6, 0.014)):
    x = -5.5 + _r.uniform(0, 1.3)
    while x < 4.6:
        long = _r.uniform(1.4, 4.4)
        end = min(x + long, 5.6)
        rise = _r.normal(0, 0.10)
        way = lambda q: level + 0.34 * np.exp(-((abs(q) - 3.1) / 1.5) ** 2) - 0.10 * np.exp(-(q / 0.9) ** 2)  # noqa: E731
        pts = [(q, way(q) + rise + _r.normal(0, 0.075)) for q in np.linspace(x, end, max(3, int(long / 0.7)))]
        LINES.append((pts, _r.uniform(0.09, 0.18), deep * _r.uniform(0.45, 1.15), False))
        if _r.random() < 0.35:
            q = _r.uniform(x + 0.3, end - 0.3)
            LINES.append(([(q, way(q) + rise), (q + 0.5, way(q + 0.5) + rise + 0.18), (q + 1.1, way(q + 1.1) + rise + 0.27)], 0.08, deep * 0.5, False))
        x = end + _r.uniform(-0.5, 0.9)
# Fine lines: across the cheeks, fans under the eyes.
for side_ in (1, -1):
    for k in range(9):
        a, b = _r.uniform(4.4, 6.0), _r.uniform(-5.6, -2.2)
        LINES.append(([(a * side_, b), ((a + 0.35) * side_, b - 0.7), ((a + 0.5) * side_, b - 1.5 - _r.uniform(0, 0.7))], 0.06, 0.020, False))
    for k in range(7):
        a = 1.9 + k * 0.5
        LINES.append(([(a * side_, -1.0 - 0.1 * (k % 2)), ((a + 0.22) * side_, -1.55), ((a + 0.55) * side_, -2.15)], 0.05, 0.014, False))
# The neck: rings and hanging cords.
LINES += [
    ([(-5.0, -12.4), (-2.5, -13.2), (0, -13.6), (2.5, -13.2), (5.0, -12.4)], 0.18, 0.06, False),
    ([(-5.0, -14.0), (-2.2, -14.9), (0.3, -15.2), (2.8, -14.8), (5.0, -13.9)], 0.18, 0.06, False),
    ([(-4.0, -15.9), (-1.6, -16.5), (1.2, -16.6), (3.8, -16.0)], 0.16, 0.04, False),
]
# Seen from the side: (D, Y).
SIDE = [
    ([(-3.6, 2.2), (-4.3, 3.0), (-3.9, 3.9), (-4.9, 4.8), (-4.6, 5.8)], 0.2, -0.014),  # the vein on the temple
    ([(-7.0, -1.0), (-7.2, -2.5), (-7.0, -4.2)], 0.14, 0.02),  # before the ear
]


def wrinkles(a, h, front):
    """Sum of all folds: a groove with a swelling at both sides. Also gives how deep in a groove a place is."""
    from scipy.spatial import cKDTree
    bump, groove = np.zeros(len(h)), np.zeros(len(h))
    seen = np.nonzero(front)[0]
    tree = cKDTree(h[seen][:, :2])
    side = np.nonzero((np.abs(h[:, 0]) > 4.5) & a.outside)[0]

    def fold(line, wide, deep, jitter, broken=0.0):
        nonlocal bump, groove
        d, t = near(h, line, wide * 5)
        ok = np.isfinite(d)
        d = d[ok] * (1 + 0.25 * jitter[ok])
        ends = smooth(0, 0.16, t[ok]) * (1 - smooth(0.80, 1, t[ok])) if len(line) > 8 else 1
        ends = ends * (1 - broken * smooth(-0.1, 0.5, noise(h[ok], 1.6, 41, 1)))
        cut = np.exp(-(d / wide) ** 2)
        swell = np.exp(-((d - wide * 2.0) / (wide * 1.3)) ** 2) * 0.38
        bump[ok] += (-cut + swell) * deep * ends
        groove[ok] = np.maximum(groove[ok], np.exp(-(d / (wide * 0.75)) ** 2) * np.clip(abs(deep) / 0.09, 0, 1) * ends)

    jitter = noise(h, 0.7, 21, 2)
    for path, wide, deep, both in LINES:
        for flip in (1, -1) if both else (1,):
            line = polyline([(x * flip, y) for x, y in path], 0.04)
            line = line + np.stack([noise(np.c_[line, line[:, :1]], 1.1, 31, 2), noise(np.c_[line, line[:, :1]], 1.1, 32, 2)], 1) * 0.07
            _, i = tree.query(line)
            z = ndimage.gaussian_filter1d(h[seen][i][:, 2], 3)
            fold(np.c_[line, z], wide, deep, jitter, 0.35)
    for path, wide, deep in SIDE:
        for flip in (1, -1):
            line = polyline(path, 0.05)
            q = side[h[side][:, 0] * flip > 0]
            far = cKDTree(h[q][:, [2, 1]])
            _, i = far.query(line)
            x = ndimage.gaussian_filter1d(h[q][i][:, 0], 3)
            fold(np.c_[x, line[:, 1], line[:, 0]], wide, deep, jitter)
    return bump, groove


BODY = [
    # collar bones: ridges with hollows above and below; negative depth stands out
    ([(1.6, -18.3), (5.0, -17.6), (9.5, -16.6), (14.5, -15.9), (18.5, -16.6)], 0.75, -0.42, B),
    ([(3.0, -19.8), (7.0, -19.4), (12.0, -18.8), (16.0, -18.9)], 1.1, 0.26, B),
    ([(3.2, -15.8), (6.5, -15.2), (10.5, -14.6)], 1.1, 0.30, B),
    # cords of the neck
    ([(6.2, -6.5), (4.6, -10.5), (2.9, -14.5), (1.3, -18.0)], 0.70, -0.38, B),
    ([(3.6, -10.0), (2.4, -13.5), (1.0, -17.0)], 0.60, 0.22, B),
    ([(0.9, -10.6), (1.2, -13.5), (1.7, -16.6)], 0.24, -0.13, B),
    # breast bone and edge of the breast muscle
    ([(0, -20.5), (0, -27), (0, -34), (0, -39)], 0.9, 0.16, False),
    ([(2.6, -35.6), (6.0, -38.0), (10.0, -38.4), (13.5, -36.2), (15.5, -32.5)], 0.7, 0.24, B),
    # arch of the ribs and the hollow below
    ([(1.2, -40.5), (4.2, -43.8), (8.0, -48.0), (11.5, -52.0)], 0.9, -0.24, B),
    ([(0.6, -43.0), (3.6, -46.6), (7.2, -50.8), (10.6, -54.4)], 1.3, 0.30, B),
    ([(0, -42), (0, -48), (0, -55), (0, -60)], 0.5, 0.13, False),
    # folds of the thin belly
    ([(-9, -52.2), (-4, -53.4), (0, -53.0), (4, -53.5), (9, -52.4)], 0.32, 0.15, False),
    ([(-10, -56.6), (-4, -58.0), (0, -57.8), (4, -58.0), (10, -56.4)], 0.35, 0.17, False),
    ([(-7, -49.2), (-2, -49.8), (3, -49.6), (7, -49.0)], 0.28, 0.07, False),
    # loose skin at the arm pit
    ([(15.2, -23.5), (14.6, -27.0), (15.4, -31.0)], 0.45, 0.18, B),
    ([(13.6, -24.5), (13.2, -28.0), (14.0, -31.5)], 0.45, 0.09, B),
]
for k in range(8):
    top = -23.0 - 2.75 * k
    deep = (0.05, 0.06, 0.07, 0.07, 0.09, 0.13, 0.15, 0.14)[k]
    BODY.append(([(2.6 + 0.35 * max(0, k - 5) * 2, top), (6.5, top - 1.3), (10.5, top - 0.6), (13.5, top + 1.6), (15.5, top + 4.0)], 0.62, deep, B))
BACK = [
    ([(0, -14), (0, -25), (0, -40), (0, -57)], 1.3, 0.22, False),
    ([(3.4, -19.0), (5.0, -22.5), (6.3, -27.5), (8.4, -31.5)], 0.8, -0.36, B),
    ([(8.4, -31.8), (11.5, -29.0), (14.5, -25.0)], 0.8, -0.22, B),
    ([(3.6, -18.6), (8.5, -18.8), (14.0, -17.6)], 0.8, -0.25, B),
    ([(4.2, -46.0), (4.6, -52.0), (5.0, -58.0)], 1.4, -0.22, B),
]
for k in range(8):
    top = -28.5 - 2.9 * k
    BACK.append(([(3.4, top), (7.5, top - 1.8), (11.5, top - 2.6), (14.5, top - 1.8)], 0.65, 0.04 + 0.013 * k, B))


def folds(h, seen, lines, jitter, broken=0.25):
    """As wrinkles(), for the trunk. seen: texels the lines may lie on."""
    from scipy.spatial import cKDTree
    bump, groove = np.zeros(len(h)), np.zeros(len(h))
    tree = cKDTree(h[seen][:, :2])
    for path, wide, deep, both in lines:
        for flip in (1, -1) if both else (1,):
            line = polyline([(x * flip, y) for x, y in path], 0.15)
            wave = np.c_[line, line[:, :1]]
            line = line + np.stack([noise(wave, 5, 31, 2), noise(wave, 5, 32, 2)], 1) * 0.25
            gap, i = tree.query(line)
            line = np.c_[line, ndimage.gaussian_filter1d(h[seen][i][:, 2], 3)][gap < 1.0]
            if len(line) < 5:
                continue
            d, t = near(h, line, wide * 4)
            ok = np.isfinite(d)
            d = d[ok] * (1 + 0.15 * jitter[ok])
            ends = smooth(0, 0.18, t[ok]) * (1 - smooth(0.78, 1, t[ok])) * (1 - broken * smooth(-0.2, 0.6, noise(h[ok], 5, 41, 1)))
            shape = -np.exp(-(d / wide) ** 2) + 0.35 * np.exp(-((d - wide * 2) / (wide * 1.2)) ** 2)
            bump[ok] += shape * deep * ends
            if deep > 0:
                groove[ok] = np.maximum(groove[ok], np.exp(-(d / wide) ** 2) * np.clip(deep / 0.3, 0, 1) * ends)
    return bump, groove


def trunk(a, h, n):
    """Bones and folds of the bare upper body; the head picture uses it too, for the neck."""
    arm = a.limb["arm"] + a.limb["hand"]
    jitter = noise(h, 3, 21, 2)
    here = (arm < 0.45) & (h[:, 1] > -64) & a.outside
    bump, groove = np.zeros(len(h)), np.zeros(len(h))
    neck = 1 - smooth(-10.5, -6.5, h[:, 1])
    for lines, way in ((BODY, 1), (BACK, -1)):
        seen = np.nonzero(here & (n[:, 2] * way > 0.05))[0]
        if len(seen) == 0:
            continue
        b, g = folds(h, seen, lines, jitter)
        w = smooth(-0.25, 0.15, n[:, 2] * way) * neck * (1 - smooth(0.35, 0.8, arm)) * a.outside
        bump += b * w
        groove = np.maximum(groove, g * w)
    for y in np.arange(-11.5, -58, -3.1):
        q = np.linalg.norm((h - (0, y, 0)) * (1, 1, 0), axis=1)
        bump += 0.20 * np.exp(-(q / 0.95) ** 2) * (n[:, 2] < -0.2) * a.outside * here
    return bump, groove


def paint_body(size):
    a = atlas(1, size)
    a.outside = np.ones(len(a.P), bool)
    h, n = a.P, a.N
    x, y, d = h.T
    print("texels", len(h))
    c = base_color(a, h)
    bump, groove = trunk(a, h, n)
    arm, hand, leg, foot = (a.limb[k] for k in ("arm", "hand", "leg", "foot"))
    jitter = noise(h, 0.8, 22, 3)
    # Veins: winding lines along the fore-arms, hands, shins and feet.
    way = np.where((arm + hand > 0.5)[:, None], np.array([[0.62, -0.62, 0.48]]) * np.sign(x)[:, None] ** np.array([[1, 0, 0]]), np.array([[0, 1.0, 0]]))
    along = (h * way).sum(1, keepdims=True) * way
    q = h - along * 0.72
    line = np.abs(noise(q, 2.1, 51, 2))
    low = np.clip(hand + arm * smooth(-34, -44, y) + foot + leg * smooth(-95, -110, y), 0, 1)
    palm = hand * smooth(0.0, 0.4, (n * np.array([0, -0.9, 0.0]) - n * [0, 0, 0.35]).sum(1))
    vein = np.exp(-(line / 0.055) ** 2) * low * (1 - palm) * smooth(-0.2, 0.3, noise(h, 6, 52, 1))
    bump += vein * 0.050
    c = mix(c, c * np.array([0.90, 0.94, 0.98]), vein * 0.35)
    # Thin dry skin: fine crossing lines, slack at elbows, knees and belly.
    p1, p2 = pores(h, 0.13)
    q1, q2 = pores(h * np.array([1.0, 1.6, 1.0]) + noise(h, 1.5, 14, 2)[:, None] * 0.2, 0.42, 12)
    slack = np.clip(0.45 + 0.8 * hand + 0.5 * foot + 0.5 * smooth(-44, -52, y) * (1 - leg - foot - arm - hand), 0, 1.4)
    height = bump - (1 - smooth(0, 0.35, q2)) * 0.016 * slack + 0.006 * smooth(0, 0.5, p2) + noise(h, 2.2, 15, 3) * 0.035 + noise(h, 0.7, 16, 2) * 0.010
    c = c * (1 - 0.13 * groove)[:, None]
    c = c * (1 - 0.10 * (1 - smooth(0, 0.3, q2)) * slack)[:, None]
    # Chest hair: grey, thin, thickest over the breast bone.
    chest = np.exp(-(x / 6.5) ** 2) * np.exp(-((y + 31) / 8.5) ** 2) * (n[:, 2] > 0.2) * (arm < 0.3)
    chest = np.maximum(chest, 0.35 * np.exp(-(x / 1.6) ** 2) * smooth(-62, -50, y) * (1 - smooth(-44, -38, y)) * (n[:, 2] > 0.2) * (leg < 0.4))
    area = np.linalg.norm(np.cross(a.face_u, a.face_v), axis=1)[a.tri[a.mask]] / size ** 2
    fluff = 0.5 * leg * smooth(-112, -96, y) + 0.35 * arm * smooth(-32, -40, y)
    for amount, long, light in ((4.5 * chest, (0.6, 1.5), 0.60), (2.6 * fluff, (0.4, 0.9), 0.30)):
        at = np.nonzero(rng.random(len(h)) < amount * area)[0]
        way = np.stack([np.sign(x[at]) * rng.normal(0.3, 0.7, len(at)), rng.normal(-0.7, 0.5, len(at)), rng.normal(0, 0.3, len(at))], 1)
        cover, shade = a.strands(at, way, rng.uniform(*long, len(at)), np.full(len(at), 0.03), np.clip(rng.normal(light, 0.15, len(at)), 0.1, 0.95), rng.normal(0, 0.25, len(at)))
        c = mix(c, shade[:, None] * np.array([1, 0.98, 0.95]), cover * 0.42)
        height += cover * 0.012
    c *= (0.62 + 0.38 * np.clip(a.ao, 0, 1))[:, None]
    rough = 0.62 + 0.05 * noise(h, 1.0, 17, 2) + 0.10 * groove - 0.06 * smooth(-24, -14, y) + 0.08 * (hand + foot)
    save(a, "body", c, height, rough, under=MINDFRONT + "_NRM.png")


def hair_density(h):
    """Close-cropped grey hair: thick at the sides and the back, almost none on top."""
    ax, y, d = np.abs(h[:, 0]), h[:, 1], h[:, 2]
    # The line runs from the temple up and back over the head.
    edge = d + 5.2 + 0.55 * np.clip(y - 2.5, 0, 9) * np.clip((y - 1) / 5, 0, 1) + 0.12 * (7.5 - np.clip(ax, 0, 7.5)) ** 1.4
    sides = 1 - smooth(-3.2, 2.0, edge)
    low = smooth(-7.5, -3.5, y + 0.55 * np.clip(-d - 9, 0, 9))
    burn = (1 - smooth(0.2, 0.9, np.abs(d + 6.0))) * smooth(-2.6, -0.5, y) * (1 - smooth(2, 4, y)) * (ax > 5.5)
    top = 0.13 * smooth(5.5, 8.5, y) * (1 - smooth(-3.5, -1.0, d))
    return np.clip(np.maximum(np.maximum(sides * low, burn * 0.45), top), 0, 1)


def paint_head(size):
    a = atlas(0, size)
    h, n = a.P, a.N
    x, y, d = h.T
    ax = np.abs(x)
    u, v = a.yx[:, 1] / size, 1 - a.yx[:, 0] / size
    a.outside = u < 0.53
    ear = a.outside & (ax > 7.55) & (y > -6.6) & (y < 2.6) & (d < -4) & (d > -14)
    front = a.outside & (n[:, 2] > 0.12) & (d > -7.5) & ~ear
    print("texels", len(h), "ear", ear.sum())
    bump, groove = wrinkles(a, h, front)
    neck_bump, neck_groove = trunk(a, h, n)
    bump, groove = bump + neck_bump, np.maximum(groove, neck_groove * 0.8)
    cover_ear = np.where(ear, 0.0, 1.0)
    bump, groove = bump * cover_ear, groove * cover_ear
    c = base_color(a, h)
    # Zones: warm nose, cheeks and ears; lighter forehead; dark round the eyes; grey where the beard grows.
    zone = lambda at, r: sum(fall(np.linalg.norm((h * (s, 1, 1) - at) / np.array(r, float), axis=1)) for s in ((1, -1) if at[0] else (1,)))  # noqa: E731
    warm = zone((0, -4.2, 3.4), (2.6, 2.2, 3)) * 0.8 + zone((4.6, -2.6, 0), (2.6, 2.0, 3)) * 0.6 + ear * 0.35
    c = mix(c, c * np.array([1.10, 0.90, 0.84]), np.clip(warm, 0, 1) * 0.75)
    c = mix(c, c * 1.10, np.clip(zone((0, 6.5, -1), (6, 4, 6)), 0, 1))
    dark = zone((3.15, -0.35, 0), (2.5, 1.75, 2.6)) * 0.50 + zone((1.35, 0.2, 0.6), (1.1, 1.6, 2)) * 0.25
    c = mix(c, c * np.array([0.66, 0.60, 0.60]), np.clip(dark, 0, 1) * 0.30 * a.outside)
    beard = np.clip(zone((0, -9.2, 0), (5.5, 3.2, 6)) + zone((5.0, -7.2, -3), (3.0, 3.0, 5)), 0, 1)
    c = mix(c, c * np.array([0.93, 0.95, 0.99]), beard * 0.5)
    # Lips: dark, a little violet.
    from scipy.spatial import cKDTree
    lip = np.zeros(len(h))
    lower = polyline([(-2.55, -7.0), (-1.5, -7.45), (0, -7.62), (1.5, -7.45), (2.55, -7.0)], 0.05)
    upper = polyline([(-2.5, -6.9), (-1.3, -6.75), (0, -6.8), (1.3, -6.75), (2.5, -6.9)], 0.05)
    for line, wide in ((lower, 0.62), (upper, 0.28)):
        q, _ = cKDTree(line).query(h[:, :2])
        lip = np.maximum(lip, (1 - smooth(wide * 0.65, wide * 1.1, q)) * (d > -3))
    lip *= a.outside
    c = mix(c, rgb("8a5a4c") * (1 + 0.10 * noise(h, 0.25, 9, 2))[:, None], lip * 0.62)
    # The rims of the lids: wet, reddish, with a dark line of short lashes on the upper one.
    for name in ("1", "-1"):
        f = float(name)
        e = data["eye_at"] * np.array([f, 1, 1])
        q = np.linalg.norm(h - e, axis=1) / data["eye_r"]
        rim = (1 - smooth(1.03, 1.10, q)) * a.outside * (np.abs(h[:, 0] - e[0]) < 1.7)
        c = mix(c, np.tile(rgb("7a463c"), (len(h), 1)), rim * 0.35)
        a.ao = np.where((q < 1.4) & a.outside, np.maximum(a.ao, 0.85), a.ao)
        lash = (1 - smooth(1.04, 1.09, q)) * smooth(0.02, 0.14, y - e[1]) * a.outside
        c = mix(c, np.tile(rgb("2a1c17"), (len(h), 1)), lash * 0.6)
    # Dirt of age in the folds, light on their edges.
    c = c * (1 - 0.24 * groove)[:, None] * np.stack([np.ones(len(h)), 1 - 0.06 * groove, 1 - 0.08 * groove], 1)
    # Fine skin: pores, small crossing lines round the eyes and on the cheeks.
    p1, p2 = pores(h)
    skinbump = -0.0150 * (1 - smooth(0.0, 0.42, p1)) + 0.0085 * smooth(0, 0.5, p2)
    rough_zone = np.clip(0.70 + zone((4.4, -1.5, 0), (3.4, 3.5, 4)) * 0.7 + zone((0, -3.6, 3), (2.2, 2.6, 3)) * 0.3 + beard * 0.4, 0, 1.5)
    q1, q2 = pores(h * np.array([1.0, 1.7, 1.0]) + noise(h, 1.2, 14, 2)[:, None] * 0.15, 0.24, 12)
    cross = -(1 - smooth(0, 0.32, q2)) * 0.022 * np.clip(zone((4.9, -0.6, -0.5), (3.2, 3.6, 4)) + zone((4.6, -6, -1), (2.6, 4, 4)) * 0.8 + 0.40, 0, 1)
    lump = noise(h, 1.4, 15, 3) * 0.030 + noise(h, 0.45, 16, 2) * 0.014
    height = bump + (skinbump * rough_zone + cross + lump) * a.outside
    c = c * (1 - 0.10 * (1 - smooth(0.0, 0.4, p1)) * rough_zone)[:, None]
    # Hair: every short hair is drawn.
    dens = hair_density(h) * a.outside * ~ear
    c = mix(c, c * 0.50 + rgb("8d8a86") * 0.26, np.clip(dens * 1.0, 0, 1) * 0.80)
    area = np.linalg.norm(np.cross(a.face_u, a.face_v), axis=1)[a.tri[a.mask]] / size ** 2

    def seeds(chance_per_cm2):
        return np.nonzero(rng.random(len(h)) < chance_per_cm2 * area)[0]

    at = seeds(190 * dens)
    down = np.stack([np.sign(x[at]) * 0.15, -0.9 - 0.2 * rng.random(len(at)), -0.45 - 0.3 * rng.random(len(at))], 1) + rng.normal(0, 0.28, (len(at), 3))
    tone = np.clip(rng.normal(0.66, 0.22, len(at)), 0.10, 1.0)
    cover, shade = a.strands(at, down, rng.uniform(0.10, 0.24, len(at)), np.full(len(at), 0.015), tone, rng.normal(0, 0.12, len(at)))
    c = mix(c, shade[:, None] * np.array([0.98, 0.96, 0.92]), cover * 0.90)
    height += cover * 0.018
    # Bristles of the beard, white and few.
    lipzone = np.clip(1 - smooth(2.9, 3.4, ax), 0, 1) * smooth(-6.1, -5.8, y) * (1 - smooth(-5.35 - 0.05 * ax, -5.05 - 0.1 * ax, y)) * (d > -2.5) * (d < 1.75)
    c = mix(c, np.tile(rgb("cfc6b6"), (len(h), 1)), lipzone * a.outside * 0.85)
    chin = beard * (1 - lip) * (y < -5.0)
    at = seeds(9 * chin * a.outside + 160 * lipzone * a.outside)
    down = np.stack([np.sign(x[at]) * 0.4, -np.ones(len(at)), -0.1 * np.ones(len(at))], 1) + rng.normal(0, 0.3, (len(at), 3))
    cover, shade = a.strands(at, down, rng.uniform(0.07, 0.22, len(at)), np.full(len(at), 0.016), np.clip(rng.normal(0.74, 0.12, len(at)), 0.3, 0.95))
    c = mix(c, shade[:, None] * np.array([0.98, 0.96, 0.93]), cover * 0.62)
    # Roots of the brows, dark grey under the cards.
    for s in (1, -1):
        line = polyline([(1.1 * s, 1.28), (2.3 * s, 1.52), (3.7 * s, 1.48), (5.2 * s, 0.75)], 0.05)
        q, t = near(h[:, :2], line, 1.6)
        ok = np.isfinite(q) & (d > -4) & a.outside
        w = np.zeros(len(h))
        w[ok] = (1 - smooth(0.08, 0.5, q[ok])) * (1 - 0.6 * smooth(0.75, 1, t[ok]))
        c = mix(c, rgb("4a3a32"), w * 0.40)
        at = seeds(150 * w)
        way = np.stack([s * (0.4 + 1.0 * (ax[at] - 1) / 4), 0.9 - 1.3 * (ax[at] - 1) / 4, 0 * at], 1) + rng.normal(0, 0.18, (len(at), 3))
        cover, shade = a.strands(at, way, rng.uniform(0.35, 0.75, len(at)), np.full(len(at), 0.020), np.clip(rng.normal(0.24, 0.16, len(at)), 0.06, 0.8), rng.normal(0, 0.08, len(at)))
        c = mix(c, shade[:, None] * np.array([1.0, 0.93, 0.86]), cover * 0.9)
        height += cover * 0.012
    inside = ~a.outside
    c = mix(c, np.tile(rgb("6a2f2a"), (len(h), 1)) * (0.5 + 0.5 * smooth(-9, -1, d))[:, None], inside.astype(float))
    c *= (0.62 + 0.38 * np.clip(a.ao, 0, 1))[:, None]
    # Oily forehead, nose and scalp; dry cheeks; wet mouth.
    oily = np.clip(zone((0, 6, -1), (6, 5, 7)) + zone((0, -3.4, 3), (1.8, 2.8, 3)) + zone((4.8, -2.0, 0), (1.8, 1.3, 3)) * 0.6, 0, 1)
    rough = 0.58 - 0.13 * oily + 0.09 * noise(h, 0.5, 17, 2) + 0.05 * noise(h, 0.12, 18, 1) + 0.12 * groove + 0.14 * dens - 0.12 * lip + 0.13 * (1 - p1)
    rough = np.where(inside, 0.30, rough)
    save(a, "head", c, height, rough, extra=head_extras)


def head_extras(albedo, normal, orm, size):
    """Eyes, wire, teeth and tongue live in the free part of the head picture."""
    box = json.loads(str(data["box"]))
    A, N, R = (np.asarray(i).copy() for i in (albedo, normal, orm))

    def spot(name):
        u0, v0, u1, v1 = box[name]
        return slice(int((1 - v1) * size), int((1 - v0) * size)), slice(int(u0 * size), int(u1 * size))

    for name, seed in (("eye_l", 1), ("eye_r", 2)):
        ys, xs = spot(name)
        hh, ww = A[ys, xs].shape[:2]
        yy, xx = np.mgrid[0:hh, 0:ww]
        px, py = (xx + 0.5) / ww * 2 - 1, 1 - (yy + 0.5) / hh * 2
        r, w = np.hypot(px, py) / 0.98 * np.radians(100), np.arctan2(py, px)  # angle from the axis of the eye
        q = np.c_[px.ravel(), py.ravel(), np.zeros(px.size)]
        white = rgb("c6b6a2") * (1 + 0.04 * noise(q, 0.3, seed, 2).reshape(hh, ww))[..., None]
        white = white * (1 - 0.22 * smooth(0.7, 1.2, r))[..., None] * np.stack([np.ones_like(r), 1 - 0.12 * smooth(0.6, 1.2, r), 1 - 0.18 * smooth(0.6, 1.2, r)], -1)
        vein = np.abs(noise(np.c_[(w * 2.2).ravel(), (r * 0.7).ravel(), q[:, 0] * 0], 0.35, seed + 5, 3).reshape(hh, ww))
        white = white * (1 - (np.clip(1 - vein / 0.045, 0, 1) * smooth(0.65, 1.1, r) * 0.35)[..., None] * np.array([0.2, 0.9, 0.9]))
        iris_r = 0.475
        fibre = noise(np.c_[np.cos(w).ravel() * 5, np.sin(w).ravel() * 5, (r * 1.2).ravel()], 0.35, seed + 9, 3).reshape(hh, ww)
        t = r / iris_r
        iris = rgb("2c1a0e") * (1 + 0.45 * fibre)[..., None] + rgb("4a2c12") * (np.exp(-((t - 0.55) / 0.22) ** 2) * 0.55)[..., None]
        iris = iris * (1 - 0.65 * smooth(0.82, 1.0, t))[..., None]
        # The pale ring of old eyes.
        iris = iris * (1 - 0.35 * np.exp(-((t - 0.97) / 0.07) ** 2))[..., None] + rgb("8f8a86") * (0.28 * np.exp(-((t - 0.95) / 0.06) ** 2))[..., None]
        iris = iris * smooth(0.30, 0.38, t)[..., None] + 0.008
        col = white * smooth(0.96, 1.06, t)[..., None] + iris * (1 - smooth(0.96, 1.06, t))[..., None]
        # Shadow of the upper lid.
        col = col * (1 - 0.38 * smooth(0.10, 0.40, py))[..., None] * (1 - 0.25 * smooth(-0.22, -0.5, py))[..., None]
        for gx, gy, big, power in ((-0.085, 0.035, 0.048, 1.0), (0.11, -0.11, 0.035, 0.30)):
            col = col + (np.exp(-(((px - gx) / big) ** 2 + ((py - gy) / big) ** 2) ** 2) * power)[..., None] * np.array([1.0, 0.97, 0.92])
        A[ys, xs] = (np.clip(col, 0, 1) * 255).astype(np.uint8)
        N[ys, xs] = (128, 128, 255)
        R[ys, xs] = (255, 18, 0)
    for name, color, orm_ in (("wire", "b9ab8c", (255, 70, 235)), ("teeth", "cdbb95", (230, 60, 0)), ("tongue", "8c4a44", (220, 90, 0))):
        ys, xs = spot(name)
        ys = slice(ys.start - 6, ys.stop + 6)
        A[ys, xs] = (rgb(color) * 255).astype(np.uint8)
        N[ys, xs] = (128, 128, 255)
        R[ys, xs] = orm_
    # The dark behind the teeth.
    box["throat"] = (0.77, 0.55, 0.83, 0.61)
    ys, xs = spot("throat")
    A[ys, xs], R[ys, xs] = (38, 14, 12), (60, 200, 0)
    # Dial of the watch and leather of the sandals.
    box.update(dial=(0.55, 0.36, 0.65, 0.46), leather=(0.77, 0.36, 0.97, 0.52))
    ys, xs = spot("dial")
    from PIL import ImageDraw
    hh = ys.stop - ys.start
    dial = Image.new("RGB", (hh * 2, hh * 2), (226, 220, 204))
    pen = ImageDraw.Draw(dial)
    for k in range(60):
        w = np.radians(k * 6)
        far, near_ = hh * 0.90, hh * (0.72 if k % 5 == 0 else 0.84)
        pen.line([hh + np.sin(w) * near_, hh - np.cos(w) * near_, hh + np.sin(w) * far, hh - np.cos(w) * far], fill=(25, 22, 20), width=max(1, hh // (28 if k % 5 == 0 else 80)))
    for w, far, wide in ((np.radians(310), 0.45, 18), (np.radians(62), 0.68, 26)):
        pen.line([hh, hh, hh + np.sin(w) * hh * far, hh - np.cos(w) * hh * far], fill=(20, 20, 30), width=max(1, hh // wide))
    A[ys, xs] = np.asarray(dial.resize((xs.stop - xs.start, hh), Image.LANCZOS))
    N[ys, xs], R[ys, xs] = (128, 128, 255), (255, 60, 0)
    ys, xs = spot("leather")
    hh, ww = ys.stop - ys.start, xs.stop - xs.start
    yy, xx = np.mgrid[0:hh, 0:ww]
    q = np.c_[xx.ravel() / ww * 10, yy.ravel() / ww * 10, np.zeros(hh * ww)]
    tone = (1 + 0.22 * noise(q, 1.6, 61, 4) + 0.10 * noise(q, 0.12, 62, 2)).reshape(hh, ww)
    A[ys, xs] = (np.clip(rgb("5b3a22") * tone[..., None], 0, 1) * 255).astype(np.uint8)
    N[ys, xs] = (128, 128, 255)
    R[ys, xs] = np.stack([np.full((hh, ww), 255), np.clip(150 - 60 * (tone - 1), 90, 220), np.zeros((hh, ww))], -1).astype(np.uint8)
    return Image.fromarray(A), Image.fromarray(N), Image.fromarray(R)


def save(a, part, color, height, rough, extra=None, under=None):
    albedo = to8(a.full(color))
    normal = a.normal_map(height)
    if under:
        # Muscles, tendons and knuckles of the CC0 skin below our own folds.
        img = np.asarray(Image.open(under).convert("RGB").resize((a.size, a.size), Image.LANCZOS), np.float32) / 127.5 - 1
        mine = np.asarray(normal, np.float32) / 127.5 - 1
        limbs = a.full(np.clip(0.20 + 0.45 * (a.limb["arm"] + a.limb["leg"]) + 0.8 * (a.limb["hand"] + a.limb["foot"]), 0, 1))
        mine[..., :2] += img[..., :2] * limbs[..., None]
        normal = to8(mine / np.linalg.norm(mine, axis=2, keepdims=True) * 0.5 + 0.5)
    orm = np.stack([a.full(np.clip(a.ao, 0, 1)), a.full(np.clip(rough, 0.05, 1)), np.zeros((a.size, a.size))], -1)
    orm = to8(orm)
    if extra:
        albedo, normal, orm = extra(albedo, normal, orm, a.size)
    for name, img in (("albedo", albedo), ("normal", normal), ("orm", orm)):
        img.save(f"{OUT}/skin_{part}_{name}.png")


if __name__ == "__main__":
    size = int(sys.argv[2]) if len(sys.argv) > 2 else 2048
    if sys.argv[1] == "head":
        paint_head(size)
    else:
        paint_body(size)
