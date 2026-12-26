"""The clips of Gandhi Ji: an old man with a lathi of 1.5 m. It stays in both fists and points up at the other;
every blow with the hand is a thrust or a cut of it. See clips.py for the common moves and rig.keyed for the words.

A clip `<name>_gandhi` takes the place of the common `<name>` for him.
"""
import numpy as np
import clips as common
import motion as m
from clips import CROUCH, JUMP, STAND, clip, march, over
from rig import keyed

ARMS = ("lh", "rh", "le", "re", "lp", "rp", "ld", "rd", "lg", "rg", "rs", "ls", "lt", "gp", "lc", "rc")
MARCH_SPEED, MARCH_BACK = 0.048, 0.041


def pole(place, way, left=1.0, gap=0.42, hold=None, **more):
    """The stick: right wrist, where its tip points in the world, how much the left fist holds it, how far ahead.
    place: ("w", x, y, z), or x, y, z in the space of the chest."""
    key = dict(rh=place, rs=(*way, 1), lt=(gap, left), **more)
    if hold is not None:
        key["gp"] = (hold, 0)
    return key


# Upright and light on his feet, the tip of the stick between him and the other.
ELDER = dict(
    STAND, hips=(-0.02, 0.868, -0.02), hr=(-46, 3, 0), ch=(-38, 9, 1), hd=(-5, 4, 0),
    le=(0.75, -0.9, 0.1), re=(-1.0, -0.45, -0.35), rc=(-11, 3), rp="easy", lf=(0.09, 0, 0.25, -14, 0, 0), rf=(-0.12, 0, -0.19, -54, 8, 0),
    lh=("w", 0.06, 1.33, 0.42), **pole(("w", -0.20, 1.03, 0.09), (0.12, 0.78, 0.61)))
LOW = dict(
    ELDER, **{k: CROUCH[k] for k in ("hips", "hr", "ch", "hd", "lf", "rf")})
LOW.update(pole(("w", -0.22, 0.72, 0.12), (0.12, 0.74, 0.66)))
AIR = dict(ELDER, **{k: JUMP[k] for k in ("hips", "hr", "ch", "hd", "lf", "rf")})
AIR.update(pole(("w", -0.22, 1.12, 0.08), (0.14, 0.70, 0.70)))
BASES = ((STAND, ELDER), (CROUCH, LOW), (JUMP, AIR))


def lathi_act(*poles, base=None, deep=0.0):
    """Plays the keys of a common move with the stick in hand: legs and trunk from there, arms from `poles`:
    [(frame, key)]. Its stances become those of Gandhi Ji."""
    def act(rig, keys, old=None, loop=False, lag=None):
        new, own = {}, base
        for theirs, ours in BASES:
            if own is None and old is theirs:
                own = ours
        lead, rear = own["lf"][2] - STAND["lf"][2], own["rf"][2] - STAND["rf"][2]
        if own is not ELDER:
            lead = rear = 0.0
        for f, key in keys:
            whole = next((ours for theirs, ours in BASES if key == theirs), None)
            if whole is None:
                whole = {k: v for k, v in key.items() if k not in ARMS}
                for foot, shift in (("lf", lead), ("rf", rear)):
                    if foot in whole:
                        x, y, z, *turn = whole[foot]
                        whole[foot] = (x, y, z + shift, *turn)
            new.setdefault(f, {}).update(whole)
        for f, key in poles:
            new.setdefault(f, {}).update(key)
        return keyed(rig, sorted(new.items()), own if old in (STAND, CROUCH, JUMP) else dict(own, **{k: v for k, v in old.items() if k not in ARMS}), loop, lag)
    return act


# --- Standing, walking, crouching --------------------------------------------------------

@clip(loop=True, free="", loose=0.8)
def idle_gandhi(rig, src):
    """Calm, but awake: he breathes, shifts his weight, and the tip of the stick keeps measuring the other."""
    return keyed(rig, [
        (0, {}),
        (18, dict(hips=(-0.002, 0.848, 0.004), hr=(-43, 4.5, 1.5), ch=(-34, 12, 2), hd=(-5, 2, 0))),
        (23, pole(("w", -0.19, 0.995, 0.10), (0.10, 0.75, 0.66))),
        (40, dict(hips=(-0.03, 0.874, -0.03), hr=(-48, 2, -1), ch=(-41, 7, 0), hd=(-5, 5, 1))),
        (46, pole(("w", -0.205, 1.05, 0.075), (0.15, 0.81, 0.57))),
        (60, dict(hips=(-0.026, 0.852, -0.036), hr=(-47, 3.5, -1), ch=(-38, 11, 0), hd=(-7, 3, -1), rf=(-0.12, 0, -0.19, -54, 4, 0))),
        (65, pole(("w", -0.20, 1.005, 0.08), (0.08, 0.79, 0.61))),
        (80, {})], ELDER, loop=True)


# He marches: hips to the front, heel first, the stick swings against the step.
MARCH = dict(
    ELDER, hips=(-0.015, 0.875, 0.0), hr=(-30, 5, 0), ch=(-28, 10, 0), hd=(-6, 3, 0),
    lf=(0.085, 0, 0.0, -8, 0, 0), rf=(-0.095, 0, 0.0, -22, 0, 0))


def _march(rig, middle, speed, lean):
    n, starts = 24, (0, 12)
    keys = march(rig, n, 13, starts, middle, speed, lean, MARCH)
    way = 1 if speed > 0 else -1
    for side, land in zip((1.0, -1.0), starts):
        keys[(land + 3) % n].update(pole(("w", -0.20, 1.01, 0.10 + 0.035 * side * way), (0.12 - 0.03 * side, 0.76, 0.63)))
        keys[(land + 9) % n].update(pole(("w", -0.20, 1.045, 0.10), (0.12, 0.80, 0.59)))
    return keyed(rig, sorted(keys.items()), MARCH, loop=True)


@clip(loop=True, free="")
def walk_forward_gandhi(rig, src):
    return _march(rig, 0.03, MARCH_SPEED, 6)


