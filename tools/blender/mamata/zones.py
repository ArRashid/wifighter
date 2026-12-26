"""Where hair and brows grow on this head; used by the painter and by the hair cards.
`p`: places in metres (x right, -y front, z up) on the head of Modi Ji, for which the strokes were drawn first:
both heads have the same points, so every point here knows its twin there (CANON). Results 0..1."""
import json

import numpy as np

WORK = __file__.replace("\\", "/").rsplit("/tools/", 1)[0] + "/art_source/work/mamata"
TWIN = WORK.replace("mamata", "modi") + "/fit"
MARK = {int(k): np.array(v) for k, v in json.load(open(TWIN + "/marks_now.json")).items()}
OWN = {int(k): np.array(v) for k, v in json.load(open(WORK + "/fit/marks_now.json")).items()}
CANON = np.load(TWIN + "/body_all.npz")["co"]
EYE = 1.5646


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def sym(k_right, k_left, MARK=MARK):
    """Mean of a mirrored pair, for the side x > 0."""
    return (MARK[k_left] * [1, 1, 1] + MARK[k_right] * [-1, 1, 1]) / 2


# front edge of the hair seen from the side: height -> y
HAIR_Z = [1.49, 1.530, 1.560, 1.583, 1.599, 1.612, 1.622, 1.630, 1.636]
HAIR_Y = [-0.056, -0.061, -0.071, -0.080, -0.090, -0.104, -0.120, -0.136, -0.150]
BUN = np.array([0.0, 0.080, 1.505])  # where all hair is combed to

def hair(p, ear, wobble=0.0):
    front = np.interp(p[..., 2], HAIR_Z, HAIR_Y) + wobble
    a = step(-0.004, 0.006, p[..., 1] - front)
    nape = step(1.462, 1.476, p[..., 2] + wobble)
    burn = 1 - (1 - step(-0.030, -0.020, p[..., 1])) * (1 - step(1.550, 1.560, p[..., 2]))
    return a * nape * burn * (1 - np.clip(ear * 3, 0, 1))


def lips(p):
    """1 on the red of the lips."""
    x = np.abs(p[..., 0])
    w = 0.0262
    t = np.clip(x / w, 0, 1)
    up = 1.4972 + (0.0056 - 0.0012 * np.exp(-(x / 0.0035) ** 2)) * (1 - t ** 2.2)
    low = 1.4972 - 0.0112 * (1 - t ** 2.4) ** 0.8
    return step(-0.0008, 0.0006, up - p[..., 2]) * step(-0.0008, 0.0006, p[..., 2] - low) * (x < w) * (p[..., 1] < -0.12)


BROW_TOP = [sym(a, b) for a, b in ((107, 336), (66, 296), (105, 334), (63, 293), (70, 300))]
BROW_LOW = [sym(a, b) for a, b in ((55, 285), (65, 295), (52, 282), (53, 283), (46, 276))]


def brow_line(own=False):
    """On the face of Modi Ji, or on this one."""
    top, low = BROW_TOP, BROW_LOW
    if own:
        top = [sym(a, b, OWN) for a, b in ((107, 336), (66, 296), (105, 334), (63, 293), (70, 300))]
        low = [sym(a, b, OWN) for a, b in ((55, 285), (65, 295), (52, 282), (53, 283), (46, 276))]
    flat = (-0.0018, -0.0036, -0.0060, -0.0052, -0.0010)  # hers are straighter than the ones of Modi Ji
    return [(a * 0.55 + b * 0.45) + [0, 0, 0.0010 + f] for a, b, f in zip(top, low, flat)]


def hair_density(p, ear, wobble=0.0):
    """0..1: how much of the skin the hair hides; thin along the front edge."""
    front = np.interp(p[..., 2], HAIR_Z, HAIR_Y) + wobble
    d = p[..., 1] - front
    side = step(1.622, 1.606, p[..., 2])
    edge = step(-0.004, 0.024 - 0.012 * side, d)
    return np.clip(hair(p, ear, wobble) * 1.0 + step(-0.006, 0.004, d) * 0.35 * (p[..., 2] > 1.56) * (1 - np.clip(ear * 3, 0, 1)), 0, 1) * (0.22 + 0.76 * edge)


def flow(p):
    """Which way the hair lies on the skin (not yet flattened to it): away from the parting, then to the bun."""
    x, y = p[..., 0], p[..., 1]
    to = BUN - p
    to = to / (np.linalg.norm(to, axis=-1, keepdims=True) + 1e-9)
    side = np.sign(x) * step(0.0, 0.006, np.abs(x))
    front = step(0.02, -0.10, y) * step(1.575, 1.625, p[..., 2])
    over = step(-0.028, -0.050, y) * step(1.606, 1.585, p[..., 2])  # beside the face it goes up and over the ear
    out = to + np.stack([side * 0.95 * front, 0.45 * front + 0.35 * over, 0.35 * front + 1.05 * over], -1)
    return out / (np.linalg.norm(out, axis=-1, keepdims=True) + 1e-9)


def hood(p):
    """How far the upper lids hang: more over the outer corner."""
    return 0.13 + 0.10 * step(0.026, 0.044, np.abs(p[..., 0]))
