"""Paints clothes (cloth_*, 2048) and skin of arms with the shoes (skin_*, 1024). venv python."""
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
for name in ("churidar_pants", "kurta", "jacket"):
    m, p = load(name, SIZE)
    cover |= m
    place[m] = p[m][:, :3]


def inside(b, grow=0.004):
    wide = 0.029 if b in (JACKET, LEG, SLEEVE) else grow  # these go round and need an overlap
    return (U > b[0] - wide) & (U < b[2] + wide) & (V > b[1] - grow) & (V < b[3] + grow)


def local(b):
    u = (U - b[0]) / (b[2] - b[0])
    return u % 1.0 if b in (JACKET, LEG, SLEEVE) else u, (V - b[1]) / (b[3] - b[1])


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
JACKET, LEG, SKIRT, SLEEVE = (0.03, 0.55, 0.635, 0.99), (0.70, 0.36, 0.96, 0.99), (0.01, 0.21, 0.66, 0.53), (0.70, 0.10, 0.96, 0.34)
COLLAR, COLLAR_2, BUTTON, SQUARE = (0.01, 0.15, 0.40, 0.19), (0.01, 0.10, 0.40, 0.14), (0.42, 0.10, 0.50, 0.18), (0.52, 0.08, 0.66, 0.20)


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


# --- Jacket: saffron tussar silk with slubs and a fine check of the weave ---
j = inside(JACKET) | inside(COLLAR) | inside((0.02, 0.02, 0.10, 0.06))
u, v = local(JACKET)
slub = 0.55 * weft + 0.45 * warp
saffron = rgb("cf6a1c")
silk = saffron * (1 + 0.115 * np.clip(slub, -1.6, 2)[..., None] * np.array([0.7, 1.0, 1.1]) + 0.03 * fine[..., None])
albedo[j] = silk[j]
rough[j] = (0.62 - 0.05 * slub)[j]
height[j] += (0.10 * slub)[j]
z = np.where(cover, place[..., 2], 1)
x, y = place[..., 0], place[..., 1]
pj = place / np.array([0.05, 0.05, 0.25])
wave = folds(place, [[9, 9, 2.0], [2, -2, 5], [3, 3, 1]], 1.0, 31) * step(1.30, 1.10, z) + folds(place, [[5, 3, 14], [3, 3, 4], [1, 5, 2]], 0.8, 41) * step(1.02, 0.90, z)
arm_pull = np.zeros_like(z)
for k, (dx, dz) in enumerate(((0.055, -0.035), (0.06, -0.075), (0.045, -0.115))):  # drag lines from the armhole to the chest
    line = [[0.158, -0.055, 1.26 + 0.01 * k], [0.158 - dx * 0.6, -0.12, 1.26 + dz * 0.45], [0.158 - dx * 1.5, -0.16, 1.26 + dz]]
    r, t = line_distance(np.stack([np.abs(x), y, z], -1), line)
    arm_pull += np.exp(-(r / 0.006) ** 2) * step(0, 0.2, t) * step(1, 0.4, t)
height[j] += (1.0 * wave + 1.3 * arm_pull)[j]
R = np.hypot(x, y)
front = np.minimum(u, 1 - u) * 1.12  # metres from the front edge
only = inside(JACKET, 0)
height[only] += (0.9 * step(0.0, 0.0015, np.where(u < 0.5, u * 1.12, 9)))[only] - 0.0
edge = np.where((u < 0.5) & only, np.abs(u * 1.12 - 0.001), 9)
albedo *= (1 - 0.55 * np.exp(-(np.where(only, np.minimum(u, 1 - u) * 1.12, 9) / 0.0016) ** 2))[..., None]
gold = rgb("8c4210")
stitch(only, np.where(u < 0.5, u * 1.12 - 0.026, 9), 0.0045, z, gold)
stitch(only, np.where(u > 0.5, (1 - u) * 1.12 - 0.026, 9), 0.0045, z, gold)
stitch(only, z - 0.812, 0.0045, u * 1.12, gold)
back_line = np.abs(u - 0.5) * 1.12
albedo *= (1 - 0.30 * np.exp(-(np.where(only, back_line, 9) / 0.0014) ** 2))[..., None]; height -= 0.5 * np.exp(-(np.where(only, back_line, 9) / 0.0014) ** 2)
for s in (0.245, 0.755):  # side seams
    d_ = np.where(only & (z < 1.24), np.abs(u - s) * 1.12, 9)
    albedo *= (1 - 0.30 * np.exp(-(d_ / 0.0014) ** 2))[..., None]; height -= 0.6 * np.exp(-(d_ / 0.0014) ** 2)
