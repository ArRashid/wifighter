"""Paints the head: skin from the CC0 MakeHuman picture, wrinkles, lips, hair on the scalp, eyes, teeth.
Writes face_albedo, face_normal, face_orm (2048). Run with the venv python."""
import sys
sys.path.insert(0, __file__.replace("\\", "/").rsplit("/", 1)[0])
from maps import *
import json
import zones as Z

SIZE = int(sys.argv[1]) if len(sys.argv) > 1 else 2048
d = np.load(WORK + "/fit/head_paint.npz")
# All strokes are laid out on the twin of the head, see zones.py; REAL is only for the size of the texels.
corner = np.c_[d["can"][d["vi"]], d["nor"][d["vi"]], d["old"], d["ear"][d["vi"]], d["co"][d["vi"]]]
mask, pic = raster(d["uv"], d["tri"], corner, SIZE)
P, N, OLD, EAR, REAL = pic[..., :3], pic[..., 3:6], pic[..., 6:8], pic[..., 8], pic[..., 9:12]
SKINS = WORK + "/blender_user/extensions/.user/user_default/mpfb/data/skins/"


def photo(name, away):
    im = cv2.cvtColor(cv2.imread(SKINS + name), cv2.COLOR_BGR2RGB).astype(np.float32) / 255
    fine = im / np.maximum(cv2.GaussianBlur(im, (0, 0), away), 0.02)
    at = np.stack([(1 - OLD[..., 1]) * 2048 - 0.5, OLD[..., 0] * 2048 - 0.5])
    return np.stack([map_coordinates(fine[..., c], at, order=3, mode="nearest") for c in range(3)], -1)


x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
inner = ((OLD[..., 0] < 0.16) & (OLD[..., 1] < 0.64)) | ((OLD[..., 0] > 0.755) & (OLD[..., 0] < 0.93) & (OLD[..., 1] < 0.137))  # mouth and eye sockets
wob = clouds(P, 0.012, 3, 3) * 0.004
hair, beard = Z.hair(P, EAR, wob), np.zeros((SIZE, SIZE))
lip = Z.lips(P)
E = json.load(open(Z.TWIN + "/eyes.json"))
eye = np.array(E["eyes"]["l"][0]) * [1, 1, 1]
front = np.stack([x, y, z], -1)  # both sides on one

# --- Skin colour: warm brown, redder on nose, cheeks and ears, darker round the eyes ---
skin = np.ones((SIZE, SIZE, 3)) * rgb("a37053")


def tone(colour, amount):
    global skin
    skin = skin * (1 - amount[..., None]) + skin * rgb(colour) / rgb("a87a5b") * amount[..., None]


def spot(place, radius, flat=(1, 1, 1)):
    return np.exp(-(np.linalg.norm((front - np.array(place)) / np.array(flat), axis=-1) / radius) ** 2)


M = Z.MARK
nose = M[1] * [0, 1, 1]
tone("bd8262", 0.8 * step(1.585, 1.62, z) * (y < -0.09))
tone("a5704f", 0.8 * spot(nose, 0.018) + 0.6 * spot([0.021, -0.146, 1.525], 0.009))
tone("ad7656", 0.6 * spot([0.043, -0.128, 1.533], 0.016))
tone("a5684e", 0.8 * np.clip(EAR, 0, 1))
tone("7d4d3a", 0.85 * spot(eye + [0.0, -0.006, 0.010], 0.013, (1.5, 1, 0.6)) + 0.85 * spot(eye + [-0.002, -0.006, -0.0135], 0.0085, (1.7, 1, 0.8))
        + 0.7 * spot(eye + [-0.0165, -0.006, 0.000], 0.007))
