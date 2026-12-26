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
for name in ("pants", "tshirt"):
    m, p = load(name, SIZE)
    cover |= m
    place[m] = p[m][:, :3]


def inside(b, grow=0.004):
    wide = 0.029 if b in (SHIRT, LEG, SLEEVE) else grow  # these go round and need an overlap
    return (U > b[0] - wide) & (U < b[2] + wide) & (V > b[1] - grow) & (V < b[3] + grow)


def local(b):
    u = (U - b[0]) / (b[2] - b[0])
    return u % 1.0 if b in (SHIRT, LEG, SLEEVE) else u, (V - b[1]) / (b[3] - b[1])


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
SHIRT, LEG, SLEEVE = (0.03, 0.50, 0.66, 0.99), (0.70, 0.02, 0.97, 0.99), (0.03, 0.20, 0.36, 0.46)
COLLAR, POCKET, BUTTON = (0.40, 0.36, 0.66, 0.46), (0.40, 0.20, 0.52, 0.34), (0.55, 0.22, 0.61, 0.28)
IN_SHIRT, IN_PANTS = (0.02, 0.02, 0.10, 0.18), (0.12, 0.02, 0.22, 0.18)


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


HEM = 0.835
place = spread(place, cover)  # no step in the folds where a sleeve begins
slub = 0.55 * weft + 0.45 * warp
z = np.where(cover, place[..., 2], 1)
x, y = place[..., 0], place[..., 1]
# --- Polo shirt: white cotton with the small grain of pique. The whole shirt lies left of u = 0.68 in the picture ---
c = inside(SHIRT) | inside(SLEEVE) | inside(COLLAR) | inside(IN_SHIRT)
white = rgb("cfcfce") * (1 + 0.010 * np.clip(slub, -2, 2)[..., None] + 0.008 * fine[..., None])
yy_, xx_ = np.meshgrid(np.arange(SIZE), np.arange(SIZE), indexing="ij")
pique = np.sin(xx_ * 2 * np.pi / 5.2) * np.sin(yy_ * 2 * np.pi / 5.2)
albedo[c] = white[c]; rough[c] = 0.80; height[c] += (0.035 * pique + 0.02 * slub)[c]
b = inside(SHIRT); only = inside(SHIRT, 0)
u, v = local(SHIRT)
low = step(1.10, 0.90, z)
wave = folds(place, [[9, 9, 2.0], [2, -2, 5], [3, 3, 1]], 0.9, 31) * step(1.36, 1.15, z) + folds(place, [[5, 3, 13], [3, 3, 4], [1, 5, 2]], 1.6, 41) * low + folds(place, [[2, 2, 9], [5, -4, 3], [1, 1, 2]], 1.0, 45)
pulls = np.zeros_like(z)
for k, (dx, dz) in enumerate(((0.055, -0.030), (0.065, -0.065), (0.050, -0.105), (0.035, -0.150))):  # from the armpit over the chest
    for back in (1, -1):
        line = [[0.165, -0.055 * back, 1.255 + 0.012 * k], [0.165 - dx * 0.6, -0.115 * back, 1.255 + dz * 0.45], [0.165 - dx * 1.6, -0.15 * back, 1.255 + dz]]
        r, t = line_distance(np.stack([np.abs(x), y, z], -1), line)
        pulls += np.exp(-(r / 0.010) ** 2) * step(0, 0.2, t) * step(1, 0.4, t)
form = 3.6 * wave + 0.0 * pulls
height[b] += form[b]
albedo *= (1 + 0.030 * np.clip(np.where(b, form * 0.4, 0), -1.8, 0.8))[..., None]
grey_ = rgb("9a9a98")
stitch(only, z - (HEM - 0.010 * np.cos(4 * np.pi * u)) - 0.018, 0.004, u * 1.1, grey_)
front = np.where(only & (y < 0), np.abs(x), 9)
placket = step(0.0165, 0.0150, front) * step(1.262, 1.264, z) * only  # the strip with the buttons
height += 1.1 * placket
edge = np.exp(-((front - 0.0160) / 0.0012) ** 2) * (z > 1.263) + np.exp(-((z - 1.2625) / 0.0012) ** 2) * (front < 0.016)
albedo *= (1 - 0.26 * edge * only)[..., None]
stitch(only & (z > 1.266), front - 0.0125, 0.004, z, grey_); stitch(only & (front < 0.0125), z - 1.268, 0.004, x, grey_)
stitch(only & (front < 0.0125), z - 1.279, 0.004, x, grey_)
mid = np.exp(-((np.where(only & (y < 0), x, 9) - 0.013) / 0.0009) ** 2) * (z > 1.279)
for s_ in (0.25, 0.75):  # side seams
    d_ = np.where(only & (z < 1.22), np.abs(u - s_) * 1.1, 9)
    albedo *= (1 - 0.12 * np.exp(-(d_ / 0.0014) ** 2))[..., None]; height -= 0.5 * np.exp(-(d_ / 0.0014) ** 2)
