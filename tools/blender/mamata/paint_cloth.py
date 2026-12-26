"""Paints blouse and sari (cloth_*, 2048) and the skin of arms and legs with slippers and watch (skin_*, 1024). venv python."""
import sys
sys.path.insert(0, __file__.replace("\\", "/").rsplit("/", 1)[0])
from maps import *

SIZE = int(sys.argv[1]) if len(sys.argv) > 1 else 2048
SKINS = WORK + "/blender_user/extensions/.user/user_default/mpfb/data/skins/"
WHITE, BLUE, DEEP = rgb("d9d7d1"), rgb("2b55a6"), rgb("1c3a7c")
BLOUSE = rgb("3f6cb4")


def load(name, size, extra=()):
    d = np.load(f"{WORK}/fit/{name}_paint.npz")
    corner = np.c_[d["co"][d["vi"]], d["nor"][d["vi"]], d["old"]] if extra else np.c_[d["co"][d["vi"]], d["nor"][d["vi"]], d["extra"][d["vi"]]]
    return raster(d["uv"], d["tri"], corner, size)


yy, xx = np.meshgrid(np.arange(SIZE), np.arange(SIZE), indexing="ij")
U, V = (xx + 0.5) / SIZE, 1 - (yy + 0.5) / SIZE
albedo = np.ones((SIZE, SIZE, 3)) * WHITE * 0.8
height = np.zeros((SIZE, SIZE))
rough = np.full((SIZE, SIZE), 0.82)
occ = np.ones((SIZE, SIZE))
cover, place = np.zeros((SIZE, SIZE), bool), np.zeros((SIZE, SIZE, 3), np.float32)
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
slub = 0.55 * weft + 0.45 * warp
SKIRT, DRAPE, WRAP = (0.03, 0.015, 0.63, 0.46), (0.03, 0.50, 0.63, 0.985), (0.67, 0.50, 0.985, 0.985)
SLEEVE, FRONT, INSIDE, ROLL, FLAP = (0.70, 0.27, 0.97, 0.47), (0.67, 0.14, 0.82, 0.25), (0.93, 0.03, 0.97, 0.07), (0.67, 0.015, 0.90, 0.12), (0.84, 0.14, 0.985, 0.25)
APEX = np.array([0.012, 1.322])
LINE_A, LINE_B = np.array([-0.078, 1.440]), np.array([0.128, 1.000])  # as in cloth.py
line_d = (LINE_B - LINE_A) / np.linalg.norm(LINE_B - LINE_A)


def folds(p, places, deep, seed):
    """Soft pulls in the cloth: thin long waves whose direction is given."""
    q = p @ np.array(places).T
    a = noise(np.stack([q[..., 0], q[..., 1], q[..., 2]], -1), 1.0, seed)
    b = noise(np.stack([q[..., 0], q[..., 1], q[..., 2]], -1), 0.5, seed + 1)
    return deep * (np.maximum(a, -0.2) * 0.8 + 0.4 * b)


def cotton(where, colour, deep=1.0):
    """Handwoven cotton: single threads show."""
    global albedo
    albedo[where] = (colour * (1 + 0.030 * np.clip(slub, -2, 2) + 0.014 * fine)[..., None])[where]
    height[where] += 0.05 * slub[where] * deep


def line(d, at, wide):
    return np.exp(-(((d - at) / wide) ** 4))


def border(where, d, along, wide=0.040):
    """The blue edge of the sari: two stripes and a row of woven diamonds; `d` metres from the edge, `along` metres along it."""
    global albedo
    k = wide / 0.040
    inner = step(-0.001, 0.0005, d) * step(wide, wide - 0.0012, d)
    saw = np.abs((along / (0.011 * k)) % 1.0 - 0.5) * 2
    diamond = step(0.10, -0.10, np.abs(d / k - 0.0195) / 0.0075 + saw - 1.0)
    pale = np.maximum(diamond, np.maximum(line(d / k, 0.0078, 0.0009), line(d / k, 0.0312, 0.0009)))
    dark = np.maximum(step(0.0052, 0.0046, d / k), step(0.0342, 0.0348, d / k))
    colour = BLUE * (1 - dark[..., None]) + DEEP * dark[..., None]
    colour = colour * (1 - 0.72 * pale[..., None]) + WHITE * 0.72 * pale[..., None]
    outer = line(d / k, 0.0455, 0.0011)  # one thin line beside it
    a_ = np.where(where, inner, 0)[..., None]
    albedo = albedo * (1 - a_) + colour * (1 + 0.05 * np.clip(slub, -2, 2))[..., None] * a_
    o_ = (np.where(where, outer, 0) * 0.75)[..., None]
    albedo = albedo * (1 - o_) + BLUE * o_
    height[where] += (0.10 * inner + 0.10 * pale * inner)[where]