@clip(loop=True, free="")
def walk_back_gandhi(rig, src):
    return _march(rig, -0.03, -MARCH_BACK, 0)


@clip(loop=True, free="")
def crouch_gandhi(rig, src):
    return keyed(rig, [
        (0, {}),
        (24, dict(hips=(-0.01, 0.482, -0.075), hr=(-44, 17, 1), ch=(-31, 33, 2), hd=(-6, 2, 0))),
        (29, pole(("w", -0.215, 0.69, 0.13), (0.10, 0.71, 0.70))),
        (44, dict(hr=(-47, 16, -1), ch=(-36, 31, 1))),
        (60, {})], LOW, loop=True)


GUARD = dict(ELDER, hips=(-0.02, 0.83, -0.08), hr=(-40, 3, 0), ch=(-30, 12, 0), hd=(-6, 12, 0), rf=(-0.12, 0, -0.19, -54, 12, 0))
# The stick stands before him like a bar, one fist at the hip, one above the brow.
GUARD.update(pole(("w", -0.12, 0.98, 0.32), (0.06, 0.985, 0.16), gap=0.50, hold=0.55))
GUARD_LOW = dict(LOW, hips=(-0.02, 0.50, -0.11), ch=(-28, 24, 0), hd=(-4, 12, 0))
GUARD_LOW.update(pole(("w", -0.12, 0.62, 0.36), (0.06, 0.98, 0.18), gap=0.46, hold=0.45))


@clip(loop=True, free="")
def block_gandhi(rig, src):
    return keyed(rig, [(0, {}), (20, dict(hips=(-0.015, 0.82, -0.085), ch=(-30, 14, 0))), (40, {})], GUARD, loop=True)


@clip(loop=True, free="")
def block_low_gandhi(rig, src):
    return keyed(rig, [(0, {}), (20, dict(hips=(-0.02, 0.49, -0.115), ch=(-28, 26, 0))), (40, {})], GUARD_LOW, loop=True)


@clip(free="")
def block_hit_gandhi(rig, src):
    """The stick takes the blow and is driven back at him; the rear leg gives and pushes again."""
    return keyed(rig, [
        (0, {}),
        (3, dict(hips=(-0.025, 0.79, -0.18), hr=(-36, -4, 0), ch=(-22, 3, 2), hd=(-3, 16, 0),
                 **pole(("w", -0.12, 0.98, 0.17), (0.06, 0.985, -0.10), gap=0.50))),
        (7, dict(hips=(-0.025, 0.785, -0.175), hr=(-37, -1, 0), ch=(-24, 8, 1), **pole(("w", -0.12, 0.96, 0.19), (0.06, 0.985, -0.05), gap=0.50))),
        (13, dict(hips=(-0.02, 0.815, -0.11), hd=(-6, 14, 0), **pole(("w", -0.12, 0.98, 0.29), (0.06, 0.985, 0.16), gap=0.50))),
        (20, {})], GUARD, lag=dict(ch=0, hd=1))


# --- Jumping -----------------------------------------------------------------------------

@clip(free="")
def jump_start_gandhi(rig, src):
    return common.jump_start(rig, src, lathi_act((4, pole(("w", -0.24, 0.80, 0.08), (0.12, 0.72, 0.68))), (8, pole(("w", -0.22, 1.16, 0.10), (0.12, 0.80, 0.58)))))


@clip(free="")
def jump_gandhi(rig, src):
    return common.jump(rig, src, lathi_act((0, pole(("w", -0.22, 1.16, 0.10), (0.12, 0.80, 0.58))), (13, pole(("w", -0.22, 1.12, 0.08), (0.14, 0.70, 0.70))),
                                           (22, pole(("w", -0.24, 1.14, 0.04), (0.16, 0.66, 0.73))), (40, pole(("w", -0.22, 1.10, 0.08), (0.12, 0.76, 0.64)))))


@clip(free="")
def jump_land_gandhi(rig, src):
    return common.jump_land(rig, src, lathi_act((0, pole(("w", -0.22, 1.10, 0.08), (0.12, 0.76, 0.64))), (5, pole(("w", -0.23, 0.72, 0.14), (0.12, 0.66, 0.74))),
                                                (9, pole(("w", -0.23, 0.74, 0.14), (0.12, 0.68, 0.72)))))


# --- Being hit ---------------------------------------------------------------------------
# The arms go with the chest; the stick tips back with it and comes to the front last.

@clip(free="")
def hit_high_gandhi(rig, src):
    return common.hit_high(rig, src, lathi_act(
        (4, pole((-0.17, -0.27, 0.13), (0.20, 0.97, 0.10))), (7, pole((-0.19, -0.27, 0.15), (0.28, 0.95, 0.10))),
        (15, pole((-0.13, -0.27, 0.16), (0.14, 0.72, 0.68)))))


@clip(free="")
def hit_low_gandhi(rig, src):
    return common.hit_low(rig, src, lathi_act(
        (5, pole((-0.22, -0.24, 0.20), (0.35, 0.45, 0.82), 0.0, lh=(0.30, -0.10, 0.32), le=(0.7, -0.6, -0.3), lg=(0.3, 0))),
        (11, pole((-0.20, -0.24, 0.20), (0.30, 0.52, 0.80), 0.0, lh=(0.24, -0.16, 0.34))),
        (19, pole((-0.13, -0.26, 0.17), (0.14, 0.70, 0.70), 1.0))))


@clip(free="")
def hit_body_gandhi(rig, src):
    return common.hit_body(rig, src, lathi_act(
        (4, pole((-0.11, -0.27, 0.15), (0.20, 0.62, 0.76))), (9, pole((-0.10, -0.27, 0.16), (0.28, 0.42, 0.86))),
        (17, pole((-0.12, -0.26, 0.16), (0.16, 0.62, 0.77)))))


