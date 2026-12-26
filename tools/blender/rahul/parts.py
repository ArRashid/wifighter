"""Step 3: cuts head and forearms out of the sculpted body, makes eyes, teeth, face shape keys and the
texture space, and writes everything the painter needs. Args: <out.blend>. Works on s2_head.blend."""
import gzip
import json
import sys
sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from common import *

out, = args()
body, rig, eyes = (bpy.data.objects[n] for n in ("body", "rig", "eyes"))
mesh = body.data
co = points(mesh)
BONES = {b.name for b in rig.data.bones}
index_of = {g.index: g.name for g in body.vertex_groups}
in_group = {}
weights = []
for v in mesh.vertices:
    weights.append({index_of[g.group]: g.weight for g in v.groups if index_of[g.group] in BONES and g.weight > 0.001})
    for g in v.groups:
        in_group.setdefault(index_of[g.group], set()).add(v.index)
uv = np.array([d.uv[:] for d in mesh.uv_layers[0].data])
faces = [p for p in mesh.polygons if all(i in in_group["body"] for i in p.vertices)]


# --- The beard has a body of its own: the skin below the hair cards swells ---
import zones as Z
normal = np.array([v.normal[:] for v in mesh.vertices])
no_ear = np.zeros(len(co))
for i in in_group["ears"]:
    no_ear[i] = 1.0
grow = np.maximum(Z.beard(co, no_ear), 0.8 * Z.moustache(co))
front = Z.step(-0.075, -0.125, co[:, 1])
inside = np.array([i in in_group["body"] for i in range(len(co))])
swell = grow * inside * (0.0022 + 0.0036 * front * Z.step(1.492, 1.472, co[:, 2]))
co = co + normal * swell[:, None]
co[:, 2] -= grow * inside * 0.0035 * front * Z.step(1.483, 1.462, co[:, 2])
set_points(mesh, co)

# --- Tired, hooded lids: a part of the blink stays in the rest shape, and the balls sit deeper ---
def unit(name):
    field = np.zeros_like(co)
    with gzip.open(UNITS + name + ".target.gz", "rt") as file:
        for line in file:
            p = line.split()
            if p and p[0][0] != "#":
                x, y, z = (float(v) * 0.1 for v in p[1:4])
                field[int(p[0])] = (x, -z, y)
    return field


def two(name):
    return unit(name.replace("*", "left")) + unit(name.replace("*", "right"))


UNITS = mpfb("locationservice", "LocationService").get_mpfb_data("targets") + "/expression/units/caucasian/"
HOOD = Z.hood(co)[:, None]
co = co + two("eye-*-closure") * HOOD
BACK = 0.0026
for side in (1, -1):  # the lids lie on the ball, never in it
    b = points(eyes.data); b = b[b[:, 0] * side > 0]
    c, r = (b.min(0) + b.max(0)) / 2 + [0, BACK, 0], np.ptp(b[:, 0]) / 2
    d = co - c
    far = np.linalg.norm(d, axis=1)
    skin = inside & (far < r * 1.075) & (d[:, 1] < -0.15 * r)
    deep = {i for f in mesh.polygons for i in f.vertices} if False else None
    k = np.where(skin)[0]
    co[k] = c + d[k] / far[k][:, None] * (r * 1.045 + (far[k] - r * 0.95).clip(0) * 0.25)[:, None]
set_points(mesh, co)

# --- Islands of the MakeHuman texture ---
parent = {}


def find(a):
    while parent.setdefault(a, a) != a:
        parent[a] = parent[parent[a]]
        a = parent[a]
    return a


keys = {}
for p in faces:
    ks = [(mesh.loops[l].vertex_index, round(uv[l][0], 4), round(uv[l][1], 4)) for l in p.loop_indices]
    for k in ks[1:]:
        parent[find(ks[0])] = find(k)
    keys[p.index] = ks[0]
islands = {}
for p in faces:
    islands.setdefault(find(keys[p.index]), []).append(p.index)
info = []
for name, members in islands.items():
    loops = [l for f in members for l in mesh.polygons[f].loop_indices]
    vs = list({mesh.loops[l].vertex_index for l in loops})
    info.append((members, uv[loops].min(0), uv[loops].max(0), co[vs].min(0), co[vs].max(0)))
    print("ISLAND", len(members), uv[loops].min(0).round(3), uv[loops].max(0).round(3), co[vs].min(0).round(3), co[vs].max(0).round(3))