def stripes(where, q, gap=0.0125, much=0.20):
    """Thin grey-blue lines woven into the white."""
    global albedo
    a_ = np.where(where, much * np.exp(-((((q / gap) % 1.0) - 0.5) * gap / 0.0007) ** 2), 0)[..., None]
    albedo = albedo * (1 - a_) + rgb("6d7f9f") * a_


def soft_folds(where, w, dark=0.085):
    global albedo
    height[where] += w[where]
    albedo[where] *= (1 + dark * np.clip(w, -1.6, 1.0))[where][:, None]


def piece(name):
    global cover
    m, p = load(name, SIZE)
    cover |= m
    place[m] = p[m][:, :3]
    q = cv2.dilate(m.astype(np.uint8), np.ones((9, 9))) > 0
    full = spread(p, m)
    return q, full[..., :3], full[..., 6]


# --- Skirt: pleats in front, the border along the hem ---
w, p, d = piece("sari_skirt")
u_ = (U - SKIRT[0]) / (SKIRT[2] - SKIRT[0]); own = w & (U < SKIRT[2] + 0.01) & (V < SKIRT[3] + 0.01)
cotton(own, WHITE)
fr = u_ * 2 * np.pi - 0.62
pleat = np.exp(-(fr / 0.44) ** 4)
stripes(own, d, 0.0145)
edge_ = np.abs(np.sin(fr * 15.0 + 0.4))
crease_ = np.exp(-(edge_ / 0.10) ** 2) * pleat * step(0.0, 0.05, 0.86 - d)
soft_folds(own, -2.0 * crease_ + 2.4 * pleat * (edge_ - 0.5), 0.07)
occ[own] *= (1 - 0.40 * crease_)[own]
hang_ = folds(np.stack([u_ * 1.0, d * 0.10, 0 * d], -1), [[16, 2, 0], [27, 4, 0], [2, 2, 0]], 2.4, 31) * (1 - 0.6 * pleat) * step(0.90, 0.55, d)
hips_ = folds(p, [[3, 3, 11], [4, 4, 5], [1, 5, 2]], 1.6, 37) * step(0.50, 0.80, d)
soft_folds(own, hang_ + hips_)
border(own, d, u_ * 1.35, 0.052)

# --- Over breast and back ---
w, p, d = piece("sari_drape")
own = w & (V > 0.49) & (U < 0.655)
cotton(own, WHITE)
x, y, z = p[..., 0], p[..., 1], p[..., 2]
beside = (x - LINE_A[0]) * line_d[1] - (z - LINE_A[1]) * line_d[0]
front = step(0.02, -0.05, y)
other = x * 0.80 + z * 0.60  # to her left shoulder
stripes(own, np.where(y < -0.02, other, x * 0.9 - z * 0.35))
fall = np.stack([other, x * 0.6 - z * 0.8, y], -1)
soft_folds(own, folds(fall, [[26, 2.5, 6], [14, 1.5, 3], [3, 2, 2]], 2.3, 43) * front + folds(np.stack([x * 0.9 - z * 0.45, x * 0.45 + z * 0.9, y], -1), [[24, 2, 0], [13, 2, 0], [2, 2, 2]], 2.1, 47) * (1 - front))
border(own & (y > -0.03) & (z > 0.9), x * 0.80 - z * 0.60 + 0.795, x * 0.60 + z * 0.80, 0.040)  # slants over her back
thin_ = np.where(own, step(0.0055, 0.0045, d), 0)[..., None]
albedo = albedo * (1 - thin_) + BLUE * thin_
occ[own] *= (1 - 0.30 * np.exp(-((beside + 0.004) / 0.007) ** 2) * step(-0.02, -0.05, y))[own]  # shade of the end that lies on it

