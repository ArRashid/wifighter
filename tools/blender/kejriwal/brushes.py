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
# Ears: middle size; most of them lies below the muffler.
ear = names_of("ears")
middle = co[ear][co[ear][:, 0] > 0].mean(0)
# Nose: broad and round, full wings, soft bridge.
tip, base, bridge = marks_at(1), marks_at(2), marks_at(168)
wing = marks_at(358)
pull(tip, (0, 1.6, 0.6), 0.010, False)
pull(tip + [0.007, 0.003, 0.0], (1.8, -0.6, -0.2), 0.008)
pull(wing + [0, -0.004, 0.001], (1.4, -0.8, 0.2), 0.007)
pull(marks_at(358) + [-0.001, 0.006, 0.0095], (-0.6, 0.7, 0), 0.0045)  # the furrow above the wing
# Full round cheeks, a soft fold beside the nose.
pull([0.044, -0.128, 1.529], (0.9, -1.6, 0.2), 0.014)
pull([0.030, -0.138, 1.517], (0, 1.1, 0), 0.0055)
pull(eye_l + [0.001, -0.016, -0.0165], (0, -0.6, 0), 0.0065, True, (1.7, 1, 0.8))  # bags below the eyes
# A softer, narrower jaw than MakeHuman's.
jaw_ = smooth_step(0.030, 0.062, np.abs(co[:, 0])) * smooth_step(1.525, 1.490, co[:, 2]) * smooth_step(1.44, 1.47, co[:, 2]) * smooth_step(0.0, -0.05, co[:, 1])
co[:, 0] *= 1 - 0.075 * jaw_
# The upper head is as wide as the cheeks; MakeHuman made it a cone.
wide = smooth_step(1.590, 1.640, co[:, 2]) * smooth_step(1.735, 1.690, co[:, 2])
co[:, 0] *= 1 + 0.050 * wide
pull(marks_at(1) + [0, 0.002, -0.003], (0, 1.6, 1.5), 0.009, False)  # the tip hung too low
print("PLACES", {k: [round(float(v), 4) for v in marks_at(k)] for k in (1, 2, 168, 10, 0, 17, 13, 14, 61, 291, 263, 362, 334, 300, 336, 358, 386, 374, 9, 280)}, "eye", eye_l, "ear", middle)
now = at_marks(co)
