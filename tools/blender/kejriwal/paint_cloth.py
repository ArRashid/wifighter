"""Paints clothes (cloth_*, 2048) and the skin of arms and feet with the sandals (skin_*, 1024). venv python."""
import sys
sys.path.insert(0, __file__.replace("\\", "/").rsplit("/", 1)[0])
from maps import *

SIZE = int(sys.argv[1]) if len(sys.argv) > 1 else 2048
SKINS = WORK + "/blender_user/extensions/.user/user_default/mpfb/data/skins/"


def load(name, size, extra=()):
    d = np.load(f"{WORK}/fit/{name}_paint.npz")
    mask, pic = raster(d["uv"], d["tri"], np.c_[d["co"][d["vi"]], d["nor"][d["vi"]]] if not extra else np.c_[d["co"][d["vi"]], d["nor"][d["vi"]], d["old"]], size)
    return mask, pic


yy, xx = np.meshgrid(np.arange(SIZE), np.arange(SIZE), indexing="ij")
U, V = (xx + 0.5) / SIZE, 1 - (yy + 0.5) / SIZE
albedo = np.ones((SIZE, SIZE, 3)) * 0.5
height = np.zeros((SIZE, SIZE))
rough = np.full((SIZE, SIZE), 0.85)
occ = np.ones((SIZE, SIZE))
cover, place = np.zeros((SIZE, SIZE), bool), np.zeros((SIZE, SIZE, 3), np.float32)
for name in ("trousers_pants", "shirt", "muffler"):
    m, p = load(name, SIZE)
    cover |= m
    place[m] = p[m][:, :3]


def inside(b, grow=0.004):
    wide = 0.029 if b in (TORSO, LEG, SLEEVE) else grow  # these go round and need an overlap
    return (U > b[0] - wide) & (U < b[2] + wide) & (V > b[1] - grow) & (V < b[3] + grow)


def local(b):
    u = (U - b[0]) / (b[2] - b[0])
    return u % 1.0 if b in (TORSO, LEG, SLEEVE) else u, (V - b[1]) / (b[3] - b[1])


rng = np.random.default_rng(8)


def threads(count, axis, seed, blur=3):
    """One value per thread, with slubs: thick places along the thread."""
    r = np.random.default_rng(seed)
    n = int(count)
    base = r.normal(0, 1, (n, 1)) * 0.45 + cv2.resize(r.normal(0, 1, (n, 60)).astype(np.float32), (SIZE, n), interpolation=cv2.INTER_CUBIC) * 0.7
    full = cv2.resize(base.astype(np.float32), (SIZE, SIZE), interpolation=cv2.INTER_NEAREST)
    return full if axis == 0 else full.T


weft, warp = threads(SIZE / 2.6, 0, 1), threads(SIZE / 2.6, 1, 2)
fine = rng.normal(0, 1, (SIZE, SIZE))
TORSO, LEG, SLEEVE = (0.03, 0.55, 0.635, 0.99), (0.70, 0.36, 0.96, 0.99), (0.70, 0.10, 0.96, 0.34)
HOOD, COIL, END_1, END_2 = (0.01, 0.24, 0.65, 0.53), (0.01, 0.13, 0.65, 0.23), (0.01, 0.015, 0.30, 0.12), (0.32, 0.015, 0.61, 0.12)
BUTTON, PEN, INSIDE, IN_LEG, POCKET = (0.68, 0.02, 0.74, 0.08), (0.76, 0.02, 0.80, 0.08), (0.81, 0.02, 0.85, 0.06), (0.86, 0.02, 0.90, 0.06), (0.91, 0.015, 0.985, 0.088)
HEM = 0.785


def stitch(where, distance, spacing, along, colour):
    """A sewn line: a dent with single stitches."""
    global albedo, height
    line = np.exp(-(distance / 0.0011) ** 2) * where
    dash = (np.sin(along / spacing * 2 * np.pi) > -0.3)
    height -= 0.30 * line
    albedo = albedo * (1 - 0.35 * (line * dash)[..., None]) + np.array(colour) * 0.35 * (line * dash)[..., None]