# --- New texture space of the head: the face gets most of the room ---
def monotone(x, xs, ys):
    """Smooth and rising through the points (Fritsch-Carlson)."""
    xs, ys = np.array(xs, float), np.array(ys, float)
    d = np.diff(ys) / np.diff(xs)
    m = np.r_[d[0], 2 * d[:-1] * d[1:] / (d[:-1] + d[1:]), d[-1]]
    i = np.clip(np.searchsorted(xs, x) - 1, 0, len(d) - 1)
    h = xs[i + 1] - xs[i]
    t = np.clip((x - xs[i]) / h, 0, 1)
    return ((2 * t**3 - 3 * t**2 + 1) * ys[i] + (t**3 - 2 * t**2 + t) * h * m[i] + (-2 * t**3 + 3 * t**2) * ys[i + 1]
            + (t**3 - t**2) * h * m[i + 1])


head_island = max(info, key=lambda i: (i[3][2] > 1.38) * len(i[0]))
print("HEAD", head_island[1:])
hu0, hu1 = head_island[1], head_island[2]


def head_uv(p):
    middle = (hu0[1] + hu1[1]) / 2
    x = monotone(p[:, 0], [hu0[0], 0.765, 0.80, 0.95, hu1[0]], [0.006, 0.23, 0.34, 0.90, 0.994])
    y = monotone(p[:, 1], [hu0[1], middle - 0.115, middle - 0.085, middle + 0.085, middle + 0.115, hu1[1]],
            [0.006, 0.20, 0.27, 0.73, 0.80, 0.994])
    return np.c_[x, y]


CUT = lambda p: p[2] > 1.405 + 0.25 * (p[1] + 0.09)  # hidden below the collar


def patch(p, low, high, box):
    return (p - low) / (high - low + 1e-9) * (np.array(box[2:]) - box[:2]) + box[:2]


chosen = []
SOCKET = points(eyes.data)[:, 1].mean() - 0.004
for members, a, b, _c, _d in info:
    is_head = members is head_island[0]
    for f in members:
        ring = list(mesh.polygons[f].vertices)
        if not is_head and not (all(CUT(co[i]) for i in ring) and abs(co[ring][:, 0]).max() < 0.12):
            continue
        if not is_head and len(members) > 2000:
            continue  # the neck is a piece of its own, see below
        c = co[ring].mean(0)
        if not is_head and len(members) == 293 and c[1] > SOCKET:
            continue  # behind the eyeball
        loops = list(mesh.polygons[f].loop_indices)
        if is_head:
            place = head_uv(uv[loops])
            old = uv[loops]
        else:
            place, old = None, uv[loops]
        chosen.append((ring, place, old, len(info) if is_head else id(members)))
small = {}
for ring, place, old, kind in chosen:
    if place is None:
        small.setdefault(kind, []).append(old)
boxes = {}
corner_boxes = [(0.935, 0.01, 0.995, 0.075), (0.935, 0.08, 0.995, 0.12), (0.905, 0.01, 0.93, 0.03), (0.905, 0.035, 0.93, 0.055)]
for (kind, olds), box in zip(sorted(small.items(), key=lambda i: -len(i[1])), corner_boxes):
    olds = np.vstack(olds)
    boxes[kind] = (olds.min(0), olds.max(0), box)
    print("SMALL", len(olds) // 4, box)


def make(name, chosen_faces, weight_of, parts=None):
    used = sorted({i for ring, _ in chosen_faces for i in ring})
    new = {i: k for k, i in enumerate(used)}
    data = bpy.data.meshes.new(name)
    data.from_pydata([co[i] for i in used], [], [[new[i] for i in ring] for ring, _ in chosen_faces])
    layer = data.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv", np.vstack([place for _, place in chosen_faces]).ravel())
    for f in data.polygons:
        f.use_smooth = True
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    for i in used:
        for bone, w in weight_of[i].items():
            (obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)).add([new[i]], w, "REPLACE")
    return obj, used


final = []
sources = []
for ring, place, old, kind in chosen:
    if place is None:
        low, high, box = boxes[kind]
        place = patch(old, low, high, box)
    final.append((ring, place))
    sources.append(old)
head, head_used = make("head", final, weights)
layer = head.data.uv_layers.new(name="old")
layer.data.foreach_set("uv", np.vstack(sources).ravel())

