# Run inside sculpt.py: strokes by hand. `co` all points, `ball` the eyes, `marks_at(k)` a landmark.
def marks_at(k):
    return at_marks(co)[where[k]].copy()


def soft(d, radius):
    return np.exp(-(np.asarray(d) / radius) ** 2)


def pull(place, way, radius, both_sides=True, flat=(1, 1, 1)):
    """Moves the skin near a place; millimetres; mirrored if wanted."""
    global co
    sides = (1, -1) if both_sides and abs(place[0]) > 1e-4 else (1,)
    move = np.zeros_like(co)
    for s in sides:
        d = np.linalg.norm((co - np.array(place) * [s, 1, 1]) / np.array(flat), axis=1)
        move += soft(d, radius)[:, None] * np.array(way) * [s, 1, 1] / 1000
    co = co + move


def smooth_step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


eye_l = ball[ball[:, 0] > 0].mean(0)
# Skull: his is shorter at the back than the MakeHuman one.
ear_y = -0.035
back = smooth_step(ear_y, ear_y + 0.05, co[:, 1]) * smooth_step(1.44, 1.53, co[:, 2]) * (np.abs(co[:, 0]) < 0.12)
co[:, 1] -= back * (co[:, 1] - ear_y) * 0.17
# Ears: large, with long lobes, standing out a little.
ear = names_of("ears")
middle = co[ear][co[ear][:, 0] > 0].mean(0)
for s in (1, -1):
    c = middle * [s, 1, 1]
    own = ear[co[ear][:, 0] * s > 0]
    d = np.min(np.linalg.norm(co[:, None] - co[own][None, ::6], axis=2), axis=1)
    w = 1 - smooth_step(0.001, 0.010, d)
    w[own] = np.maximum(w[own], smooth_step(0.066, 0.078, np.abs(co[own, 0])))
    root = c - [0.008 * s, 0, 0]
    co = co + (co - root) * [0.15, 0.2, 0.24] * w[:, None] + np.array([0.001 * s, 0, -0.001]) * w[:, None]
# Nose: broad round tip, wide wings, not so long.
tip, base, bridge = marks_at(1), marks_at(2), marks_at(168)
wing = marks_at(358)
pull(tip, (0, 3.2, 0.8), 0.011, False)
pull(tip + [0.007, 0.003, 0.0], (2.6, -0.6, -0.4), 0.008)
pull(wing + [0, -0.004, 0.001], (2.6, -1.2, 0.3), 0.008)
pull((tip + bridge) / 2 + [0.006, 0.002, 0], (1.3, -0.3, 0), 0.010)
pull(tip + [0, 0.003, -0.004], (0, -0.4, 2.4), 0.0085, False)  # the tip turns up, the nostrils show
pull([0.0100, -0.1500, 1.5185], (0.6, 0.8, 1.6), 0.0050)
pull([0.044, -0.128, 1.529], (0.8, -1.8, 0.3), 0.013)  # full cheek over the fold
pull([0.030, -0.138, 1.519], (0, 1.2, 0), 0.006)
pull(eye_l + [0.001, -0.016, -0.0165], (0, -0.8, 0), 0.0065, True, (1.7, 1, 0.8))  # bags below the eyes
# the photos show a narrower head behind the cheeks
slim = smooth_step(0.045, 0.078, np.abs(co[:, 0])) * smooth_step(1.42, 1.46, co[:, 2]) * smooth_step(1.655, 1.59, co[:, 2])
co[:, 0] *= 1 - 0.045 * slim
pull(marks_at(1) + [0.006, 0.002, 0.001], (1.0, -0.4, 0), 0.009)  # rounder tip, wings that show
pull(marks_at(358) + [0.001, -0.003, 0.0015], (1.1, -0.7, 0.3), 0.006)
pull(marks_at(358) + [-0.001, 0.006, 0.0095], (-0.7, 0.8, 0), 0.0045)  # the furrow above the wing
pull([0.047, -0.124, 1.531], (0.6, -1.1, 0.2), 0.012)
pull([0.0315, -0.137, 1.517], (0, 0.9, 0), 0.0055)
pull(marks_at(334) + [0.004, -0.002, -0.004], (0, -1.6, -0.9), 0.011, True, (1.6, 1, 0.8))  # the brow hangs over the eye
pull(eye_l + [-0.015, -0.012, 0.007], (0, 1.3, 0), 0.007)
print("PLACES", {k: [round(float(v), 4) for v in marks_at(k)] for k in (1, 2, 168, 10, 0, 17, 13, 14, 61, 291, 263, 362, 334, 300, 336, 358, 386, 374, 9, 280)}, "eye", eye_l, "ear", middle)
now = at_marks(co)