def folds(p, places, deep, seed):
    """Soft pulls in the cloth: thin long waves whose direction is given."""
    q = p @ np.array(places).T
    a = noise(np.stack([q[..., 0], q[..., 1], q[..., 2]], -1), 1.0, seed)
    b = noise(np.stack([q[..., 0], q[..., 1], q[..., 2]], -1), 0.5, seed + 1)
    return deep * (np.maximum(a, -0.2) * 0.8 + 0.4 * b)


z = np.where(cover, place[..., 2], 1)
x, y = place[..., 0], place[..., 1]
slub = 0.55 * weft + 0.45 * warp

# --- Shirt: light cotton with a fine blue check ---
def checked(a, b):
    """Colour of the cloth at a, b metres along its two threads."""
    line = lambda q, at, wide: np.exp(-((((q / 0.0160) % 1.0) - at) * 0.0160 / wide) ** 4)
    one = 0.80 * np.maximum(line(a, 0.30, 0.0013), 0.55 * line(a, 0.72, 0.0008))
    two = 0.80 * np.maximum(line(b, 0.30, 0.0013), 0.55 * line(b, 0.72, 0.0008))
    share = 1 - (1 - one * 0.62) * (1 - two * 0.62)
    return rgb("a0afc1") * (1 - share[..., None]) + rgb("34568c") * share[..., None]


u, v = local(TORSO)
j = inside(TORSO) | inside(POCKET)
R_ = 0.155  # mean radius of the trunk: turns the angle into metres
ang = np.arctan2(x, -(y + 0.02))  # 0 in front
behind = y > -0.02
ang = np.where(behind, np.sign(ang) * np.pi - ang, ang)  # each half from its own middle to the side seam
high = step(1.24, 1.34, z)
across = ang * 0.1528 * (1 - high) + x * 1.06 * high
upward = z + 0.75 * np.where(behind, 0.055 - y, y + 0.095) * step(1.33, 1.41, z)
albedo[j] = checked(across + 0.0009 * noise(place, 0.03, 91), upward + 0.0009 * noise(place, 0.03, 92))[j]
sl = inside(SLEEVE)
u4, v4 = local(SLEEVE)
albedo[sl] = checked(u4 * 21 * 0.0160, v4 * 0.40)[sl]
both_ = j | sl
albedo[both_] *= (1 + 0.035 * np.clip(slub, -2, 2) + 0.016 * fine)[both_][:, None]
rough[both_] = 0.66; height[both_] += 0.05 * slub[both_]
wave = folds(place, [[9, 9, 2.0], [2, -2, 5], [3, 3, 1]], 1.3, 31) * step(1.30, 1.10, z) + folds(place, [[5, 3, 14], [3, 3, 4], [1, 5, 2]], 1.0, 41) * step(1.02, 0.90, z)
pulls = np.zeros_like(z)
for k, (dx, dz) in enumerate(((0.055, -0.035), (0.06, -0.075), (0.045, -0.115))):  # drag lines from the armhole to the chest
    line = [[0.158, -0.055, 1.26 + 0.01 * k], [0.158 - dx * 0.6, -0.12, 1.26 + dz * 0.45], [0.158 - dx * 1.5, -0.16, 1.26 + dz]]
    r, t = line_distance(np.stack([np.abs(x), y, z], -1), line)
    pulls += np.exp(-(r / 0.006) ** 2) * step(0, 0.2, t) * step(1, 0.4, t)
height[j] += (wave + 1.4 * pulls)[j]
albedo[j] *= (1 + 0.04 * np.clip(wave, -1.5, 1))[j][:, None]
w4 = folds(np.stack([u4 * 0.45, v4 * 0.40, u4 * 0], -1), [[5, 16, 0], [9, 3, 0], [2, 7, 0]], 2.0, 61) * step(0.05, 0.25, v4)
height[sl] += w4[sl]
albedo *= (1 + 0.04 * np.clip(np.where(sl, w4, 0), -1.5, 1))[..., None]
thread = rgb("73869f")
only = inside(TORSO, 0)
stitch(only, np.where(u < 0.5, u * 1.05 - 0.028, 9), 0.004, z, thread)  # button strip
stitch(only, np.where(u > 0.5, (1 - u) * 1.05 - 0.004, 9), 0.004, z, thread)
albedo *= (1 - 0.50 * np.exp(-(np.where(only, np.minimum(u, 1 - u) * 1.05, 9) / 0.0014) ** 2))[..., None]
height[only] += (0.8 * step(0.0, 0.0015, np.where(u < 0.5, u * 1.05, 9)))[only]
stitch(only, z - HEM - 0.014, 0.004, u * 1.05, thread)
stitch(sl, v4 * 0.40 - 0.071 - 0.022, 0.004, u4 * 0.45, thread)
for s in (0.245, 0.755):  # side seams
    d_ = np.where(only & (z < 1.24), np.abs(u - s) * 1.05, 9)
    albedo *= (1 - 0.25 * np.exp(-(d_ / 0.0014) ** 2))[..., None]; height -= 0.6 * np.exp(-(d_ / 0.0014) ** 2)