for cx in (0.105, -0.105):  # flap pockets low at the front
    d_ = np.where(only & (y < 0) & (np.abs(x - cx) < 0.058), np.abs(z - 0.945), 9)
    height += 0.8 * step(0.0, 0.004, np.where(d_ < 0.02, z - 0.945, -1)) * (d_ < 0.02) * step(0.02, 0.012, d_)
    albedo *= (1 - 0.6 * np.exp(-(d_ / 0.0013) ** 2))[..., None]
    stitch(only, np.where(np.abs(x - cx) < 0.058, z - 0.957, 9) + (y > 0) * 9, 0.0045, x, gold)
# button holes on the left side of the front
for zb in (1.375, 1.285, 1.195, 1.105, 1.015, 0.925):
    d_ = np.where(only & (np.minimum(u, 1 - u) * 1.12 < 0.05), np.hypot(x - 0.0065, z - zb), 9)
    occ *= 1 - 0.45 * np.exp(-((d_ - 0.008) / 0.006) ** 2)
u2, v2 = local(COLLAR)
c = inside(COLLAR, 0)
stitch(c, (v2 - 0.80) * 0.030, 0.0045, u2 * 0.5, gold); stitch(c, (v2 - 0.12) * 0.030, 0.0045, u2 * 0.5, gold)
dark = inside((0.02, 0.02, 0.10, 0.06)); albedo[dark] *= 0.42