tone("96624a", 0.35 * spot([0.0225, -0.140, 1.516], 0.007, (1, 1, 1.5)))  # fold beside the nose
tone("a1694d", 0.6 * step(-0.09, -0.06, y) * step(1.57, 1.6, z))
tone("96644b", 0.55 * step(1.47, 1.45, z))
patchy = clouds(P, 0.022, 4, 11)
skin *= 1 + 0.095 * patchy[..., None] * np.array([0.8, 1.0, 1.15])
spots = step(0.55, 0.75, clouds(P, 0.006, 2, 21)) * step(0.0, 0.5, clouds(P, 0.03, 2, 22)) * (beard < 0.3)
tone("8a573d", 0.15 * spots)
marks_ = step(0.62, 0.80, clouds(P, 0.0035, 2, 23)) * step(0.1, 0.5, clouds(P, 0.05, 2, 24)) * (beard < 0.3)
tone("6f4029", 0.10 * marks_)
for k_, (a_, b_, c_) in enumerate(((0.047, 1.527, 0.006), (0.052, 1.537, 0.004), (0.041, 1.533, 0.0035), (0.055, 1.524, 0.003))):  # sun on the cheeks
    tone("8a573d", 0.30 * step(0.15, 0.55, clouds(P, 0.0045, 2, 70)) * np.exp(-(((x - a_) / c_) ** 2 + ((z - b_) / c_ / 1.2) ** 2)) * (y < -0.09))
tone("b8705a", 0.18 * step(0.1, 0.7, clouds(P, 0.012, 3, 25)) * step(-0.09, -0.12, y))
fine = photo("middleage_asian_female/middleage_lightskinned_female_diffuse2.png", 14)
keep = (1 - 0.85 * step(-0.086, -0.070, y) * step(1.560, 1.575, z)) * (1 - hair) * (1 - step(1.62, 1.635, z)) * np.where(y > -0.05, 0.3, 1)
brow_d, brow_t = line_distance(front, Z.brow_line())
keep *= step(0.006, 0.012, brow_d)
fine = 1 + (np.clip(fine, 0.6, 1.35) - 1) * keep[..., None] * 1.05
grain = noise(P, 0.0011, 5) * 0.5 + noise(P, 0.0006, 6) * 0.5
skin *= fine * (1 + 0.06 * grain[..., None])
height = np.zeros((SIZE, SIZE))
grey = cv2.GaussianBlur(fine.mean(-1).astype(np.float32), (0, 0), 1.0) - 1
height += grey * 0.75 * keep + grain * 0.030
pore = np.clip(noise(P, 0.0014, 7) - 0.35, 0, 1) * (0.5 + 0.5 * spot(nose, 0.03) + 0.5 * spot([0.035, -0.130, 1.535], 0.022)) * keep
height -= pore * 0.21
skin *= (1 - 0.16 * pore)[..., None]

# --- Wrinkles: strokes along lines on the skin (mm deep, metres wide) ---
def on(*places):
    return [np.array(p, float) for p in places]


def bend(points, n=24):
    points = np.array(points)
    t = np.linspace(0, len(points) - 1, n)
    from scipy.interpolate import CubicSpline
    return CubicSpline(np.arange(len(points)), points)(t) if len(points) > 2 else np.array([np.interp(t, np.arange(len(points)), points[:, c]) for c in range(3)]).T


def crease(points, deep, wide, rim=0.45, dark=0.22, ends=0.25, where=None):
    """A groove with soft raised rims, fading at both ends."""
    global height, skin
    deep, dark = deep * 0.70, dark * 0.75  # younger than the head they were drawn for
    r, t = line_distance(where if where is not None else front, bend(points))
    r = r + noise(P, 0.004, int(abs(points[0][2]) * 1e5) % 997) * wide * 0.18
    fade = step(0, ends, t) * step(1, 1 - ends, t)
    height -= deep * np.exp(-(r / wide) ** 2) * fade
    height += deep * rim * np.exp(-((r - 2.1 * wide) / (1.2 * wide)) ** 2) * fade
    skin *= (1 - dark * np.exp(-(r / (wide * 1.2)) ** 2) * fade)[..., None] ** np.array([0.85, 1.0, 1.1])


