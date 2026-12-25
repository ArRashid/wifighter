"""Sculpting of a face by numbers: soft brushes that move, scale and crease points.

Head space, in centimetres: X to the left of the person (+x), Y up, D ahead. The origin is the middle
between the eyes. Everything is mirrored unless told otherwise. Works on plain numpy arrays, so the same
brush moves the skin, the eyes and the teeth. Free to use for every face (copy in work/face_common).
"""
import numpy as np


class Head:
    def __init__(self, eyes, mid):
        self.c = np.asarray(eyes, float)
        self.mid = mid

    def to(self, p):
        p = np.asarray(p, float)
        return np.stack([p[:, 0] - self.c[0], p[:, 2] - self.c[2], self.c[1] - p[:, 1]], 1) * 100

    def back(self, h):
        h = np.asarray(h, float) / 100
        return np.stack([h[:, 0] + self.c[0], self.c[1] - h[:, 2], h[:, 1] + self.c[2]], 1)


def fall(d):
    """1 in the middle, 0 at the rim, smooth at both ends."""
    d = np.clip(d, 0, 1)
    return (1 - d * d) ** 2


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Brush:
    """Collects strokes, then runs them over any set of points."""

    def __init__(self):
        self.strokes = []

    def move(self, at, by, r, sym=True, mask=None):
        self.strokes.append(("move", np.array(at, float), np.array(by, float), np.array(r, float) * np.ones(3), sym, mask))

    def scale(self, at, by, r, sym=True, mask=None):
        self.strokes.append(("scale", np.array(at, float), np.array(by, float), np.array(r, float) * np.ones(3), sym, mask))

    def turn(self, at, axis, degrees, r, sym=True, mask=None):
        self.strokes.append(("turn", np.array(at, float), (np.array(axis, float), np.radians(degrees)), np.array(r, float) * np.ones(3), sym, mask))

    def run(self, p, masks=None):
        p = p.copy()
        for kind, at, by, r, sym, mask in self.strokes:
            total = np.zeros_like(p)
            for flip in ((1, -1) if sym and at[0] != 0 else (1,)):
                f = np.array([flip, 1, 1.0])
                q = p * f
                w = fall(np.linalg.norm((q - at) / r, axis=1))[:, None]
                if mask is not None and masks is not None:
                    w = w * masks[mask][:, None]
                if kind == "move":
                    d = w * by
                elif kind == "scale":
                    d = w * (q - at) * (by - 1)
                else:
                    axis, angle = by
                    axis = axis / np.linalg.norm(axis)
                    v = q - at
                    a = angle * w
                    d = v * np.cos(a) + np.cross(axis, v) * np.sin(a) + axis * (v @ axis)[:, None] * (1 - np.cos(a)) - v
                total += d * f
            p += total
        return p


def polyline(points, step=0.05):
    """Catmull-Rom curve through the points, evenly fine."""
    p = np.asarray(points, float)
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for k in range(1, len(q) - 2):
        n = max(2, int(np.linalg.norm(q[k + 1] - q[k]) / step))
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        a, b, c, d = q[k - 1], q[k], q[k + 1], q[k + 2]
        out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - 3 * c + d - a) * t ** 3))
    out.append(q[-2][None])
    return np.vstack(out)