@clip(free="")
def hit_heavy_gandhi(rig, src):
    return common.hit_heavy(rig, src, lathi_act(
        (5, pole((-0.16, -0.26, 0.20), (0.16, 0.55, 0.82), 0.0, lh=(0.22, -0.10, 0.42), le=(0.8, -0.6, 0), lg=(0.2, 0))),
        (9, pole((-0.12, -0.26, 0.17), (0.22, 0.45, 0.86), 0.0, lh=(0.10, -0.22, 0.30))), (17, pole((-0.12, -0.26, 0.17), (0.18, 0.55, 0.81), 0.4)),
        (25, pole((-0.13, -0.26, 0.16), (0.13, 0.70, 0.70), 1.0, le=(0.75, -0.9, 0.1)))))


@clip(free="")
def hit_spin_gandhi(rig, src):
    """One hand is torn off the stick and grabs it again as he catches himself."""
    return common.hit_spin(rig, src, lathi_act(
        (5, pole((-0.24, -0.18, 0.18), (-0.10, 0.96, -0.25), 0.0, lh=(0.40, 0.02, 0.16), le=(0.6, -0.5, -0.5), lg=(0.2, 0))),
        (11, pole((-0.26, -0.24, 0.16), (-0.05, 0.90, 0.42), 0.0, lh=(0.40, -0.18, 0.06))),
        (18, pole((-0.20, -0.25, 0.18), (0.08, 0.66, 0.75), 0.0, lh=(0.16, -0.10, 0.34), lg=(0.5, 0))),
        (25, pole((-0.13, -0.26, 0.16), (0.12, 0.72, 0.68), 1.0, le=(0.75, -0.9, 0.1)))))


# Thrown on his back he keeps the stick in the right hand; it comes down flat beside him.
FLAT = (-0.06, 0.02, 0.99)
ROLLING = dict(common.ROLLING, rp="easy", **{k: ELDER[k] for k in ("le", "re")})
ROLLING.update(pole(("w", -0.42, 0.60, 0.12), (0.02, 0.45, 0.89), 0.0, hold=0.75))
LYING = dict(common.LYING, rp="easy", lf=(0.13, 0, 0.25, 6, 0, 0), le=(0.9, -0.2, -0.3), re=(-0.8, -0.3, -0.5))
LYING.update(pole(("w", -0.40, 0.07, -0.16), FLAT, 0.0, hold=0.75))


@clip(free="", loose=0.0)
def fall_gandhi(rig, src):
    return common.fall(rig, src, lathi_act(
        (3, pole(("w", -0.26, 1.02, 0.30), (0.12, 0.76, 0.64), 0.6, lh=("w", 0.16, 1.16, 0.50))),
        (8, pole(("w", -0.30, 0.88, 0.32), (0.10, 0.68, 0.73), 0.0, lh=("w", 0.32, 0.98, 0.40), le=(0.8, -0.6, -0.2), lg=(0.25, 0), hold=0.68)),
        (14, pole(("w", -0.36, 0.76, 0.26), (0.06, 0.58, 0.81), 0.0, lh=("w", 0.46, 0.94, 0.22), hold=0.75)),
        (21, {k: v for k, v in ROLLING.items() if k != "rp"})))


@clip(free="", loose=0.0)
def land_gandhi(rig, src):
    return common.land(rig, src, lathi_act(
        (3, pole(("w", -0.43, 0.30, -0.02), (-0.02, 0.22, 0.97), 0.0, lh=("w", 0.58, 0.40, -0.22), hold=0.75)),
        (6, pole(("w", -0.42, 0.075, -0.12), FLAT, 0.0, lh=("w", 0.58, 0.06, -0.34), hold=0.75)),
        (9, pole(("w", -0.41, 0.085, -0.14), FLAT, 0.0, lh=("w", 0.55, 0.13, -0.32), lf=(0.15, 0.14, 0.27, 8, -14, 0), hold=0.75)),
        (12, dict(lh=("w", 0.40, 0.24, -0.34), lf=(0.13, 0, 0.25, 6, 0, 0))),
        (26, {k: v for k, v in LYING.items() if k != "rp"}), base=ROLLING))


@clip(loop=True, free="", loose=0.0)
def lie_gandhi(rig, src):
    return common.lie(rig, src, lathi_act((36, dict(lh=("w", 0.09, 0.285, -0.36))), base=LYING))


@clip(free="", loose=0.0)
def get_up_gandhi(rig, src):
    """He rolls up over the left hand; the fist with the stick helps on the other side."""
    hand = dict(lh=("w", 0.40, 0.135, -0.50), lp=("w", 0, -1, 0.1), ld=("w", 0.4, 0.1, -1, 1), lg=(0.05, 0), le=(0.7, 0.2, -0.8))
    return common.get_up(rig, src, lathi_act(
        (5, pole(("w", -0.42, 0.075, -0.16), FLAT, 0.0, hold=0.75, **hand)),
        (10, pole(("w", -0.42, 0.12, -0.12), (-0.02, 0.08, 0.99), 0.0, hold=0.72, **hand)),
        (15, pole(("w", -0.34, 0.44, 0.0), (0.04, 0.42, 0.91), 0.0, hold=0.66, **hand)),
        (19, pole(("w", -0.26, 0.70, 0.12), (0.10, 0.64, 0.76), 0.3, lh=("w", 0.16, 0.86, 0.40), ld=("w", 0.4, 0, -1, 0), lg=(0.5, 0), le=(0.75, -0.9, 0.1), rf=ELDER["rf"])),
        (24, pole(("w", -0.21, 0.90, 0.12), (0.12, 0.75, 0.65), 1.0, lf=ELDER["lf"], rf=ELDER["rf"])), base=LYING))