S = Z.sym
lid_low = [S(a, b) for a, b in ((133, 362), (154, 381), (145, 374), (163, 390), (33, 263))]
lid_up = [S(a, b) for a, b in ((133, 362), (157, 384), (159, 386), (161, 388), (33, 263))]
# eyelid folds and bags below the eyes
crease([p + [0, 0, 0.0034 + 0.0020 * math_] for p, math_ in zip(lid_up, (0.1, 1, 1.2, 0.9, 0.1))], 0.75, 0.0007, 0.5, 0.45, 0.12)
crease([p + [0.0, 0, -0.0050 - 0.0035 * k] for p, k in zip(lid_low, (0.0, 0.7, 1, 0.8, 0.1))], 0.40, 0.0009, 0.5, 0.10, 0.3)
bag = [p + [-0.001, 0, -0.0085 - 0.0075 * k] for p, k in zip(lid_low, (0.0, 0.75, 1, 0.8, 0.25))]
crease(bag, 1.1, 0.0024, 0.2, 0.24, 0.32)
r, t = line_distance(front, bend([p + [0, 0, -0.0050 - 0.004 * k] for p, k in zip(lid_low, (0.1, 0.8, 1, 0.8, 0.2))]))
height += 0.8 * np.exp(-(r / 0.0042) ** 2)  # the soft sack itself
crease([p + [0.004, 0, -0.018 - 0.004 * k] for p, k in zip(lid_low[1:], (1, 1, 0.6, 0.0))], 0.30, 0.0014, 0.4, 0.05, 0.35)
# crow's feet
out = lid_low[-1]
for k, (dx, dz) in enumerate(((0.017, 0.010), (0.021, 0.003), (0.021, -0.005), (0.017, -0.012), (0.012, -0.017))):
    crease(on(out + [0.004, 0.002, dz * 0.16], out + [0.004 + dx * 0.5, 0.008, dz * 0.62], out + [0.004 + dx, 0.022, dz]), 0.5 - 0.05 * k, 0.0008, 0.4, 0.09, 0.25)
# frown: two short lines over the nose and folds of the root
crease(on([0.0065, -0.1535, 1.570], [0.0072, -0.1530, 1.581], [0.0085, -0.1505, 1.592]), 0.40, 0.0015, 0.5, 0.06, 0.42)
crease(on([0.0125, -0.1500, 1.580], [0.0135, -0.1495, 1.587], [0.0145, -0.1480, 1.594]), 0.35, 0.0011, 0.4, 0.06, 0.4)
crease(on([0.0, -0.1535, 1.5655], [0.006, -0.1515, 1.5665], [0.011, -0.1470, 1.5645]), 0.45, 0.0008, 0.4, 0.10, 0.4)
# forehead
for k, (h, deep) in enumerate(((1.5985, 0.32), (1.6075, 0.42), (1.6175, 0.30))):
    line = []
    for a in np.linspace(-0.052, 0.052, 9):
        near = np.argmin(np.abs(d["can"][:, 0] - a) + np.abs(d["can"][:, 2] - h - 0.0025 * np.cos(a * 70 + k)) + (d["can"][:, 1] > -0.08))
        line.append([a, d["can"][near, 1], h + 0.0025 * np.cos(a * 70 + k)])
    crease(line, deep, 0.0009, 0.45, 0.09, 0.3, where=P)
# from the nose to the corners of the mouth, and the cheek above the beard
crease(on([0.0205, -0.1430, 1.5315], [0.0275, -0.1400, 1.5230], [0.0335, -0.1330, 1.5125], [0.0375, -0.1270, 1.5010]), 1.9, 0.0030, 0.15, 0.20, 0.35)
crease(on([0.0290, -0.1320, 1.4960], [0.0315, -0.1290, 1.4880], [0.0330, -0.1260, 1.4800]), 0.8, 0.0026, 0.10, 0.12, 0.42)  # from the corners of the mouth down
crease(on([0.0735, -0.060, 1.560], [0.0725, -0.062, 1.547], [0.0720, -0.062, 1.535]), 0.6, 0.0009, 0.4, 0.15, 0.3)
for k in range(3):  # neck
    line = []
    for a in np.linspace(-1.1, 1.1, 9):
        line.append([0.062 * np.sin(a), -0.028 - 0.058 * np.cos(a), 1.449 - 0.009 * k + 0.004 * np.cos(2 * a)])
    crease(line, 0.6, 0.0012, 0.4, 0.13, 0.25, where=P)

