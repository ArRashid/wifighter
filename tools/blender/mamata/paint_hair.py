"""Paints the strand picture of the hair cards: 8 columns; top row smooth head hair, bottom row beard;
the last column holds short brow hair and a patch of hair without gaps for the bun.
Writes hair_albedo (with alpha), hair_normal, hair_orm (1024). venv python."""
import sys
sys.path.insert(0, __file__.replace("\\", "/").rsplit("/", 1)[0])
from maps import *

S, UP = 1024, 4
rng = np.random.default_rng(4)
W = S * UP
value = np.full((W, W), 0.8, np.float32)
alpha = np.zeros((W, W), np.float32)
depth = np.zeros((W, W), np.float32)
greys = np.zeros((W, W), np.float32)  # grey hairs of the moustache
cell_w, cell_h = W // 8, W // 2


def strand(x0, y0, x1, y1, xs, ys, wide, tone, level):
    """One hair inside a cell: thin at both ends."""
    n = len(xs) - 1
    old = float(y0 >= W * 3 // 4 and x0 < 7 * cell_w and rng.random() < 0.03)
    for k in range(n):
        t = (k + 0.5) / n
        w = max(1, int(round(wide * min(1.0, 0.45 + 2.2 * t, 0.35 + 1.9 * (1 - t)))))
        pa, pb = [(int(np.clip(xs[i], x0 + 5, x1 - 5) * 16), int(np.clip(ys[i], y0 + 5, y1 - 5) * 16)) for i in (k, k + 1)]
        for picture, v in ((value, tone * (0.93 + 0.09 * t)), (alpha, 1.0), (depth, level), (greys, old)):
            cv2.line(picture, pa, pb, float(v), w, cv2.LINE_AA, 4)


# column: hairs, locks, how much they wave, spread of the roots along the hair, how wide the card is filled
HEAD = ((84, 7, 0.5, 0.42, 0.86), (72, 6, 0.6, 0.45, 0.86), (62, 6, 0.6, 0.5, 0.84), (88, 8, 0.4, 0.42, 0.86), (46, 5, 0.7, 0.5, 0.82), (30, 5, 0.8, 0.5, 0.80), (16, 5, 1.0, 0.4, 0.8), (8, 5, 1.4, 0.3, 0.8))
BEARD = ((72, 8, 1.0, 0.42, 0.86), (62, 7, 1.2, 0.45, 0.86), (54, 7, 1.3, 0.48, 0.84), (44, 7, 1.2, 0.5, 0.84), (26, 9, 1.0, 0.6, 0.84), (15, 9, 1.0, 0.6, 0.84), (9, 7, 1.6, 0.35, 0.8), (34, 7, 0.7, 0.42, 0.80))
# The cells have the shape of their cards, else the small pictures for the distance get blocky:
# long hair of the top, hair of the sides, two rows of beard (the last of the first one: brows).
SIDE = tuple((int(c * 0.9), l, w, late, f) for c, l, w, late, f in HEAD[:7])
BEARD_2 = BEARD[:7] + (BEARD[4],)
for top_, high_, kinds in ((0, W // 2, HEAD), (W // 2, W // 4, SIDE), (W * 3 // 4, W // 8, BEARD), (W * 7 // 8, W // 8, BEARD_2)):
    for col, (count, locks, wave, late, fill) in enumerate(kinds):
        x0, x1, y0, y1 = col * cell_w, (col + 1) * cell_w, top_, top_ + high_  # roots at the lower end
        high = y1 - y0 - 12
        lock = [(rng.uniform(-0.5, 0.5), rng.random() * 6.28, rng.uniform(0.7, 1.5), rng.normal(0, 0.07), rng.normal(0, 0.075), rng.uniform(0.62, 1.0), rng.random() ** 1.4) for _ in range(locks)]
        lock = [((i + 0.5) / locks - 0.5 + rng.normal(0, 0.10) / locks, *l[1:]) for i, l in enumerate(lock)]
        for k in range(count):
            c, phase, turns, lean, shade, tall, begin = lock[rng.integers(locks)]
            off = np.clip(rng.normal(0, 0.30), -0.62, 0.62) / locks if rng.random() < 0.88 else rng.normal(0, 0.9) / locks
            u = np.clip(c + off, -0.5, 0.5)
            start = late * np.clip(0.75 * begin + 0.25 * rng.random(), 0, 1) * high
            length = (high - start) * tall * rng.uniform(0.80, 1.0) * (1 - 0.5 * abs(off) * locks)
            t = np.linspace(0, 1, 24)
            home = x0 + cell_w * (0.5 + u * fill)
            pull_ = x0 + cell_w * (0.5 + (c * 0.9 + lean) * fill)
            f = (start + length * t) / high
            xs = home + (pull_ - home) * 0.85 * f ** 1.2 + wave * cell_w * 0.045 * np.sin(phase + rng.normal(0, 0.15) + f * turns * 6.28) * f ** 0.7 + rng.normal(0, 0.016) * cell_w * t ** 2
            level = k / count
            strand(x0, y0, x1, y1, xs, y1 - 6 - start - length * t, rng.uniform(3.6, 6.0), np.clip(rng.normal(0.90, 0.05) + shade + 0.14 * (level - 0.6) - 0.12 * abs(off) * locks, 0.5, 1.02), 0.2 + 0.8 * level)
# Roughness stays near 0.56: the edge light of the game covers rougher things completely.
small = lambda a: cv2.resize(a, (S, S), interpolation=cv2.INTER_AREA)
hit = alpha > 0.4
value = spread(value, hit)
value, alpha_s, depth_s = small(value), small(alpha), small(depth)
grey = np.random.default_rng(9).random(value.shape[1] // 2 + 1).repeat(2)[:value.shape[1]] > 0.87  # single grey hairs
value = np.clip((value - 0.5) * 1.9, 0.05, 1.25)  # black hair lives from its shine
colour = value[..., None] * rgb("231d1b") * (1 + 1.4 * grey[None, :, None] )
old_ = small(greys) / np.maximum(alpha_s, 0.05)
low_ = np.zeros((S, S), bool); low_[S * 3 // 4:, :S * 7 // 8] = True  # the moustache: very dark brown with some grey
colour = np.where(low_[..., None], value[..., None] * rgb("2c2320"), colour)
colour = colour * (1 - old_[..., None].clip(0, 1)) + rgb("c2bbb2") * (0.6 + 0.4 * value.clip(0, 1))[..., None] * old_[..., None].clip(0, 1)
# hair without gaps for the bun: strands along u
m0, m1, p0, p1 = S * 7 // 8, S, S // 2, S * 3 // 4 - 4
r_ = np.random.default_rng(21)
grain_ = cv2.GaussianBlur(r_.random((p1 - p0, 1200)).astype(np.float32), (0, 0), sigmaX=90, sigmaY=1.1)[:, 400:400 + m1 - m0]
grain_ = (grain_ - grain_.mean()) / grain_.std()
colour[p0:p1, m0:m1] = rgb("231d1b") * np.clip(0.82 + 0.34 * grain_, 0.15, 1.9)[..., None]
line_ = np.clip(grain_ - 2.1, 0, 1)[..., None]
colour[p0:p1, m0:m1] = colour[p0:p1, m0:m1] * (1 - line_) + rgb("6f6965") * line_
alpha_s[p0:p1, m0:m1] = 1
depth_s[p0:p1, m0:m1] = np.clip(0.6 + 0.2 * grain_, 0, 1)
rough = np.full((S, S), 0.52); metal = np.full((S, S), 0.98); occ = 0.80 + 0.20 * depth_s
gx = -np.gradient(cv2.GaussianBlur(depth_s, (0, 0), 1.0), axis=1) * 1.1
gy = np.zeros_like(gx); gx[p0:p1, m0:m1] = 0; gy[p0:p1, m0:m1] = np.gradient(cv2.GaussianBlur(depth_s, (0, 0), 1.0), axis=0)[p0:p1, m0:m1] * 1.1
n = np.stack([gx, gy, np.ones_like(gx)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
rgba = np.dstack([colour, np.clip(alpha_s * 1.0, 0, 1)])
cv2.imwrite(WORK + "/tex/hair_albedo.png", cv2.cvtColor((np.clip(rgba, 0, 1) * 255).astype(np.uint8), cv2.COLOR_RGBA2BGRA))
save(WORK + "/tex/hair_normal.png", n * 0.5 + 0.5)
save(WORK + "/tex/hair_orm.png", np.stack([occ, rough, metal], -1))
print("hair painted")
