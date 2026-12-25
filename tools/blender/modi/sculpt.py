"""Step 2: shapes the head after the measured landmarks, then by hand. Args: <shape.json> <out.blend>.

First the MakeHuman targets that explain the measurements best, then a smooth warp for what is left,
then brushes. Eyes move as whole balls. Works on s1_base.blend.
"""
import glob
import gzip
import json
import sys
sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from common import *
from mathutils.bvhtree import BVHTree

shape, target_file = args()
body, rig, eyes = (bpy.data.objects[n] for n in ("body", "rig", "eyes"))
mesh = body.data
co = points(mesh)
ball = points(eyes.data)
TARGETS = mpfb("locationservice", "LocationService").get_mpfb_data("targets").replace("\\", "/")


def offsets(name):
    out = np.zeros_like(co)
    with gzip.open(f"{TARGETS}/{name}.target.gz", "rt") as file:
        for line in file:
            part = line.split()
            if part and part[0][0] != "#":
                x, y, z = (float(v) * 0.1 for v in part[1:4])
                out[int(part[0])] = (x, -z, y)
    return out


def both(name):
    folder, rest = name.split("/")
    return offsets(f"{folder}/l-{rest}") + offsets(f"{folder}/r-{rest}")


def names_of(vertex_group):
    k = body.vertex_groups[vertex_group].index
    return np.array([v.index for v in mesh.vertices if any(g.group == k for g in v.groups)])


# --- Forms the landmarks say nothing about ---
BY_HAND = {"ears/ear-scale-incr": 0.35, "ears/ear-lobe-incr": 0.6, "ears/ear-wing-incr": 0.25}
for name, amount in BY_HAND.items():
    co += (both(name) if name.startswith("ears") else offsets(name)) * amount

# --- Measured landmarks ---
data = json.load(open(shape))
raw, fitted = np.array(data["X0"]), np.array(data["X"])
in_body = set(names_of("body").tolist())
faces = [list(f.vertices) for f in mesh.polygons if all(i in in_body for i in f.vertices)]
first = points(mesh)
tree = BVHTree.FromPolygons([Vector(p) for p in first], faces)
OVAL = [10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109]
skip = set(OVAL[8:29])
marks, corner, weight, goal = [], [], [], []
for k in range(468):
    if k in skip:
        continue
    place, _n, face, far = tree.find_nearest(Vector(raw[k]))
    ids = faces[face][:4]
    w = 1 / (np.linalg.norm(first[ids] - np.array(place), axis=1) + 1e-5) ** 2
    marks.append(k); corner.append(ids); weight.append(w / w.sum()); goal.append(fitted[k])
corner, weight, goal = np.array(corner), np.array(weight), np.array(goal)


def at_marks(field):
    return (field[corner] * weight[:, :, None]).sum(1)


pool = []
for path in sorted(glob.glob(TARGETS + "/*/*.target.gz")):
    folder, name = path.replace("\\", "/").split("/")[-2:]
    name = name[:-10]
    if folder not in ("cheek", "chin", "eyes", "eyebrows", "nose", "forehead", "mouth", "head") or name.startswith("r-") \
            or name.endswith(("-in", "-out")) and "trans" in name and not name.startswith("l-") or "angle-in" in name or "angle-out" in name \
            or "eye-scale" in name:
        continue
    pool.append((f"{folder}/{name}", both(f"{folder}/{name[2:]}") if name.startswith("l-") else offsets(f"{folder}/{name}")))
A = np.array([at_marks(f).ravel() for _n, f in pool]).T * 1000
b = (goal - at_marks(co)).ravel() * 1000
x = np.zeros(A.shape[1])
gram, right = A.T @ A + np.eye(len(x)) * 40, A.T @ b
step = 1 / np.linalg.eigvalsh(gram).max()
for _ in range(20000):
    x = np.clip(x - step * (gram @ x - right), 0, 0.9)
print("before mm %.2f, after targets %.2f" % (np.abs(b).mean(), np.abs(b - A @ x).mean()))
print({pool[i][0]: round(float(x[i]), 2) for i in np.argsort(-x)[:26]})
for amount, (_name, field) in zip(x, pool):
    co += field * amount

# --- Smooth warp for the rest; the skull, ears and neck stay ---
head = names_of("head")
still = [i for i in head if first[i, 1] > raw[:, 1].max() + 0.035 or first[i, 2] < raw[152, 2] - 0.05]
still = still[::9]
P = np.vstack([at_marks(co), co[still]])
delta = np.vstack([goal - at_marks(co), np.zeros((len(still), 3))])


def kernel(a, b):
    d = np.linalg.norm(a[:, None] - b[None], axis=2)
    return np.exp(-(d / 0.022) ** 2) + 0.6 * np.exp(-(d / 0.055) ** 2)


K = kernel(P, P)
solve = np.linalg.solve(K + np.eye(len(P)) * 0.6, delta)
near = np.where((co[:, 2] > raw[152, 2] - 0.09))[0]
move = np.zeros_like(co)
for part in np.array_split(near, 30):
    move[part] = kernel(co[part], P) @ solve
co += move
print("left mm %.2f" % (np.linalg.norm(goal - at_marks(co), axis=1).mean() * 1000))

# --- Eyes go along as balls ---
RIGHT, LEFT = [33, 133, 159, 145, 158, 153, 160, 144], [263, 362, 386, 374, 385, 380, 387, 373]
where = {k: i for i, k in enumerate(marks)}
now, before = at_marks(co), at_marks(first)
for side, ring in ((-1, RIGHT), (1, LEFT)):
    ids = np.where(np.sign(ball[:, 0]) == side)[0]
    d = np.mean([now[where[k]] - before[where[k]] for k in ring], axis=0)
    ball[ids] += d
    print("eye", side, np.round(d * 1000, 1))

exec(open(__file__.replace("\\", "/").rsplit("/", 1)[0] + "/brushes.py").read())
set_points(mesh, co)
set_points(eyes.data, ball)
json.dump({str(k): list(map(float, now[i])) for k, i in where.items()}, open(WORK + "/fit/marks_now.json", "w"))
bpy.ops.wm.save_as_mainfile(filepath=target_file)
