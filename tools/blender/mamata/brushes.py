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
# Skull: shorter at the back than the MakeHuman one; the hair adds its own height.
ear_y = -0.045
back = smooth_step(ear_y, ear_y + 0.05, co[:, 1]) * smooth_step(1.44, 1.53, co[:, 2]) * (np.abs(co[:, 0]) < 0.12)
co[:, 1] -= back * (co[:, 1] - ear_y) * 0.20
crown = smooth_step(1.655, 1.72, co[:, 2])
co[:, 2] -= crown * (co[:, 2] - 1.655) * 0.16
ear = names_of("ears")
middle = co[ear][co[ear][:, 0] > 0].mean(0)
# Nose: short, flat and round, with full wings.
tip, base, bridge = marks_at(1), marks_at(2), marks_at(168)
wing = marks_at(358)
pull(tip, (0, 4.2, 1.0), 0.013, False)
pull(tip + [0, 0.002, 0.014], (0, 1.6, 0), 0.010, False)
pull(tip + [0.007, 0.004, 0.0], (2.6, -0.8, -0.3), 0.009)
pull(wing + [0, -0.004, 0.001], (3.4, -1.1, 0.2), 0.0098)
pull(wing + [-0.001, 0.006, 0.0095], (-0.5, 0.6, 0), 0.0045)
# High broad cheeks, a soft fold beside the nose, soft jowls beside the chin.
cheek = marks_at(280)
pull(cheek + [0.002, 0.0, 0.002], (0.9, -2.2, 0.2), 0.018)
pull(marks_at(291) + [0.006, 0.000, 0.013], (0, 1.9, 0), 0.0055)
pull(marks_at(291) + [0.010, 0.003, 0.003], (0, 1.5, 0), 0.0050)
pull(marks_at(291) + [0.024, 0.016, -0.004], (1.0, -2.2, -0.4), 0.016)
pull([0.050, -0.122, cheek[2] - 0.016], (1.2, -1.4, 0), 0.015)  # no hollow below the cheekbone
pull(marks_at(291) + [0.006, 0.001, -0.008], (0, 1.8, 0), 0.0050)
pull(marks_at(291) + [0.017, 0.008, -0.020], (1.6, -1.8, -1.4), 0.011)  # the jowls
pull(eye_l + [0.001, -0.016, -0.0165], (0, -0.7, 0), 0.0065, True, (1.7, 1, 0.8))  # bags below the eyes
# Round and soft below: full lower cheeks, jowls, a short chin and a little softness under it.
pull([0.056, -0.100, 1.530], (3.2, -1.8, 0), 0.023)
pull(marks_at(291) + [0.025, 0.014, -0.016], (1.3, -2.6, -0.4), 0.018)
pull([0.0, -0.088, 1.462], (0, -2.6, -1.6), 0.020, False)
front_ = smooth_step(0.0, -0.05, co[:, 1])
co[:, 2] += 0.0042 * smooth_step(1.512, 1.480, co[:, 2]) * smooth_step(1.430, 1.462, co[:, 2]) * front_
broad = smooth_step(1.470, 1.525, co[:, 2]) * smooth_step(1.600, 1.550, co[:, 2]) * smooth_step(0.032, 0.055, np.abs(co[:, 0])) * front_
co[:, 0] *= 1 + 0.028 * broad
print("PLACES", {k: [round(float(v), 4) for v in marks_at(k)] for k in (1, 2, 168, 10, 0, 17, 13, 14, 61, 291, 263, 362, 334, 300, 336, 358, 386, 374, 9, 280)}, "eye", eye_l, "ear", middle)
now = at_marks(co)