sl = inside(SLEEVE); sl0 = inside(SLEEVE, 0)
u4, v4 = local(SLEEVE)
w4 = folds(np.stack([u4 * 0.42, v4 * 0.28, u4 * 0], -1), [[5, 16, 0], [9, 3, 0], [2, 7, 0]], 1.9, 61)
height[sl] += 1.8 * w4[sl]; albedo *= (1 + 0.028 * np.clip(np.where(sl, w4, 0), -1.5, 0.8))[..., None]
end = (v4 * 0.28) - 0.0055  # metres from the edge of the sleeve
rib = sl0 & (end < 0.022)
height[rib] = (0.30 * np.sin(u4 * 2 * np.pi * 150))[rib]
albedo *= (1 - 0.14 * np.exp(-((np.where(sl0, end, 9) - 0.022) / 0.0014) ** 2))[..., None]
k = inside(COLLAR); u5, v5 = local(COLLAR)
height[k] = (0.22 * np.sin(u5 * 2 * np.pi * 170))[k]
stitch(inside(COLLAR, 0), (v5 - 0.94) * 0.075, 0.004, u5 * 0.5, grey_)
albedo[k] *= 1.02
lining = inside(IN_SHIRT); albedo[lining] *= 0.72
q = inside(BUTTON); u7, v7 = local(BUTTON)
r7 = np.hypot(u7 - 0.5, v7 - 0.5) * 2
albedo[q] = (rgb("e4e2dc") * (1 - 0.18 * np.exp(-((r7 - 0.72) / 0.1) ** 2))[..., None])[q]; rough[q] = 0.35; height[q] = 0
for du, dv in ((0.08, 0.08), (-0.08, 0.08), (0.08, -0.08), (-0.08, -0.08)):
    albedo *= (1 - 0.6 * np.exp(-(np.hypot(u7 - 0.5 - du, v7 - 0.5 - dv) / 0.045) ** 4) * q)[..., None]

# --- Trousers: dark blue-grey cotton, cargo pockets at the outside of the thighs ---
l = inside(LEG) | inside(IN_PANTS)
twill = np.sin((xx_ + yy_) * 2 * np.pi / 4.6)
navy = rgb("23272f") * (1 + 0.10 * np.clip(slub, -2, 2)[..., None] + 0.05 * twill[..., None])
albedo[l] = navy[l]; rough[l] = 0.82; height[l] += (0.03 * twill + 0.03 * slub)[l]
u6, v6 = local(LEG)
zz = 0.03 + v6 * 0.97
a6 = u6 * 2 * np.pi
w6 = folds(np.stack([np.cos(a6) * 0.08, np.sin(a6) * 0.08, zz], -1), [[5, 5, 12], [3, -3, 5], [2, 2, 2]], 1.6, 75)
knee = np.exp(-((zz - 0.50) / 0.075) ** 2) * noise(np.stack([np.cos(a6) * 0.03, np.sin(a6) * 0.03, zz], -1), (0.03, 0.03, 0.012), 73) * 2.2
ankle = step(0.24, 0.08, zz) * noise(np.stack([np.cos(a6) * 0.04, np.sin(a6) * 0.04, zz], -1), (0.05, 0.05, 0.014), 74) * 2.6
form = 2.0 * w6 + 1.6 * knee + 1.6 * ankle
leg = inside(LEG)
height[leg] += form[leg]
albedo *= (1 + 0.10 * np.clip(np.where(leg, form * 0.55, 0), -1.5, 1.5))[..., None]
thread = rgb("4a5262")
side = ((u6 - 0.5 + 0.5) % 1.0 - 0.5) * 0.50  # metres from the outer seam, see leg_uv
stitch(leg, side, 0.0045, zz, thread)
px, pz = np.abs(side), zz - 0.60
pocket = step(0.076, 0.073, px) * step(0.088, 0.085, np.abs(pz)) * leg
flap = step(0.080, 0.077, px) * step(0.044, 0.047, pz) * step(0.100, 0.097, pz) * leg
height += 1.5 * pocket + 1.6 * flap
rim_ = np.exp(-((np.maximum(px - 0.0745, np.abs(pz) - 0.0865)) / 0.0018) ** 2) * leg
rim2 = (np.exp(-((pz - 0.0455) / 0.002) ** 2) * (px < 0.08)) * leg
albedo *= (1 - 0.45 * np.clip(rim_ + rim2, 0, 1))[..., None]; occ *= 1 - 0.3 * np.clip(rim_ + rim2, 0, 1)
stitch(leg & (px < 0.073) & (np.abs(pz) < 0.085), np.minimum(0.070 - px, 0.082 - np.abs(pz)), 0.0045, zz + side, thread)
stitch(leg & (px < 0.077) & (pz > 0.047) & (pz < 0.1), pz - 0.052, 0.0045, side, thread)
stitch(leg, zz - 0.062, 0.0045, u6 * 0.5, thread)
albedo[inside(IN_PANTS)] *= 0.55

