"""Painting in the space of the body: every texel of the picture knows its place on the skin.

Atlas rasterises the UV map; then colours, bumps and hairs are functions of the place in centimetres, not
of the picture. Bumps become a tangent space normal map (glTF, y up). numpy and scipy, no Blender.
Shared helper: copy in work/face_common.
"""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import cKDTree


class Atlas:
    def __init__(self, size, v, n, tris, uv):
        """v, n: points and normals; tris: (k, 3) points; uv: (k, 3, 2) with v up."""
        self.size, self.v, self.n, self.tris, self.uv = size, v, n, tris, uv
        self.tri = np.full((size, size), -1, np.int32)
        self.bary = np.zeros((size, size, 3), np.float32)
        px = np.stack([uv[..., 0] * size - 0.5, (1 - uv[..., 1]) * size - 0.5], -1)
        lo = np.clip(np.floor(px.min(1)).astype(int) - 1, 0, size - 1)
        hi = np.clip(np.ceil(px.max(1)).astype(int) + 1, 0, size - 1)
        for k in range(len(tris)):
            a, b, c = px[k]
            det = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if abs(det) < 1e-9:
                continue
            xs, ys = np.arange(lo[k, 0], hi[k, 0] + 1), np.arange(lo[k, 1], hi[k, 1] + 1)
            x, y = np.meshgrid(xs, ys)
            l0 = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (y - c[1])) / det
            l1 = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (y - c[1])) / det
            l2 = 1 - l0 - l1
            inside = (l0 >= -1e-6) & (l1 >= -1e-6) & (l2 >= -1e-6)
            if inside.any():
                yy, xx = y[inside], x[inside]
                self.tri[yy, xx] = k
                self.bary[yy, xx] = np.stack([l0[inside], l1[inside], l2[inside]], 1)
        self.mask = self.tri >= 0
        self.yx = np.argwhere(self.mask)
        t, w = self.tri[self.mask], self.bary[self.mask].astype(float)
        self.P = np.einsum("ij,ijk->ik", w, v[tris[t]])
        self.N = np.einsum("ij,ijk->ik", w, n[tris[t]])
        self.N /= np.maximum(np.linalg.norm(self.N, axis=1, keepdims=True), 1e-9)
        # Tangents as the engines make them: along u, per corner, averaged at the points.
        e1, e2 = v[tris[:, 1]] - v[tris[:, 0]], v[tris[:, 2]] - v[tris[:, 0]]
        d1, d2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]
        det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
        safe = np.where(np.abs(det) < 1e-12, 1e-12, det)
        self.face_u = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / safe[:, None]
        self.face_v = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / safe[:, None]
        sign = np.sign(det)
        unit = self.face_u / np.maximum(np.linalg.norm(self.face_u, axis=1, keepdims=True), 1e-12)
        # Points on a seam have one tangent for each side of it.
        key = np.round(uv.reshape(-1, 2) * 8192).astype(np.int64)
        key = tris.reshape(-1).astype(np.int64) * 2 ** 32 + key[:, 0] * 2 ** 16 + key[:, 1]
        _, at = np.unique(key, return_inverse=True)
        total = np.zeros((at.max() + 1, 3))
        np.add.at(total, at, unit.repeat(3, 0))
        corner = total[at].reshape(-1, 3, 3)
        T = np.einsum("ij,ijk->ik", w, corner[t])
        T -= self.N * (T * self.N).sum(1, keepdims=True)
        self.T = T / np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9)
        self.B = np.cross(self.N, self.T) * sign[t][:, None]
        self.near = ndimage.distance_transform_edt(~self.mask, return_distances=False, return_indices=True)

    def full(self, values, blank=0.0):
        """Texel list -> picture, spread over the seams."""
        shape = (self.size, self.size) + values.shape[1:]
        out = np.full(shape, blank, np.float32)
        out[self.mask] = values
        return out[self.near[0], self.near[1]]

    def blur(self, values, sigma):
        """Blur in the picture that does not mix in the empty parts."""
        w = ndimage.gaussian_filter(self.mask.astype(np.float32), sigma)
        img = np.zeros((self.size, self.size) + values.shape[1:], np.float32)
        img[self.mask] = values
        s = (sigma, sigma) + (0,) * (values.ndim - 1)
        out = ndimage.gaussian_filter(img, s)[self.mask]
        w = w[self.mask]
        return out / (w[:, None] if values.ndim > 1 else w)

    def normal_map(self, height):
        """height in the unit of the points, one for each texel. Returns an 8 bit picture."""
        img = self.full(height)
        du = ndimage.sobel(img, 1) / 8 * self.size
        dv = -ndimage.sobel(img, 0) / 8 * self.size
        du, dv = du[self.mask], dv[self.mask]
        t = self.tri[self.mask]
        U, V = self.face_u[t], self.face_v[t]
        a, b, c = (U * U).sum(1), (U * V).sum(1), (V * V).sum(1)
        det = np.maximum(a * c - b * b, 1e-20)
        g = U * ((c * du - b * dv) / det)[:, None] + V * ((a * dv - b * du) / det)[:, None]
        length = np.linalg.norm(g, axis=1, keepdims=True)
        g *= np.minimum(1, 1.6 / np.maximum(length, 1e-9))
        n = self.N - g
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        local = np.stack([(n * self.T).sum(1), (n * self.B).sum(1), (n * self.N).sum(1)], 1)
        local[:, 2] = np.maximum(local[:, 2], 0.05)
        out = self.full(local)
        out /= np.maximum(np.linalg.norm(out, axis=2, keepdims=True), 1e-6)
        return to8(out * 0.5 + 0.5)

    def strands(self, at, way, length, width, shade, bend=None, over=2):
        """Draws hairs: `at` texel numbers, `way` directions on the skin, length and width in the unit of
        the points. Returns coverage 0-1 and the mean shade for each texel."""
        big = self.size * over
        cover, tone = Image.new("L", (big, big), 0), Image.new("L", (big, big), 0)
        dc, dt = ImageDraw.Draw(cover), ImageDraw.Draw(tone)
        t = self.tri[self.mask][at]
        U, V = self.face_u[t], self.face_v[t]
        way = way - self.N[at] * (way * self.N[at]).sum(1, keepdims=True)
        way /= np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-9)
        a, b, c = (U * U).sum(1), (U * V).sum(1), (V * V).sum(1)
        det = np.maximum(a * c - b * b, 1e-20)
        wu, wv = (way * U).sum(1), (way * V).sum(1)
        step = np.stack([(c * wu - b * wv) / det, -(a * wv - b * wu) / det], 1) * big
        scale = np.linalg.norm(step, axis=1)
        side = np.stack([-step[:, 1], step[:, 0]], 1)
        start = (self.yx[at][:, ::-1] + 0.5) * over
        bend = np.zeros(len(at)) if bend is None else bend
        for k in range(len(at)):
            s, l = start[k], length[k]
            mid = s + step[k] * l * 0.5 + side[k] * l * bend[k]
            end = s + step[k] * l
            line = [tuple(s), tuple(mid), tuple(end)]
            wide = max(1, int(round(width[k] * scale[k])))
            dc.line(line, fill=255, width=wide)
            dt.line(line, fill=int(shade[k] * 255), width=wide)
        small = (self.size, self.size)
        c = np.asarray(cover.resize(small, Image.BOX), np.float32) / 255
        s = np.asarray(tone.resize(small, Image.BOX), np.float32) / 255
        return c[self.mask], (s / np.maximum(c, 1e-3))[self.mask]


