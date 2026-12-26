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
ear = names_of("ears")
middle = co[ear][co[ear][:, 0] > 0].mean(0)
# Photos with a beard say little about depth: nose back a little, round tip, lips that show.
pull(marks_at(1), (0, 3.4, 0.4), 0.012, False)
pull(marks_at(1) + [0.006, 0.003, 0.0], (1.5, -0.4, 0), 0.008)
pull(marks_at(358) + [0, -0.003, 0.001], (1.6, -0.8, 0.2), 0.007)
pull(marks_at(358) + [-0.001, 0.006, 0.0095], (-0.6, 0.6, 0), 0.0045)
pull(marks_at(0) + [0.006, 0, -0.001], (0, -1.5, 0), 0.0075, True, (1.6, 1, 0.6))
pull(marks_at(17) + [0.006, 0, 0.002], (0, -1.7, -0.6), 0.0080, True, (1.6, 1, 0.6))
# Straight heavy brows close over the eyes, deep inner corners.
pull(marks_at(334) + [-0.004, -0.002, -0.004], (0, -2.4, -2.6), 0.011, True, (1.8, 1, 0.7))
pull(marks_at(336) + [0.002, 0, -0.004], (0, -1.2, -0.6), 0.008)
pull(eye_l + [-0.015, -0.012, 0.007], (0, 1.2, 0), 0.007)
pull(eye_l + [0.001, -0.016, -0.0165], (0, -0.5, 0), 0.0065, True, (1.7, 1, 0.8))
# Full jaw below the cheek bones, back of the head a little shorter.
pull([0.060, -0.075, 1.478], (3.0, -0.6, 0), 0.020)
pull([0.047, -0.124, 1.531], (0.6, -0.8, 0.2), 0.012)
back = smooth_step(-0.035, 0.015, co[:, 1]) * smooth_step(1.44, 1.53, co[:, 2]) * (np.abs(co[:, 0]) < 0.12)
co[:, 1] -= back * (co[:, 1] + 0.035) * 0.10
print("PLACES", {k: [round(float(v), 4) for v in marks_at(k)] for k in (1, 2, 168, 10, 0, 17, 13, 14, 61, 291, 263, 362, 334, 300, 336, 358, 386, 374, 9, 280)}, "eye", eye_l, "ear", middle)
now = at_marks(co)