d_ = np.where(only & (y > 0) & (np.abs(x) < 0.17), np.abs(z - 1.335), 9)  # yoke
stitch(only, d_, 0.004, x, thread); height -= 0.5 * np.exp(-(d_ / 0.0016) ** 2)
# pocket: PX, PZ, PW, PH as in cloth.py
px, pz, pw, ph = 0.092, 1.262, 0.098, 0.115
off = np.maximum(np.abs(x - px) - pw / 2, np.maximum(z - pz, pz - ph - z))
near_ = only & (y < 0) & (np.abs(off) < 0.012)
pk = inside(POCKET, 0)
stitch(pk, np.where(np.abs(off) < 0.02, off + 0.005, 9), 0.004, x + z, thread)
albedo *= (1 - 0.35 * np.exp(-(np.where(near_, off, 9) / 0.0013) ** 2))[..., None]
occ *= 1 - 0.3 * np.exp(-(np.where(near_, off - 0.001, 9) / 0.003) ** 2)
stitch(pk, z - pz + 0.022, 0.004, x, thread)
for zb in (1.270, 1.185, 1.100, 1.015, 0.930):
    d_ = np.where(only & (np.minimum(u, 1 - u) * 1.05 < 0.05), np.hypot(x - 0.0065, z - zb), 9)
    occ *= 1 - 0.40 * np.exp(-((d_ - 0.006) / 0.004) ** 2)
q = inside(INSIDE); albedo[q] = rgb("8d97a3")

# --- Trousers: dark grey cotton with a crease ---
l = inside(LEG) | inside(IN_LEG)
twill = np.sin((xx + yy) * 2 * np.pi / 5.0)
albedo[l] = (rgb("2f3238") * (1 + 0.06 * np.clip(slub, -2, 2) + 0.05 * twill + 0.03 * fine)[..., None])[l]
height[l] += (0.05 * slub + 0.03 * twill)[l]; rough[l] = 0.74
u6, v6 = local(LEG)
zz = 0.05 + v6 * 0.86
a6 = u6 * 2 * np.pi
lp = np.stack([np.cos(a6) * 0.08, np.sin(a6) * 0.08, zz], -1)
w6 = folds(lp, [[5, 5, 12], [3, -3, 5], [2, 2, 2]], 1.5, 75) * (0.5 + 0.8 * step(0.22, 0.05, zz) + 0.8 * np.exp(-((zz - 0.50) / 0.07) ** 2))
height[l] += w6[l]
albedo[l] *= (1 + 0.08 * np.clip(w6, -1.5, 1.2))[l][:, None]
only = inside(LEG, 0)
for s in (0.25, 0.75):  # pressed crease in front and behind
    d_ = np.where(only & (zz < 0.72), np.abs(u6 - s) * 0.45, 9)
    height += 1.2 * np.exp(-(d_ / 0.0035) ** 2); albedo *= (1 + 0.10 * np.exp(-(d_ / 0.002) ** 2))[..., None]
stitch(only, zz - 0.086, 0.004, u6 * 0.45, rgb("1d1f23"))
albedo[inside(IN_LEG)] *= 0.6

# --- Muffler: grey wool, knitted; darker bands near the ends ---
wool, dark_wool = rgb("8b8883"), rgb("4a4a4e")