# --- Kurta and churidar: cream cotton and white ---
k = inside(SLEEVE) | inside(SKIRT) | inside(COLLAR_2) | inside((0.12, 0.02, 0.20, 0.06))
cream = rgb("bfb5a0") * (1 + 0.035 * np.clip(slub, -2, 2)[..., None] + 0.018 * fine[..., None])
albedo[k] = cream[k]; height[k] += 0.055 * slub[k]; rough[k] = 0.62
s = inside(SKIRT, 0)
u3, v3 = local(SKIRT)
w3 = folds(np.stack([u3 * 1.4, v3 * 0.0 + u3, v3 * 0.475], -1), [[26, 0, 1.4], [0, 9, 1.0], [7, 0, 2.2]], 1.6, 51) + folds(place, [[6, 6, 9], [3, -3, 4], [2, 2, 2]], 0.6, 55)
height[s] += w3[s]
albedo *= (1 + 0.035 * np.clip(np.where(s, w3, 0), -1.5, 1))[..., None]
stitch(s, (v3 * 0.475) - 0.018, 0.004, u3 * 1.4, rgb("a2967b"))
sl = inside(SLEEVE, 0)
u4, v4 = local(SLEEVE)
w4 = folds(np.stack([u4 * 0.45, v4 * 0.40, u4 * 0], -1), [[5, 16, 0], [9, 3, 0], [2, 7, 0]], 1.9, 61) * step(0.05, 0.25, v4)
height[sl] += w4[sl]
albedo *= (1 + 0.03 * np.clip(np.where(sl, w4, 0), -1.5, 1))[..., None]
stitch(sl, v4 * 0.40 - 0.060, 0.004, u4 * 0.45, rgb("a2967b"))
u5, v5 = local(COLLAR_2)
c = inside(COLLAR_2, 0); stitch(c, (v5 - 0.85) * 0.04, 0.004, u5 * 0.5, rgb("a2967b"))
lining = inside((0.12, 0.02, 0.20, 0.06)); albedo[lining] *= 0.62
l = inside(LEG)
white = rgb("b9b5ad") * (1 + 0.022 * np.clip(slub, -2, 2)[..., None] + 0.014 * fine[..., None])
albedo[l] = white[l]; height[l] += 0.04 * slub[l]; rough[l] = 0.62
u6, v6 = local(LEG)
zz = 0.05 + v6 * 0.86
a6 = u6 * 2 * np.pi
# churi: rings of gathered cloth round the shin, closer towards the ankle
warped = zz + 0.010 * np.sin(a6 + 1) + 0.006 * np.sin(2 * a6 + zz * 30) + 0.006 * noise(np.stack([np.cos(a6) * 0.05, np.sin(a6) * 0.05, zz], -1), 0.05, 71)
low = step(0.40, 0.14, zz)
phase = 2 * np.pi * (np.interp(warped, [0.0, 0.12, 0.25, 0.42, 0.9], [0, 8.5, 15, 20, 24]))
patchy = 0.55 + 0.45 * noise(np.stack([np.cos(a6) * 0.05, np.sin(a6) * 0.05, zz], -1), (0.04, 0.04, 0.02), 73)
gather = (np.abs(np.sin(phase / 2)) ** 0.7 * 2 - 1) * low * patchy
bend_ = np.exp(-((zz - 0.515) / 0.05) ** 2) * np.sin(warped * 260) * patchy
height[l] += (2.4 * gather + 0.9 * bend_ + folds(np.stack([np.cos(a6) * 0.08, np.sin(a6) * 0.08, zz], -1), [[5, 5, 12], [3, -3, 5], [2, 2, 2]], 1.0, 75))[l]
occ[l] *= (1 - 0.30 * low * np.clip(-gather, 0, 1))[l]
albedo[l] *= (1 - 0.14 * low * np.clip(-gather, 0, 1))[l][:, None]

# --- Buttons, pocket square ---
b = inside(BUTTON)
u7, v7 = local(BUTTON)
r7 = np.hypot(u7 - 0.5, v7 - 0.5) * 2
wood = rgb("4a2411") * (1 + 0.25 * np.sin(r7 * 26))[..., None]
albedo[b] = wood[b]; rough[b] = 0.30; height[b] = 0
for du, dv in ((0.075, 0.075), (-0.075, 0.075), (0.075, -0.075), (-0.075, -0.075)):
    hole = np.exp(-(np.hypot(u7 - 0.5 - du, v7 - 0.5 - dv) / 0.035) ** 4) * b
    albedo *= (1 - 0.8 * hole)[..., None]
q = inside(SQUARE)
u8, v8 = local(SQUARE)
petals = np.sin(u8 * 34 + 3 * np.sin(v8 * 9)) * np.sin(v8 * 22 + 2 * np.sin(u8 * 12))
col = np.where((petals > 0.35)[..., None], rgb("e8b820"), np.where((petals < -0.35)[..., None], rgb("1d7a55"), rgb("1b3f8f")))
border = (v8 > 0.90) | (u8 < 0.04) | (u8 > 0.96)
col = np.where(border[..., None], rgb("f2efe4"), col)
albedo[q] = col[q]; rough[q] = 0.45; height[q] = (0.8 * np.sin(u8 * 40))[q]

cover_ = cv2.dilate(cover.astype(np.uint8), np.ones((5, 5))) > 0
scale = 1.12 / ((JACKET[2] - JACKET[0]) * SIZE)
normal = normal_map(cv2.GaussianBlur(height.astype(np.float32), (0, 0), 0.6), place, np.ones_like(cover), 1.0, scale)
save(WORK + "/tex/cloth_albedo.png", albedo)
save(WORK + "/tex/cloth_normal.png", normal)
save(WORK + "/tex/cloth_orm.png", np.stack([occ, rough, np.zeros_like(occ)], -1))