@clip(loop=True, free="", loose=0.0)
def dizzy_gandhi(rig, src):
    """Both hands on the planted stick; he hangs on it and circles around it, the head rolls after."""
    n = 120
    base = dict(ELDER, hips=(0, 0.84, -0.06), hr=(-32, 8, 0), ch=(-24, 24, 0), hd=(-14, 20, 0),
                lf=(0.14, 0, 0.18, -8, 0, 0), rf=(-0.16, 0, -0.16, -46, 6, 0))
    keys = {}
    for f in range(0, n + 1, 5):
        a = 2 * np.pi * f / n
        keys[f] = dict(
            hips=(0.045 * np.cos(a), 0.83 + 0.012 * np.cos(2 * a), -0.07 + 0.08 * np.sin(a)),
            hr=(-32 + 5 * np.cos(a), 8 + 4 * np.sin(a - 0.4), 5 * np.cos(a)),
            ch=(-24 + 10 * np.cos(a - 0.6), 24 + 10 * np.sin(a - 0.8), -7 * np.cos(a - 0.6)),
            hd=(-14 + 20 * np.cos(a - 1.3), 18 + 16 * np.sin(a - 1.5), -18 * np.cos(a - 1.3)),
            **pole(("w", -0.10 + 0.02 * np.cos(a), 1.0, 0.38), (-0.04 * np.cos(a), 1.0, -0.10 - 0.05 * np.sin(a)), gap=0.13, hold=1.2))
    return keyed(rig, sorted(keys.items()), base, loop=True, lag={})


# --- Attacks -----------------------------------------------------------------------------

@clip(times=(7, 10, 26), free="")
def punch_gandhi(rig, src):
    """A short thrust at the throat: the stick is drawn back to the hip and shot out of both hands with a step."""
    return keyed(rig, [
        (0, {}),
        (3, dict(hips=(-0.03, 0.855, -0.075), hr=(-54, 4, 0), ch=(-52, 9, 0), **pole(("w", -0.26, 1.02, -0.10), (0.14, 0.40, 0.90), gap=0.40))),
        (4, dict(lf=(0.09, 0.04, 0.26, -12, -10, 0))),
        (5, pole(("w", -0.21, 1.04, 0.04), (0.15, 0.26, 0.95), gap=0.38)),
        (7, dict(hips=(0.0, 0.80, 0.10), hr=(-40, 8, 0), ch=(-26, 14, 2), hd=(-3, 6, -2), lf=(0.09, 0, 0.40, -8, 0, 0), rf=(-0.12, 0, -0.19, -46, 38, 0),
                 **pole(("w", -0.15, 1.06, 0.26), (0.11, 0.20, 0.97), gap=0.34, hold=0.72))),
        (10, dict(hips=(0.0, 0.797, 0.108), ch=(-25, 15, 2), **pole(("w", -0.145, 1.06, 0.272), (0.11, 0.195, 0.97), gap=0.34, hold=0.72))),
        (14, dict(hips=(-0.01, 0.82, 0.06), ch=(-34, 12, 1), **pole(("w", -0.19, 1.04, 0.10), (0.12, 0.38, 0.92), gap=0.38, hold=0.66), lf=(0.09, 0, 0.40, -10, 0, 0))),
        (20, dict(lf=(0.09, 0.025, 0.29, -13, 0, 0), **pole(("w", -0.20, 1.06, 0.07), (0.12, 0.72, 0.68)))),
        (26, ELDER)], ELDER, lag=dict(ch=0, hd=0))


@clip(times=(8, 11, 32), free="")
def punch_2_gandhi(rig, src):
    """A cut from above: the stick swings back over the shoulder and whips down on the crown."""
    return keyed(rig, [
        (0, {}),
        (4, dict(hips=(-0.035, 0.87, -0.06), hr=(-52, -2, 0), ch=(-50, -4, 3), hd=(-6, 2, 0), re=(-0.9, -0.1, 0.5), le=(0.9, 0.1, 0.5), **pole(("w", -0.24, 1.36, 0.11), (0.02, 0.92, -0.38), gap=0.32))),
        (6, dict(hr=(-44, 4, 0), **pole(("w", -0.19, 1.34, 0.20), (0.06, 0.93, 0.36), gap=0.33))),
        (7, pole(("w", -0.15, 1.28, 0.25), (0.07, 0.60, 0.80), gap=0.35)),
        (8, dict(hips=(0.01, 0.80, 0.09), hr=(-30, 12, 0), ch=(-12, 24, -2), hd=(-2, 6, 2), rf=(-0.12, 0, -0.19, -40, 44, 0), re=(-0.9, -0.5, 0.1), le=(0.9, -0.6, 0.2),
                 **pole(("w", -0.10, 1.10, 0.29), (0.08, 0.16, 0.985), gap=0.34, hold=0.70))),
        (11, dict(hips=(0.012, 0.79, 0.10), ch=(-10, 27, -2), **pole(("w", -0.095, 1.04, 0.30), (0.08, 0.06, 0.99), gap=0.34, hold=0.70))),
        (16, dict(hips=(0.0, 0.805, 0.07), ch=(-18, 25, 0), **pole(("w", -0.12, 1.0, 0.24), (0.10, 0.10, 0.99), gap=0.36))),
        (24, dict(hr=(-42, 5, 0), ch=(-32, 13, 1), hips=(-0.01, 0.85, 0.0), rf=(-0.12, 0, -0.19, -52, 16, 0), **pole(("w", -0.19, 1.0, 0.12), (0.12, 0.62, 0.77)))),
        (32, ELDER)], ELDER, lag=dict(ch=0.5, hd=0))


@clip(times=(14, 18, 48), source="CMU 135_11 side kick (free to use), re-timed, arms, head and ends hand-keyed", free="", loose=0.0)
def kick_gandhi(rig, src):
    """The side kick with the stick held close across the body."""
    return common.kick(rig, src, lathi_act(
        (8, pole((-0.14, -0.24, 0.16), (0.06, 0.62, 0.78), gap=0.40)), (14, pole((-0.14, -0.26, 0.15), (0.10, 0.42, 0.90), gap=0.40)),
        (18, pole((-0.14, -0.26, 0.15), (0.10, 0.42, 0.90), gap=0.40)), (30, pole((-0.14, -0.24, 0.16), (0.10, 0.66, 0.74), gap=0.40)), base=ELDER))