def knit(a, b, wide=0.0052, high=0.0040):
    """Height of plain knitting, 0..1: columns of small V. `a` across the columns, `b` along them, metres."""
    c_ = (a / wide) % 1.0
    leg = np.abs(c_ - 0.5) * 2  # 0 in the middle of the V, 1 between the columns
    row = (b / high + leg * 0.75) % 1.0
    loop_ = np.sin(np.pi * row) ** 0.8
    body_ = np.sqrt(np.clip(1 - ((np.abs(c_ - 0.25) if True else 0) * 0 + (np.abs((c_ * 2) % 1.0 - 0.5) * 2) ** 2.2), 0, 1))
    return body_ * (0.35 + 0.65 * loop_)


def woollen(where, a, b, colour, seed, slant=0.0):
    global albedo, height
    k_ = knit(a, b)
    rib = 0.5 + 0.5 * np.cos(2 * np.pi * (a + slant) / 0.0312)  # broad ribs
    fuzz = cv2.GaussianBlur(np.random.default_rng(seed).normal(0, 1, (SIZE, SIZE)).astype(np.float32), (0, 0), 0.8) * 2
    height[where] += (1.05 * k_ + 0.9 * rib)[where]
    heather = noise(np.stack([a, b, a * 0], -1), (0.0025, 0.004, 1), seed) * 0.10 + clouds(np.stack([a, b, a * 0], -1), 0.02, 3, seed + 1) * 0.05
    albedo[where] = (colour * ((0.62 + 0.46 * k_) * (0.90 + 0.13 * rib) * (1 + heather + 0.035 * fuzz))[..., None])[where]
    rough[where] = 0.90
    occ[where] = (0.70 + 0.30 * k_)[where]


uh, vh = local(HOOD)
woollen(inside(HOOD), vh * 0.33, uh * 0.55, wool * np.ones((SIZE, SIZE, 1)), 201, 0.055 * np.sin(2 * np.pi * uh + 0.7) * step(0.1, 0.6, vh))
uc, vc = local(COIL)
woollen(inside(COIL), (vc % 0.5) * 2 * 0.156, uc * 0.52, wool * np.ones((SIZE, SIZE, 1)), 203)
for bx, long_, seed in ((END_1, 0.235, 205), (END_2, 0.125, 207)):
    ue, ve = local(bx)
    e_ = ue * long_  # metres from the fringe
    band = np.maximum(step(0.018, 0.021, e_) * step(0.040, 0.037, e_), np.maximum(step(0.047, 0.049, e_) * step(0.056, 0.054, e_), step(0.063, 0.065, e_) * step(0.072, 0.070, e_)))[..., None]
    woollen(inside(bx), ve * 0.094, e_, wool * (1 - band) + dark_wool * band, seed)

# --- Buttons, pen ---
b = inside(BUTTON)
u7, v7 = local(BUTTON)
r7 = np.hypot(u7 - 0.5, v7 - 0.5) * 2
albedo[b] = (rgb("d9dce0") * (1 - 0.2 * step(0.55, 0.7, r7) * step(0.9, 0.75, r7))[..., None])[b]; rough[b] = 0.32; height[b] = 0
for du, dv in ((0.075, 0.075), (-0.075, 0.075), (0.075, -0.075), (-0.075, -0.075)):
    hole = np.exp(-(np.hypot(u7 - 0.5 - du, v7 - 0.5 - dv) / 0.035) ** 4) * b
    albedo *= (1 - 0.7 * hole)[..., None]
p_ = inside(PEN)
u8, v8 = local(PEN)
albedo[p_] = np.where((v8 > 0.62)[..., None], rgb("1656a8"), rgb("cfd8e2"))[p_]; rough[p_] = 0.28; height[p_] = 0

cover_ = cv2.dilate(cover.astype(np.uint8), np.ones((5, 5))) > 0
scale = 1.0 / ((TORSO[2] - TORSO[0]) * SIZE)
normal = normal_map(cv2.GaussianBlur(height.astype(np.float32), (0, 0), 0.6), place, np.ones_like(cover), 1.0, scale)
save(WORK + "/tex/cloth_albedo.png", albedo)
save(WORK + "/tex/cloth_normal.png", normal)
save(WORK + "/tex/cloth_orm.png", np.stack([occ, rough, np.zeros_like(occ)], -1))