# ================= Arms and shoes =================
S = 1024
m, p = load("arms", S, ("old",))
P, N, OLD = p[..., :3], p[..., 3:6], p[..., 6:8]
im = cv2.cvtColor(cv2.imread(SKINS + "old_asian_male/old_lightskinned_male_diffuse2.png"), cv2.COLOR_BGR2RGB).astype(np.float32) / 255
at = np.stack([(1 - OLD[..., 1]) * 2048 - 0.5, OLD[..., 0] * 2048 - 0.5])
near = np.stack([map_coordinates(im[..., c], at, order=3, mode="nearest") for c in range(3)], -1)
wide = cv2.GaussianBlur(im, (0, 0), 60)
far = np.stack([map_coordinates(wide[..., c], at, order=1, mode="nearest") for c in range(3)], -1)
detail = np.clip(near / np.maximum(far, 0.05), 0.80, 1.22)
base = rgb("a87a5b") * detail ** np.array([0.75, 0.9, 0.95])
base *= (1 + 0.05 * clouds(P, 0.02, 3, 5) + 0.03 * noise(P, 0.0012, 6))[..., None]
base *= (1 - 0.18 * step(0.5, 0.75, clouds(P, 0.006, 2, 21)) * step(0, 0.5, clouds(P, 0.03, 2, 22)))[..., None]
hand = OLD[..., 1] < 0.3
h = (cv2.GaussianBlur(near.mean(-1).astype(np.float32), (0, 0), 0.7) - cv2.GaussianBlur(near.mean(-1).astype(np.float32), (0, 0), 6)) * np.where(hand, 5.0, 2.0)
h += 0.03 * noise(P, 0.0012, 6)
A = spread(np.clip(base, 0, 1), m)
R = np.full((S, S), 0.55)
H = np.where(m, h, 0)
yy, xx = np.meshgrid(np.arange(S), np.arange(S), indexing="ij")
U, V = (xx + 0.5) / S, 1 - (yy + 0.5) / S
b = V > 0.615
u, v = (U - 0.01) / 0.98, (V - 0.63) / 0.36
w = np.abs(v - 0.5) * 2
leather = rgb("1b1614") * (1 + 0.10 * noise(np.stack([u * 0.28, v * 0.2, v * 0], -1), 0.004, 81))[..., None]
sole = w > 0.83
leather = np.where(sole[..., None], rgb("0f0c0b"), leather)
seam = np.exp(-((u - (0.47 + 0.10 * (1 - w))) / 0.004) ** 2) + np.exp(-((w - 0.46) / 0.012) ** 2) * (u > 0.45) * (u < 0.86) + np.exp(-((w - 0.80) / 0.008) ** 2)
strap = step(0.40, 0.41, u) * step(0.475, 0.465, u) * (w < 0.62)
A[b] = (leather * (1 - 0.3 * np.clip(seam, 0, 1))[..., None])[b]
R[b] = np.where(sole, 0.8, 0.32 + 0.05 * noise(np.stack([u, v, v * 0], -1), 0.05, 82))[b]
H[b] = (-0.5 * seam + 0.7 * strap + 0.05 * noise(np.stack([u * 0.28, v * 0.2, v * 0], -1), 0.002, 83) + 0.5 * np.exp(-((u - 0.66) / 0.05) ** 2) * np.sin(u * 160) * (w < 0.6))[b]
n = normal_map(H.astype(np.float32), P, np.ones((S, S), bool), 1.0, 0.00028)
n = np.where((m | b)[..., None], n, [0.5, 0.5, 1])
save(WORK + "/tex/skin_albedo.png", A); save(WORK + "/tex/skin_normal.png", n)
save(WORK + "/tex/skin_orm.png", np.stack([np.ones((S, S)), R, np.zeros((S, S))], -1))
print("cloth painted")