# --- Shape keys from the MakeHuman expression units ---
KEYS = {
    "blink": [("eye-*-closure", 1.0 - HOOD)],
    "mouth_open": [("mouth-open", 0.62), ("mouth-part-later", 0.3)],
    "smile": [("mouth-corner-puller", 1.25), ("eye-*-slit", 0.6), ("mouth-elevation", 0.2), ("mouth-part-later", 0.5)],
    "angry": [("eyebrows-*-down", 1.3), ("eye-*-slit", 0.75), ("nose-compression", 0.8), ("nose-*-dilatation", 0.8), ("mouth-compression", 0.3), ("mouth-depression", 1.1), ("mouth-upward-retraction", 0.75)],
    "wink": [("eye-left-closure", 1.0 - HOOD), ("mouth-corner-puller", 0.9), ("eye-left-slit", 0.4)],
    "pain": [("eye-*-closure", 0.5), ("eyebrows-*-inner-up", 0.7), ("mouth-open", 0.45), ("mouth-retraction", 0.7), ("mouth-upward-retraction", 0.6), ("nose-compression", 0.6)],
}
fields = {}
for key, list_of in KEYS.items():
    fields[key] = sum((two(n) if "*" in n else unit(n)) * w for n, w in list_of)
# By hand: brows that meet low over the nose, cheeks that rise with the smile.
BROW = np.array(Z.brow_line())
ax_, side_ = np.abs(co[:, 0]), np.sign(co[:, 0])
blob = lambda c, sx, sz: np.exp(-((ax_ - c[0]) / sx) ** 2 - ((co[:, 2] - c[2]) / sz) ** 2) * (co[:, 1] < -0.085)
low_, up_ = blob(BROW[0], 0.014, 0.012), blob(BROW[3], 0.013, 0.012)
fields["angry"] = fields["angry"] + np.c_[-side_ * low_ * 0.0030, -low_ * 0.0016, -low_ * 0.0034 + up_ * 0.0022]
cheek_ = blob([0.044, 0, 1.534], 0.017, 0.014)
fields["smile"] = fields["smile"] + np.c_[side_ * cheek_ * 0.0012, -cheek_ * 0.0032, cheek_ * 0.0036]
left_ = (co[:, 0] > 0) * 1.0
fields["wink"] = fields["wink"] * (0.35 + 0.65 * Z.step(-0.012, 0.012, co[:, 0]))[:, None] + np.c_[0 * cheek_, -cheek_ * left_ * 0.0025, cheek_ * left_ * 0.0036 - up_ * left_ * 0.0018]
head.shape_key_add(name="Basis")
base = co[head_used]
for key, field in fields.items():
    block = head.shape_key_add(name=key, from_mix=False)
    block.data.foreach_set("co", (base + field[head_used]).ravel())

# --- Eyes: own balls with a cornea; both share one picture ---
ball = points(eyes.data)
eye_box = (0.004, 0.4625, 0.079, 0.5375)  # in the notch of the hair, clear of the neck
verts, polys, uvs, eye_info = [], [], [], {}
GAZE = (math.cos(-0.10), math.sin(-0.10))  # a little down, to the middle of the narrow opening
for side in (1, -1):
    b = ball[ball[:, 0] * side > 0]
    centre = (b.min(0) + b.max(0)) / 2 + np.array([0, BACK, 0])
    r = np.ptp(b[:, 0]) / 2
    eye_info["l" if side > 0 else "r"] = [centre.tolist(), float(r)]
    start = len(verts)
    RINGS, AROUND = 11, 20
    for i in range(RINGS + 1):
        angle = i / RINGS * 1.75  # from the front to a little behind the middle
        for k in range(AROUND):
            t = math.tau * k / AROUND
            bulge = 1 + 0.075 * math.exp(-(angle / 0.42) ** 4)
            d = np.array([math.sin(angle) * math.cos(t), -math.cos(angle) * bulge, math.sin(angle) * math.sin(t)])
            d = np.array([d[0], d[1] * GAZE[0] + d[2] * GAZE[1], -d[1] * GAZE[1] + d[2] * GAZE[0]])
            verts.append(centre + d * r)
    reach = lambda v: ((v - centre) / r)
    for i in range(RINGS):
        for k in range(AROUND):
            q = [start + i * AROUND + k, start + i * AROUND + (k + 1) % AROUND, start + (i + 1) * AROUND + (k + 1) % AROUND, start + (i + 1) * AROUND + k]
            polys.append(q[::-1])
            for j in q[::-1]:
                ring_, at = (j - start) // AROUND, (j - start) % AROUND
                rad = ring_ / RINGS * 0.5
                t = math.tau * at / AROUND
                uvs.append((eye_box[0] + (0.5 + rad * math.cos(t)) * (eye_box[2] - eye_box[0]), eye_box[1] + (0.5 + rad * math.sin(t)) * (eye_box[3] - eye_box[1])))