# --- Lips ---
red = np.ones_like(skin) * rgb("8f5145")
red *= (1 + 0.10 * noise(P, (0.0009, 0.02, 0.012), 41) + 0.05 * patchy)[..., None]
upper = step(1.4968, 1.4985, z)
red = red * (1 - 0.10 * upper[..., None])
skin = skin * (1 - lip[..., None] * 0.9) + red * lip[..., None] * 0.9
height += lip * 0.10 * noise(P, (0.0009, 0.02, 0.012), 41)
shut = np.exp(-((z - 1.4970) / 0.0009) ** 2) * (x < 0.0285) * (y < -0.12)
skin *= (1 - 0.6 * shut)[..., None]

# --- Hair on the skin, below the cards: fine strands drawn along the lie of the hair (line integral convolution) ---
def strands(flow_, length, fine_, seed):
    """0..1 with an even spread: streaks along `flow_` (3D) on the skin, `length` texels long."""
    q = spread(P, mask)
    du, dv = (np.stack([cv2.blur(np.gradient(q[..., c], axis=k), (7, 7)) for c in range(3)], -1) for k in (1, 0))
    aa, bb, ab = (du * du).sum(-1) + 1e-14, (dv * dv).sum(-1) + 1e-14, (du * dv).sum(-1)
    fu, fv = (flow_ * du).sum(-1), (flow_ * dv).sum(-1)
    det = np.maximum(aa * bb - ab * ab, 1e-22)
    gu, gv = (fu * bb - fv * ab) / det, (fv * aa - fu * ab) / det
    n_ = np.hypot(gu, gv) + 1e-9
    gu, gv = (gu / n_).astype(np.float32), (gv / n_).astype(np.float32)
    grain_ = cv2.GaussianBlur(np.random.default_rng(seed).random((SIZE, SIZE)).astype(np.float32), (0, 0), fine_)
    gy, gx = np.meshgrid(np.arange(SIZE, dtype=np.float32), np.arange(SIZE, dtype=np.float32), indexing="ij")
    total = np.zeros((SIZE, SIZE), np.float32)
    steps = int(length / 1.5 / 2)
    for way in (1, -1):
        x_, y_ = gx.copy(), gy.copy()
        for _ in range(steps):
            total += cv2.remap(grain_, x_, y_, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
            u_ = cv2.remap(gu, x_, y_, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
            v_ = cv2.remap(gv, x_, y_, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
            x_ += u_ * 1.5 * way; y_ += v_ * 1.5 * way
    local_ = total - cv2.GaussianBlur(total, (0, 0), 14)
    order = np.sqrt(cv2.GaussianBlur(local_ ** 2, (0, 0), 40)) + 1e-9
    from scipy.special import ndtr
    return ndtr(local_ / order)


K = SIZE / 2048
wander = np.stack([noise(P, 0.007, 81 + c) for c in range(3)], -1) * 0.35 + np.stack([noise(P, 0.0028, 91 + c) for c in range(3)], -1) * 0.30
lie = Z.flow(P) + wander * 0.7
long_, short_ = strands(lie, 74 * K, 0.75 * max(K, 0.6), 61), strands(lie, 34 * K, 0.7 * max(K, 0.6), 62)
hair_d, beard_d = Z.hair_density(P, EAR, wob), np.zeros((SIZE, SIZE))
brow_wide = 0.0036 * (1 - 0.45 * brow_t)
brow_dens = np.exp(-(brow_d / brow_wide) ** 2.6) * step(1.02, 0.62, brow_t) * step(-0.02, 0.22, brow_t)
B_LINE = np.array(Z.brow_line()); along_ = B_LINE[-1] - B_LINE[0]; along_ = along_ / np.linalg.norm(along_)
b_flow = np.stack([np.sign(P[..., 0]) * along_[0], along_[1] * np.ones_like(x), along_[2] + 0.75 - 1.25 * brow_t], -1) + wander * 0.8
brow_s = strands(b_flow, 40 * K, 0.75 * max(K, 0.6), 63)
WHITE = rgb("1b1614")  # his hair is black


def grow_(dens, streak, tone_, tall):
    """Every strand shows where the streak passes the threshold of the density: stubble where it is thin."""
    global skin, height
    a_ = step(-0.10, 0.13, streak - (1 - dens) * 1.06 + 0.03) * (dens > 0.01)
    lit = 0.74 + 0.32 * step(0.1, 1.0, streak)
    skin = skin * (1 - a_[..., None]) + WHITE * tone_ * lit[..., None] * a_[..., None]
    skin *= (1 - 0.10 * (1 - a_) * step(0.05, 0.4, dens))[..., None]
    height += tall * (streak - 0.5) * a_


grow_(hair_d, long_, 1.02, 0.28)
# Brows: a soft shade with fine hairs in it, no hard edge anywhere.
b_ = cv2.GaussianBlur((brow_dens * (0.62 + 0.38 * step(0.15, 0.85, brow_s))).astype(np.float32), (0, 0), 0.8 * K)[..., None] * 0.92
skin = skin * (1 - b_) + rgb("2b211d") * b_
height += 0.12 * (brow_s - 0.5) * brow_dens
hair = hair_d * step(0.2, 0.7, hair_d)

# --- Edges of the lids, sockets, mouth ---
r, t = line_distance(front, bend(lid_up)); skin *= (1 - 0.80 * np.exp(-(r / 0.0012) ** 2))[..., None]
r, t = line_distance(front, bend(lid_low)); skin *= (1 - 0.28 * np.exp(-(r / 0.0009) ** 2))[..., None]
skin[inner] = rgb("1d0a08") * (1 + 0.1 * grain[inner])[:, None]
socket = inner & (z > 1.53)
skin[socket] = rgb("8a5648")
height[inner] = 0
# holes: nostrils and ears
hole = spot([0.0095, -0.1555, 1.5195], 0.0056, (1.1, 1.3, 0.8))
skin *= (1 - 0.88 * hole * step(0.0, -0.5, N[..., 2]))[..., None]
hole = np.exp(-(((x - 0.0108) / 0.0036) ** 2 + ((z - 1.5200 - 0.12 * (x - 0.0108)) / 0.0019) ** 2) ** 1.5) * (y < -0.135)  # seen from the front
skin *= (1 - 0.82 * hole)[..., None]

rough = 0.62 + 0.05 * grain - 0.05 * spot(nose, 0.018) - 0.02 * step(1.59, 1.61, z) * (hair < 0.4) - 0.06 * spot([0.045, -0.125, 1.54], 0.016)
rough = rough * (1 - lip) + 0.42 * lip
cloth = np.clip(hair, 0, 1)
rough = rough * (1 - cloth) + 0.52 * cloth
rough[inner] = 0.35
occ = np.ones((SIZE, SIZE))
rough[inner & (z < 1.53)], occ[inner & (z < 1.53)] = 0.50, 0.15  # the lamps of the studio must not shine in the mouth
occ *= 1 - 0.35 * spot(eye + [-0.014, -0.004, 0.006], 0.008) - 0.35 * shut
inner_ = distance_transform_edt(cv2.copyMakeBorder(mask.astype(np.uint8), 1, 1, 1, 1, cv2.BORDER_CONSTANT))[1:-1, 1:-1]
height *= step(1.0, 9.0 * SIZE / 2048, inner_)  # no edges of relief where the pieces of the picture meet
normal = normal_map(cv2.GaussianBlur(height.astype(np.float32), (0, 0), SIZE / 2048 * 0.7), REAL, mask)
albedo = spread(np.clip(skin, 0, 1), mask)
metal = 0.95 * np.clip(np.maximum(hair_d, 0.55 * brow_dens), 0, 1)  # black hair must not shine white
mouth_ = inner & (z < 1.53)
behind_lip = step(-0.1462, -0.1436, y - 27 * x ** 2) * step(1.4860, 1.4890, z) * step(1.5040, 1.5010, z) * (np.abs(x) < 0.0275) * (cloth < 0.1)
turned = step(-0.50, -0.22, N[..., 1]) * step(1.4800, 1.4840, z) * step(1.5060, 1.5030, z) * (np.abs(x) < 0.0275) * (y < -0.115)  # inner side of the lips
behind_lip = np.maximum(behind_lip, turned)
metal = np.maximum(metal, behind_lip); albedo *= (1 - behind_lip)[..., None]
albedo[mouth_] = 0  # a pure black metal gives no light back at any angle
rough = rough * (1 - behind_lip) + 0.9 * behind_lip
metal[mouth_], rough[mouth_] = 1.0, 0.85  # a dark metal takes no light from the rim lamp: the mouth stays dark
orm = spread(np.stack([occ, rough, metal], -1), mask)
cv2.imwrite(WORK + "/tex/face_mask.png", mask.astype(np.uint8) * 255)
normal, albedo = spread(normal, mask), spread(albedo, mask)  # the last time for the colour: the mouth was filled in between


# --- Eyes and teeth get their own corners ---
def corner_of(box):
    x0, x1 = int(box[0] * SIZE), int(box[2] * SIZE)
    y0, y1 = int((1 - box[3]) * SIZE), int((1 - box[1]) * SIZE)
    return slice(y0, y1), slice(x0, x1), np.meshgrid(np.linspace(0, 1, x1 - x0), np.linspace(1, 0, y1 - y0))


sy, sx, (u, v) = corner_of(E["eye_box"])
a, b = (u - 0.5) * 2, (v - 0.5) * 2
rad, turn = np.hypot(a, b) * 1.75, np.arctan2(b, a)  # radians on the ball
q = np.stack([a, b, a * 0], -1)
sclera = rgb("d3c5b4") * (1 - 0.30 * step(0.5, 1.2, rad))[..., None]
veins = np.clip(noise(np.stack([turn, rad * 0.5, rad * 0], -1), 0.13, 71) * 1.2 - 0.35, 0, 1) * step(0.55, 0.9, rad)
sclera = sclera * (1 - veins[..., None] * np.array([0.1, 0.45, 0.42]))
IRIS = 0.52
fibres = noise(np.stack([turn * 9, rad * 2, rad * 0], -1), 0.4, 72) * 0.5 + noise(np.stack([turn * 24, rad * 3, rad * 0], -1), 0.5, 73) * 0.5
iris = (rgb("1d110b") * (1 + 0.45 * fibres[..., None]) + rgb("28160c") * (step(0.34, 0.2, rad) * 0.7)[..., None])
iris *= (1 - 0.75 * step(0.35, IRIS, rad))[..., None]
iris *= step(0.14, 0.18, rad)[..., None]
iris = iris + rgb("8fa0ac") * (0.05 * np.exp(-((rad - IRIS) / 0.035) ** 2))[..., None]  # pale ring of age
m = step(IRIS + 0.03, IRIS - 0.03, rad)[..., None]
ball = sclera * 0.97 * (1 - m) + iris * m
ball *= (1 - 0.26 * step(0.10, 0.75, b * 1.75))[..., None]  # shadow of the upper lid
gleam = np.exp(-(np.hypot((a * 1.75 - 0.16) / 0.085, (b * 1.75 - 0.10) / 0.075)) ** 4) + 0.35 * np.exp(-(np.hypot((a * 1.75 + 0.20) / 0.07, (b * 1.75 + 0.22) / 0.05)) ** 2)
ball = ball * (1 - gleam[..., None]) + 0.97 * gleam[..., None]  # a lamp in the eye
albedo[sy, sx], normal[sy, sx], orm[sy, sx] = ball, [0.5, 0.5, 1], np.stack([np.ones_like(u), np.where(rad < IRIS + 0.1, 0.10, 0.22), u * 0], -1)
sy, sx, (u, v) = corner_of(E["teeth_box"])
tooth = u * 12
gap = np.abs(tooth - np.round(tooth))
ivory = np.ones(u.shape + (3,)) * rgb("bdb29c") * (1 - 0.75 * np.exp(-(gap / 0.07) ** 2) - 0.12 * np.abs(np.sin(tooth * 2.1)))[..., None]
gum = step(0.23, 0.16, np.abs(v - 0.5))[..., None]
albedo[sy, sx] = ivory * (1 - gum) + rgb("8a4a44") * gum
albedo[sy, sx] *= (1 - 0.45 * (v < 0.5))[..., None]  # the lower row stands in the shade
albedo[sy, sx] *= (1 - 0.65 * step(0.2, 0.5, np.abs(u - 0.5)))[..., None]
normal[sy, sx], orm[sy, sx] = [0.5, 0.5, 1], np.stack([np.ones_like(u), np.full_like(u, 0.55), u * 0], -1)
save(WORK + "/tex/face_albedo.png", albedo)
save(WORK + "/tex/face_normal.png", normal)
save(WORK + "/tex/face_orm.png", orm)
print("face painted", mask.mean())