@clip(times=(7, 10, 26), free="")
def low_punch_gandhi(rig, src):
    """The same thrust from below, at the belt."""
    return keyed(rig, [
        (0, {}),
        (3, dict(hips=(-0.03, 0.50, -0.13), hr=(-50, 14, 0), ch=(-46, 26, 0), **pole(("w", -0.25, 0.76, -0.08), (0.14, 0.30, 0.94), gap=0.38))),
        (7, dict(hips=(0.0, 0.49, 0.03), hr=(-42, 18, 0), ch=(-24, 32, 2), hd=(-4, 2, -2), rf=(-0.15, 0, -0.20, -46, 52, 0),
                 **pole(("w", -0.13, 0.76, 0.27), (0.11, 0.04, 0.99), gap=0.33, hold=0.76))),
        (10, dict(hips=(0.0, 0.487, 0.04), ch=(-23, 33, 2), **pole(("w", -0.125, 0.76, 0.282), (0.11, 0.04, 0.99), gap=0.33, hold=0.76))),
        (15, dict(hips=(-0.01, 0.49, -0.02), ch=(-30, 31, 2), **pole(("w", -0.20, 0.76, 0.10), (0.12, 0.32, 0.93), gap=0.38))),
        (26, LOW)], LOW, lag=dict(ch=0, hd=0))


@clip(times=(10, 14, 36), free="")
def low_kick_gandhi(rig, src):
    return common.low_kick(rig, src, lathi_act(
        (4, pole((-0.17, -0.16, 0.17), (0.07, 0.82, 0.56))), (10, pole((-0.18, -0.20, 0.17), (-0.10, 0.95, 0.28))), (14, pole((-0.18, -0.20, 0.17), (-0.10, 0.95, 0.28))),
        (24, pole((-0.15, -0.23, 0.17), (0.06, 0.82, 0.56)))))


@clip(times=(7, 15, 34), free="")
def air_punch_gandhi(rig, src):
    """Out of the air the stick comes down over his head on whoever stands below."""
    return keyed(rig, [
        (0, {}),
        (4, dict(hr=(-48, 2, 0), ch=(-46, 2, 0), hd=(-4, 14, 0), re=(-0.9, -0.1, 0.5), le=(0.9, 0.1, 0.5), **pole(("w", -0.22, 1.43, 0.14), (0.02, 0.96, -0.24), gap=0.32))),
        (6, pole(("w", -0.16, 1.37, 0.31), (0.06, 0.45, 0.89), gap=0.33)),
        (7, dict(hips=(0, 0.95, -0.04), hr=(-26, 26, 0), ch=(-10, 42, -3), hd=(0, 22, 0), lf=(0.12, 0.38, 0.10, -6, 40, 0), rf=(-0.14, 0.40, -0.40, -16, 64, 0), re=(-0.9, -0.4, 0.0), le=(0.9, -0.5, 0.2),
                 **pole(("w", -0.12, 1.20, 0.38), (0.08, -0.38, 0.92), gap=0.30, hold=0.84))),
        (15, dict(hips=(0, 0.95, -0.04), hr=(-25, 28, 0), ch=(-8, 46, -3), rf=(-0.14, 0.38, -0.38, -16, 62, 0),
                  **pole(("w", -0.12, 1.10, 0.36), (0.08, -0.62, 0.78), gap=0.30, hold=0.84))),
        (24, dict(ch=(-18, 34, 0), **pole(("w", -0.18, 1.06, 0.20), (0.12, 0.25, 0.96), gap=0.38))),
        (34, over(AIR))], AIR, lag=dict(ch=0.5, hd=0))


@clip(times=(8, 16, 36), free="")
def air_kick_gandhi(rig, src):
    return common.air_kick(rig, src, lathi_act(
        (4, pole((-0.14, -0.20, 0.17), (0.08, 0.90, 0.42), gap=0.38)), (8, pole((-0.14, -0.18, 0.17), (-0.06, 0.99, 0.08), gap=0.38)),
        (16, pole((-0.14, -0.18, 0.17), (-0.06, 0.99, 0.06), gap=0.38)), (25, pole((-0.14, -0.21, 0.17), (0.08, 0.86, 0.50), gap=0.40))))


@clip(times=(7, 9, 38), free="")
def grab_gandhi(rig, src):
    """The stick is laid across and both fists shoot out with it at the collar; empty, he pulls it back to the chest."""
    return keyed(rig, [
        (0, {}),
        (3, dict(hips=(-0.03, 0.83, -0.07), hr=(-40, 6, 0), ch=(-30, 12, 0), **pole(("w", -0.21, 1.16, 0.18), (0.62, 0.62, 0.48), gap=0.34))),
        (4, dict(lf=(0.09, 0.04, 0.27, -12, -10, 0))),
        (7, dict(hips=(0, 0.80, 0.14), hr=(-14, 12, 0), ch=(-6, 22, 0), hd=(-2, 4, 0), lf=(0.15, 0, 0.36, 0, 0, 0), rf=(-0.12, 0, -0.19, -40, 46, 0),
                 re=(-0.9, -0.6, 0), le=(0.9, -0.6, 0), **pole(("w", -0.16, 1.32, 0.62), (0.97, 0.20, 0.10), gap=0.32))),
        (9, dict(hips=(0, 0.797, 0.15), **pole(("w", -0.16, 1.32, 0.63), (0.97, 0.20, 0.10), gap=0.32))),
        (18, dict(hips=(-0.01, 0.815, 0.06), hr=(-28, 8, 0), ch=(-20, 17, 0), lf=(0.15, 0, 0.36, -4, 0, 0),
                  **pole(("w", -0.19, 1.18, 0.36), (0.72, 0.60, 0.35), gap=0.34))),
        (26, dict(lf=(0.11, 0.03, 0.30, -10, 0, 0), ch=(-32, 13, 1), re=(-0.7, -0.6, -0.6), le=(0.75, -0.9, 0.1), **pole(("w", -0.20, 1.07, 0.18), (0.30, 0.77, 0.56), gap=0.40))),
        (38, ELDER)], ELDER, lag=dict(ch=0, hd=0))