data = bpy.data.meshes.new("eyeballs")
data.from_pydata(verts, [], polys)
data.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(uvs).ravel())
for f in data.polygons:
    f.use_smooth = True
balls = bpy.data.objects.new("eyeballs", data)
bpy.context.scene.collection.objects.link(balls)
balls.vertex_groups.new(name="head").add(range(len(verts)), 1.0, "REPLACE")

# --- Teeth: two rows along the gums, painted later ---
lip = json.load(open(WORK + "/fit/marks_now.json"))
line = (np.array(lip["13"]) + np.array(lip["14"])) / 2
tverts, tpolys, tuvs, lower = [], [], [], []
for row, (z0, z1, setback, v0, v1) in enumerate(((0.0105, 0.0002, 0.0110, 0.62, 0.99), (-0.0040, -0.0125, 0.0150, 0.38, 0.01))):
    start = len(tverts)
    N = 14
    for k in range(N + 1):
        a = (k / N - 0.5) * 2.5
        x, y = 0.0235 * math.sin(a), line[1] + setback + 0.030 * (1 - math.cos(a))
        for z in (z0, z1):
            tverts.append((x, y + (0.0015 if z == z0 and row == 0 else 0), line[2] + z)); lower.append(row)
    for k in range(N):
        i = start + 2 * k
        tpolys.append((i, i + 1, i + 3, i + 2) if row == 0 else (i + 2, i + 3, i + 1, i))
        q = [(k / N, v0), (k / N, v1), ((k + 1) / N, v1), ((k + 1) / N, v0)]
        tuvs += q if row == 0 else [q[3], q[2], q[1], q[0]]
teeth_box = (0.900, 0.965, 0.985, 0.995)
data = bpy.data.meshes.new("teeth")
data.from_pydata(tverts, [], tpolys)
data.uv_layers.new(name="UVMap").data.foreach_set("uv", patch(np.array(tuvs), np.zeros(2), np.ones(2), teeth_box).ravel())
teeth = bpy.data.objects.new("teeth", data)
bpy.context.scene.collection.objects.link(teeth)
teeth.vertex_groups.new(name="head").add(range(len(tverts)), 1.0, "REPLACE")
chin = np.argmin(np.linalg.norm(co - [0, -0.147, line[2] - 0.028], axis=1))
teeth.shape_key_add(name="Basis")
lower = np.array(lower)
for key, field in fields.items():
    teeth.shape_key_add(name=key, from_mix=False).data.foreach_set("co", (np.array(tverts) + lower[:, None] * field[chin]).ravel())
print("JAW MOVES", {k: (f[chin] * 1000).round(1) for k, f in fields.items()})

# --- Forearms and hands ---
elbow = {s: np.array(rig.data.bones[f"lowerarm_{s}"].head_local) for s in "lr"}
wrist = {s: np.array(rig.data.bones[f"hand_{s}"].head_local) for s in "lr"}
arm_faces, arm_old = [], []
for p in faces:
    ring = list(p.vertices)
    c = co[ring].mean(0)
    s = "l" if c[0] > 0 else "r"
    axis = wrist[s] - elbow[s]
    along = np.dot(c - elbow[s], axis) / axis.dot(axis)
    if along > -0.47 and abs(c[0]) > 0.22 and c[2] > 0.8:
        old = uv[list(p.loop_indices)].copy()
        # Both arms share one picture: the right one takes the place of the left.
        if s == "r":
            old[:, 0] = (0.7612 if old[:, 1].mean() > 0.3 else 1.1244) - old[:, 0]
        arm_faces.append((ring, patch(old, np.array([0.57, 0.011]), np.array([0.7635, 0.1965]), (0.01, 0.01, 0.62, 0.59)) if old[:, 1].mean() < 0.3
                else patch(old, np.array([0.515, 0.725]), np.array([0.77, 0.895]), (0.64, 0.01, 0.99, 0.51))))
        arm_old.append(old)