# --- The end over the right shoulder ---
w, p, d = piece("sari_wrap")
own = w & (V > 0.49) & (U > 0.655)
cotton(own, WHITE)
x, y, z = p[..., 0], p[..., 1], p[..., 2]
along = x * line_d[0] + z * line_d[1]
stripes(own, d + 0.006)
soft_folds(own, folds(np.stack([d, along, y], -1), [[30, 2.0, 0], [17, 1.6, 0], [2, 2, 2]], 2.2, 53) * step(0.03, 0.06, d))
border(own, d, along, 0.040)

# --- Roll at the waist and the tucked end ---
w, p, d = piece("sari_roll")
own = w & (V < 0.13) & (U > 0.66) & (U < 0.915)
cotton(own, WHITE)
u_, v_ = (U - ROLL[0]) / (ROLL[2] - ROLL[0]), (V - ROLL[1]) / (ROLL[3] - ROLL[1])
soft_folds(own, folds(np.stack([u_ * 0.9 + v_ * 0.05, v_ * 0.05, 0 * u_], -1), [[9, 60, 0], [5, 90, 0], [2, 2, 0]], 1.8, 57))
own = w & (V > 0.13) & (U > 0.83)
cotton(own, WHITE)
u_, v_ = (U - FLAP[0]) / (FLAP[2] - FLAP[0]), (V - FLAP[1]) / (FLAP[3] - FLAP[1])
stripes(own, d + 0.004)
soft_folds(own, folds(np.stack([u_ * 0.16, v_ * 0.05, 0 * u_], -1), [[60, 5, 0], [35, 5, 0], [2, 2, 0]], 2.0, 59))
border(own, d, u_ * 0.17, 0.040)

# --- Blouse: blue with fine white lines ---
w, p, d = piece("blouse_shirt")
own = w & (((V > 0.26) & (V < 0.48) & (U > 0.67)) | ((V > 0.13) & (V < 0.26) & (U < 0.83) & (U > 0.66)))
cotton(own, BLOUSE)
u_, v_ = (U - SLEEVE[0]) / (SLEEVE[2] - SLEEVE[0]), (V - SLEEVE[1]) / (SLEEVE[3] - SLEEVE[1])
sl = own & (V > 0.26)
a_ = np.where(own, np.where(sl, 1, 0) * np.exp(-((((u_ * 40) % 1.0) - 0.5) / 0.11) ** 2) + np.where(sl, 0, 1) * np.exp(-((((p[..., 0] / 0.0075) % 1.0) - 0.5) / 0.11) ** 2), 0)[..., None] * 0.42
albedo = albedo * (1 - a_) + WHITE * a_
# Under the arms the sari covers it; white there, so that nothing blue shines through a deep fold.
hid_ = (own * step(0.100, 0.115, np.abs(p[..., 0])) * step(0.205, 0.190, np.abs(p[..., 0])))[..., None]
albedo = albedo * (1 - hid_) + WHITE * hid_
soft_folds(sl, folds(np.stack([u_ * 0.34, v_ * 0.24, 0 * u_], -1), [[6, 22, 0], [10, 6, 0], [2, 7, 0]], 1.7, 61) * step(0.05, 0.25, v_), 0.06)
band = np.where(sl, step(0.021, 0.0195, d), 0)[..., None]  # white band at the end of the sleeve
albedo = albedo * (1 - band) + WHITE * 0.97 * band
for at_ in (0.0205, 0.004):
    s_ = np.where(sl, np.exp(-((d - at_) / 0.0011) ** 2), 0)
    height -= 0.35 * s_; albedo *= (1 - 0.18 * s_)[..., None]

