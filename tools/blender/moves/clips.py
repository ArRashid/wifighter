"""Every clip of fight_moves.glb. Each function returns Controls; see rig.keyed for the words used in keys.

Attack clips begin and end in the stance of `idle` (or `crouch`, `jump`), so that they chain without a jump.
"""
import numpy as np
import motion as m
from rig import CHANNELS, STANCE, blur, curve, keyed, on_floor, smooth_step

CLIPS = {}
LOOPS = set()
TIMES = {}
ORIGIN = {}
## Hands that swing after the body, and how much; a hand that strikes or holds is not free.
FREE = {}
## Metres per tick the rules move a walking fighter; feet on the ground go back at this speed.
WALK, WALK_BACK, RUN = 0.044, 0.034, 0.095

STAND = dict(STANCE, hips=(-0.02, 0.86, -0.03), hr=(-42, 3, 0), ch=(-32, 4, 1), hd=(-6, 1, 0), lf=(0.09, 0, 0.31, -18, 0, 0), rf=(-0.13, 0, -0.25, -62, 18, 0),
             lh=("w", 0.10, 1.36, 0.385), rh=("w", -0.13, 1.285, 0.225), re=(-0.75, -1, -0.3), le=(0.6, -1, 0.0))
CROUCH = dict(
    STAND, hips=(-0.02, 0.50, -0.09), hr=(-46, 16, 0), ch=(-34, 30, 2), hd=(-6, 4, 0),
    lh=("w", 0.09, 0.99, 0.48), rh=("w", -0.15, 0.95, 0.30),
    lf=(0.12, 0, 0.29, -14, 0, 0), rf=(-0.15, 0, -0.20, -52, 42, 0))
JUMP = dict(
    STAND, hips=(0, 0.96, -0.02), hr=(-38, 14, 0), ch=(-28, 26, 0), hd=(-4, 6, 0),
    lh=("w", 0.20, 1.40, 0.40), rh=("w", -0.32, 1.28, 0.14),
    lf=(0.11, 0.44, 0.20, -14, 30, 0), rf=(-0.13, 0.32, -0.20, -36, 50, 0))
UPRIGHT = dict(
    STAND, hips=(0, 0.905, -0.045), hr=(-24, 0, 0), ch=(-20, 2, 0), hd=(-8, 2, 0),
    lh=("w", 0.24, 0.86, 0.08), rh=("w", -0.26, 0.86, 0.0), le=(0.5, -0.4, -0.9), re=(-0.5, -0.4, -0.9),
    lp=(-1, 0, 0), rp=(1, 0, 0), lg=(0.35, 0), rg=(0.35, 0),
    lf=(0.11, 0, 0.16, -4, 0, 0), rf=(-0.12, 0, 0.04, -36, 0, 0))


def clip(loop=False, times=None, source="hand-keyed", free="lr", loose=1.0):
    def add(make):
        name = make.__name__.lstrip("_")
        CLIPS[name] = make
        ORIGIN[name] = source
        FREE[name] = (free, loose)
        if loop:
            LOOPS.add(name)
        if times:
            TIMES[name] = dict(zip(("hit", "hold", "end"), times))
        return make
    return add


def over(pose, **more):
    """A base pose as a key, with changes."""
    return dict(pose, **more)


def fade(count, start, stop):
    """0 before start, 1 after stop."""
    return smooth_step((np.arange(count) - start) / max(stop - start, 1e-6))


def warp(places, count):
    """Which source frame to show in each new frame: [(new, source)], smooth."""
    a = np.array(places, float)
    return curve(a[:, 0], a[:, 1:], np.arange(count))[:, 0]


# --- Standing, walking, crouching --------------------------------------------------------

@clip(loop=True, loose=0.6)
def idle(rig, src):
    """Heavy and sure of himself: planted, chest out. Two breaths in a round: in the first the weight rolls onto the front
    foot and the shoulders roll with it, in the second he sinks back, lifts the chin and the fists circle to measure."""
    return keyed(rig, [
        (0, {}),
        (15, dict(hips=(0.012, 0.826, 0.008), hr=(-37, 6, 2.5), ch=(-25, 10, 4), hd=(-7, 3, 1))),
        (21, dict(lh=("w", 0.13, 1.275, 0.43), rh=("w", -0.11, 1.215, 0.235), rf=(-0.13, 0, -0.25, -62, 26, 0))),
        (36, dict(hips=(-0.006, 0.872, -0.012), hr=(-41, 1, 0.5), ch=(-33, -2, 1), hd=(-6, -3, 0))),
        (43, dict(lh=("w", 0.095, 1.415, 0.375), rh=("w", -0.14, 1.345, 0.20))),
        (58, dict(hips=(-0.052, 0.828, -0.076), hr=(-47, 4, -2.5), ch=(-41, 8, -2), hd=(-4, 3, -1.5), rf=(-0.13, 0, -0.25, -62, 10, 0))),
        (65, dict(lh=("w", 0.075, 1.30, 0.345), rh=("w", -0.165, 1.235, 0.265))),
        (82, dict(hips=(-0.032, 0.874, -0.044), hr=(-43, 0, -0.5), ch=(-32, -3, 1), hd=(-6, -9, 1.5))),
        (89, dict(lh=("w", 0.115, 1.41, 0.39), rh=("w", -0.12, 1.34, 0.245))),
        (104, {})], STAND, loop=True)


def steps(count, contact, lead, rear, speed, height, stance=None):
    """Foot keys of a hopping step on the spot. lead, rear: (first frame on the ground, middle z)."""
    stance = stance or STAND
    keys = {}
    for name, (start, middle), base in (("lf", lead, stance["lf"]), ("rf", rear, stance["rf"])):
        half = speed * contact / 2
        for f in range(count + 1):
            t = (f - start) % count
            if t <= contact:
                z, y, heel = middle + half - speed * t, 0.0, 0.0
                push = t / contact
                heel = 34 * smooth_step((push - 0.45) / 0.55) if speed > 0 else 26 * smooth_step(1 - push * 2.2)
            else:
                s = (t - contact) / (count - contact)
                # Leaves the ground with the speed of the ground and lands with it: no jerk.
                slope = -speed * (count - contact)
                h00, h10 = (1 + 2 * s) * (1 - s) ** 2, s * (1 - s) ** 2
                h01, h11 = s * s * (3 - 2 * s), s * s * (s - 1)
                z = h00 * (middle - half) + h10 * slope + h01 * (middle + half) + h11 * slope
                y = height * np.sin(np.pi * s) ** 1.3
                end = 0.0 if speed > 0 else 26.0
                begin = 34.0 if speed > 0 else 0.0
                heel = begin + (end - begin) * smooth_step(s) + 12 * np.sin(np.pi * s)
            rest = base[4] * (0.6 if name == "rf" else 0.0)
            keys.setdefault(f, {})[name] = (base[0], y, z, base[3], max(heel, rest), 0)
    return keys


