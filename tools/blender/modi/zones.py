"""Where hair, beard, moustache and brows grow on this head; used by the painter and by the hair cards.
`p`: places on the rest pose head in metres (x right, -y front, z up). Results 0..1."""
import json

import numpy as np

WORK = __file__.replace("\\", "/").rsplit("/tools/", 1)[0] + "/art_source/work/modi"
MARK = {int(k): np.array(v) for k, v in json.load(open(WORK + "/fit/marks_now.json")).items()}
for a, b in ((10, 10), (152, 152)):
    pass
EYE = 1.5646


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def sym(k_right, k_left):
    """Mean of a mirrored pair, for the side x > 0."""
    return (MARK[k_left] * [1, 1, 1] + MARK[k_right] * [-1, 1, 1]) / 2


# front edge of the hair seen from the side: height -> y
HAIR_Z = [1.49, 1.545, 1.575, 1.592, 1.606, 1.618, 1.628, 1.636, 1.644]
HAIR_Y = [-0.061, -0.064, -0.064, -0.060, -0.058, -0.063, -0.079, -0.106, -0.146]  # drawn back at the temples
# upper edge of the beard on the cheek: y -> height
BEARD_Y = [-0.150, -0.135, -0.120, -0.100, -0.080, -0.064, -0.058, -0.030]
BEARD_Z = [1.497, 1.497, 1.4985, 1.508, 1.523, 1.545, 1.60, 1.60]
# lower edge below the jaw
LOW_Y = [-0.150, -0.120, -0.100, -0.080, -0.060, -0.045, -0.035]
LOW_Z = [1.440, 1.452, 1.455, 1.460, 1.472, 1.490, 1.500]


def hair(p, ear, wobble=0.0):
    front = np.interp(p[..., 2], HAIR_Z, HAIR_Y) + wobble
    a = step(-0.004, 0.006, p[..., 1] - front)
    nape = step(1.486, 1.500, p[..., 2] + wobble)
    burn = 1 - (1 - step(-0.030, -0.020, p[..., 1])) * (1 - step(1.550, 1.560, p[..., 2]))
    return a * nape * burn * (1 - np.clip(ear * 3, 0, 1))


def lips(p):
    """1 on the red of the lips."""
    x = np.abs(p[..., 0])
    w = 0.0268
    t = np.clip(x / w, 0, 1)
    up = 1.4972 + (0.0058 - 0.0012 * np.exp(-(x / 0.0035) ** 2)) * (1 - t ** 2.2)
    low = 1.4972 - 0.0112 * (1 - t ** 2.4) ** 0.8
    return step(-0.0008, 0.0006, up - p[..., 2]) * step(-0.0008, 0.0006, p[..., 2] - low) * (x < w) * (p[..., 1] < -0.12)


def moustache(p, wobble=0.0):
    x = np.abs(p[..., 0])
    top = np.interp(x, [0, 0.006, 0.014, 0.022, 0.030, 0.037], [1.5165, 1.517, 1.5165, 1.5145, 1.509, 1.498])
    low = np.interp(x, [0, 0.010, 0.020, 0.027, 0.032, 0.037], [1.5024, 1.5014, 1.4982, 1.492, 1.480, 1.474])
    z = p[..., 2] + wobble
    return step(-0.001, 0.0015, top - z) * step(-0.001, 0.001, z - low) * step(0.0415, 0.037, x) * (p[..., 1] < -0.10)


def beard(p, ear, wobble=0.0):
    """Cheeks, jaw and chin, without the moustache."""
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    top = np.interp(y, BEARD_Y, BEARD_Z) + wobble
    low = np.interp(y, LOW_Y, LOW_Z)
    a = step(-0.0065, 0.0065, top - z) * step(-0.004, 0.004, z - low) * step(-0.034, -0.042, y + wobble)
    # free around the mouth
    mouth = ((x / 0.0298) ** 2 + ((z - 1.4962) / 0.0128) ** 2)
    chin = step(0.85, 1.35, mouth)
    patch = 1 - 0.35 * np.exp(-((x - 0.013) / 0.005) ** 2 - ((z - 1.4795) / 0.0035) ** 2) * (y < -0.12)
    return a * np.where(y < -0.105, chin, 1) * patch * (1 - np.clip(ear * 3, 0, 1))