q = (U > 0.92) & (V < 0.09); albedo[q] = WHITE * 0.80; height[q] = 0
scale = 1.0 / ((DRAPE[2] - DRAPE[0]) * SIZE)
albedo, height = np.clip(albedo, 0, 1), height.astype(np.float32)
normal = normal_map(cv2.GaussianBlur(height, (0, 0), 0.6), place, np.ones_like(cover), 1.0, scale)
save(WORK + "/tex/cloth_albedo.png", albedo)
save(WORK + "/tex/cloth_normal.png", normal)
save(WORK + "/tex/cloth_orm.png", np.stack([occ, rough, np.zeros_like(occ)], -1))

# ================= Arms, feet and slippers, watch =================
S = 1024
m, p = load("arms", S, ("old",))
P, N, OLD = p[..., :3], p[..., 3:6], p[..., 6:8]
im = cv2.cvtColor(cv2.imread(SKINS + "middleage_asian_female/middleage_lightskinned_female_diffuse2.png"), cv2.COLOR_BGR2RGB).astype(np.float32) / 255
at = np.stack([(1 - OLD[..., 1]) * 2048 - 0.5, OLD[..., 0] * 2048 - 0.5])
near = np.stack([map_coordinates(im[..., c], at, order=3, mode="nearest") for c in range(3)], -1)
wide = cv2.GaussianBlur(im, (0, 0), 60)
far = np.stack([map_coordinates(wide[..., c], at, order=1, mode="nearest") for c in range(3)], -1)
detail = np.clip(near / np.maximum(far, 0.05), 0.80, 1.22)
SKIN = rgb("a37053")  # as in paint_face.py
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
b = (U > 0.635) & (V > 0.52)
u, v = (U - 0.64) / 0.35, (V - 0.53) / 0.08
rubber = np.ones((S, S, 3)) * rgb("2c56a4")  # straps
rubber = np.where((v < 0.60)[..., None], rgb("e4e2da") * (1 - 0.10 * (np.sin(u * 230) * np.sin(v * 95) > 0.2))[..., None], rubber)  # foot bed with small dents
rubber = np.where((v < 0.33)[..., None], rgb("2c56a4"), rubber)  # its side
rubber = np.where((v < 0.18)[..., None], rgb("23406f"), rubber)
A[b] = rubber[b]; R[b] = np.where(v > 0.6, 0.42, 0.62)[b]; H[b] = 0
w_ = b & (V > 0.615)
wv = (V - 0.62) / 0.08
A[w_] = (rgb("2a1d17") * (1 + 0.15 * noise(np.stack([u * 0.2, wv * 0.02, u * 0], -1), 0.003, 81))[..., None])[w_]; R[w_] = 0.5  # leather band
r_ = np.hypot((U - 0.80) / 0.075, (V - 0.755) / 0.045)
face_ = b & (V > 0.705)
A[face_] = rgb("a9abad"); R[face_] = 0.30  # steel
dial = face_ & (r_ < 0.80)
A[dial] = rgb("eceae2"); R[dial] = 0.12
turn_ = np.arctan2((V - 0.755) / 0.045, (U - 0.80) / 0.075)
mark = dial & (np.abs((turn_ / (2 * np.pi) * 12 + 0.5) % 1.0 - 0.5) < 0.07) & (r_ > 0.60) & (r_ < 0.74)
A[mark] = rgb("22252b")
for ang_, long_ in ((0.6, 0.55), (2.2, 0.40)):
    c_, s_ = np.cos(ang_), np.sin(ang_); px_, py_ = (U - 0.80) / 0.075, (V - 0.755) / 0.045
    A[dial & (px_ * c_ + py_ * s_ > 0) & (px_ * c_ + py_ * s_ < long_) & (np.abs(px_ * s_ - py_ * c_) < 0.05)] = rgb("22252b")
gold = (U > 0.885) & (V > 0.885)
A[gold] = rgb("c08f3c"); R[gold] = 0.34
P = np.where(m2[..., None], P2, P); m = m | m2
n = normal_map(H.astype(np.float32), P, np.ones((S, S), bool), 1.0, 0.00028)
n = np.where((m | b)[..., None], n, [0.5, 0.5, 1])
save(WORK + "/tex/skin_albedo.png", A); save(WORK + "/tex/skin_normal.png", n)
save(WORK + "/tex/skin_orm.png", np.stack([np.ones((S, S)), R, 0.75 * gold], -1))
print("cloth painted")