scale = 1.10 / ((SHIRT[2] - SHIRT[0]) * SIZE)
normal = normal_map(cv2.GaussianBlur(height.astype(np.float32), (0, 0), 0.6), place, np.ones_like(cover), 1.0, scale)
save(WORK + "/tex/cloth_albedo.png", albedo)
save(WORK + "/tex/cloth_normal.png", normal)
save(WORK + "/tex/cloth_orm.png", np.stack([occ, rough, np.zeros_like(occ)], -1))

# ================= Arms, neck, shoes and the band =================
S = 1024
m, p = load("arms", S, ("old",))
P, N, OLD = p[..., :3], p[..., 3:6], p[..., 6:8]
im = cv2.cvtColor(cv2.imread(SKINS + "old_asian_male/old_lightskinned_male_diffuse2.png"), cv2.COLOR_BGR2RGB).astype(np.float32) / 255
at = np.stack([(1 - OLD[..., 1]) * 2048 - 0.5, OLD[..., 0] * 2048 - 0.5])
near = np.stack([map_coordinates(im[..., c], at, order=3, mode="nearest") for c in range(3)], -1)
wide = cv2.GaussianBlur(im, (0, 0), 60)
far = np.stack([map_coordinates(wide[..., c], at, order=1, mode="nearest") for c in range(3)], -1)
detail = np.clip(near / np.maximum(far, 0.05), 0.80, 1.22)
base = rgb("bb9075") * detail ** np.array([0.75, 0.9, 0.95])
base *= (1 + 0.05 * clouds(P, 0.02, 3, 5) + 0.03 * noise(P, 0.0012, 6))[..., None]
base *= (1 - 0.06 * step(0.5, 0.75, clouds(P, 0.006, 2, 21)) * step(0, 0.5, clouds(P, 0.03, 2, 22)))[..., None]
hand = OLD[..., 1] < 0.3
h = (cv2.GaussianBlur(near.mean(-1).astype(np.float32), (0, 0), 0.7) - cv2.GaussianBlur(near.mean(-1).astype(np.float32), (0, 0), 6)) * np.where(hand, 5.0, 2.0)
h += 0.03 * noise(P, 0.0012, 6)
# hair on the forearms, soft
A = spread(np.clip(base, 0, 1), m)
R_ = np.full((S, S), 0.55)
H = np.where(m, h, 0)
n_m, n_p = load("neck", S)
Q = n_p[..., :3]
neck = np.ones((S, S, 3)) * rgb("bb9075")


def tone(colour, amount):  # the same steps as in paint_face, so that no line shows
    global neck
    neck = neck * (1 - amount[..., None]) + neck * rgb(colour) / rgb("a87a5b") * amount[..., None]