def to8(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))


def rgb(text):
    return np.array([int(text[k:k + 2], 16) for k in (0, 2, 4)]) / 255.0


def noise(p, size, seed=0, octaves=3):
    """Soft value noise at places p, about -1 to 1. size: distance between bumps."""
    rng = np.random.default_rng(seed)
    out, power, total = np.zeros(len(p)), 1.0, 0.0
    for _ in range(octaves):
        grid = rng.uniform(-1, 1, (64, 64, 64)).astype(np.float32)
        q = p / size + rng.uniform(0, 64, 3)
        out += power * ndimage.map_coordinates(grid, q.T % 64, order=1, mode="grid-wrap")
        total += power
        power *= 0.5
        size *= 0.5
    return out / total * 1.6


def cells(p, count_per, seed=0):
    """Distance to the nearest and second nearest of random points, spread `count_per` apart: pores, cracks."""
    rng = np.random.default_rng(seed)
    pick = rng.choice(len(p), min(len(p), 400000), replace=False)
    base = p[pick]
    key = np.floor(base / count_per).astype(np.int64)
    _, first = np.unique(key[:, 0] * 73856093 ^ key[:, 1] * 19349663 ^ key[:, 2] * 83492791, return_index=True)
    d, _ = cKDTree(base[first]).query(p, k=2, workers=-1)
    return d[:, 0], d[:, 1]


def near(p, line, reach):
    """Distance of places to a curve and where along it (0-1); far ones give inf."""
    d, i = cKDTree(line).query(p, distance_upper_bound=reach, workers=-1)
    return d, np.minimum(i, len(line) - 1) / max(1, len(line) - 1)