@clip(free="")
def throw_gandhi(rig, src):
    """The lift and heave of the common throw, the stick lies across the other's chest between the fists."""
    across = (0.98, 0.12, 0.05)
    return common.throw(rig, src, lathi_act(
        (0, pole(("w", -0.16, 1.32, 0.56), across, gap=0.30)), (7, pole(("w", -0.16, 1.28, 0.42), across, gap=0.30)), (13, pole(("w", -0.16, 1.21, 0.42), across, gap=0.30)),
        (20, pole(("w", -0.16, 1.50, 0.42), across, gap=0.30)), (28, pole(("w", -0.16, 1.34, 0.74), across, gap=0.30)), (33, pole(("w", -0.17, 1.10, 0.66), (0.92, 0.20, 0.30), gap=0.32)),
        (40, pole(("w", -0.20, 1.06, 0.30), (0.40, 0.70, 0.58), gap=0.38)), base=ELDER))


# --- Specials ----------------------------------------------------------------------------

@clip(times=(18, 22, 50), free="")
def salt(rig, src):
    """Dandi: he leans on the planted stick, scoops deep before the front foot, and the salt flies low."""
    return keyed(rig, [
        (0, {}),
        (5, dict(hips=(-0.02, 0.70, -0.09), hr=(-36, 24, 0), ch=(-18, 40, -4), hd=(-6, 22, 0), le=(0.8, -0.3, -0.5), lg=(0.3, 0),
                 lh=("w", 0.24, 0.68, 0.34), **pole(("w", -0.32, 0.88, 0.16), (-0.02, 0.99, 0.10), 0.0, hold=0.95))),
        (10, dict(hips=(-0.02, 0.45, -0.06), hr=(-26, 38, -4), ch=(-4, 70, -8), hd=(-10, 38, 0), ld=("w", -0.1, -0.5, 0.9, 0.7), lp=("w", -0.2, -0.3, 1),
                  lh=("w", 0.21, 0.115, 0.30), rf=(-0.12, 0, -0.19, -50, 46, 0), re=(-0.8, 0.1, -0.5), **pole(("w", -0.34, 0.80, 0.22), (-0.04, 0.99, 0.05), 0.0, hold=0.95))),
        (13, dict(hips=(-0.01, 0.44, 0.02), ch=(-18, 72, -6), lh=("w", 0.17, 0.135, 0.46), hd=(-8, 32, 0), lg=(0.5, 0), lp=("w", -0.1, 0.5, 1))),
        (15, dict(lf=(0.10, 0.03, 0.30, -10, -6, 0))),
        (16, dict(ch=(-38, 58, 0), lh=("w", 0.12, 0.27, 0.68))),
        (18, dict(hips=(0.0, 0.56, 0.13), hr=(-48, 24, 0), ch=(-54, 40, 6), hd=(-4, 14, 0), lh=("w", 0.05, 0.60, 0.82), le=(0.6, -0.9, 0),
                  ld=("w", 0, 0.1, 1, 0.8), lp=("w", 0, 1, 0.3), lg=(0.05, 0), lf=(0.10, 0, 0.36, -10, 0, 0), rf=(-0.12, 0, -0.19, -40, 54, 0),
                  **pole(("w", -0.36, 0.86, 0.10), (-0.10, 0.98, 0.16), 0.0, hold=0.95))),
        (22, dict(hips=(0.0, 0.60, 0.14), hr=(-52, 20, 0), ch=(-60, 34, 7), lh=("w", 0.02, 0.80, 0.85))),
        (27, dict(lh=("w", 0.06, 0.98, 0.72), lg=(0.2, 0))),
        (33, dict(hips=(-0.01, 0.76, 0.03), hr=(-44, 10, 0), ch=(-44, 22, 2), hd=(-5, 8, 0), lh=("w", 0.08, 1.16, 0.52), le=(0.6, -1, -0.1), lg=(0.6, 0), ld=("w", 0, 0.9, 0.35, 0),
                  rf=(-0.12, 0, -0.19, -50, 26, 0), lf=(0.10, 0, 0.36, -12, 0, 0), re=(-0.7, -0.6, -0.6), **pole(("w", -0.27, 0.94, 0.12), (0.04, 0.88, 0.46), 0.0, hold=0.75))),
        (40, dict(lf=(0.095, 0.03, 0.30, -13, 0, 0), **pole(("w", -0.21, 1.0, 0.10), (0.11, 0.80, 0.59), 1.0, hold=0.6))),
        (50, ELDER)], ELDER, lag=dict(ch=0.5, hd=1))


