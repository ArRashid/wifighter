"""Numbers that tell a broken clip: sliding, sinking, pops, bad joints. One line per clip, faults in capitals."""
import numpy as np
import motion as m

ENDS = {"low_punch": "crouch", "low_kick": "crouch", "crouch_down": "crouch", "air_punch": "jump", "air_kick": "jump"}
FREE = ("fall", "get_up", "lie", "land", "air_punch", "air_kick", "jump", "held", "held_grab", "pray", "sorry", "landing_up", "escape_up")
FREE += tuple(n + s for n in ("launch", "fall_spin", "fall_fold", "fall_out", "fall_again", "chase", "chase_start", "dash_punch", "flying_kick", "spin_kick") for s in ("", "_gandhi"))
SPEED = {"walk_forward": -0.044, "walk_back": 0.034, "walk_forward_gandhi": -0.048, "walk_back_gandhi": 0.041}
# Runs until this frame, then stands.
SPEED.update({"walk_forward_rahul": -0.054, "walk_forward_kejriwal": -0.048, "walk_forward_mamata": -0.052, "walk_back_mamata": 0.041,
              "dash_forward": -0.103, "dash_back": 0.076, "dash_forward_gandhi": -0.103, "dash_back_gandhi": 0.076})
RUNS = {"jhappi": (31, -0.095), "dash": (25, -0.092), "jhaadu": (22, -0.014)}


for _name in ("low_punch", "low_kick"):
    ENDS[_name + "_gandhi"] = "crouch_gandhi"
FREE += tuple(n + "_kejriwal" for n in ("land", "lie", "get_up"))
FREE += tuple(n + "_gandhi" for n in ("get_up", "fall", "land", "lie", "air_punch", "air_kick", "jump"))


def report(rig, name, c, pose, clips):
    b = rig.body
    turns, places = pose.world()
    said, bad = [], []
    # Feet: the ball of a foot on the ground does not move (or goes back with the ground).
    slide, where = 0.0, ""
    for s in "lr":
        ball = places[:, b.id["ball_" + s]]
        down = ball[:, 1] < 0.0155 + 0.004
        both = down[1:] & down[:-1]
        step = np.diff(ball[:, [0, 2]], axis=0) - [0, SPEED.get(name, 0.0)]
        if name in RUNS:
            step[:RUNS[name][0], 1] -= RUNS[name][1]
        if both.any():
            way = np.linalg.norm(step, axis=1) * both * 1000
            if way.max() > slide:
                slide, where = way.max(), f"{s}@{way.argmax()}"
    said.append(f"slide {slide:4.1f} mm/f {where}")
    if slide > 4.0 and name not in FREE:
        bad.append("SLIDE")
    # Joints under the floor. The knuckles of a fist are 9 cm from the wrist.
    low = {n: places[:, b.id[n], 1].min() for n in b.names if "leaf" not in n and n != "root"}
    worst = min(low, key=low.get)
    said.append(f"lowest {worst} {low[worst] * 100:5.1f} cm")
    if min(low["calf_l"], low["calf_r"]) < 0.045:
        bad.append(f"KNEE LOW {min(low['calf_l'], low['calf_r']) * 100:.1f}")
    if low[worst] < -0.005:
        bad.append("SINKS")
    # Hips stay near the origin.
    far = np.abs(places[:, b.id["pelvis"]][:, [0, 2]]).max()
    if far > 0.35:
        bad.append(f"AWAY {far:.2f}")
    # Elbows and knees: 0 is straight. They bend one way only by construction.
    for part, up, mid, end in (("elbow", "upperarm_", "lowerarm_", "hand_"), ("knee", "thigh_", "calf_", "foot_")):
        most, least = 0, 180
        for s in "lr":
            p, q, r = [places[:, b.id[n + s]] for n in (up, mid, end)]
            a = np.degrees(np.arccos(np.clip((m.unit(q - p) * m.unit(r - q)).sum(1), -1, 1)))
            most, least = max(most, a.max()), min(least, a.min())
        said.append(f"{part} {least:3.0f}-{most:3.0f}")
        if most > 152:
            bad.append(part.upper())
    # Wrist: angle between hand and forearm; and how far IK could not reach.
    wrist = 0
    for s in "lr":
        fore = m.unit(places[:, b.id["hand_" + s]] - places[:, b.id["lowerarm_" + s]])
        hand = turns[:, b.id["hand_" + s], :, 1]
        wrist = max(wrist, np.degrees(np.arccos(np.clip((fore * hand).sum(1), -1, 1))).max())
    twist = max(np.abs(rig.stretch["twist_l"]).max(), np.abs(rig.stretch["twist_r"]).max())
    said.append(f"wrist {wrist:3.0f} twist {twist:3.0f}")
    if wrist > 88:
        bad.append("WRIST")
    if twist > 115:
        bad.append("TWIST")
    short = {k: v.max() for k, v in rig.stretch.items() if k[:3] in ("arm", "leg")}
    k = max(short, key=short.get)
    if short[k] > 0.055:
        bad.append(f"SHORT {k} {short[k] * 100:.0f}cm@{int(rig.stretch[k].argmax())}")
    # Neck: the head against the chest.
    neck = np.degrees(np.linalg.norm(m.vector(np.swapaxes(c.chest_r, 1, 2) @ c.head_r), axis=1)).max()
    said.append(f"neck {neck:3.0f}")
    if neck > 88:
        bad.append("NECK")
    # Pops: the change of speed from frame to frame, in degrees; and the seam of loops and clip ends.
    main = [i for i, n in enumerate(b.names) if "leaf" not in n and n[:5] not in ("index", "middl", "ring_", "pinky", "thumb")]
    local = pose.local[:, main]
    speed = np.degrees(m.vector(np.swapaxes(local[:-1], -1, -2) @ local[1:]))
    if name in clips.LOOPS:
        seam = np.degrees(np.linalg.norm(m.vector(np.swapaxes(local[0], -1, -2) @ local[-1]), axis=-1)).max()
        jerk = np.linalg.norm(speed[0] - speed[-1], axis=-1).max()
        usual = np.linalg.norm(np.diff(speed, axis=0), axis=-1).max() if len(speed) > 1 else 0
        said.append(f"seam {seam:.2f} jerk {jerk:.1f}/{usual:.1f}")
        if seam > 0.5 or jerk > max(2.0, usual * 1.2):
            bad.append("SEAM")
    if len(speed) > 1:
        sharp = np.linalg.norm(np.diff(speed, axis=0), axis=-1)
        f, j = np.unravel_index(sharp.argmax(), sharp.shape)
        said.append(f"sharpest {sharp[f, j]:.0f} {b.names[main[j]]}@{f + 1}")
        # A blow may stop hard, nothing else.
        hit = clips.TIMES.get(name, {}).get("hit", -99)
        struck = name[:4] == "hit_" and f < 6
        if sharp[f, j] > (90 if struck else 75 if abs(f + 1 - hit) <= 4 else 42):
            bad.append("POP")
    if name in clips.TIMES:
        hit = clips.TIMES[name]["hit"]
        front = max(places[hit, b.id[n], 2] for n in ("hand_l", "hand_r", "ball_l", "ball_r", "foot_l", "foot_r"))
        said.append(f"front joint at hit {front:.2f}")
    said += getattr(c, "notes", [])
    print(f"{name:13s} {len(pose):3d}f {'; '.join(said)} {' '.join(bad)}")
    return len(bad)