# ================= Arms, feet and sandals =================
S = 1024
m, p = load("arms", S, ("old",))
P, N, OLD = p[..., :3], p[..., 3:6], p[..., 6:8]
im = cv2.cvtColor(cv2.imread(SKINS + "old_asian_male/old_lightskinned_male_diffuse2.png"), cv2.COLOR_BGR2RGB).astype(np.float32) / 255
at = np.stack([(1 - OLD[..., 1]) * 2048 - 0.5, OLD[..., 0] * 2048 - 0.5])
near = np.stack([map_coordinates(im[..., c], at, order=3, mode="nearest") for c in range(3)], -1)
wide = cv2.GaussianBlur(im, (0, 0), 60)
far = np.stack([map_coordinates(wide[..., c], at, order=1, mode="nearest") for c in range(3)], -1)
detail = np.clip(near / np.maximum(far, 0.05), 0.80, 1.22)
SKIN = rgb("946b4d")  # as in paint_face.py
base = SKIN * detail ** np.array([0.75, 0.9, 0.95])
base *= (1 + 0.05 * clouds(P, 0.02, 3, 5) + 0.03 * noise(P, 0.0012, 6))[..., None]
base *= (1 - 0.06 * step(0.5, 0.75, clouds(P, 0.006, 2, 21)) * step(0, 0.5, clouds(P, 0.03, 2, 22)))[..., None]
hand = OLD[..., 1] < 0.3
h = (cv2.GaussianBlur(near.mean(-1).astype(np.float32), (0, 0), 0.7) - cv2.GaussianBlur(near.mean(-1).astype(np.float32), (0, 0), 6)) * np.where(hand, 5.0, 2.0)
h += 0.03 * noise(P, 0.0012, 6)
A = spread(np.clip(base, 0, 1), m)
R = np.full((S, S), 0.55)
H = np.where(m, h, 0)
yy, xx = np.meshgrid(np.arange(S), np.arange(S), indexing="ij")
U, V = (xx + 0.5) / S, 1 - (yy + 0.5) / S
m2, p2 = load("feet", S, ("old",))
P2, OLD2 = p2[..., :3], p2[..., 6:8]
at = np.stack([(1 - OLD2[..., 1]) * 2048 - 0.5, OLD2[..., 0] * 2048 - 0.5])
near = np.stack([map_coordinates(im[..., c], at, order=3, mode="nearest") for c in range(3)], -1)
far = np.stack([map_coordinates(wide[..., c], at, order=1, mode="nearest") for c in range(3)], -1)
foot = SKIN * 0.94 * np.clip(near / np.maximum(far, 0.05), 0.72, 1.25) ** np.array([0.75, 0.9, 0.95])
foot *= (1 + 0.05 * clouds(P2, 0.02, 3, 5) + 0.03 * noise(P2, 0.0012, 6))[..., None]
A = np.where((V > 0.615)[..., None], spread(np.clip(foot, 0, 1), m2), A)
grey_ = near.mean(-1).astype(np.float32)
H = np.where(m2, (cv2.GaussianBlur(grey_, (0, 0), 0.7) - cv2.GaussianBlur(grey_, (0, 0), 6)) * 4.0, H)
b = (U > 0.63) & (V > 0.52) & (V < 0.615)
u, v = (U - 0.64) / 0.35, (V - 0.53) / 0.08
leather = rgb("1d1815") * (1 + 0.12 * noise(np.stack([u * 0.28, v * 0.1, v * 0], -1), 0.004, 81))[..., None]
leather = np.where((v < 0.32)[..., None], rgb("0f0d0c"), np.where((v < 0.52)[..., None], rgb("33261d"), leather))
A[b] = leather[b]; R[b] = np.where(v < 0.32, 0.8, 0.42)[b]
H[b] = (0.05 * noise(np.stack([u * 0.28, v * 0.1, v * 0], -1), 0.002, 83))[b]
P = np.where(m2[..., None], P2, P); m = m | m2
n = normal_map(H.astype(np.float32), P, np.ones((S, S), bool), 1.0, 0.00028)
n = np.where((m | b)[..., None], n, [0.5, 0.5, 1])
save(WORK + "/tex/skin_albedo.png", A); save(WORK + "/tex/skin_normal.png", n)
save(WORK + "/tex/skin_orm.png", np.stack([np.ones((S, S)), R, np.zeros((S, S))], -1))
print("cloth painted")