@clip(times=(16, 20, 52), free="")
def lathi(rig, src):
    """The stick goes back over the shoulder, the hands slide to its end, the body drops, and it scythes round at
    ankle height."""
    return keyed(rig, [
        (0, {}),
        (6, dict(hips=(-0.03, 0.83, -0.08), hr=(-60, 4, 0), ch=(-68, 8, 4), hd=(-10, 6, 0),
                 **pole(("w", -0.30, 1.24, -0.06), (-0.30, 0.72, -0.62), gap=0.24, hold=0.45))),
        (10, dict(hips=(-0.03, 0.74, -0.08), hr=(-64, 10, 0), ch=(-76, 20, 6), hd=(-10, 2, 0), lf=(0.10, 0.05, 0.30, -14, -8, 0),
                  **pole(("w", -0.40, 1.08, -0.06), (-0.72, 0.30, -0.62), gap=0.22, hold=0.36))),
        (13, dict(hips=(0, 0.62, 0.02), hr=(-42, 18, 0), ch=(-46, 38, 4), lf=(0.11, 0, 0.42, -10, 0, 0),
                  **pole(("w", -0.40, 0.66, 0.24), (-0.90, -0.22, 0.38), gap=0.20, hold=0.30))),
        (16, dict(hips=(0.03, 0.53, 0.12), hr=(-14, 24, 0), ch=(-10, 50, -4), hd=(-2, 6, 0), rf=(-0.12, 0, -0.19, -24, 60, 0),
                  **pole(("w", -0.14, 0.50, 0.58), (-0.04, -0.30, 0.95), gap=0.20, hold=0.24))),
        (20, dict(hips=(0.04, 0.525, 0.12), hr=(-2, 24, 0), ch=(12, 50, -6), hd=(0, 4, 0), **pole(("w", 0.04, 0.50, 0.58), (0.46, -0.30, 0.84), gap=0.20, hold=0.24))),
        (26, dict(hips=(0.03, 0.60, 0.08), hr=(-4, 18, 0), ch=(12, 36, -4), **pole(("w", 0.08, 0.68, 0.48), (0.66, 0.10, 0.74), gap=0.22, hold=0.32))),
        (35, dict(hips=(0, 0.77, 0.0), hr=(-30, 8, 0), ch=(-20, 20, 0), hd=(-4, 5, 0), rf=(-0.12, 0, -0.19, -46, 30, 0), lf=(0.11, 0, 0.42, -12, 0, 0),
                  **pole(("w", -0.10, 0.92, 0.28), (0.40, 0.52, 0.75), gap=0.36, hold=0.50))),
        (43, dict(lf=(0.09, 0.04, 0.31, -14, 0, 0), rf=(-0.12, 0, -0.19, -52, 16, 0), **pole(("w", -0.18, 1.01, 0.14), (0.18, 0.74, 0.65), hold=0.6))),
        (52, ELDER)], ELDER, lag=dict(ch=1, hd=0))


@clip(loop=True, free="")
def charkha(rig, src):
    """Both hands on the rim of a wheel in front of the chest (wrists around 0, 1.08, 0.39; radius 0.15), half a turn apart."""
    n = 26
    base = dict(STAND, hips=(-0.01, 0.81, 0.0), hr=(-26, 6, 0), ch=(-6, 17, 0), hd=(-4, 10, 0), le=(1, -0.6, 0), re=(-1, -0.6, 0),
                lp=(-1, 0, 0), rp=(1, 0, 0), lg=(0.65, 0), rg=(0.65, 0), lf=(0.13, 0, 0.25, -10, 0, 0), rf=(-0.15, 0, -0.19, -50, 8, 0))
    keys = {}
    for f in range(0, n + 1, 2):
        a = 2 * np.pi * f / n
        s, c = np.sin(a), np.cos(a)
        keys[f] = dict(lh=("w", 0.11, 1.08 + 0.15 * c, 0.39 + 0.15 * s), rh=("w", -0.11, 1.08 - 0.15 * c, 0.39 - 0.15 * s),
                       ch=(-6 + 10 * np.sin(a - 0.3), 17 + 1.5 * np.sin(2 * a), 5 * c), hr=(-26 + 3 * np.sin(a - 0.1), 4, 0),
                       hips=(-0.01 + 0.012 * s, 0.81 + 0.008 * np.cos(2 * a), 0.0), hd=(-4 + 2 * s, 10, 0))
    return keyed(rig, sorted(keys.items()), base, loop=True, lag={})


@clip(times=(13, 18, 54), free="l")
def dandi(rig, src):
    """Lifts the stick to the sky with one hand, stamps, and points the way: march!"""
    return keyed(rig, [
        (0, {}),
        (5, dict(hips=(-0.03, 0.88, -0.07), hr=(-50, 0, 0), ch=(-48, 0, 4), hd=(-6, -4, 0), re=(-0.8, -0.8, -0.3), le=(0.6, -1, -0.1), lg=(0.6, 0),
                 lh=("w", 0.14, 1.16, 0.38), **pole(("w", -0.32, 1.46, 0.10), (-0.06, 0.99, 0.0), 0.0, hold=0.5))),
        (9, dict(hips=(-0.03, 0.89, -0.09), hr=(-52, -4, 0), ch=(-52, -8, 5), hd=(-6, -10, 0), lf=(0.10, 0.17, 0.26, -10, -4, 0),
                 lh=("w", 0.16, 1.04, 0.34), **pole(("w", -0.32, 1.70, 0.04), (-0.08, 0.95, -0.28), 0.0, hold=0.42))),
        (13, dict(hips=(0.02, 0.80, 0.12), hr=(-14, 6, 0), ch=(6, 14, -4), hd=(0, 2, 0), re=(-0.4, -1, 0), lf=(0.10, 0, 0.42, -8, 0, 0), rf=(-0.12, 0, -0.19, -26, 52, 0),
                  lh=("w", 0.32, 0.98, -0.04), le=(0.8, 0, -0.8), lg=(1, 0), lp=(-0.5, 0, -1), **pole(("w", -0.10, 1.34, 0.70), (0.06, 0.36, 0.93), 0.0, hold=0.36))),
        (18, dict(hips=(0.02, 0.795, 0.13), ch=(8, 15, -4), **pole(("w", -0.09, 1.33, 0.715), (0.06, 0.40, 0.915), 0.0, hold=0.36))),
        (32, dict(hips=(0.02, 0.80, 0.12), ch=(6, 13, -4), hd=(0, 0, 0), lf=(0.10, 0, 0.42, -8, 0, 0), rf=(-0.12, 0, -0.19, -26, 50, 0), lh=("w", 0.32, 0.99, -0.03),
                  **pole(("w", -0.10, 1.35, 0.70), (0.06, 0.42, 0.905), 0.0, hold=0.36))),
        (42, dict(hips=(0, 0.835, 0.03), hr=(-30, 4, 0), ch=(-20, 12, 0), re=(-0.7, -0.6, -0.6), lh=("w", 0.14, 1.18, 0.34), le=(0.75, -0.9, 0.1),
                  lf=(0.10, 0.03, 0.34, -12, 0, 0), rf=(-0.12, 0, -0.19, -46, 22, 0), **pole(("w", -0.20, 1.12, 0.30), (0.12, 0.66, 0.74), 0.0, hold=0.52))),
        (47, dict(lf=(0.09, 0, 0.25, -14, 0, 0), **pole(("w", -0.20, 1.05, 0.15), (0.12, 0.75, 0.65), 1.0, hold=0.6))),
        (54, ELDER)], ELDER, lag=dict(ch=0.5, hd=0))


