"""Things added to the sculpted man: eyes, glasses, moustache, brows, hair. Built from the shape of the face,
so they follow every change of sculpt.py. Used by build.py inside Blender."""
import math

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from brushes import polyline


class Skin:
    """Finds places on the face from the front: (X, Y) in cm -> point and normal."""

    def __init__(self, head, verts, faces):
        self.head = head
        self.h = head.to(verts)
        self.tree = BVHTree.FromPolygons([Vector(p) for p in self.h], faces)

    def at(self, x, y, up=0.0):
        hit, normal, _, _ = self.tree.ray_cast(Vector((x, y, 12)), Vector((0, 0, -1)))
        if hit is None:
            hit, normal, _, _ = self.tree.find_nearest(Vector((x, y, 0)))
        if normal.z < 0:
            normal = -normal
        return np.array(hit) + np.array(normal) * up, np.array(normal)

    def close(self, p):
        hit, normal, _, _ = self.tree.find_nearest(Vector(p))
        return np.array(hit), np.array(normal)


class Soup:
    """Collects points, faces, UVs and optional normals for one object."""

    def __init__(self):
        self.v, self.f, self.uv, self.n, self.root = [], [], [], [], []

    def add(self, v, f, uv, n=None):
        k = len(self.v)
        self.v += [tuple(p) for p in v]
        self.f += [tuple(k + i for i in face) for face in f]
        self.uv += [tuple(p) for p in uv]
        self.n += [tuple(p) for p in (n if n is not None else [(0, 0, 0)] * len(v))]

    def make(self, name, head, material, normals=False):
        mesh = bpy.data.meshes.new(name)
        if normals:
            # Seen from behind, the engine turns the normal round and the hair takes the light of the wrong side.
            v, n = np.array(self.v), np.array(self.n)
            for k, f in enumerate(self.f):
                if np.cross(v[f[1]] - v[f[0]], v[f[2]] - v[f[0]]) @ n[list(f)].sum(0) < 0:
                    self.f[k] = tuple(reversed(f))
        world = head.back(np.array(self.v))
        mesh.from_pydata([tuple(p) for p in world], [], self.f)
        layer = mesh.uv_layers.new(name="UVMap")
        for loop in mesh.loops:
            layer.data[loop.index].uv = self.uv[loop.vertex_index]
        mesh.shade_smooth()
        mesh.materials.append(material)
        if normals:
            n = np.array(self.n)
            mesh.normals_split_custom_set_from_vertices([(a, -c, b) for a, b, c in n])
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def tube(soup, path, radius, box, sides=6, closed=False, squash=1.0):
    """A wire along a path. box: (u0, v0, u1, v1) of its picture."""
    p = np.asarray(path, float)
    n = len(p)
    radius = np.ones(n) * radius
    if closed:
        t = np.roll(p, -1, 0) - np.roll(p, 1, 0)
    else:
        t = np.gradient(p, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    up = np.array([0, 0, 1.0]) if abs(t[0, 2]) < 0.8 else np.array([0, 1.0, 0])
    v, uv, f, nn = [], [], [], []
    for k in range(n):
        a = np.cross(up, t[k])
        a /= np.linalg.norm(a)
        b = np.cross(t[k], a)
        up = b
        for s in range(sides):
            w = math.tau * s / sides
            d = a * math.cos(w) + b * math.sin(w) * squash
            v.append(p[k] + d * radius[k])
            nn.append(d)
            uv.append((box[0] + (box[2] - box[0]) * k / (n - 1 or 1), box[1] + (box[3] - box[1]) * s / sides))
    for k in range(n if closed else n - 1):
        for s in range(sides):
            a, b = k * sides + s, k * sides + (s + 1) % sides
            c, d = (k + 1) % n * sides + (s + 1) % sides, (k + 1) % n * sides + s
            f.append((a, b, c, d))
    if not closed:
        f += [tuple(reversed(range(sides))), tuple((n - 1) * sides + s for s in range(sides))]
    soup.add(v, f, uv, nn)


# Glasses, measured on "Gandhi Sept1944": rings low on the nose, the eyes in their upper half.
RING = dict(x=3.42, y=-1.25, d=2.15, r=2.08, wire=0.105)


def glasses(skin, wire, lens, box, lens_box):
    r = RING
    for side in (1, -1):
        # The rings follow the face a little round the sides.
        turn = math.radians(7) * side
        c = np.array([r["x"] * side, r["y"], r["d"]])
        ax, ay = np.array([math.cos(turn), 0, -math.sin(turn)]), np.array([0, math.cos(0.10), math.sin(0.10)])
        ring = [c + ax * math.cos(a) * r["r"] + ay * math.sin(a) * r["r"] for a in np.linspace(0, math.tau, 24, endpoint=False)]
        tube(wire, ring, r["wire"], box, 5, True)
        n = np.cross(ax, ay)
        v, uv = [c + n * 0.12], [((lens_box[0] + lens_box[2]) / 2, (lens_box[1] + lens_box[3]) / 2)]
        for a in np.linspace(0, math.tau, 20, endpoint=False):
            v.append(c + (ax * math.cos(a) + ay * math.sin(a)) * r["r"] * 0.99)
            uv.append((uv[0][0] + math.cos(a) * (lens_box[2] - lens_box[0]) * 0.49, uv[0][1] + math.sin(a) * (lens_box[3] - lens_box[1]) * 0.49))
        lens.add(v, [(0, k + 1, (k + 1) % 20 + 1) for k in range(20)], uv)
        # Hinge and arm: up to the top of the ear, round behind it.
        outer = c + ax * r["r"] * side
        ear = np.array([skin.ear[0] * side, skin.ear[1], skin.ear[2]])
        path = polyline([outer + np.array([0.02 * side, 0.15, 0]), outer + np.array([0.28 * side, 0.22, -0.25]),
                         outer * 0.55 + ear * 0.45 + np.array([0.25 * side, 0.0, 0]), ear, ear + np.array([0.12 * side, -0.9, -1.0]),
                         ear + np.array([-0.05 * side, -2.4, -1.45])], 1.1)
        for k in range(2, len(path) - 1):
            hit, normal = skin.close(path[k])
            out = (path[k] - hit) @ normal
            if out < 0.12 and abs(hit[0]) < abs(ear[0]) + 0.6 and path[k][2] > ear[2] - 0.2:
                path[k] = path[k] + normal * (0.12 - out)
        tube(wire, path, r["wire"] * 0.85, box, 5)
        tube(wire, [outer + np.array([-0.05 * side, 0.32, 0.03]), outer + np.array([0.05 * side, -0.05, 0.03])], 0.12, box, 6)
    # The bridge: a high arch that rests on the nose.
    a = np.array([r["x"] - r["r"] * 0.93, r["y"] + 0.62, r["d"] + 0.12])
    top, _ = skin.at(0, r["y"] + 0.95, 0.12)
    tube(wire, polyline([a, (a[0] * 0.55, top[1] + 0.05, max(top[2] - 0.05, a[2] + 0.25)), (0, top[1] + 0.1, max(top[2], a[2] + 0.3)),
                         (-a[0] * 0.55, top[1] + 0.05, max(top[2] - 0.05, a[2] + 0.25)), a * (-1, 1, 1)], 0.18), r["wire"], box, 6)


def card(soup, root, way, normal, length, width, box, lift=0.25, drop=0.0, steps=3, twist=0.0):
    """One strip of hairs from root along way, rising from the skin. box: its part of the hair picture, roots at v0."""
    way = way - normal * (way @ normal)
    way = way / np.linalg.norm(way)
    side = np.cross(way, normal)
    side = side * math.cos(twist) + normal * math.sin(twist)
    v, uv, n = [], [], []
    for k in range(steps + 1):
        t = k / steps
        c = root + way * length * t + normal * (lift * math.sin(min(1, t * 1.15) * math.pi * 0.62)) + np.array([0, -drop * t * t, 0])
        w = width * (1 - 0.35 * t * t)
        for s in (-1, 1):
            v.append(c + side * s * w / 2)
            uv.append((box[0] + (box[2] - box[0]) * (s + 1) / 2, box[1] + (box[3] - box[1]) * t))
            n.append(np.array([normal[0] * 0.7 + side[0] * s * 0.25, 0.30, 0.9]))  # one soft body of hair in the light
    n = [q / np.linalg.norm(q) for q in n]
    soup.add(v, [(2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2) for k in range(steps)], uv, n)
    soup.root += [tuple(root)] * len(v)


def moustache(skin, soup, boxes, seed=4):
    """Grey-white, thick at the philtrum, combed down and out, ends just past the corners of the mouth."""
    rng = np.random.default_rng(seed)
    # The dense part: a swelling strip that never gets lost in small pictures.
    N, M = 26, 4
    v, uv, n = [], [], []
    box = boxes[0]
    for i in range(N + 1):
        t = i / N * 2 - 1
        a = abs(t)
        for j in range(M + 1):
            s = j / M
            wide = 1.02 * (1 - 0.72 * a ** 2.2)
            x = t * 3.35
            y = -5.02 - a ** 1.6 * 0.42 - s * wide + 0.05 * math.sin(t * 40)
            root, normal = skin.at(x, y, 0.0)
            z = min(root[2], skin.lip + 0.62 - 0.1 * abs(x))
            v.append(np.array([x, y, z]) + normal * (0.05 + 0.30 * math.sin(math.pi * min(0.92, 0.25 + 0.7 * s)) * (1 - 0.6 * a * a)))
            way = np.array([normal[0] * 0.5 + t * 0.2, 0.30, 0.9])
            n.append(way / np.linalg.norm(way))
            uv.append((box[0] + (box[2] - box[0]) * (0.25 + 0.5 * ((i * 0.37) % 1)), box[1] + (box[3] - box[1]) * (0.04 + 0.42 * s)))
    soup.add(v, [(i * (M + 1) + j, i * (M + 1) + j + 1, (i + 1) * (M + 1) + j + 1, (i + 1) * (M + 1) + j) for i in range(N) for j in range(M)], uv, n)
    soup.root += [tuple(q) for q in v]
    rows = [(-4.75, 0.0, 24), (-5.0, 0.1, 30), (-5.3, 0.2, 34), (-5.6, 0.3, 32)]
    for y, back, count in rows:
        for k in range(count):
            t = (k + rng.uniform(0.1, 0.9)) / count * 2 - 1
            a = abs(t)
            x = t * (3.1 + back * 0.9)
            yy = y - a ** 1.6 * 0.42 + rng.normal(0, 0.07)
            root, normal = skin.at(x, yy, 0.02)
            while root[2] > skin.lip + 0.55 - 0.1 * abs(x) and yy > -6.2:  # that is the nose
                yy -= 0.12
                root, normal = skin.at(x, yy, 0.02)
            way = np.array([math.copysign(0.25 + 1.05 * a, t) if a > 0.05 else rng.uniform(-0.3, 0.3), -1.0, 0.1]) + rng.normal(0, 0.13, 3)
            length = rng.uniform(0.75, 1.25) * (1.05 - 0.25 * (1 - a)) * (0.75 if y < -5.4 else 1)
            card(soup, root, way, normal, length, rng.uniform(0.55, 0.85), boxes[rng.integers(len(boxes))],
                 lift=rng.uniform(0.20, 0.42) * (1.1 - 0.6 * a), twist=rng.normal(0, 0.14))


def brows(skin, soup, boxes, seed=5):
    rng = np.random.default_rng(seed)
    for side in (1, -1):
        for k in range(30):
            t = (k + rng.uniform(0, 1)) / 30
            x = 1.15 + 3.9 * t
            y = 1.22 + 0.22 * math.sin(min(1, t * 1.25) * math.pi * 0.55) - 0.75 * max(0, t - 0.6) ** 1.2 * 2 + rng.normal(0, 0.13)
            root, normal = skin.at(x * side, y, 0.0)
            way = np.array([side * (0.35 + 1.0 * t), 0.55 - 1.05 * t, 0.0]) + rng.normal(0, 0.2, 3)
            card(soup, root, way, normal, rng.uniform(0.32, 0.58), rng.uniform(0.26, 0.42), boxes[rng.integers(len(boxes))],
                 lift=rng.uniform(0.08, 0.2), steps=2, twist=rng.normal(0, 0.3))


def eye(soup, c, radius, box, look=0.0, rings=9, around=16):
    """Front half of an eye ball with a bulging cornea. The picture is a round map seen from the front."""
    v, uv, n = [], [], []
    mid = ((box[0] + box[2]) / 2, (box[1] + box[3]) / 2)
    for k in range(rings):
        a = math.radians(100) * k / (rings - 1)
        bulge = 0.055 * max(0.0, 1 - (a / 0.52) ** 2)
        for s in range(around if k else 1):
            w = math.tau * s / around
            d = np.array([math.sin(a) * math.cos(w), math.sin(a) * math.sin(w), math.cos(a)])
            v.append(np.array(c) + d * radius * (1 + bulge))
            n.append(d)
            far = k / (rings - 1) * 0.49
            uv.append((mid[0] + math.cos(w) * far * (box[2] - box[0]), mid[1] + math.sin(w) * far * (box[3] - box[1])))
    f = [(0, 1 + s, 1 + (s + 1) % around) for s in range(around)]
    for k in range(rings - 2):
        for s in range(around):
            a, b = 1 + k * around + s, 1 + k * around + (s + 1) % around
            f.append((a, a + around, b + around, b))
    soup.add(v, f, uv, n)