# hands and arms move into their own picture
hands, arms_ = [], []
arm, arm_used = make("arms", arm_faces, weights)
arm.data.uv_layers.new(name="old").data.foreach_set("uv", np.vstack(arm_old).ravel())
old = np.vstack(arm_old)
print("ARMS", len(arm_faces), old.min(0), old.max(0))
hist = [(round(float(a), 2), round(float(b), 2)) for a, b in sorted({(round(x, 1), round(y, 1)) for x, y in old})]
print(hist)
print("ARM UV", np.vstack([p for _r, p in arm_faces]).min(0), np.vstack([p for _r, p in arm_faces]).max(0))
# --- Neck and the open collar: round the neck, and down to the chest in front ---
NECK_BOX, NECK_Y = (0.02, 0.608, 0.98, 0.712), -0.022
big_ = max(info, key=lambda i: len(i[0]))[0]
neck_faces = []
for f in big_:
    ring = list(mesh.polygons[f].vertices)
    p = co[ring]
    if not (all(CUT(q) for q in p) and abs(p[:, 0]).max() < 0.12 or p[:, 1].max() < -0.03 and p[:, 2].min() > 1.33 and abs(p[:, 0]).max() < 0.048 + 0.6 * max(0.0, p[:, 2].min() - 1.352)):
        continue
    an = np.arctan2(p[:, 0], -(p[:, 1] - NECK_Y)) % math.tau
    an = (an + math.pi) % math.tau
    if an.max() - an.min() > math.pi:
        an = np.where(an < math.pi, an + math.tau, an)
    # Only as wide as the open collar shows: more would come through the shirt when he runs.
    neck_faces.append((ring, np.c_[NECK_BOX[0] + (NECK_BOX[2] - NECK_BOX[0]) * np.clip(an / math.tau, 0, 1), NECK_BOX[1] + (NECK_BOX[3] - NECK_BOX[1]) * np.clip((p[:, 2] - 1.28) / 0.19, 0, 1)]))
neck, neck_used = make("neck", neck_faces, weights)
print("HEADT neck", len(neck_faces))
whole = np.array([v.normal[:] for v in mesh.vertices])
neck.data.normals_split_custom_set_from_vertices([tuple(whole[i]) for i in neck_used])
for o in (head, arm, balls, teeth, neck):
    o.parent = rig
    m = o.modifiers.new("Armature", "ARMATURE"); m.object = rig
np.savez(WORK + "/fit/head_fields.npz", used=head_used, whole=whole[head_used], edge=np.array([i in set(neck_used) for i in head_used]), **{k: f[head_used] for k, f in fields.items()}, jaw=unit("mouth-open")[head_used])
np.savez(WORK + "/fit/body_all.npz", co=co, tights=sorted(in_group["helper-tights"]),
        faces=np.array([list(p.vertices) for p in mesh.polygons if len(p.vertices) == 4]), body=sorted(in_group["body"]))
json.dump({"eyes": eye_info, "eye_box": eye_box, "teeth_box": teeth_box}, open(WORK + "/fit/eyes.json", "w"))
for o in (head, arm, neck):
    m = o.data
    m.calc_loop_triangles()
    tri = np.array([t.loops[:] for t in m.loop_triangles])
    vi = np.array([l.vertex_index for l in m.loops])
    nor = np.array([v.normal[:] for v in m.vertices])
    used = head_used if o is head else arm_used if o is arm else neck_used
    ears = co[sorted(in_group["ears"])]
    ear = np.array([1.0 if i in in_group["ears"] and abs(co[i][0]) > 0.0735 else 0.0 for i in used])
    np.savez(f"{WORK}/fit/{o.name}_paint.npz", ear=ear, tri=tri, vi=vi, co=points(m), nor=nor,
            uv=np.array([d.uv[:] for d in m.uv_layers["UVMap"].data]), old=np.array([d.uv[:] for d in m.uv_layers["old" if "old" in m.uv_layers else "UVMap"].data]))
    if "old" in m.uv_layers:
        m.uv_layers.remove(m.uv_layers["old"])
print("HEADTRIS", len(head.data.polygons) * 2)
bpy.ops.wm.save_as_mainfile(filepath=out)