# --- Before and after the fight ----------------------------------------------------------

# The stick is planted beside him like that of a pilgrim.
PILGRIM = dict(
    ELDER, hips=(0, 0.90, -0.03), hr=(-30, 0, 0), ch=(-24, 3, 0), hd=(-8, 2, 0), re=(-0.6, -0.9, -0.3),
    lf=(0.10, 0, 0.16, -8, 0, 0), rf=(-0.13, 0, -0.04, -44, 0, 0))
PILGRIM.update(pole(("w", -0.30, 1.16, 0.20), (-0.02, 1.0, 0.04), 0.0, hold=1.2))


@clip(free="")
def win_gandhi(rig, src):
    """Swings the stick down to his side, straightens up, and blesses the loser with an open palm."""
    bless = dict(le=(0.7, -1, 0), lp=("w", 0, -0.1, 1), ld=("w", 0, 1, 0.1, 1), lg=(0, 0))
    return keyed(rig, [
        (0, {}),
        (12, dict(hips=(-0.02, 0.855, -0.03), ch=(-32, 14, 0), hd=(-6, 12, 0), lh=("w", 0.12, 1.10, 0.36), lg=(0.5, 0),
                  **pole(("w", -0.28, 1.10, 0.18), (0.0, 0.98, 0.18), 0.0, hold=0.9))),
        (30, dict(PILGRIM, rf=(-0.12, 0, -0.19, -46, 8, 0), lf=(0.09, 0, 0.25, -10, 0, 0), lh=("w", 0.17, 1.50, 0.38), **bless)),
        # The stick stands well in front of his face.
        (32, pole(("w", -0.26, 1.14, 0.33), (-0.02, 1.0, 0.13), 0.0, hold=1.1)),
        (34, dict(rf=(-0.13, 0.025, -0.11, -42, 10, 0))),
        (40, dict(rf=(-0.13, 0, -0.06, -40, 0, 0), hd=(-8, 4, 0), lh=("w", 0.17, 1.48, 0.40))),
        (62, dict(hd=(-6, 12, 0), ch=(-22, 6, 0), lh=("w", 0.17, 1.44, 0.43))),
        (84, dict(hd=(-8, 2, 0), ch=(-24, 2, 0), lh=("w", 0.17, 1.49, 0.39))),
        (120, dict(hd=(-8, 5, 0), ch=(-24, 3, 0), lh=("w", 0.17, 1.48, 0.40)))], ELDER)


@clip(free="")
def intro_gandhi(rig, src):
    """Greets with a bow over the raised palm, swings the stick once around beside him, and takes it in both hands. 100 ticks."""
    calm = dict(lh=("w", 0.02, 1.22, 0.24), le=(1, -0.6, 0), lp=("w", -1, 0, 0), ld=("w", 0, 1, 0.2, 1), lg=(0, 0))
    return keyed(rig, [
        (0, dict(PILGRIM, **calm)), (8, {}),
        (24, dict(hips=(0, 0.885, -0.09), hr=(-28, 12, 0), ch=(-22, 32, 0), hd=(-8, 34, 0), lh=("w", 0.02, 1.10, 0.38))),
        (34, dict(hips=(0, 0.885, -0.09), ch=(-22, 32, 0), hd=(-8, 32, 0), lh=("w", 0.02, 1.10, 0.38))),
        (46, dict(hips=PILGRIM["hips"], hr=PILGRIM["hr"], ch=PILGRIM["ch"], hd=(-8, 4, 0), **calm, **pole(("w", -0.30, 1.16, 0.20), (-0.02, 1.0, 0.04), 0.0, hold=1.2))),
        (54, dict(ch=(-34, 2, 2), re=(-0.7, -0.8, -0.4), lh=("w", 0.08, 1.20, 0.34), lg=(0.3, 0), ld=("w", 0, 0.9, 0.35, 0.3),
                  **pole(("w", -0.42, 1.20, 0.22), (-0.10, 0.92, 0.36), 0.0, hold=0.62))),
        (60, pole(("w", -0.44, 1.16, 0.26), (-0.12, 0.0, 0.99), 0.0, hold=0.6)),
        (66, dict(ch=(-42, 0, 3), hd=(-10, -2, 0), **pole(("w", -0.44, 1.14, 0.18), (-0.12, -0.98, 0.10), 0.0, hold=0.6))),
        (71, pole(("w", -0.46, 1.16, 0.08), (-0.20, -0.10, -0.97), 0.0, hold=0.6)),
        (77, dict(ch=(-42, 4, 2), rf=(-0.13, 0.04, -0.12, -48, 12, 0), **pole(("w", -0.36, 1.16, 0.10), (-0.10, 0.98, -0.10), 0.0, hold=0.6))),
        (83, dict(rf=(-0.12, 0, -0.19, -52, 6, 0), hips=(-0.02, 0.86, -0.03), lf=(0.10, 0, 0.16, -8, 0, 0), lh=("w", 0.06, 1.28, 0.42), le=(0.75, -0.9, 0.1), lg=(0.6, 0),
                  re=(-0.7, -0.6, -0.6), **pole(("w", -0.22, 1.04, 0.11), (0.10, 0.80, 0.59), 0.3))),
        (87, dict(lf=(0.095, 0.03, 0.21, -11, 0, 0), **pole(("w", -0.20, 1.03, 0.09), (0.12, 0.78, 0.61), 1.0))),
        (91, dict(lf=ELDER["lf"])),
        (100, ELDER)], ELDER)