BROW_TOP = [sym(a, b) for a, b in ((107, 336), (66, 296), (105, 334), (63, 293), (70, 300))]
BROW_LOW = [sym(a, b) for a, b in ((55, 285), (65, 295), (52, 282), (53, 283), (46, 276))]


def brow_line():
    return [(a * 0.62 + b * 0.38) + [0, 0, 0.0022] for a, b in zip(BROW_TOP, BROW_LOW)]


def hair_density(p, ear, wobble=0.0):
    """0..1: how much of the skin the hair hides; thin along the front edge."""
    front = np.interp(p[..., 2], HAIR_Z, HAIR_Y) + wobble
    d = p[..., 1] - front
    side = step(1.622, 1.606, p[..., 2])
    edge = step(-0.004, 0.024 - 0.012 * side, d)
    return np.clip(hair(p, ear, wobble) * 1.0 + step(-0.006, 0.004, d) * 0.35 * (p[..., 2] > 1.56) * (1 - np.clip(ear * 3, 0, 1)), 0, 1) * (0.22 + 0.76 * edge)


def beard_density(p, ear, wobble=0.0):
    """Stubble below the cheeks, dense at the jaw, white at the chin and before the ears."""
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    top = np.interp(y, BEARD_Y, BEARD_Z) + wobble + 0.007
    low = np.interp(y, LOW_Y, LOW_Z)
    t = top - z
    region = step(-0.001, 0.003, t) * step(-0.006, 0.006, z - low) * step(-0.034, -0.044, y + wobble) * (1 - np.clip(ear * 3, 0, 1))
    front = step(-0.098, -0.126, y)
    burn = step(-0.078, -0.064, y)
    ramp = np.maximum(step(0.0, 0.034 - 0.014 * front, t), burn * step(0.0, 0.012, t))
    mouth = ((x / 0.0298) ** 2 + ((z - 1.4962) / 0.0128) ** 2)
    chin = np.where(y < -0.105, step(0.85, 1.35, mouth), 1)
    return region * chin * (0.10 + 0.90 * ramp) * (0.80 + 0.18 * np.maximum(front, burn))


def flow(p):
    """Which way the hair lies on the skin (not yet flattened to it)."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    side = np.sign(x)
    back = step(-0.02, 0.04, y)
    top = np.stack([0.22 * (1 - back) + x * 5, np.ones_like(x), -0.1 - 0.8 * back], -1)
    burn = step(-0.040, -0.052, y)
    b2 = step(0.0, 0.035, y)
    low = np.stack([x * 0, 0.85 * (1 - b2) * (1 - burn * 0.8), -0.75 - 0.5 * b2], -1)
    k = step(1.612, 1.626, z)[..., None]
    head = low * (1 - k) + top * k
    front = step(-0.085, -0.128, y)
    face = np.stack([x * 1.5, -0.35 + 0.35 * front, -np.ones_like(x)], -1)
    s2 = side * step(0.001, 0.012, np.abs(x))
    lip = np.stack([s2 * 0.9, 0.05 * np.abs(s2), -0.85 * np.ones_like(x)], -1)
    m = moustache(p)[..., None]
    face = face * (1 - m) + lip * m
    is_face = (step(-0.052, -0.060, y) * step(1.575, 1.55, z))[..., None]
    out = head * (1 - is_face) + face * is_face
    return out / (np.linalg.norm(out, axis=-1, keepdims=True) + 1e-9)


def hood(p):
    """How far the upper lids hang: more over the outer corner."""
    return 0.20 + 0.16 * step(0.026, 0.044, np.abs(p[..., 0]))