def march(rig, n, contact, starts, middle, speed, lean, base, low=0.835, high=0.878, height=0.075, roll=2, turn=7):
    """A walk on the spot: heel first, hips and shoulders turn against each other. low, high: the hips just after
    a foot comes down and over the standing leg."""
    keys = steps(n, contact, (starts[0], middle), (starts[1], middle), speed, height, base)
    way = 1 if speed > 0 else -1
    (_, _, hz), (hy, _, _), (cy, _, _), (dy, dp, _) = base["hips"], base["hr"], base["ch"], base["hd"]
    for side in (1.0, -1.0):
        land = starts[0] if side > 0 else starts[1]
        down, up = (land + 3) % n, (land + 3 + n // 4) % n
        keys[down].update(hips=(-0.015 + 0.012 * side, low, hz), hr=(hy - turn * side * way, lean + 1, roll * side),
                          ch=(cy + (turn - 1) * side * way, lean + 6, -roll * side), hd=(dy, dp + 1.5, 0))
        keys[up].update(hips=(-0.015 + 0.024 * side, high, hz), hr=(hy, lean, -roll * side), ch=(cy, lean + 3, roll * 0.5 * side), hd=(dy, dp - 1, 0))
    return keys


@clip(loop=True)
def walk_forward(rig, src):
    """The left side stays in front, so that the kurta hangs well; each foot comes down with his whole weight."""
    n = 26
    keys = steps(n, 11, (5, 0.24), (17, -0.20), WALK, 0.07)
    for f, more in ((0, dict(hips=(-0.03, 0.862, -0.01), hr=(-46, 4, -2), ch=(-32, 6, 1), hd=(-6, 1, 0))),
                    (8, dict(hips=(0.0, 0.80, 0.0), hr=(-39, 6, 3), ch=(-35, 10, 0), hd=(-6, 4, 0))),
                    (14, dict(hips=(-0.01, 0.858, 0.015), hr=(-42, 4, 1), ch=(-30, 6, 2), hd=(-6, 0, 0))),
                    (20, dict(hips=(-0.045, 0.812, 0.01), hr=(-49, 6, -3), ch=(-31, 10, 3), hd=(-6, 4, 0)))):
        keys[f].update(more)
    for f, y, z in ((1, 1.385, 0.01), (10, 1.315, -0.02), (15, 1.38, 0.0), (22, 1.325, 0.03)):
        keys[f].update(lh=("w", 0.10, y, 0.40 + z), rh=("w", -0.13, y - 0.075, 0.24 - z))
    return keyed(rig, sorted(keys.items()), STAND, loop=True)


@clip(loop=True)
def walk_back(rig, src):
    n = 28
    keys = steps(n, 12, (18, 0.22), (5, -0.24), -WALK_BACK, 0.07)
    for f, more in ((0, dict(hips=(-0.02, 0.85, -0.05), hr=(-44, 1, 0), ch=(-32, 3, 2))),
                    (9, dict(hips=(-0.02, 0.806, -0.06), hr=(-48, 2, 0), ch=(-30, 7, 2))),
                    (15, dict(hips=(-0.02, 0.848, -0.05), hr=(-44, 1, 0), ch=(-34, 3, 2))),
                    (22, dict(hips=(-0.02, 0.81, -0.04), hr=(-40, 2, 0), ch=(-32, 7, 2)))):
        keys[f].update(more)
    for f, y in ((0, 1.385), (11, 1.335), (17, 1.385), (24, 1.34)):
        keys[f].update(lh=("w", 0.10, y, 0.365), rh=("w", -0.13, y - 0.07, 0.20))
    return keyed(rig, sorted(keys.items()), STAND, loop=True)


@clip(loop=True)
def crouch(rig, src):
    return keyed(rig, [
        (0, {}),
        (15, dict(hr=(-44, 17, 1), ch=(-31, 31, 3))),
        (30, dict(hips=(-0.01, 0.478, -0.075), ch=(-34, 34, 2), hd=(-6, 2, 0))),
        (34, dict(lh=("w", 0.095, 0.96, 0.49), rh=("w", -0.145, 0.915, 0.305))),
        (46, dict(hr=(-48, 16, -1), ch=(-37, 31, 1))),
        (60, {})], CROUCH, loop=True)


@clip()
def crouch_down(rig, src):
    return keyed(rig, [
        (0, {}), (6, dict(hips=(-0.02, 0.52, -0.09), ch=(-34, 33, 2), rf=(-0.14, 0, -0.21, -55, 38, 0))),
        (8, dict(hips=(-0.02, 0.478, -0.09))), (12, CROUCH)], STAND)


GUARD = dict(
    STAND, hips=(-0.02, 0.79, -0.10), hr=(-46, 5, 0), ch=(-34, 16, 0), hd=(-6, 20, 0),
    lh=("w", 0.095, 1.47, 0.285), rh=("w", -0.065, 1.44, 0.24), le=(0.55, -1, 0.1), re=(-0.55, -1, 0.1),
    lp=("w", -0.45, 0, -1), rp=("w", 0.45, 0, -1), rf=(-0.13, 0, -0.25, -62, 14, 0))


@clip(loop=True, loose=0.5)
def block(rig, src):
    """Forearms upright before the face, elbows down on the ribs, chin behind the fists."""
    return keyed(rig, [(0, {}), (20, dict(hips=(-0.015, 0.775, -0.105), ch=(-34, 18, 0), hd=(-6, 22, 0))),
                       (23, dict(lh=("w", 0.095, 1.45, 0.28), rh=("w", -0.065, 1.42, 0.235))), (40, {})],
                 GUARD, loop=True)


@clip(loop=True)
def block_low(rig, src):
    base = over(CROUCH, hips=(-0.02, 0.49, -0.12), ch=(-28, 22, 0), hd=(-4, 12, 0),
                lh=("w", 0.09, 1.10, 0.37), rh=("w", -0.09, 1.07, 0.335), le=(0.1, -1, 0.9), re=(0.05, -1, 1.3),
                lp=("w", -0.45, 0, -1), rp=("w", 0.45, 0, -1))
    return keyed(rig, [(0, {}), (20, dict(hips=(-0.02, 0.48, -0.125), ch=(-28, 24, 0))), (40, {})], base, loop=True)


@clip()
def block_hit(rig, src, act=keyed):
    """The guard is driven into the chest, the weight goes to the rear leg and comes back."""
    return act(rig, [
        (0, {}), (3, dict(hips=(-0.025, 0.755, -0.205), hr=(-40, -3, 0), ch=(-24, 7, 2), hd=(-2, 24, 0),
                          lh=("w", 0.085, 1.43, 0.125), rh=("w", -0.06, 1.40, 0.095), rf=(-0.13, 0, -0.25, -62, 4, 0))),
        (7, dict(hips=(-0.025, 0.75, -0.20), hr=(-42, 1, 0), ch=(-27, 13, 1))),
        (12, dict(hd=(-6, 24, 0), hips=(-0.02, 0.768, -0.14), lh=("w", 0.09, 1.43, 0.22), rh=("w", -0.062, 1.40, 0.18))),
        (20, {})], GUARD, lag=dict(ch=0, hd=1))


# --- Jumping -----------------------------------------------------------------------------

@clip()
def jump_start(rig, src, act=keyed):
    return act(rig, [
        (0, {}), (4, dict(hips=(-0.02, 0.62, -0.06), hr=(-44, 18, 0), ch=(-32, 34, 0), hd=(-5, -2, 0),
                          lh=("w", 0.17, 1.02, 0.34), rh=("w", -0.24, 0.98, 0.14), le=(0.5, -0.9, -0.4), re=(-0.7, -0.9, -0.6), rf=(-0.13, 0, -0.25, -55, 34, 0))),
        (8, dict(hips=(-0.01, 0.93, 0.02), hr=(-40, 4, 0), ch=(-30, 8, 0), hd=(-4, -4, 0),
                 lh=("w", 0.17, 1.45, 0.36), rh=("w", -0.24, 1.35, 0.26), le=(0.45, -1, -0.1), re=(-0.75, -1, -0.35),
                 lf=(0.09, 0.0, 0.17, -16, 58, 0), rf=(-0.13, 0.0, -0.13, -50, 62, 0)))], STAND, lag=dict(ch=0.5, hd=0.5))


@clip(free="")
def jump(rig, src, act=keyed):
    """Tucks at the top, stretches for the ground. 40 ticks in the air."""
    return act(rig, [
        (0, dict(hips=(-0.01, 0.95, 0.02), hr=(-40, 4, 0), ch=(-30, 8, 0), hd=(-4, -4, 0),
                 lh=("w", 0.17, 1.45, 0.36), rh=("w", -0.24, 1.35, 0.26),
                 lf=(0.09, 0.06, 0.17, -16, 58, 0), rf=(-0.13, 0.03, -0.13, -50, 62, 0))),
        (13, JUMP),
        (22, over(JUMP, hips=(0, 0.955, -0.02), lh=("w", 0.24, 1.37, 0.40), rh=("w", -0.37, 1.26, 0.10))),
        (40, dict(hips=(-0.01, 0.92, -0.03), hr=(-42, 6, 0), ch=(-32, 16, 0), hd=(-5, 10, 0),
                  lh=("w", 0.24, 1.38, 0.34), rh=("w", -0.34, 1.34, 0.16),
                  lf=(0.10, 0.05, 0.26, -16, 22, 0), rf=(-0.14, 0.05, -0.14, -50, 40, 0)))], JUMP)


@clip()
def jump_land(rig, src, act=keyed):
    return act(rig, [
        (0, dict(hips=(-0.01, 0.88, -0.03), hr=(-42, 6, 0), ch=(-32, 16, 0), hd=(-5, 10, 0),
                 lh=("w", 0.24, 1.38, 0.34), rh=("w", -0.34, 1.34, 0.16),
                 lf=(0.10, 0.0, 0.27, -16, 14, 0), rf=(-0.14, 0.0, -0.20, -52, 34, 0))),
        (5, dict(hips=(-0.02, 0.60, -0.08), hr=(-46, 18, 0), ch=(-36, 36, 0), hd=(-6, 0, 0),
                 lh=("w", 0.16, 0.98, 0.46), rh=("w", -0.24, 0.93, 0.26),
                 lf=(0.09, 0, 0.31, -18, 0, 0), rf=(-0.13, 0, -0.25, -60, 26, 0))),
        (8, dict(hips=(-0.02, 0.61, -0.075), ch=(-36, 34, 0))),
        (20, STAND)], STAND, lag=dict(ch=1.5, hd=2))


# --- Being hit ---------------------------------------------------------------------------

@clip()
def hit_high(rig, src, act=keyed):
    """The head goes first, the shoulders after it, the feet last."""
    return act(rig, [
        (0, {}),
        (2, dict(hd=(28, -40, 18))),
        (4, dict(hips=(-0.03, 0.825, -0.21), hr=(-32, -14, 2), ch=(8, -38, 16), hd=(50, -64, 30), lf=(0.09, 0, 0.31, -14, -14, 0),
                 lh=("w", 0.32, 1.20, 0.12), rh=("w", -0.42, 1.16, -0.02), le=(0.9, -0.5, -0.5), re=(-0.8, -0.5, -0.6), lg=(0.4, 0), rg=(0.4, 0))),
        (6, dict(rf=(-0.14, 0.05, -0.33, -60, 24, 0), lh=("w", 0.35, 1.06, 0.08), rh=("w", -0.44, 1.02, -0.10))),
        (9, dict(hips=(-0.03, 0.79, -0.19), ch=(-16, -8, 5), hd=(20, -10, 10), lf=(0.09, 0, 0.31, -16, 0, 0), rf=(-0.14, 0, -0.40, -60, 20, 0))),
        (15, dict(hips=(-0.02, 0.795, -0.15), ch=(-32, 17, 2), hd=(-4, 18, 0), lh=("w", 0.10, 1.24, 0.35),
                  rh=("w", -0.14, 1.22, 0.16), rf=(-0.14, 0, -0.40, -60, 24, 0))),
        (20, dict(rf=(-0.13, 0.03, -0.30, -62, 26, 0), hd=(-7, 2, 0))),
        (26, STAND)], STAND, lag=dict(ch=0.5, hd=0))


@clip()
def hit_low(rig, src, act=keyed):
    """The front leg is kicked away: the knee gives, he pitches over it and catches himself."""
    return act(rig, [
        (0, {}),
        (3, dict(lf=(0.06, 0.05, 0.20, -30, 24, 0), hips=(-0.02, 0.76, -0.10))),
        (5, dict(hips=(0.03, 0.66, -0.10), hr=(-62, 24, 8), ch=(-52, 44, 12), hd=(-18, 38, 10), lf=(0.05, 0, 0.10, -34, 40, 0),
                 lh=("w", 0.30, 0.98, 0.36), rh=("w", -0.36, 1.10, 0.10), le=(0.7, -0.6, -0.3), re=(-0.8, -0.4, -0.3), lg=(0.4, 0), rg=(0.5, 0))),
        (9, dict(hips=(0.03, 0.63, -0.07), hr=(-60, 26, 7), ch=(-48, 50, 9), hd=(-14, 28, 6))),
        (17, dict(hips=(0.0, 0.70, -0.06), hr=(-52, 16, 2), ch=(-38, 32, 4), hd=(-6, 12, 0), lh=("w", 0.12, 1.12, 0.40), rh=("w", -0.18, 1.14, 0.18),
                  lf=(0.05, 0, 0.10, -28, 30, 0), le=(0.45, -1, -0.1), re=(-0.75, -1, -0.35))),
        (21, dict(lf=(0.08, 0.04, 0.25, -20, 6, 0))),
        (24, dict(lf=(0.09, 0, 0.31, -18, 0, 0))),
        (28, STAND)], STAND, lag=dict(ch=0.5, hd=1))


@clip()
def hit_body(rig, src, act=keyed):
    """The wind goes out of him: he folds over the blow, elbows in, and is pushed half a step back."""
    return act(rig, [
        (0, {}),
        (4, dict(hips=(-0.03, 0.79, -0.30), hr=(-46, 30, 0), ch=(-32, 66, 0), hd=(-6, 16, 6),
                 lh=("w", 0.08, 1.05, 0.34), rh=("w", -0.12, 1.02, 0.26), le=(0.6, -0.7, -0.4), re=(-0.6, -0.7, -0.4), lg=(0.5, 0), rg=(0.5, 0))),
        (6, dict(rf=(-0.14, 0.05, -0.38, -62, 30, 0))),
        (9, dict(hips=(-0.03, 0.75, -0.26), hr=(-46, 26, 0), ch=(-32, 64, 0), hd=(-6, 48, 2), rf=(-0.14, 0, -0.44, -62, 24, 0),
                 lh=("w", 0.05, 0.94, 0.24), rh=("w", -0.12, 0.92, 0.16))),
        (17, dict(hips=(-0.03, 0.765, -0.20), hr=(-46, 18, 0), ch=(-34, 42, 0), hd=(-6, 26, 0), lh=("w", 0.05, 1.05, 0.30),
                  rh=("w", -0.12, 1.02, 0.20))),
        (23, dict(rf=(-0.13, 0.045, -0.35, -62, 26, 0), hd=(-6, 6, 0))),
        (30, STAND)], STAND, lag=dict(ch=0.5, hd=1))


@clip()
def hit_heavy(rig, src, act=keyed):
    """Folds like a knife over a foot or fist in the belly: the hips are driven out behind, arms and head fall forward over
    it, he is shoved back on his toes, hangs there, and comes up behind his fists."""
    return act(rig, [
        (0, {}),
        (2, dict(rf=STAND["rf"], hd=(-8, 14, 4))),
        (5, dict(hips=(-0.03, 0.94, -0.34), hr=(-42, 26, 2), ch=(-26, 58, 4), hd=(-4, 66, 6),
                 lh=("w", 0.26, 1.04, 0.52), rh=("w", -0.26, 0.98, 0.48), le=(0.8, -0.6, 0), re=(-0.8, -0.6, 0), lg=(0.25, 0), rg=(0.25, 0),
                 lf=(0.09, 0.0, 0.10, -14, 44, 0), rf=(-0.14, 0.02, -0.40, -58, 54, 0))),
        (9, dict(hips=(-0.03, 0.80, -0.33), hr=(-44, 28, 1), ch=(-30, 56, 2), hd=(-6, 52, 2), rf=(-0.14, 0, -0.52, -60, 34, 0), lf=(0.09, 0.0, 0.10, -14, 26, 0),
                 lh=("w", 0.12, 0.84, 0.22), rh=("w", -0.12, 0.86, 0.14))),
        (17, dict(hips=(-0.03, 0.715, -0.28), hr=(-46, 22, -2), ch=(-36, 48, -2), hd=(-8, 32, -4), lh=("w", 0.02, 0.88, 0.22), rh=("w", -0.12, 0.90, 0.12), lf=(0.09, 0, 0.10, -14, 12, 0))),
        (21, dict(lf=(0.09, 0.05, 0.22, -16, 4, 0))),
        (25, dict(hips=(-0.02, 0.76, -0.17), hr=(-44, 12, 0), ch=(-34, 28, 0), hd=(-6, 10, 0), lf=(0.09, 0, 0.31, -18, 0, 0), lh=("w", 0.09, 1.16, 0.36), rh=("w", -0.12, 1.13, 0.19),
                  rf=(-0.14, 0, -0.52, -60, 40, 0), le=(0.45, -1, -0.1), re=(-0.75, -1, -0.35), lg=(0.9, 0), rg=(0.9, 0))),
        (31, dict(rf=(-0.13, 0.05, -0.36, -62, 34, 0))),
        (36, dict(rf=STAND["rf"])),
        (40, STAND)], STAND, lag=dict(ch=0, hd=0))


@clip()
def hit_spin(rig, src, act=keyed):
    """The blow turns him half around; he catches himself with a long step back."""
    return act(rig, [
        (0, {}),
        (2, dict(hd=(34, -20, 18))),
        (5, dict(hips=(0.0, 0.80, -0.21), hr=(-18, -18, 6), ch=(24, -44, 18), hd=(50, -66, 32),
                 lh=("w", 0.50, 1.36, 0.10), rh=("w", -0.42, 1.34, 0.30), le=(0.6, -0.5, -0.5), re=(-0.8, -0.6, 0),
                 lg=(0.4, 0), rg=(0.4, 0))),
        (6, dict(rf=(-0.16, 0.06, -0.36, -50, 30, 0))),
        (11, dict(hips=(-0.01, 0.765, -0.30), hr=(-26, -4, 3), ch=(16, -14, 13), hd=(36, -16, 18),
                  lh=("w", 0.46, 1.02, -0.02), rh=("w", -0.20, 1.05, 0.30), rf=(-0.17, 0, -0.60, -56, 22, 0),
                  lf=(0.09, 0, 0.31, -10, 0, 0))),
        (18, dict(hips=(-0.02, 0.74, -0.28), hr=(-40, 14, 0), ch=(-14, 34, 4), hd=(4, 30, 6),
                  lh=("w", 0.22, 0.92, 0.30), rh=("w", -0.24, 0.90, 0.10))),
        (26, dict(hips=(-0.02, 0.775, -0.19), ch=(-32, 26, 2), hd=(-6, 12, 0), lh=("w", 0.09, 1.20, 0.36),
                  rh=("w", -0.12, 1.17, 0.18), rf=(-0.16, 0, -0.60, -58, 34, 0), le=(0.45, -1, -0.1), re=(-0.75, -1, -0.35))),
        (32, dict(rf=(-0.14, 0.05, -0.40, -62, 34, 0))),
        (40, STAND)], STAND, lag=dict(ch=0, hd=0))


# Beaten off his feet. He flies away from the other (-z), the hips first; arms and legs trail behind.
# `fall` ends when the hips touch the floor, `land` rolls the back down and lets the limbs drop, `lie` breathes.
ROLLING = dict(
    hips=(-0.01, 0.135, -0.17), hr=(-12, -58, 2), ch=(-14, -40, 5), hd=(-12, -8, 4), lh=("w", 0.52, 0.78, 0.02), rh=("w", -0.44, 0.72, 0.18),
    le=(0.8, -0.5, -0.4), re=(-0.8, -0.5, -0.4), lg=(0.25, 0), rg=(0.25, 0), lp=(-0.6, 0, 0.8), rp=(0.6, 0, 0.8),
    lf=(0.16, 0.50, 0.42, 8, -40, 0), rf=(-0.12, 0.60, 0.58, -14, -30, 0), lk=(0.25, 1, 0.3, 1), rk=(-0.15, 1, 0.2, 1))
# The left knee is up, the right leg long, one hand on the belly, the head rolled to the camera.
LYING = dict(
    ROLLING, hips=(-0.01, 0.118, -0.17), hr=(-8, -86, 0), ch=(-10, -86, 3), hd=(-34, -84, -6), lh=("w", 0.09, 0.27, -0.36), rh=("w", -0.52, 0.05, -0.26),
    le=(0.9, -0.2, -0.3), re=(-0.8, -0.3, -0.5), lp=(-0.3, 0, -1), rp=("w", 0, 1, 0.2), lg=(0.3, 0), rg=(0.35, 0),
    lf=(0.13, 0, 0.31, 6, 0, 0), rf=(-0.17, 0.12, 0.64, -34, -62, 0), lk=(0.35, 1, 0.2, 1), rk=(-0.45, 1, 0.1, 1))


@clip(free="", loose=0.0)
def fall(rig, src, act=keyed):
    """He folds around the blow, then the shoulders tip back while hands and feet are still where he was hit."""
    return act(rig, [
        (0, {}),
        (3, dict(hips=(-0.02, 0.83, -0.12), hr=(-36, 6, 0), ch=(-24, 24, 0), hd=(-8, 34, 0), lh=("w", 0.20, 1.12, 0.46), rh=("w", -0.24, 1.08, 0.38),
                 lf=(0.09, 0.05, 0.33, -14, -8, 0), rf=(-0.13, 0.02, -0.18, -44, 34, 0), lg=(0.4, 0), rg=(0.4, 0))),
        (8, dict(hips=(-0.01, 0.64, -0.20), hr=(-24, -18, 2), ch=(-16, 10, 3), hd=(-8, 30, 0), lh=("w", 0.30, 0.94, 0.42), rh=("w", -0.30, 0.90, 0.40),
                 le=(0.8, -0.6, -0.2), re=(-0.8, -0.6, -0.2), lf=(0.11, 0.26, 0.46, -6, -10, 0), rf=(-0.13, 0.20, 0.20, -30, 26, 0), lk=(0.2, 1, 0.5, 1), rk=(-0.2, 1, 0.6, 1))),
        (14, dict(hips=(-0.01, 0.42, -0.20), hr=(-16, -44, 4), ch=(-12, -22, 6), hd=(-10, 6, 4), lh=("w", 0.46, 0.94, 0.22), rh=("w", -0.40, 0.84, 0.34),
                  lf=(0.15, 0.50, 0.40, 4, -26, 0), rf=(-0.12, 0.44, 0.52, -20, -10, 0))),
        (21, dict(ROLLING))], STAND, lag=dict(ch=0, hd=0))


@clip(free="", loose=0.0)
def land(rig, src, act=keyed):
    """Hips, back, shoulders, head; the arms slap down, the legs come last, one heel jumps once."""
    return act(rig, [
        (0, {}),
        (3, dict(hips=(-0.01, 0.12, -0.17), hr=(-10, -76, 2), ch=(-12, -74, 6), hd=(-14, -34, 4), lh=("w", 0.60, 0.40, -0.22), rh=("w", -0.54, 0.34, -0.08),
                 lf=(0.18, 0.56, 0.34, 10, -50, 0), rf=(-0.13, 0.66, 0.50, -16, -44, 0))),
        (6, dict(hips=(-0.01, 0.215, -0.17), hr=(-8, -90, 0), ch=(-12, -88, 6), hd=(-18, -86, 2), lh=("w", 0.60, 0.06, -0.34), rh=("w", -0.56, 0.05, -0.20),
                 lf=(0.18, 0.40, 0.34, 10, -40, 0), rf=(-0.15, 0.44, 0.60, -22, -54, 0))),
        (9, dict(hips=(-0.01, 0.125, -0.17), hr=(-8, -86, 0), hd=(-22, -76, -2), lh=("w", 0.56, 0.13, -0.32), rh=("w", -0.55, 0.09, -0.22), lf=(0.15, 0.14, 0.32, 8, -14, 0), rf=(-0.16, 0.13, 0.64, -28, -62, 0))),
        (12, dict(lf=(0.13, 0, 0.31, 6, 0, 0), rf=(-0.16, 0.17, 0.63, -30, -62, 0), lh=("w", 0.40, 0.24, -0.34), hd=(-28, -86, -4), lk=(0.05, 1, 0.2, 1))),
        (16, dict(rf=(-0.17, 0.12, 0.64, -34, -62, 0), rh=("w", -0.52, 0.05, -0.26))),
        (26, dict(LYING))], ROLLING, lag={})


@clip(loop=True, free="", loose=0.0)
def lie(rig, src, act=keyed):
    return act(rig, [
        (0, {}),
        (36, dict(ch=(-10, -83.5, 3), hd=(-37, -83, -7), lh=("w", 0.09, 0.285, -0.36), lk=(0.40, 1, 0.2, 1))),
        (84, {})], LYING, loop=True)


@clip(free="", loose=0.0)
def get_up(rig, src, act=keyed):
    """Rolls up over the right hand, which stays on the floor until the right foot is under him."""
    hand = dict(rh=("w", -0.40, 0.135, -0.50), rp=("w", 0, -1, 0.1), rd=("w", -0.4, 0.1, -1, 1), rg=(0.05, 0), re=(-0.7, 0.2, -0.8))
    return act(rig, [
        (0, {}),
        (5, dict(hips=(-0.02, 0.125, -0.17), hr=(-14, -58, 0), ch=(-26, -44, 4), hd=(-12, -14, 0), lh=("w", 0.24, 0.52, 0.06), lg=(0.2, 0), **hand)),
        (10, dict(hips=(-0.03, 0.15, -0.15), hr=(-34, -22, 4), ch=(-46, 6, 8), hd=(-10, 14, 0), lh=("w", 0.20, 0.56, 0.24), rf=(-0.18, 0.05, 0.36, -40, -10, 0), le=(0.8, -0.6, 0), **hand)),
        (15, dict(hips=(-0.03, 0.34, -0.12), hr=(-50, 14, 4), ch=(-52, 40, 8), hd=(-8, 8, 0), rf=(-0.17, 0.07, 0.0, -52, 34, 0), rk=(-0.8, 0.7, 0.4, 1), **hand)),
        (19, dict(hips=(-0.02, 0.52, -0.10), hr=(-46, 18, 0), ch=(-44, 46, 4), hd=(-7, 4, 0), rf=(-0.13, 0, -0.25, -56, 38, 0), rk=(-0.6, 0.4, 0.8, 0), lk=(0.2, 1, 0.6, 0),
                  rh=("w", -0.32, 0.36, -0.10), rd=("w", -0.4, 0, -1, 0), rg=(0.5, 0), lh=("w", 0.13, 0.72, 0.36))),
        (24, dict(hips=(-0.02, 0.72, -0.05), hr=(-42, 10, 2), ch=(-36, 24, 2), hd=(-7, 3, 0), rh=("w", -0.18, 0.96, 0.22), lh=("w", 0.12, 1.12, 0.40), lf=STAND["lf"])),
        (30, STAND)], LYING, lag=dict(ch=0.3, hd=0))


def grounded(rig, c, start=0, stop=10 ** 6, floor=0.0):
    """Lifts a body that lies or rolls so that no joint sinks into the floor (joints have a thickness)."""
    pose = rig.solve(c)
    _, places = pose.world()
    thick = {"pelvis": 0.105, "spine_01": 0.10, "spine_02": 0.105, "spine_03": 0.105, "Head": 0.095, "neck_01": 0.06,
             "lowerarm_l": 0.045, "lowerarm_r": 0.045, "hand_l": 0.035, "hand_r": 0.035, "calf_l": 0.06, "calf_r": 0.06,
             "upperarm_l": 0.06, "upperarm_r": 0.06}
    need = np.max([t - places[:, rig.body.id[b], 1] for b, t in thick.items()], 0)
    t = np.arange(len(c))
    lift = blur(np.maximum(need, 0) * ((t >= start) & (t <= stop)), 1.5)
    c = c.copy()
    c.hips[:, 1] += lift
    for s in "lr":
        foot = getattr(c, "foot_" + s)
        foot[:, 1] = np.maximum(foot[:, 1] + lift * (foot[:, 1] > 0.12), 0.065)
    return c


@clip(loop=True, free="")
def dizzy(rig, src):
    """Circles over the feet; the head rolls behind the body, the arms hang and swing last."""
    n = 120
    base = over(STAND, hips=(0, 0.835, -0.03), hr=(-36, 6, 0), ch=(-28, 16, 0), hd=(-14, 16, 0),
                lh=("w", 0.26, 0.86, 0.22), rh=("w", -0.32, 0.86, 0.06), le=(0.6, -0.3, -0.9), re=(-0.6, -0.3, -0.9),
                lg=(0.25, 0), rg=(0.25, 0), lp=(-0.8, 0, -0.5), rp=(0.8, 0, -0.5),
                lf=(0.14, 0, 0.24, -8, 0, 0), rf=(-0.16, 0, -0.16, -52, 6, 0))
    keys = {}
    for f in range(0, n + 1, 5):
        a = 2 * np.pi * f / n
        two = 2 * a
        keys[f] = dict(
            hips=(0.055 * np.cos(a), 0.825 + 0.012 * np.cos(two), -0.03 + 0.12 * np.sin(a)),
            hr=(-36 + 6 * np.cos(a), 6 + 5 * np.sin(a - 0.4), 5 * np.cos(a)),
            ch=(-28 + 14 * np.cos(a - 0.6), 15 + 16 * np.sin(a - 0.8), -8 * np.cos(a - 0.6)),
            hd=(-14 + 22 * np.cos(a - 1.3), 14 + 20 * np.sin(a - 1.5), -20 * np.cos(a - 1.3)),
            lh=(0.30 + 0.05 * np.cos(a - 1.8), -0.33 + 0.02 * np.sin(two), 0.12 + 0.13 * np.sin(a - 2.0)),
            rh=(-0.30 + 0.05 * np.cos(a - 1.8), -0.33 + 0.02 * np.cos(two), 0.12 + 0.13 * np.sin(a - 1.6)))
    return keyed(rig, sorted(keys.items()), base, loop=True, lag={})


@clip(loop=True, free="")
def held(rig, src):
    """Hugged by somebody in front: arms pinned, squeezed onto the toes, lifted, head thrown back, feet kicking."""
    base = over(STAND, hips=(0, 0.90, 0.13), hr=(-6, 2, 0), ch=(-4, -6, 0), hd=(8, -16, 6),
                lh=("w", 0.27, 0.98, 0.12), rh=("w", -0.27, 0.98, 0.12), le=(0.8, -0.3, -0.7), re=(-0.8, -0.3, -0.7),
                lg=(0.2, 0), rg=(0.2, 0), lp=(-1, 0, 0), rp=(1, 0, 0),
                lf=(0.05, 0.01, 0.04, 4, 44, 0), rf=(-0.11, 0.01, -0.04, -8, 48, 0))
    return keyed(rig, [
        (0, {}),
        (8, dict(hips=(0.012, 0.87, 0.14), hr=(-2, 4, 2), ch=(2, -12, -3), hd=(16, -30, 10), lh=("w", 0.28, 1.0, 0.16),
                 lf=(0.05, 0.01, 0.04, 4, 40, 0), rf=(-0.10, 0.04, -0.08, -8, 58, 0))),
        (16, dict(hips=(-0.012, 0.98, 0.12), hr=(-10, 0, -2), ch=(-8, -2, 3), hd=(-6, -10, -8), rh=("w", -0.29, 1.06, 0.20),
                  lf=(0.11, 0.13, -0.10, 4, 72, 0), rf=(-0.10, 0.10, 0.06, -8, 50, 0))),
        (22, dict(hips=(0.01, 0.89, 0.14), hr=(-2, 4, 2), ch=(2, -12, -3), hd=(14, -30, 6), lh=("w", 0.28, 1.02, 0.12),
                  lf=(0.05, 0.04, 0.04, 4, 56, 0), rf=(-0.10, 0.08, -0.10, -8, 66, 0))),
        (28, dict(hips=(0.0, 0.99, 0.02), hr=(-4, -10, 0), ch=(0, -8, 0), hd=(4, 4, 0), lf=(0.11, 0.17, 0.12, 4, 40, 0), rf=(-0.10, 0.14, 0.06, -8, 48, 0),
                  lh=("w", 0.32, 1.1, 0.26), rh=("w", -0.32, 1.1, 0.26))),
        (40, {})], base, loop=True)


# --- Basic attacks -----------------------------------------------------------------------

@clip(times=(7, 10, 26), free="r")
def punch(rig, src):
    """Lead jab: a short load on the back foot, a step, the shoulder drives behind the fist."""
    return keyed(rig, [
        (0, {}),
        (3, dict(hips=(-0.035, 0.805, -0.09), hr=(-36, 7, 1), ch=(-10, 14, -3), hd=(-6, 4, 2), lh=("w", 0.07, 1.32, 0.29), rh=("w", -0.14, 1.32, 0.24))),
        (4, dict(lf=(0.09, 0.045, 0.34, -14, -12, 0))),
        (5, dict(lh=("w", 0.04, 1.34, 0.46))),
        (6, dict(lh=("w", 0.02, 1.37, 0.70))),
        (7, dict(hips=(0.005, 0.755, 0.08), hr=(-70, 9, 0), ch=(-84, 14, 8), hd=(-6, 9, -7), lh=("w", 0.0, 1.38, 0.855),
                 rh=("w", -0.09, 1.36, 0.31), le=(0.8, -0.8, 0), lp=("w", 0, -1, 0), lf=(0.09, 0, 0.52, -12, 0, 0),
                 rf=(-0.13, 0, -0.25, -54, 52, 0))),
        (10, dict(hips=(0.005, 0.75, 0.09), ch=(-86, 15, 8), lh=("w", 0.0, 1.37, 0.865))),
        (13, dict(lh=("w", 0.05, 1.30, 0.66), hd=(-6, 4, -2))),
        (16, dict(hips=(-0.01, 0.80, 0.055), hr=(-54, 6, 0), ch=(-46, 14, 3), lh=("w", 0.09, 1.31, 0.47), le=(0.6, -1, 0.1),
                  lf=(0.09, 0, 0.52, -13, 0, 0), rf=(-0.13, 0, -0.25, -60, 28, 0))),
        (20, dict(lf=(0.09, 0.025, 0.38, -16, 0, 0), ch=(-30, 7, 1), hips=(-0.02, 0.85, -0.02))),
        (26, STAND)], STAND, lag=dict(ch=0, hd=0))


@clip(times=(8, 11, 32), free="l")
def punch_2(rig, src):
    """Rear cross: heel and hips turn first, then the shoulder, the fist last; it hangs, then snaps back."""
    return keyed(rig, [
        (0, {}),
        (3, dict(hips=(-0.045, 0.785, -0.12), hr=(-62, 6, 3), ch=(-78, 8, 6), hd=(-7, 4, 2), rh=("w", -0.30, 1.27, -0.02), re=(-0.8, -0.6, -0.8), lh=("w", 0.11, 1.37, 0.44))),
        (5, dict(hr=(-32, 9, 0), rh=("w", -0.23, 1.33, 0.22), re=(-0.8, -0.8, -0.3), rf=(-0.13, 0, -0.25, -44, 38, 0))),
        (6, dict(hr=(-14, 10, 0), rh=("w", -0.13, 1.37, 0.47))),
        (7, dict(rh=("w", -0.025, 1.365, 0.76))),
        (8, dict(hips=(0.035, 0.74, 0.14), hr=(10, 13, -3), ch=(38, 23, -10), hd=(2, 9, 6), rh=("w", 0.005, 1.345, 0.945),
                 re=(-0.8, -0.75, 0), rp=("w", 0, -1, 0), lh=(0.25, -0.05, 0.14), le=(0.7, -0.6, -0.6),
                 rf=(-0.13, 0, -0.25, 0, 68, 0))),
        (11, dict(hips=(0.036, 0.732, 0.155), hr=(13, 14, -3), ch=(43, 26, -10), rh=("w", 0.02, 1.33, 0.965))),
        (14, dict(rh=("w", 0.08, 1.25, 0.82), ch=(40, 27, -8))),
        (18, dict(hips=(0.01, 0.775, 0.09), hr=(-10, 10, 0), ch=(8, 22, -2), hd=(-3, 6, 1), rh=("w", -0.05, 1.22, 0.58), re=(-0.6, -1, 0), lh=(0.12, 0.08, 0.32), le=(0.55, -1, 0))),
        (25, dict(hips=(-0.02, 0.845, -0.02), hr=(-45, 6, 0), ch=(-33, 9, 2), rf=(-0.13, 0, -0.25, -52, 24, 0), rh=("w", -0.12, 1.33, 0.25))),
        (32, STAND)], STAND, lag=dict(ch=0.5, hd=0))


@clip(times=(14, 18, 48), source="CMU 135_11 side kick (free to use), re-timed, arms, head and ends hand-keyed", free="", loose=0.0)
def kick(rig, src, act=keyed):
    """Rear foot crosses in, the lead leg chambers and drives out with the heel."""
    n = 49
    # The capture kicks with the right leg out of a stance facing the other way: mirrored it fits ours.
    c = src.capture("135_11").mirrored()
    c = c.at(120 + warp([(0, 21), (3, 28), (8, 42), (11, 47), (14, 53.5), (18, 55), (24, 62), (31, 71), (38, 79), (48, 86)], n))
    ball = c.foot_r + m.apply(c.foot_r_r, rig.ball["r"])
    # On the spot: the standing foot comes to rest under the body.
    t = np.arange(n)
    away = np.stack([np.interp(np.maximum(t, 9), t, blur(ball[:, k], 1.5)) for k in (0, 2)], 1)
    c = c.moved(np.stack([-0.05 - away[:, 0], 0 * t, 0.10 - away[:, 1]], 1))
    arms = act(rig, [
        (0, {}), (8, dict(ch=(-60, 4, -4), hips=(-0.02, 0.86, 0), lh=("w", 0.06, 1.28, 0.36), rh=("w", -0.1, 1.40, 0.2))),
        (14, dict(lh=(0.30, -0.08, 0.16), rh=(0.02, 0.10, 0.28), le=(0.5, -0.6, -0.6), re=(-0.7, -0.8, 0))),
        (18, dict(lh=(0.31, -0.10, 0.14), rh=(0.02, 0.10, 0.28))),
        (28, dict(lh=(0.22, 0.08, 0.30), rh=(0.0, 0.14, 0.26), le=(0.45, -1, -0.1), re=(-0.75, -1, -0.35))),
        (48, STAND)], STAND)
    hands = [k for k in CHANNELS if k.startswith(("hand", "elbow", "clav", "grip"))]
    c = c.mixed(arms, 1.0, hands)
    look = keyed(rig, [(0, {}), (14, dict(hd=(-6, 0, -10))), (18, dict(hd=(-6, 0, -10))), (48, {})], STAND)
    c = c.mixed(look, 0.85, ["head_r"])
    c.neck_r = m.mix(c.chest_r, c.head_r, np.full(n, 0.5))
    still = act(rig, [
        (0, {}), (4, dict(rf=(-0.10, 0.05, -0.08, -76, 20, 0))), (3, dict(lf=(0.09, 0, 0.31, -22, 8, 0))),
        (7, dict(lf=(0.09, 0.06, 0.32, -30, 14, 0))),
        (8, dict(rf=(-0.05, 0, 0.10, -98, 6, 0), hips=(-0.02, 0.80, 0.04))),
        (14, dict(rf=(-0.05, 0, 0.10, -128, 0, 0))), (20, dict(rf=(-0.05, 0, 0.10, -124, 0, 0))),
        (30, dict(hips=(-0.02, 0.79, 0.06), hr=(-62, 6, 0), ch=(-48, 12, 0), rf=(-0.05, 0, 0.10, -98, 0, 0), lf=(0.07, 0.10, 0.40, -24, -6, 0))),
        (35, dict(lf=(0.09, 0, 0.31, -18, 0, 0), rf=(-0.05, 0.0, 0.10, -90, 16, 0), hips=(-0.02, 0.775, 0.04))),
        (40, dict(rf=(-0.10, 0.05, -0.14, -74, 26, 0), hips=(-0.02, 0.80, -0.01))),
        (45, dict(rf=(-0.13, 0, -0.25, -62, 20, 0))),
        (48, STAND)], STAND)
    share = 1 - fade(n, 1, 8) * (1 - fade(n, 22, 35))
    foot, lead = ["foot_r", "foot_r_r", "toe_r"], ["foot_l", "foot_l_r", "toe_l", "knee_l"]
    late = 1 - fade(n, 5, 10) * (1 - fade(n, 22, 34))
    c = c.mixed(still, share, [k for k in CHANNELS if k not in hands + foot + lead]).mixed(still, 1.0, foot).mixed(still, late, lead)
    # The kicker of the capture stands taller than our legs reach.
    c.hips[:, 1] -= 0.05 * fade(n, 5, 11) * (1 - fade(n, 24, 34))
    # At the belly and not at the chin, so that he who is hit can fold over it.
    c.foot_l[:, 1] -= 0.32 * fade(n, 9, 13) * (1 - fade(n, 18, 27))
    c = on_floor(rig, c, False)
    c.stick = getattr(arms, "stick", None)
    return c


@clip(times=(7, 10, 26), free="r")
def low_punch(rig, src):
    """Crouching straight to the belly."""
    return keyed(rig, [
        (0, {}),
        (3, dict(hips=(-0.03, 0.495, -0.12), ch=(-22, 30, 0), lh=("w", 0.03, 1.0, 0.40))),
        (7, dict(hips=(0.0, 0.485, 0.0), hr=(-64, 16, 0), ch=(-70, 28, 6), hd=(-6, 2, -4), lh=("w", 0.0, 0.94, 0.80),
                 rh=("w", -0.09, 1.02, 0.36), le=(0.8, -0.8, 0), lp=("w", 0, -1, 0))),
        (10, dict(hips=(0.0, 0.482, 0.035), ch=(-71, 31, 6), lh=("w", 0.0, 0.935, 0.805))),
        (16, dict(hips=(-0.01, 0.49, -0.04), ch=(-46, 31, 3), lh=("w", 0.05, 0.98, 0.58), le=(0.6, -1, 0.1))),
        (26, CROUCH)], CROUCH, lag=dict(ch=0, hd=0))


@clip(times=(10, 14, 36))
def low_kick(rig, src, act=keyed):
    """Sweep: the weight drops on the lead leg, the rear leg whips round at ankle height."""
    return act(rig, [
        (0, {}),
        (4, dict(hips=(0.0, 0.46, -0.06), hr=(-66, 14, 4), ch=(-62, 34, 6), rf=(-0.34, 0.03, -0.16, -64, 30, 0),
                 lh=("w", 0.06, 1.06, 0.42), rh=("w", -0.24, 0.90, 0.18))),
        (7, dict(hr=(-34, 4, 10), rf=(-0.52, 0.05, 0.38, -40, 6, -30))),
        (10, dict(hips=(0.05, 0.37, 0.0), hr=(6, -16, 16), ch=(-22, 8, 22), hd=(-4, 6, 8), rf=(-0.02, 0.05, 0.98, 12, -20, -55),
                  rk=(-0.6, 0.9, 0.3, 1), lh=("w", 0.16, 0.92, 0.26), rh=("w", -0.40, 0.40, -0.18), re=(-0.6, 0.2, -0.8), rg=(0.3, 0),
                  lf=(0.12, 0, 0.18, 16, 52, 0))),
        (14, dict(hips=(0.05, 0.37, 0.01), hr=(16, -16, 16), ch=(-14, 8, 22), rf=(0.12, 0.05, 0.96, 26, -20, -55),
                  rh=("w", -0.40, 0.40, -0.18))),
        (20, dict(hips=(0.03, 0.62, -0.10), hr=(-10, 14, 6), ch=(-24, 34, 8), rf=(-0.30, 0.04, 0.42, -10, 14, -20), rk=(-0.9, 0.3, 0.6, 1),
                  rh=("w", -0.32, 0.72, -0.02), re=(-0.6, -0.4, -0.4))),
        (27, dict(hips=(-0.02, 0.58, -0.08), hr=(-38, 14, 2), ch=(-30, 32, 4), rf=(-0.26, 0.04, -0.02, -42, 34, 0), rk=(-0.9, 0.3, 0.6, 0),
                  rg=(1, 0), lf=(0.12, 0, 0.24, -4, 24, 0))),
        (31, dict(rf=(-0.15, 0, -0.20, -50, 42, 0))),
        (36, CROUCH)], CROUCH, lag=dict(ch=0.5, hd=0))


@clip(times=(7, 15, 34), free="l")
def air_punch(rig, src):
    """Overhand from the air, straight down at the head."""
    return keyed(rig, [
        (0, {}),
        (4, dict(hr=(-52, 2, 0), ch=(-64, 2, 0), hd=(-4, 14, 0), rh=("w", -0.28, 1.62, -0.10), re=(-0.9, 0.1, -0.5),
                 lh=("w", 0.12, 1.42, 0.44))),
        (7, dict(hips=(0, 0.95, -0.04), hr=(-14, 26, 0), ch=(12, 42, -8), hd=(0, 22, 0), rh=("w", -0.02, 0.98, 0.68), re=(-0.9, 0.4, 0),
                 rp=("w", 0, -0.8, -0.6), lh=("w", 0.22, 1.24, 0.12), le=(0.6, -0.6, -0.6),
                 lf=(0.12, 0.38, 0.10, -6, 40, 0), rf=(-0.14, 0.40, -0.40, -16, 64, 0))),
        (15, dict(hips=(0, 0.95, -0.04), hr=(-12, 28, 0), ch=(14, 45, -8), rh=("w", 0.0, 0.94, 0.66), rf=(-0.14, 0.38, -0.38, -16, 62, 0))),
        (24, dict(ch=(-10, 34, 0), rh=("w", -0.14, 1.08, 0.46), re=(-0.75, -1, -0.35))),
        (34, over(JUMP))], JUMP, lag=dict(ch=0.5, hd=0))


@clip(times=(8, 16, 36))
def air_kick(rig, src, act=keyed):
    """Flying side kick, downward; the other leg stays tucked."""
    return act(rig, [
        (0, {}),
        (4, dict(hips=(0, 0.97, -0.05), hr=(-70, 4, 6), ch=(-56, 18, 6), lf=(0.06, 0.62, 0.30, -30, 0, 20))),
        (8, dict(hips=(0, 0.95, 0.03), hr=(-84, -4, 24), ch=(-62, 4, 26), hd=(-4, 10, -6), lf=(0.0, 0.52, 0.90, -58, -14, 40),
                 lk=(-0.2, 1, 0.3, 1), rf=(-0.14, 0.52, -0.06, -60, 58, 0), rk=(-0.5, 0.5, 0.8, 1),
                 lh=(0.32, -0.12, 0.08), le=(0.6, -0.4, -0.8), rh=(0.02, 0.10, 0.28), re=(-0.7, -0.8, 0))),
        (16, dict(hips=(0, 0.95, 0.03), hr=(-85, -4, 24), ch=(-63, 5, 26), lf=(0.0, 0.50, 0.905, -58, -14, 40), lh=(0.33, -0.10, 0.04))),
        (25, dict(hips=(0, 0.955, 0), hr=(-58, 8, 8), ch=(-44, 18, 8), lf=(0.06, 0.46, 0.46, -30, 14, 12), lk=(-0.2, 1, 0.3, 0),
                  rk=(-0.5, 0.5, 0.8, 0), le=(0.45, -1, -0.1), re=(-0.75, -1, -0.35))),
        (36, JUMP)], JUMP, lag=dict(ch=0.5, hd=0))


@clip(times=(7, 9, 38), free="")
def grab(rig, src):
    """Both hands shoot out for the collar; empty, they close and he pulls back."""
    return keyed(rig, [
        (0, {}),
        (3, dict(hips=(-0.03, 0.80, -0.07), hr=(-36, 8, 0), ch=(-22, 14, 0), lh=("w", 0.16, 1.28, 0.28), rh=("w", -0.20, 1.26, 0.20),
                 lg=(0.1, 0), rg=(0.1, 0))),
        (4, dict(lf=(0.09, 0.04, 0.34, -12, -10, 0))),
        (7, dict(hips=(0, 0.785, 0.14), hr=(-14, 12, 0), ch=(-4, 24, 0), hd=(-2, 4, 0), lh=("w", 0.13, 1.38, 0.68), rh=("w", -0.13, 1.36, 0.68),
                 le=(0.9, -0.6, 0), re=(-0.9, -0.6, 0), lp=("w", -0.7, -0.4, 0.5), rp=("w", 0.7, -0.4, 0.5), lg=(0.2, 0), rg=(0.2, 0),
                 lf=(0.17, 0, 0.44, 0, 0, 0), rf=(-0.13, 0, -0.20, -44, 48, 0))),
        (9, dict(hips=(0, 0.782, 0.15), lh=("w", 0.12, 1.38, 0.69), rh=("w", -0.12, 1.36, 0.69), lg=(0.3, 0), rg=(0.3, 0))),
        (13, dict(lg=(0.95, 0), rg=(0.95, 0), lh=("w", 0.09, 1.33, 0.60), rh=("w", -0.09, 1.31, 0.60))),
        (20, dict(hips=(-0.01, 0.80, 0.04), hr=(-30, 8, 0), ch=(-20, 18, 0), lh=("w", 0.09, 1.26, 0.42), rh=("w", -0.12, 1.24, 0.34),
                  le=(0.6, -1, 0), re=(-0.6, -1, 0), lf=(0.17, 0, 0.44, -4, 0, 0))),
        (26, dict(lf=(0.12, 0.03, 0.36, -14, 0, 0), ch=(-32, 16, 1))),
        (38, STAND)], STAND, lag=dict(ch=0, hd=0))


# --- Modi Ji -----------------------------------------------------------------------------

@clip(times=(17, 20, 48), free="l")
def mic_drop(rig, src):
    """Breathes in over the raised microphone, shouts, and hurls the arm at the opponent."""
    return keyed(rig, [
        (0, {}),
        (6, dict(hips=(-0.02, 0.86, -0.08), hr=(-46, -2, 0), ch=(-38, -8, 0), hd=(-4, -14, 0), rh=("w", -0.08, 1.37, 0.17),
                 re=(-0.9, -0.7, 0.1), rs=(0.25, 0.85, -0.35, 1), rp=("w", 0.8, 0, -0.8), lh=("w", 0.34, 1.16, 0.24), le=(0.8, -0.5, -0.4),
                 lg=(0.15, 0))),
        (10, dict(hips=(-0.02, 0.85, -0.10), hr=(-52, -4, 0), ch=(-46, -12, 0), hd=(-4, -16, 0), rh=("w", -0.08, 1.38, 0.13),
                  lh=("w", 0.42, 1.24, 0.26))),
        (13, dict(hips=(-0.01, 0.82, 0.0), hr=(-40, 8, 0), ch=(-34, 14, 0), hd=(-4, 10, 0), rh=("w", -0.09, 1.35, 0.25),
                  lf=(0.09, 0.05, 0.36, -14, -10, 0))),
        (15, dict(rh=("w", -0.18, 1.44, 0.46), rs=(0.05, 0.95, 0.3, 1), rp=("w", 1, -0.2, 0))),
        (17, dict(hips=(0.03, 0.765, 0.09), hr=(12, 12, 0), ch=(38, 24, -6), hd=(2, 2, 0), rh=("w", -0.02, 1.34, 0.88), re=(-0.8, -0.7, 0),
                  rs=(0.05, 0.6, 0.8, 1), lf=(0.09, 0, 0.48, -10, 0, 0), rf=(-0.13, 0, -0.18, -20, 56, 0), lh=("w", 0.40, 1.10, -0.12),
                  le=(0.7, -0.2, -0.8))),
        (18, dict(rg=(0.9, 0))),
        (21, dict(hips=(0.03, 0.76, 0.10), ch=(41, 27, -6), rh=("w", 0.0, 1.24, 0.89), rg=(0.05, 0), rs=(0.05, 0.6, 0.8, 0),
                  rp=("w", 0, -1, 0.1))),
        (30, dict(hips=(0.01, 0.79, 0.08), hr=(-16, 9, 0), ch=(0, 20, 0), rh=("w", -0.10, 1.12, 0.60), lh=("w", 0.24, 1.10, 0.18),
                  re=(-0.6, -1, 0), lf=(0.09, 0, 0.48, -12, 0, 0), rg=(0.5, 0), lg=(0.5, 0))),
        (38, dict(lf=(0.09, 0.03, 0.31, -15, 0, 0), hr=(-42, 7, 0), ch=(-28, 16, 2), rf=(-0.13, 0, -0.19, -52, 26, 0))),
        (48, STAND)], STAND, lag=dict(ch=0.5, hd=0.5))


def run(legs, speed, height):
    """Foot keys of a run on the spot: [(foot, down at, up at, z when it comes down, or None while it goes on from there)]."""
    keys = {}
    for foot, x, yaw, spans in legs:
        for k, (down, up, z) in enumerate(spans):
            for f in range(down, up + 1):
                t = (f - down) / max(up - down, 1)
                keys.setdefault(f, {})[foot] = (x, 0.0, z - speed * (f - down), yaw, max(46 * smooth_step((t - 0.35) / 0.65), 30 if up - down < 2 else 0) if up - down < 12 else 0, 0)
            if k + 1 == len(spans):
                continue
            after, _, goal = spans[k + 1]
            here = z - speed * (up - down)
            for f in range(up + 1, after):
                s = (f - up) / (after - up)
                slope = -speed * (after - up)
                h = (1 + 2 * s) * (1 - s) ** 2 * here + s * (1 - s) ** 2 * slope + s * s * (3 - 2 * s) * goal + s * s * (s - 1) * slope
                # The heel folds up behind, the shin swings through, the toes come up for the ground.
                heel = 46 * (1 - s) ** 1.2 + 62 * np.sin(np.pi * min(1.0, s * 1.5)) * (s < 0.67) - 12 * smooth_step((s - 0.6) / 0.4) * (1 - smooth_step((s - 0.93) / 0.07))
                lift = height * np.sin(np.pi * s ** 0.8) ** 1.2
                keys.setdefault(f, {})[foot] = (x, max(lift, 0.005), h, yaw, heel, 0)
    return keys


@clip(times=(18, 32, 58), free="")
def jhappi(rig, src):
    """Runs in with arms as wide as the heart; every step stays where it lands. The hug snaps shut and finds air."""
    feet = run([("lf", 0.085, -10, [(0, 7, 0.31), (29, 32, 0.36), (33, 58, 0.36 - 3 * RUN)]),
                ("rf", -0.10, -24, [(0, 1, -0.25), (14, 21, 0.33), (39, 58, -0.20)])], RUN, 0.17)
    # The rules stop him at 31: the front foot brakes, the other closes up behind it.
    for f in range(32, 59):
        feet[f]["lf"] = (0.085, 0.0, 0.17, -12, 0, 0)
    for f in range(29, 32):
        feet[f]["lf"] = (0.085, 0.0, 0.17 + RUN * (31 - f), -12, 0, 0)
    for f in range(39, 59):
        feet[f]["rf"] = (-0.13, 0.0, -0.25, -56, 22, 0)
    for f, more in (
            (0, {}),
            (4, dict(hips=(-0.02, 0.79, 0.04), hr=(-30, 16, 0), ch=(-20, 20, 0), hd=(-3, 2, 0), lh=("w", 0.34, 1.12, 0.26),
                     rh=("w", -0.36, 1.12, 0.10), lg=(0.1, 0), rg=(0.1, 0), le=(0.6, -0.8, -0.5), re=(-0.6, -0.8, -0.5))),
            (7, dict(hips=(0, 0.83, 0.07), hr=(-4, 14, 0))),
            (11, dict(hips=(0, 0.855, 0.05), hr=(8, 12, 0), ch=(-10, 10, 2), hd=(0, -6, 0), lh=(0.50, 0.20, 0.20), rh=(-0.50, 0.20, 0.16), lp=("w", -0.2, 0.1, 1),
                      rp=("w", 0.2, 0.1, 1), le=(0.4, -1, -0.5), re=(-0.4, -1, -0.5), lg=(0.05, 0), rg=(0.05, 0))),
            (17, dict(hips=(0, 0.80, 0.05), hr=(-6, 12, 0), ch=(4, 11, 3), hd=(0, -8, -3), lh=(0.49, 0.20, 0.24), rh=(-0.49, 0.22, 0.24))),
            (24, dict(hips=(0, 0.855, 0.05), hr=(-14, 12, 0), ch=(4, 10, -3), hd=(0, -8, 3), lh=(0.45, 0.17, 0.31), rh=(-0.45, 0.17, 0.31))),
            (31, dict(hips=(0, 0.80, 0.02), hr=(-10, 12, 0), ch=(0, 18, 0), hd=(0, -2, 0), lh=(0.24, 0.10, 0.44), rh=(-0.24, 0.08, 0.44), le=(1, -0.3, 0), re=(-1, -0.3, 0),
                      lp=(-0.9, 0, -0.5), rp=(0.9, 0, -0.5))),
            (36, dict(hips=(-0.01, 0.77, 0.03), hr=(-6, 16, 0), ch=(-4, 28, 0), hd=(-2, 10, 0), lh=(-0.08, 0.08, 0.29), rh=(0.08, 0.02, 0.25), le=(0.9, -0.5, 0.3),
                      re=(-0.9, -0.5, 0.3), lp=(0, 0, -1), rp=(0, 0, -1))),
            (40, dict(hips=(-0.01, 0.765, -0.01), hr=(-12, 12, 0), ch=(-8, 24, 0), hd=(-4, 22, 0))),
            (47, dict(hr=(-32, 9, 0), ch=(-24, 18, 0), hd=(-6, 18, 0), hips=(-0.02, 0.79, -0.03), lh=("w", 0.12, 1.10, 0.38),
                      rh=("w", -0.12, 1.08, 0.28), lp=(-0.4, 0.3, -1), rp=(0.4, 0.3, -1), le=(0.6, -1, 0), re=(-0.6, -1, 0))),
            (51, dict(lg=(0.6, 0), rg=(0.6, 0))),
            (58, {k: v for k, v in STAND.items() if k not in ("lf", "rf")})):
        feet[f].update(more)
    # A last short step brings the front foot into the stance.
    for f, z, y in ((50, 0.185, 0.012), (51, 0.21, 0.028), (52, 0.24, 0.036), (53, 0.275, 0.028), (54, 0.30, 0.012)):
        feet[f]["lf"] = (0.09, y, z, -15, 0, 0)
    for f in range(55, 59):
        feet[f]["lf"] = STAND["lf"]
    for f in (55, 58):
        feet[f]["rf"] = STAND["rf"]
    return keyed(rig, sorted(feet.items()), STAND, lag=dict(ch=0.5, hd=0.5))


@clip(free="")
def hug_squeeze(rig, src):
    """The bear hug, 28 ticks: arms close round him, squeeze, lift, squeeze again, and off he goes; then the way back
    to the stance. The engine puts the hands on the other's back."""
    base = over(STAND, hips=(0, 0.80, 0.10), hr=(-8, 6, 0), ch=(-2, 12, 0), hd=(-24, 6, 14),
                lh=("w", -0.04, 1.27, 0.52), rh=("w", 0.06, 1.13, 0.50), le=(1, -0.45, 0), re=(-1, -0.55, 0),
                lp=("w", 0, 0, -1), rp=("w", 0, 0, -1), lg=(0.25, 0), rg=(0.25, 0),
                lf=(0.19, 0, 0.24, 8, 0, 0), rf=(-0.17, 0, -0.16, -36, 10, 0))
    return keyed(rig, [
        (0, over(base, lh=("w", 0.22, 1.32, 0.46), rh=("w", -0.22, 1.20, 0.46))),
        (4, {k: base[k] for k in ("lh", "rh")}),
        (8, dict(hips=(0.02, 0.765, 0.11), ch=(-2, 17, -3), hd=(-20, 14, 12), lh=("w", -0.04, 1.20, 0.50), rh=("w", 0.06, 1.06, 0.48))),
        (16, dict(hips=(0.03, 0.855, 0.07), hr=(-4, -6, -4), ch=(4, -10, -6), hd=(-16, -8, 10), lh=("w", -0.04, 1.36, 0.46),
                  rh=("w", 0.06, 1.22, 0.44), rf=(-0.17, 0, -0.16, -36, 20, 0))),
        (22, dict(hips=(-0.02, 0.77, 0.09), hr=(-10, 6, 3), ch=(-10, 14, 4), hd=(-22, 12, 14), lh=("w", -0.05, 1.20, 0.50),
                  rh=("w", 0.05, 1.07, 0.48), rf=(-0.17, 0, -0.16, -36, 14, 0))),
        (28, dict(hips=(0, 0.845, 0.16), hr=(-4, 4, 0), ch=(4, 10, 0), hd=(-6, 0, 2), lh=("w", 0.10, 1.38, 0.62), rh=("w", -0.10, 1.32, 0.62),
                  rf=(-0.17, 0, -0.16, -30, 44, 0))),
        (33, dict(hips=(0, 0.80, 0.18), hr=(-6, 8, 0), ch=(2, 24, 0), hd=(-4, 2, 0), lh=("w", 0.20, 1.26, 0.72), rh=("w", -0.22, 1.24, 0.70),
                  le=(0.7, -0.8, 0), re=(-0.7, -0.8, 0), lp=("w", -0.6, -0.2, 0.8), rp=("w", 0.6, -0.2, 0.8), lg=(0.05, 0), rg=(0.05, 0))),
        (38, dict(rf=(-0.15, 0.04, -0.22, -48, 30, 0), hips=(-0.01, 0.80, 0.06), lg=(0.6, 0), rg=(0.6, 0))),
        (42, dict(rf=(-0.13, 0, -0.25, -62, 16, 0))), (44, dict(lf=(0.13, 0.03, 0.30, -8, 0, 0))),
        (48, STAND)], base, lag=dict(ch=0.5, hd=1))


@clip(free="")
def throw(rig, src, act=keyed):
    """After a grab, 28 ticks: pulls him in by the collar, gets under him, lifts, and heaves him away."""
    base = over(STAND, hips=(0, 0.785, 0.12), hr=(-14, 12, 0), ch=(-4, 20, 0), hd=(-2, 4, 0), lh=("w", 0.12, 1.36, 0.58), rh=("w", -0.12, 1.34, 0.58),
                le=(0.8, -0.8, 0), re=(-0.8, -0.8, 0), lp=("w", -0.7, -0.4, 0.5), rp=("w", 0.7, -0.4, 0.5), lg=(0.6, 0), rg=(0.6, 0),
                lf=(0.20, 0, 0.42, 4, 0, 0), rf=(-0.15, 0, -0.20, -44, 40, 0))
    return act(rig, [
        (0, {}),
        (3, dict(lg=(0.95, 0), rg=(0.95, 0))),
        (7, dict(hips=(-0.01, 0.76, 0.01), hr=(-24, 8, 0), ch=(-16, 10, 0), hd=(-4, 6, 0), lh=("w", 0.11, 1.32, 0.42), rh=("w", -0.12, 1.30, 0.40),
                 rf=(-0.15, 0, -0.20, -50, 20, 0))),
        (13, dict(hips=(-0.01, 0.685, 0.02), hr=(-30, 14, 0), ch=(-24, 20, 0), hd=(-4, -4, 0), lh=("w", 0.11, 1.24, 0.42), rh=("w", -0.12, 1.22, 0.40))),
        (20, dict(hips=(-0.01, 0.85, 0.04), hr=(-22, -2, 0), ch=(-14, -8, 0), hd=(-4, -16, 0), lh=("w", 0.12, 1.55, 0.42), rh=("w", -0.12, 1.54, 0.40),
                  rf=(-0.15, 0, -0.20, -46, 26, 0))),
        (24, dict(hips=(0, 0.85, 0.09), hr=(-10, 2, 0), ch=(0, 4, 0), lh=("w", 0.12, 1.54, 0.56), rh=("w", -0.12, 1.53, 0.56))),
        (28, dict(hips=(0.01, 0.78, 0.18), hr=(6, 14, 0), ch=(16, 26, 0), hd=(0, 2, 0), lh=("w", 0.13, 1.36, 0.74), rh=("w", -0.12, 1.36, 0.80),
                  lg=(0.3, 0), rg=(0.3, 0), rf=(-0.15, 0, -0.20, -22, 58, 0))),
        (33, dict(hips=(0.01, 0.755, 0.18), hr=(8, 16, 0), ch=(20, 38, 0), hd=(0, 6, 0), lh=("w", 0.20, 1.04, 0.66), rh=("w", -0.14, 1.02, 0.74),
                  lg=(0.2, 0), rg=(0.2, 0))),
        (39, dict(hips=(0, 0.785, 0.07), hr=(-22, 9, 0), ch=(-14, 22, 1), lh=("w", 0.10, 1.18, 0.46), rh=("w", -0.12, 1.16, 0.38), lg=(0.8, 0), rg=(0.8, 0),
                  rf=(-0.15, 0, -0.20, -46, 34, 0))),
        (43, dict(lf=(0.14, 0.03, 0.38, -10, 0, 0))),
        (48, STAND)], base, lag=dict(ch=1, hd=1))


@clip(free="")
def held_grab(rig, src):
    """Grabbed at the collar: jerked forward, hands on the other's wrists, lifted off his feet and thrown back."""
    base = over(STAND, hips=(0, 0.83, 0.0), hr=(-14, 4, 0), ch=(-6, 8, 0), hd=(-4, -8, 0), lh=("w", 0.15, 1.22, 0.33), rh=("w", -0.15, 1.20, 0.33),
                le=(0.8, -0.8, 0), re=(-0.8, -0.8, 0), lg=(0.5, 0), rg=(0.5, 0), lf=(0.05, 0, 0.10, -8, 0, 0), rf=(-0.13, 0, -0.16, -40, 20, 0))
    return keyed(rig, [
        (0, {}),
        (3, dict(hd=(-4, -30, 0))),
        (7, dict(hips=(0, 0.82, 0.02), hr=(-10, 8, 0), ch=(-2, 8, 0), hd=(-2, 4, 0), lh=("w", 0.17, 1.24, 0.38), rh=("w", -0.17, 1.22, 0.38),
                 lf=(0.05, 0, 0.10, -8, 30, 0), rf=(-0.13, 0, -0.16, -36, 44, 0))),
        (13, dict(hips=(0, 0.86, 0.05), hr=(-8, 4, 0), ch=(-2, 6, 0), hd=(-2, -4, 0), lf=(0.05, 0.01, 0.06, -8, 50, 0), rf=(-0.11, 0.01, -0.08, -28, 54, 0))),
        (20, dict(hips=(0, 1.02, 0.04), hr=(-6, -4, 0), ch=(0, -8, 0), hd=(0, -20, 6), lh=("w", 0.18, 1.42, 0.36), rh=("w", -0.18, 1.40, 0.36),
                  lf=(0.06, 0.17, 0.02, -6, 48, 0), rf=(-0.11, 0.10, -0.14, -20, 66, 0))),
        (28, dict(hips=(0, 1.0, -0.12), hr=(-8, -22, 0), ch=(-2, -14, 0), hd=(0, 14, 0), lh=("w", 0.22, 1.40, 0.31), rh=("w", -0.24, 1.38, 0.29),
                  lf=(0.10, 0.30, 0.20, -6, 24, 0), rf=(-0.12, 0.20, 0.20, -14, 30, 0), lg=(0.1, 0), rg=(0.1, 0))),
        (32, {})], base, lag=dict(ch=0.5, hd=1)).at(np.minimum(np.arange(33), 28))


@clip(times=(15, 21, 48))
def chest(rig, src):
    """56 inches: hollows out, then throws the chest forward with the arms flung back."""
    return keyed(rig, [
        (0, {}),
        (5, dict(hips=(-0.02, 0.79, -0.10), hr=(-40, 12, 0), ch=(-26, 34, 0), hd=(-5, 8, 0), lh=("w", 0.20, 1.04, 0.42), rh=("w", -0.22, 1.02, 0.36), le=(0.7, -0.6, -0.4), re=(-0.7, -0.6, -0.4),
                 lc=(0, 12), rc=(0, 12))),
        (9, dict(hips=(-0.02, 0.775, -0.12), ch=(-20, 38, 0), hd=(-5, 4, 0), lh=("w", 0.18, 1.0, 0.40), rh=("w", -0.20, 0.98, 0.36))),
        (12, dict(rf=(-0.13, 0.04, -0.20, -44, 44, 0), lf=(0.15, 0.07, 0.40, -4, -12, 0), hips=(-0.01, 0.81, 0.04), hr=(-24, 2, 0), ch=(-14, 8, 0))),
        (15, dict(hips=(0, 0.80, 0.21), hr=(-10, -14, 0), ch=(-4, -34, 0), hd=(-2, -14, 0), lh=(0.40, -0.16, -0.36), rh=(-0.40, -0.16, -0.36),
                  le=(0.5, 0.5, -0.8), re=(-0.5, 0.5, -0.8), lc=(4, -22), rc=(4, -22), lp=(-1, 0, 0.3), rp=(1, 0, 0.3),
                  lf=(0.19, 0, 0.44, -6, 0, 0), rf=(-0.13, 0, -0.12, -34, 58, 0))),
        (21, dict(hips=(0, 0.81, 0.245), hr=(-10, -17, 0), ch=(-4, -37, 0), hd=(-2, -10, 0), lh=(0.42, -0.12, -0.39), rh=(-0.42, -0.12, -0.39))),
        (30, dict(hips=(0, 0.80, 0.13), hr=(-24, 0, 0), ch=(-16, 2, 0), hd=(-4, 2, 0), lh=(0.34, -0.10, 0.12), rh=(-0.32, -0.10, 0.10),
                  lc=(0, 0), rc=(0, 0), le=(0.6, -0.8, -0.4), re=(-0.6, -0.8, -0.4), lf=(0.19, 0, 0.44, -8, 0, 0), rf=(-0.13, 0, -0.12, -44, 46, 0))),
        (36, dict(rf=(-0.13, 0, -0.12, -50, 36, 0), lf=(0.14, 0.05, 0.40, -14, 0, 0))),
        (37, dict(hips=(-0.01, 0.80, 0.04), ch=(-30, 13, 1))),
        (41, dict(lf=(0.09, 0, 0.31, -18, 0, 0), rf=(-0.13, 0.055, -0.20, -58, 26, 0))),
        (48, STAND)], STAND, lag=dict(ch=1, hd=1))


@clip(times=(22, 26, 36), free="l")
def landing_up(rig, src):
    """Points to the sky, gathers, and leaves like a rocket. `hit` is the take-off."""
    return keyed(rig, [
        (0, {}),
        (8, dict(hips=(-0.01, 0.885, -0.02), hr=(-32, -2, 0), ch=(-28, -8, -4), hd=(-14, -34, 0), rh=("w", -0.20, 1.86, 0.12), re=(-1, -0.2, -0.3),
                 rg=(1, 1), rp=("w", 0.3, 0, 1), lh=("w", 0.26, 1.02, 0.06), le=(1, 0.1, -0.5), lp=(-0.4, 0, -1))),
        (12, dict(hips=(-0.01, 0.89, -0.02), rh=("w", -0.20, 1.89, 0.13))),
        (18, dict(hips=(-0.01, 0.60, -0.06), hr=(-34, 18, 0), ch=(-28, 30, 0), hd=(-10, -26, 0), rh=("w", -0.22, 1.60, 0.24),
                  lh=("w", 0.32, 0.86, -0.12), rf=(-0.13, 0, -0.25, -54, 34, 0))),
        (22, dict(hips=(0, 0.92, 0.03), hr=(-24, -4, 0), ch=(-18, -8, -5), hd=(-10, -40, 0), rh=("w", -0.14, 1.96, 0.16),
                  lh=("w", 0.24, 0.98, -0.10), le=(0.5, -0.2, -1), lg=(1, 0), lp=(-1, 0, 0),
                  lf=(0.09, 0, 0.31, -10, 60, 0), rf=(-0.13, 0, -0.25, -40, 68, 0))),
        (26, dict(hips=(0, 1.0, 0.03), rh=("w", -0.12, 2.01, 0.16), lf=(0.09, 0.10, 0.05, -6, 74, 0), rf=(-0.11, 0.12, -0.14, -20, 78, 0))),
        (36, dict(hips=(0, 1.0, 0.03), hr=(-18, 0, 0), ch=(-14, -4, -5), rh=("w", -0.10, 2.01, 0.16), lf=(0.08, 0.34, 0.12, -6, 60, 0),
                  rf=(-0.10, 0.11, -0.12, -16, 80, 0)))], STAND, lag=dict(ch=0.5, hd=0))


@clip(times=(8, 13, 46), free="l")
def landing_down(rig, src):
    """Comes down fist first: one knee, one fist, head low, then slowly looks up and rises."""
    return keyed(rig, [
        (0, dict(hips=(0, 0.98, -0.06), hr=(-30, 24, 0), ch=(-46, 26, 0), hd=(-4, 34, 0), rh=("w", -0.26, 1.80, 0.06), re=(-1, 0.1, -0.4),
                 lh=("w", 0.34, 1.30, 0.30), lf=(0.10, 0.40, 0.24, -8, 10, 0), rf=(-0.13, 0.34, -0.26, -20, 50, 0))),
        (5, dict(hips=(0, 0.74, -0.04), ch=(-24, 48, 4), rh=("w", -0.19, 0.98, 0.42))),
        (8, dict(hips=(0, 0.46, 0.0), hr=(-14, 30, 0), ch=(18, 79, 14), hd=(4, 48, 0), rh=("w", -0.12, 0.12, 0.36), re=(-0.9, 0.2, -0.3),
                 rd=("w", 0, -1, 0.05, 1), rp=("w", 0, 0, -1), lh=("w", 0.42, 0.94, -0.04), le=(0.4, 0.3, -1), lp=(0, -0.3, 1),
                 lf=(0.18, 0, 0.30, 8, 0, 0), rf=(-0.13, 0, -0.42, -10, 74, 0), rk=(-0.12, -0.2, 1, 1))),
        (11, dict(hips=(0, 0.455, -0.02), hr=(-14, 32, 0), ch=(17, 80, 14), hd=(4, 50, 0), lh=("w", 0.44, 0.98, -0.06))),
        (18, dict(hips=(0, 0.455, -0.01), ch=(16, 79, 13), hd=(2, 18, 0), rh=("w", -0.12, 0.12, 0.36), lh=("w", 0.45, 0.84, -0.10))),
        (23, dict(hips=(0, 0.46, -0.01), hr=(-14, 32, 0), ch=(14, 77, 13), hd=(0, 4, 0), rh=("w", -0.12, 0.13, 0.38), re=(-0.9, 0.2, -0.3), rd=("w", 0, -1, 0.05, 1))),
        (28, dict(rh=("w", -0.13, 0.46, 0.40), ch=(0, 58, 6), rd=("w", 0, -1, 0.05, 0.3))),
        (34, dict(hips=(-0.01, 0.66, -0.05), hr=(-34, 18, 0), ch=(-20, 34, 0), hd=(-4, 4, 0), rh=("w", -0.14, 0.96, 0.36), re=(-0.75, -1, -0.35),
                  rd=("w", 0, -1, 0.05, 0), rp=(1, -0.15, -0.3), lh=("w", 0.16, 1.02, 0.40), le=(0.45, -1, -0.1), rk=(-0.12, -0.2, 1, 0),
                  lf=(0.18, 0, 0.30, 0, 0, 0), rf=(-0.14, 0.05, -0.32, -40, 46, 0))),
        (38, dict(lf=(0.13, 0.02, 0.30, -10, 0, 0), rf=(-0.13, 0, -0.25, -58, 26, 0))),
        (46, STAND)], over(STAND, rk=(-0.12, -0.2, 1, 0), rd=("w", 0, -1, 0.05, 0)), lag=dict(ch=0, hd=1))


# --- Before and after the fight ----------------------------------------------------------

NAMASTE = dict(lh=("w", 0.018, 1.17, 0.235), rh=("w", -0.018, 1.17, 0.235), le=(1, -0.55, 0), re=(-1, -0.55, 0),
               ld=("w", 0, 1, 0.25, 1), rd=("w", 0, 1, 0.25, 1), lp=("w", -1, 0, 0), rp=("w", 1, 0, 0), lg=(0, 0), rg=(0, 0))


@clip(loop=True, free="", loose=0.0)
def pray(rig, src):
    """Seated, legs crossed, hands folded; breathes and nods."""
    base = over(STAND, **NAMASTE)
    base.update(hips=(0, 0.110, -0.12), hr=(-14, -4, 0), ch=(-10, 5, 0), hd=(-8, 16, 0),
                lh=("w", 0.018, 0.47, 0.16), rh=("w", -0.018, 0.47, 0.16),
                lf=(-0.13, 0.105, 0.25, -70, 24, 66), rf=(0.12, 0.085, 0.17, 70, 24, -66),
                lk=(1, 0.10, 0.55, 1), rk=(-1, 0.10, 0.55, 1))
    return keyed(rig, [
        (0, {}),
        (36, dict(hips=(0, 0.110, -0.12), ch=(-10, 2, 0), hd=(-8, 12, 0), lh=("w", 0.018, 0.482, 0.165), rh=("w", -0.018, 0.482, 0.165))),
        (72, dict(ch=(-10, 10, 0), hd=(-8, 28, 2), lh=("w", 0.018, 0.462, 0.165), rh=("w", -0.018, 0.462, 0.165))),
        (110, {})], base, loop=True)


@clip(loop=True, free="")
def sorry(rig, src):
    """On both knees with folded hands, begging: two quick bows, a look up."""
    base = over(STAND, **NAMASTE)
    base.update(hips=(0, 0.45, -0.16), hr=(-14, 6, 0), ch=(-10, 20, 0), hd=(-6, 2, 0), lh=("w", 0.018, 0.86, 0.26), rh=("w", -0.018, 0.86, 0.26),
                lf=(0.11, 0, -0.42, -4, 80, 0), rf=(-0.12, 0, -0.44, -10, 80, 0), lk=(0.12, -0.35, 1, 1), rk=(-0.16, -0.35, 1, 1))
    low = dict(hips=(0, 0.42, -0.20), hr=(-14, 22, 0), ch=(-10, 58, 0), hd=(-6, 52, 0), lh=("w", 0.018, 0.68, 0.42), rh=("w", -0.018, 0.68, 0.42))
    mid = dict(hips=(0, 0.44, -0.17), hr=(-14, 10, 0), ch=(-10, 30, 0), hd=(-6, 14, 0), lh=("w", 0.018, 0.82, 0.32), rh=("w", -0.018, 0.82, 0.32))
    return keyed(rig, [
        (0, {}), (14, low), (24, mid), (36, low), (54, dict(ch=(-10, 18, 0), hd=(-6, -8, 4), hips=(0, 0.45, -0.16), hr=(-14, 6, 0),
                                                        lh=("w", 0.018, 0.90, 0.26), rh=("w", -0.018, 0.90, 0.26))),
        (66, dict(hd=(-6, -6, -5), lh=("w", 0.018, 0.89, 0.30), rh=("w", -0.018, 0.89, 0.30))),
        (80, {})], base, loop=True)


@clip(loop=True, free="")
def talk(rig, src):
    """A speech: both hands weigh the matter, the right finger counts, then an open sweep over the nation."""
    base = over(UPRIGHT, lh=("w", 0.20, 1.10, 0.32), rh=("w", -0.22, 1.12, 0.28), le=(0.7, -1, -0.2), re=(-0.7, -1, -0.2),
                lp=("w", -0.4, 1, 0), rp=("w", 0.4, 1, 0), lg=(0.2, 0), rg=(0.2, 0))
    chop = lambda f: [(f, dict(rh=("w", -0.20, 1.46, 0.30), hd=(-8, -4, -3))),
                      (f + 5, dict(rh=("w", -0.18, 1.30, 0.42), hd=(-8, 9, -2), ch=(-14, 7, 0))),
                      (f + 12, dict(rh=("w", -0.20, 1.44, 0.32), ch=(-14, 2, 0)))]
    keys = [
        (0, {}),
        (8, dict(lh=("w", 0.24, 1.16, 0.36), rh=("w", -0.26, 1.18, 0.32), hd=(-8, -3, 4), hips=(0.012, 0.90, -0.04))),
        (16, dict(lh=("w", 0.21, 1.04, 0.38), rh=("w", -0.23, 1.06, 0.34), hd=(-8, 8, 2), ch=(-20, 6, 0))),
        (26, dict(lh=("w", 0.25, 1.15, 0.34), rh=("w", -0.26, 1.18, 0.30), hd=(-12, 0, -2), ch=(-18, 1, 2))),
        (40, dict(rp=("w", 0.6, 0, 1), rg=(1, 1), rd=("w", 0, 1, 0.2, 0.6), lh=("w", 0.24, 1.0, 0.24), lg=(0.4, 0), hips=(-0.015, 0.905, -0.045))),
        *chop(44), *chop(60),
        (80, dict(rh=("w", -0.20, 1.40, 0.34), rd=("w", 0, 1, 0.2, 0), rg=(0.4, 0.5))),
        (92, dict(lh=("w", 0.44, 1.34, 0.36), rh=("w", -0.48, 1.32, 0.26), lp=("w", 0, 0.8, 0.7), rp=("w", 0, 0.8, 0.7), lg=(0.05, 0), rg=(0.05, 0),
                  ch=(-20, -8, 0), hd=(-14, -10, 3), hips=(0, 0.91, -0.03))),
        (104, dict(lh=("w", 0.47, 1.37, 0.33), rh=("w", -0.51, 1.35, 0.23), ch=(-24, -9, 0), hd=(2, -8, -2))),
        (120, dict(lh=("w", 0.24, 1.12, 0.34), rh=("w", -0.26, 1.14, 0.30), ch=(-20, 5, 0), hd=(-8, 7, 0))),
        (132, dict(base))]
    return keyed(rig, sorted(keys, key=lambda x: x[0]), base, loop=True)


@clip(free="")
def win_modi(rig, src):
    """Both fists pump, then the arms open to the crowd and wave."""
    up = dict(lh=("w", 0.36, 1.88, 0.04), rh=("w", -0.38, 1.88, -0.06), le=(1, -0.3, 0), re=(-1, -0.3, 0), lp=("w", -0.2, 0, 1), rp=("w", 0.2, 0, 1),
              lg=(0.05, 0), rg=(0.05, 0), hd=(-16, -14, 0), ch=(-22, -9, 0), hr=(-26, -3, 0), hips=(0, 0.905, -0.01))
    keys = [
        (0, {}),
        (9, dict(hips=(-0.01, 0.80, -0.03), hr=(-36, 8, 0), ch=(-30, 22, 0), hd=(-6, 18, 0), lh=("w", 0.20, 1.06, 0.34), rh=("w", -0.24, 1.04, 0.26))),
        (16, dict(hips=(0, 0.915, -0.01), hr=(-28, -3, 0), ch=(-24, -10, 0), hd=(-12, -18, 0), lh=("w", 0.26, 1.78, 0.18), rh=("w", -0.30, 1.78, 0.10),
                  le=(1, -0.3, 0), re=(-1, -0.3, 0), rf=(-0.13, 0, -0.25, -54, 30, 0))),
        (22, dict(hips=(0, 0.86, -0.02), ch=(-24, 0, 0), hd=(-10, 2, 0), lh=("w", 0.25, 1.52, 0.24), rh=("w", -0.29, 1.52, 0.16))),
        (30, dict(hips=(0, 0.915, -0.01), ch=(-24, -10, 0), hd=(-12, -16, 0), lh=("w", 0.27, 1.82, 0.18), rh=("w", -0.31, 1.82, 0.10))),
        (36, dict(rf=(-0.14, 0.05, -0.16, -46, 20, 0))),
        (42, dict(up, lf=(0.09, 0, 0.31, -14, 0, 0), rf=(-0.15, 0, -0.06, -40, 0, 0))),
    ]
    for k in range(5):
        side = 1 if k % 2 == 0 else -1
        keys.append((54 + 12 * k, dict(up, lh=("w", 0.37 + 0.07 * side, 1.87, 0.04), rh=("w", -0.39 + 0.07 * side, 1.87, -0.06),
                                    ch=(-22 + 3 * side, -9, -3 * side), hd=(-16 + 8 * side, -12, 2 * side), hips=(0.015 * side, 0.90, -0.01))))
    keys.append((120, dict(up)))
    return keyed(rig, keys, STAND)


@clip(free="")
def intro_modi(rig, src):
    """Tugs the waistcoat straight, waves to the camera, then the fists come up. 100 ticks."""
    return keyed(rig, [
        (0, {}),
        (10, dict(lh=("w", 0.10, 1.26, 0.20), rh=("w", -0.12, 1.26, 0.16), le=(1, -0.5, 0), re=(-1, -0.5, 0), lp=("w", 0, 0, -1), rp=("w", 0, 0, -1),
                  lg=(0.8, 0), rg=(0.8, 0), hd=(-8, 14, 0))),
        (17, dict(lh=("w", 0.11, 1.00, 0.19), rh=("w", -0.13, 1.00, 0.15), ch=(-20, -5, 0), hd=(-8, -6, 0), hips=(0, 0.91, -0.03))),
        (24, dict(lh=("w", 0.11, 1.01, 0.19), rh=("w", -0.14, 1.02, 0.15))),
        (36, dict(rh=("w", -0.46, 1.60, 0.14), re=(-0.8, -1, 0), rp=("w", -0.7, 0, 0.8), rd=("w", -0.1, 1, 0, 0.6), rg=(0.05, 0), hd=(-34, -6, 4), ch=(-26, -4, 3),
                  lh=("w", 0.24, 0.90, 0.10), lg=(0.35, 0), le=(0.5, -0.4, -0.9), lp=(-1, 0, 0))),
        (42, dict(rh=("w", -0.36, 1.62, 0.16), rd=("w", 0.25, 1, 0, 0.6))),
        (48, dict(rh=("w", -0.49, 1.60, 0.13), rd=("w", -0.25, 1, 0, 0.6))),
        (54, dict(rh=("w", -0.36, 1.62, 0.16), rd=("w", 0.25, 1, 0, 0.6), hd=(-34, -4, 4))),
        (60, dict(rh=("w", -0.48, 1.58, 0.14), rd=("w", -0.2, 1, 0, 0.5))),
        (72, dict(hips=(-0.01, 0.885, -0.05), hr=(-34, 3, 0), ch=(-28, 8, 0), hd=(-8, 6, 0), rh=("w", -0.22, 1.18, 0.24), re=(-0.75, -1, -0.35),
                  rd=("w", 0, 1, 0, 0), lh=("w", 0.20, 1.12, 0.32), le=(0.45, -1, -0.1), lg=(0.7, 0), rg=(0.7, 0), rp=(1, -0.15, -0.3),
                  lf=(0.11, 0, 0.16, -6, 0, 0), rf=(-0.12, 0, 0.04, -38, 10, 0))),
        (77, dict(lf=(0.10, 0.05, 0.24, -12, -6, 0))),
        (82, dict(lf=(0.09, 0, 0.31, -18, 0, 0), hips=(-0.02, 0.84, 0.0), rf=(-0.12, 0, 0.04, -42, 26, 0))),
        (87, dict(rf=(-0.13, 0.05, -0.11, -54, 30, 0))),
        (92, dict(rf=(-0.13, 0, -0.25, -62, 16, 0), hips=(-0.02, 0.825, -0.04))),
        (100, STAND)], UPRIGHT)
