"""Helpers for painting textures with numpy: which place of the body every texel shows, noise, strokes,
normal maps from heights in millimetres. venv python (numpy, scipy, opencv)."""
import cv2
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

ROOT = __file__.replace("\\", "/").rsplit("/tools/", 1)[0]
WORK = ROOT + "/art_source/work/kejriwal"


def raster(uv, tri, attributes, size):
    """Pictures of `attributes` (per triangle corner) in texture space; row 0 is v = 1. Returns mask, pictures."""
    width = attributes.shape[-1]
    out = np.zeros((size, size, width), np.float32)
    mask = np.zeros((size, size), bool)
    px = np.empty_like(uv)
    px[:, 0], px[:, 1] = uv[:, 0] * size - 0.5, (1 - uv[:, 1]) * size - 0.5
    for t in tri:
        a, b, c = px[t]
        x0, y0 = np.maximum(np.floor(np.minimum(np.minimum(a, b), c) - 0.6).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c) + 0.6).astype(int) + 1, size)
        area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(area) < 1e-9 or x1 <= x0 or y1 <= y0:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / area
        w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / area
        w0 = 1 - w1 - w2
        edge = -0.6 / np.sqrt(abs(area)) if abs(area) > 1 else -0.6
        ok = (w0 > edge) & (w1 > edge) & (w2 > edge)
        if ok.any():
            w = np.stack([w0, w1, w2], -1)[ok]
            out[Y[ok], X[ok]] = w @ attributes[t]
            mask[Y[ok], X[ok]] = True
    return mask, out


def spread(picture, mask):
    """Fills the empty texels with the nearest painted one, so that mipmaps do not bleed."""
    at = distance_transform_edt(~mask, return_distances=False, return_indices=True)
    return picture[tuple(at)]


def noise(p, scale, seed=0):
    """Smooth value noise, about -1..1, at the places p (..., 3) with cells of `scale` metres (or a triple)."""
    rng = np.random.default_rng(seed)
    table = rng.random((32, 32, 32)).astype(np.float32) * 2 - 1
    q = (p / np.array(scale) + rng.random(3) * 32) % 32
    return map_coordinates(table, q.reshape(-1, 3).T, order=1, mode="grid-wrap").reshape(p.shape[:-1])


def clouds(p, scale, octaves=4, seed=0):
    return sum(noise(p, np.array(scale) / 2**k, seed + k) / 1.7**k for k in range(octaves)) / 1.6


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def line_distance(p, line):
    """Distance to a polyline and how far along (0..1)."""
    line = np.asarray(line, float)
    if p.ndim == 3:  # only the texels near the line
        near = np.all((p > line.min(0) - 0.02) & (p < line.max(0) + 0.02), axis=-1)
        best, along = np.full(p.shape[:-1], 9.0), np.zeros(p.shape[:-1])
        if near.any():
            best[near], along[near] = line_distance(p[near], line)
        return best, along
    best, along = np.full(p.shape[:-1], 9.0), np.zeros(p.shape[:-1])
    n = len(line) - 1
    for k in range(n):
        d = line[k + 1] - line[k]
        t = np.clip(((p - line[k]) @ d) / (d @ d + 1e-12), 0, 1)
        r = np.linalg.norm(p - line[k] - t[..., None] * d, axis=-1)
        closer = r < best
        best[closer] = r[closer]
        along[closer] = (k + t[closer]) / n
    return best, along


def normal_map(height_mm, position, mask, strength=1.0, scale=None):
    """OpenGL normal map (green up). `scale`: metres per texel, else measured from the position picture."""
    h = spread(height_mm, mask) / 1000 * strength
    if scale is None:
        p = spread(position, mask)
        tu = np.linalg.norm(cv2.blur(np.gradient(p, axis=1), (5, 5)), axis=-1)
        tv = np.linalg.norm(cv2.blur(np.gradient(p, axis=0), (5, 5)), axis=-1)
        m = np.median(tu[mask])
        tu, tv = np.clip(tu, m * 0.2, m * 6), np.clip(tv, m * 0.2, m * 6)
    else:
        tu = tv = scale
    nx, ny = -np.gradient(h, axis=1) / tu, np.gradient(h, axis=0) / tv
    n = np.stack([nx, ny, np.ones_like(nx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def save(path, picture):
    cv2.imwrite(path, cv2.cvtColor((np.clip(picture, 0, 1) * 255 + 0.5).astype(np.uint8), cv2.COLOR_RGB2BGR))


def rgb(text):
    return np.array([int(text[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0