qx, qy, qz = np.abs(Q[..., 0]), Q[..., 1], Q[..., 2]
tone("96644b", 0.30 * step(1.47, 1.45, qz))
neck *= 1 + 0.095 * clouds(Q, 0.022, 4, 11)[..., None] * np.array([0.8, 1.0, 1.15])
grain = noise(Q, 0.0011, 5) * 0.5 + noise(Q, 0.0006, 6) * 0.5
neck *= (1 + 0.06 * grain)[..., None]
chest = step(1.385, 1.345, qz) * step(0.045, 0.015, qx) * (qy < -0.05)
curl = noise(Q, (0.0012, 0.004, 0.0030), 91) + 0.6 * noise(Q, (0.0016, 0.004, 0.0022), 92)
neck *= (1 - 0.50 * chest * step(0.35, 0.8, curl))[..., None]
A2, P2 = spread(np.clip(neck, 0, 1), n_m), spread(Q, n_m)
yy, xx = np.meshgrid(np.arange(S), np.arange(S), indexing="ij")
U, V = (xx + 0.5) / S, 1 - (yy + 0.5) / S
nb = (V > 0.600) & (V < 0.722)
A[nb] = A2[nb]; P[nb] = P2[nb]; H[nb] = (0.03 * grain)[nb]; R_[nb] = 0.57
b = V > 0.725
u, v = (U - 0.01) / 0.98, (V - 0.735) / 0.255
w = np.abs(v - 0.5) * 2
flat = np.stack([u * 0.28, v * 0.2, v * 0], -1)
mesh_ = np.sin(xx * 2 * np.pi / 6) * np.sin(yy * 2 * np.pi / 6)
upper = rgb("d2d3d4") * (1 + 0.03 * mesh_ + 0.02 * noise(flat, 0.004, 81))[..., None]
sole = w > 0.605
upper = np.where(sole[..., None], rgb("dcdcda") * (1 - 0.05 * (np.sin(u * 150) > 0.6))[..., None], upper)
under = w > 0.86
upper = np.where(under[..., None], rgb("4a4d52"), upper)
# overlays: toe cap, heel, and three slanted bands of light grey at the side; no maker's sign
cap = step(0.80, 0.82, u + 0.05 * w) * ~sole; heel = step(0.17, 0.15, u) * ~sole
bands = np.zeros((S, S))
for c_ in (0.44, 0.51, 0.58):
    bands = np.maximum(bands, step(0.013, 0.010, np.abs(u - c_ - 0.10 * (w - 0.4))) * step(0.24, 0.28, w) * ~sole)
over = np.maximum(np.maximum(cap * 0.5, heel), bands)[..., None]
upper = upper * (1 - over) + rgb("a9afb6") * over
opening = (u < 0.31) & (u > 0.045) & (w < 0.27)
upper = np.where(opening[..., None], rgb("b4b8bd"), upper)
tongue = (w < 0.19) & (u > 0.31) & (u < 0.70)
upper = np.where(tongue[..., None], rgb("b9bdc2"), upper)
lace = tongue & (np.sin((u - 0.35) * 2 * np.pi / 0.050) > 0.05)
upper = np.where(lace[..., None], rgb("e6e6e4"), upper)
seam = np.exp(-((w - 0.605) / 0.012) ** 2) + np.exp(-((w - 0.86) / 0.010) ** 2)
A[b] = (upper * (1 - 0.35 * np.clip(seam, 0, 1))[..., None])[b]
R_[b] = np.where(sole, 0.6, 0.75)[b]
H[b] = (-0.5 * seam + 0.10 * mesh_ * ~sole + 0.7 * over[..., 0] + 0.8 * lace + 0.3 * sole * np.sin(w * 90))[b]
w_ = (V > 0.535) & (V < 0.598) & (U > 0.645)
A[w_] = rgb("1f2a33"); R_[w_] = 0.5; H[w_] = 0
screen = w_ & (np.abs(U - 0.72) < 0.030) & (np.abs(V - 0.565) < 0.012); A[screen] = rgb("0c0e10"); R_[screen] = 0.15
n = normal_map(H.astype(np.float32), P, np.ones((S, S), bool), 1.0, 0.00028)
n = np.where((m | b | nb)[..., None], n, [0.5, 0.5, 1])
save(WORK + "/tex/skin_albedo.png", A); save(WORK + "/tex/skin_normal.png", n)
save(WORK + "/tex/skin_orm.png", np.stack([np.ones((S, S)), R_, np.zeros((S, S))], -1))
print("cloth painted")
