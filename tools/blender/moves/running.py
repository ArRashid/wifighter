"""Version 1.2: dashes, the attacks out of them, the uppercut with the jump after it, the spinning kick, and how a body
flies that was launched, spun or knocked out. One frame is one tick of the rules in all of them, so what is keyed here is
what is seen. See clips.py for the older common moves and rig.keyed for the words. Versions with the stick are at the end.
"""
import numpy as np
import clips as common
import motion as m
from clips import JUMP, ROLLING, STAND, clip, over
from gandhi import AIR, ELDER, lathi_act, pole
from gandhi import ROLLING as ROLLING_STICK
from rig import curve, euler, keyed, on_floor

# How far the ground passes below in a tick, for feet that stand on it.
DASH, DASH_BACK = 0.103, 0.076


def gliding(keys, count, *grounds):
    """Foot keys for every frame, because the ground moves below: grounds: (foot, first and last frame on it, its z at the
    first one, metres a tick)."""
    frames = np.arange(count)
    for foot in ("lf", "rf"):
        own = {f: v for f, k in keys for name, v in k.items() if name == foot}
        dense = curve(list(own), list(own.values()), frames)
        for name, first, last, z, speed in grounds:
            if name == foot:
                for f in range(first, last + 1):
                    dense[f, 1:3] = 0.0, z + speed * (f - first)
        for f in frames:
            keys = keys + [(int(f), {foot: tuple(dense[f])})]
    whole = {}
    for f, key in keys:
        whole.setdefault(f, {}).update(key)
    return sorted(whole.items())


# --- Dashes ------------------------------------------------------------------------------

@clip(free="")
def dash_forward(rig, src, act=keyed):
    """One long flat leap: the rear foot shoves the floor away, the body hangs low between the feet, chin first."""
    return act(rig, gliding([
        (0, dict(hips=(-0.02, 0.79, 0.03), hr=(-46, 12, 0), ch=(-40, 22, 0), rf=(-0.13, 0, -0.25, -52, 34, 0), lf=(0.09, 0.03, 0.36, -14, 0, 0))),
        (2, dict(hips=(-0.01, 0.735, 0.10), hr=(-58, 18, 2), ch=(-58, 34, 3), hd=(-8, 4, 0), rf=(-0.13, 0, -0.25 - 2 * DASH, -46, 60, 0), lf=(0.08, 0.13, 0.50, -10, -14, 0),
                 lh=(0.04, 0.12, 0.42), rh=(-0.24, -0.06, 0.10), re=(-0.7, -0.5, -0.9))),
        (6, dict(hips=(0.0, 0.76, 0.08), hr=(-62, 17, 2), ch=(-66, 33, 4), rf=(-0.13, 0.20, -0.62, -42, 78, 0), lf=(0.08, 0.10, 0.66, -10, -18, 0),
                 lh=(0.03, 0.14, 0.44), rh=(-0.30, -0.16, -0.02))),
        (10, dict(hips=(-0.01, 0.75, 0.04), hr=(-54, 12, 0), ch=(-48, 26, 2), hd=(-6, 4, 0), lf=(0.09, 0, 0.58, -14, -6, 0), rf=(-0.13, 0.15, -0.34, -50, 56, 0),
                  rh=(-0.12, 0.06, 0.22), re=(-0.6, -1, -0.1))),
        (13, dict(hips=(-0.02, 0.785, 0.02), hr=(-45, 8, 0), ch=(-36, 14, 1), lf=(0.09, 0, 0.58 - 3 * DASH, -18, 4, 0), rf=(-0.13, 0.03, -0.22, -58, 30, 0),
                  lh=STAND["lh"], rh=STAND["rh"]))], 14, ("rf", 0, 2, -0.25, -DASH), ("lf", 10, 13, 0.58, -DASH)), STAND, lag=dict(ch=0, hd=0))


@clip(free="")
def dash_back(rig, src, act=keyed):
    """Springs away off the front foot; the trunk stays over the opponent behind both fists and arrives last."""
    return act(rig, gliding([
        (0, dict(hips=(-0.02, 0.80, -0.03), hr=(-44, 6, 0), ch=(-32, 14, 0), lf=(0.09, 0, 0.31, -16, 14, 0), rf=(-0.13, 0.03, -0.30, -58, 20, 0))),
        (2, dict(hips=(-0.02, 0.785, -0.10), hr=(-40, -2, 0), ch=(-26, 16, -2), hd=(-5, 8, 0), lf=(0.09, 0, 0.31 + 2 * DASH_BACK, -14, 40, 0), rf=(-0.14, 0.12, -0.42, -52, 14, 0),
                 lh=("w", 0.12, 1.36, 0.40), rh=("w", -0.12, 1.32, 0.26))),
        (6, dict(hips=(-0.02, 0.83, -0.12), hr=(-38, -8, -2), ch=(-22, 14, -3), hd=(-4, 10, 0), lf=(0.09, 0.17, 0.44, -10, 26, 0), rf=(-0.15, 0.11, -0.52, -50, 30, 0),
                 lh=("w", 0.14, 1.43, 0.36), rh=("w", -0.12, 1.38, 0.24))),
        (9, dict(hips=(-0.02, 0.77, -0.13), hr=(-42, 2, 0), ch=(-28, 20, -1), rf=(-0.14, 0, -0.50, -56, 34, 0), lf=(0.09, 0.11, 0.30, -14, 12, 0))),
        (13, dict(hips=(-0.02, 0.765, -0.08), hr=(-45, 8, 0), ch=(-34, 17, 0), hd=(-6, 4, 0), rf=(-0.13, 0, -0.50 + 4 * DASH_BACK, -62, 16, 0), lf=(0.09, 0.0, 0.33, -18, 0, 0),
                  lh=STAND["lh"], rh=STAND["rh"]))], 14, ("lf", 0, 2, 0.31, DASH_BACK), ("rf", 9, 13, -0.50, DASH_BACK)), STAND, lag=dict(ch=0, hd=0))


# --- Out of the dash -----------------------------------------------------------------------

@clip(times=(8, 11, 27), free="")
def dash_punch(rig, src):
    """The whole run goes into one straight: the arm is hauled back over the leap, then heel, hip, shoulder and fist arrive
    in one line and he skids behind it."""
    return keyed(rig, [
        (0, dict(hips=(-0.01, 0.76, 0.05), hr=(-56, 14, 0), ch=(-56, 28, 2), rh=(-0.24, -0.02, 0.08), re=(-0.8, -0.4, -0.9), lh=(0.05, 0.14, 0.42), lf=(0.09, 0.10, 0.46, -12, -12, 0), rf=(-0.13, 0.06, -0.40, -46, 60, 0))),
        (4, dict(hips=(-0.02, 0.80, 0.02), hr=(-66, 4, 3), ch=(-92, 8, 8), hd=(-8, 4, 0), rh=(-0.36, 0.03, -0.12), re=(-0.7, -0.3, -1), lh=(0.10, 0.16, 0.46), le=(0.6, -0.8, 0.1),
                 lf=(0.09, 0.16, 0.58, -8, -22, 0), rf=(-0.13, 0, -0.36, -44, 48, 0))),
        (6, dict(hr=(-20, 14, 0), ch=(-40, 20, 2), rh=("w", -0.26, 1.30, 0.20), re=(-0.8, -0.6, -0.4), lf=(0.09, 0.03, 0.64, -6, -12, 0))),
        (7, dict(rh=("w", -0.09, 1.33, 0.66))),
        (8, dict(hips=(0.03, 0.695, 0.17), hr=(14, 20, -3), ch=(40, 30, -9), hd=(4, 8, 6), rh=("w", 0.0, 1.29, 1.02), re=(-0.8, -0.7, 0), rp=("w", 0, -1, 0),
                 lh=(0.30, -0.04, 0.06), le=(0.7, -0.4, -0.8), lf=(0.10, 0, 0.62, -2, 0, 0), rf=(-0.13, 0, -0.46, -8, 66, 0))),
        (11, dict(hips=(0.035, 0.685, 0.19), hr=(18, 21, -3), ch=(46, 33, -10), rh=("w", 0.02, 1.27, 1.04), lh=(0.31, -0.10, -0.02))),
        (14, dict(rh=("w", 0.10, 1.16, 0.90), hips=(0.03, 0.70, 0.17), ch=(44, 36, -8), hd=(2, 12, 4))),
        (18, dict(hips=(0.0, 0.76, 0.09), hr=(-18, 13, 0), ch=(-2, 24, -2), hd=(-3, 5, 0), rh=("w", -0.06, 1.18, 0.54), re=(-0.6, -1, 0), lh=("w", 0.14, 1.24, 0.34), le=(0.6, -1, 0),
                  lf=(0.10, 0, 0.60, -8, 0, 0), rf=(-0.13, 0.04, -0.40, -40, 44, 0))),
        (22, dict(lf=(0.09, 0.03, 0.42, -14, 0, 0), rf=(-0.13, 0, -0.25, -58, 26, 0), hr=(-44, 6, 0), ch=(-34, 13, 1))),
        (27, STAND)], STAND, lag=dict(ch=0, hd=0))


@clip(times=(12, 17, 39), free="")
def flying_kick(rig, src, act=keyed):
    """Takes off from the run, both knees come up, and the lead heel shoots out: head, hips and heel in one line, the other
    foot folded under him. He lands deep and slides to a halt."""
    return on_floor(rig, act(rig, [
        (0, dict(hips=(-0.01, 0.75, 0.05), hr=(-58, 14, 0), ch=(-58, 30, 2), rh=(-0.22, -0.02, 0.10), lf=(0.09, 0.08, 0.40, -12, 0, 0), rf=(-0.13, 0.05, -0.36, -46, 58, 0))),
        (3, dict(hips=(-0.01, 0.70, 0.04), hr=(-60, 10, 0), ch=(-54, 32, 2), hd=(-6, 2, 0), rf=(-0.10, 0, -0.10, -56, 24, 0), lf=(0.07, 0.24, 0.32, -24, 20, 0),
                 lh=(0.12, -0.10, 0.36), rh=(-0.26, -0.18, 0.04), re=(-0.7, -0.4, -0.9))),
        (6, dict(hips=(-0.01, 0.93, 0.03), hr=(-72, 0, 6), ch=(-60, 12, 8), rf=(-0.10, 0.14, -0.16, -58, 66, 0), lf=(0.05, 0.58, 0.36, -36, 10, 14), lk=(-0.1, 1, 0.5, 1),
                 lh=(0.14, 0.20, 0.36), rh=(-0.16, 0.16, 0.26))),
        (9, dict(hips=(-0.01, 1.04, 0.0), hr=(-84, 0, 14), ch=(-62, 6, 18), hd=(-5, 2, -2), rf=(-0.12, 0.48, -0.08, -62, 60, 0), rk=(-0.6, 0.5, 0.7, 1), lf=(0.03, 0.88, 0.42, -52, 0, 30))),
        (11, dict(lf=(0.01, 1.02, 0.74, -58, -10, 40))),
        (12, dict(hips=(0.0, 1.06, 0.06), hr=(-90, -4, 26), ch=(-66, 2, 34), hd=(-4, 6, -10), lf=(0.0, 1.05, 1.01, -60, -16, 44), lk=(-0.2, 1, 0.3, 1),
                  rf=(-0.10, 0.62, 0.02, -62, 56, 0), rk=(-0.5, 0.5, 0.8, 1), lh=(0.34, -0.16, 0.06), le=(0.6, -0.4, -0.8), rh=(-0.02, 0.12, 0.28), re=(-0.7, -0.8, 0))),
        (17, dict(hips=(0.0, 1.02, 0.06), hr=(-92, -4, 26), ch=(-68, 3, 36), lf=(0.0, 1.00, 1.015, -60, -16, 44), rf=(-0.10, 0.58, 0.01, -62, 56, 0), lh=(0.36, -0.06, -0.02))),
        (21, dict(hips=(-0.01, 0.95, 0.03), hr=(-70, 6, 10), ch=(-50, 20, 12), hd=(-5, 6, 0), lf=(0.08, 0.46, 0.60, -30, -10, 8), rf=(-0.13, 0.32, -0.20, -56, 50, 0), lh=(0.24, 0.14, 0.32), rh=(-0.22, 0.10, 0.20))),
        (24, dict(lf=(0.09, 0, 0.50, -16, -6, 0), rf=(-0.13, 0.05, -0.30, -58, 38, 0), hips=(-0.01, 0.80, 0.03), lk=(-0.2, 1, 0.3, 0), rk=(-0.5, 0.5, 0.8, 0))),
        (25, dict(rf=(-0.13, 0, -0.30, -58, 34, 0))),
        (27, dict(hips=(-0.02, 0.635, 0.0), hr=(-48, 20, 0), ch=(-40, 40, 2), hd=(-6, 0, 0), lf=(0.09, 0, 0.50, -16, 0, 0), lh=("w", 0.16, 1.0, 0.50), rh=("w", -0.28, 0.94, 0.20), le=(0.5, -0.9, -0.2), re=(-0.75, -0.8, -0.5))),
        (31, dict(hips=(-0.02, 0.70, 0.0), ch=(-36, 28, 2), lf=(0.09, 0, 0.50, -16, 0, 0))),
        (34, dict(lf=(0.09, 0.03, 0.40, -17, 0, 0), hr=(-44, 8, 0), rf=(-0.13, 0, -0.30, -60, 24, 0))),
        (37, dict(rf=(-0.13, 0.015, -0.27, -62, 20, 0), lf=STAND["lf"])),
        (39, STAND)], STAND, lag=dict(ch=0, hd=0)), False)


# --- After the second punch, after the kick ---------------------------------------------------

@clip(times=(9, 12, 34), free="")
def uppercut(rig, src):
    """The fist falls to the hip as he drops into his knees; then the legs throw him up behind it, onto the toes, until
    fist, shoulder and rear foot are one line. The arm hangs up there before he sinks back."""
    return keyed(rig, [
        (0, {}),
        (3, dict(hips=(-0.03, 0.70, -0.03), hr=(-58, 14, 5), ch=(-66, 26, 12), hd=(-8, -2, 4), rh=("w", -0.32, 0.92, 0.02), re=(-0.6, -0.2, -1), rp=(0.3, 0.4, 1), lh=("w", 0.12, 1.22, 0.44))),
        (5, dict(hips=(-0.02, 0.61, 0.02), hr=(-56, 20, 6), ch=(-66, 36, 14), hd=(-8, -8, 4), rh=("w", -0.30, 0.72, 0.06), re=(-0.6, -0.3, -1), lh=("w", 0.14, 1.12, 0.46),
                 rf=(-0.13, 0, -0.25, -58, 30, 0), lf=(0.09, 0, 0.33, -14, 0, 0))),
        (7, dict(hips=(0.0, 0.74, 0.08), hr=(-24, 8, 0), ch=(-26, 14, 2), rh=("w", -0.17, 0.98, 0.42), re=(-0.5, -1, -0.2), rf=(-0.13, 0, -0.25, -30, 46, 0))),
        (8, dict(rh=("w", -0.09, 1.36, 0.53))),
        (9, dict(hips=(0.03, 0.93, 0.15), hr=(10, -6, -4), ch=(38, -8, -12), hd=(4, -14, -2), rh=("w", 0.0, 1.79, 0.55), re=(-0.35, -0.6, 0.9), rp=(0, 0, -1), rd=(0, 1, 0, 0), rc=(16, 4),
                 lh=(0.26, -0.18, 0.10), le=(0.7, -0.4, -0.8), rf=(-0.11, 0.01, -0.20, 0, 68, 0), lf=(0.09, 0, 0.33, -8, 34, 0))),
        (12, dict(hips=(0.035, 0.95, 0.16), hr=(18, -10, -4), ch=(52, -13, -14), hd=(6, -20, -4), rh=("w", 0.02, 1.90, 0.50), lh=(0.27, -0.24, 0.02), rf=(-0.09, 0.03, -0.17, 6, 72, 0), lf=(0.09, 0, 0.33, -4, 40, 0))),
        (16, dict(hips=(0.03, 0.90, 0.09), hr=(12, -8, -3), ch=(38, -8, -8), hd=(0, -6, 0), rh=("w", 0.03, 1.80, 0.46), rf=(-0.10, 0, -0.18, 0, 56, 0), lf=(0.09, 0, 0.33, -8, 16, 0))),
        (22, dict(hips=(0.0, 0.76, 0.03), hr=(-20, 10, 0), ch=(-6, 22, 0), hd=(-4, 5, 0), rh=("w", -0.12, 1.30, 0.40), re=(-0.6, -1, -0.1), rp=STAND["rp"], rc=(0, 0), lh=("w", 0.14, 1.18, 0.34), le=(0.6, -1, 0), rf=(-0.10, 0, -0.18, -30, 34, 0), lf=(0.09, 0, 0.33, -14, 0, 0))),
        (26, dict(rf=(-0.12, 0.03, -0.22, -50, 26, 0), hr=(-38, 7, 0), ch=(-28, 14, 1), hips=(-0.02, 0.80, -0.01))),
        (30, dict(rf=STAND["rf"], lf=(0.09, 0.01, 0.32, -17, 0, 0))),
        (34, STAND)], STAND, lag=dict(ch=0, hd=0))


UP_THERE = dict(
    JUMP, hips=(0.01, 0.97, 0.06), hr=(-14, -10, -2), ch=(0, -22, -4), hd=(-2, -22, 0), rh=("w", -0.20, 1.78, 0.20), re=(-0.8, -0.2, 0.4), rp=(0, 0, -1), lh=("w", 0.28, 1.66, 0.32), le=(0.8, -0.4, 0.2),
    lf=(0.10, 0.10, -0.04, -10, 66, 0), rf=(-0.12, 0.16, -0.34, -30, 78, 0))


@clip(free="")
def chase_start(rig, src, act=keyed):
    """After the uppercut he does not come down first: one short bend of the knees below the raised arm, and up."""
    return act(rig, [
        (0, dict(hips=(0.03, 0.88, 0.10), hr=(8, -4, -4), ch=(30, -8, -8), hd=(0, -20, 0), rh=("w", -0.02, 1.72, 0.40), re=(-0.5, -0.6, 0.6), rp=(0, 0, -1), lh=(0.27, -0.14, 0.10), le=(0.7, -0.4, -0.8),
                 lf=(0.09, 0, 0.30, -8, 14, 0), rf=(-0.10, 0, -0.16, -10, 48, 0))),
        (4, dict(hips=(0.01, 0.70, 0.04), hr=(-14, 14, 0), ch=(0, 20, -2), hd=(-2, -24, 0), rh=("w", -0.22, 1.28, 0.26), re=(-0.8, -0.7, -0.2), lh=("w", 0.24, 1.14, 0.30), lf=(0.09, 0, 0.30, -10, 26, 0), rf=(-0.12, 0, -0.16, -26, 46, 0))),
        (8, dict(UP_THERE, lf=(0.09, 0, 0.12, -10, 64, 0), rf=(-0.12, 0, -0.16, -28, 66, 0)))], STAND, lag=dict(ch=0, hd=0))


@clip(free="")
def chase(rig, src, act=keyed):
    """The jump after somebody who flies: long like a bow, face and hands up to him, then the knees come."""
    return act(rig, [
        (0, UP_THERE),
        (9, dict(hips=(0.0, 0.96, 0.04), hr=(-28, -4, 0), ch=(-26, -10, 2), rh=("w", -0.30, 1.66, 0.06), lh=("w", 0.20, 1.60, 0.42), lf=(0.10, 0.30, 0.14, -12, 40, 0), rf=(-0.13, 0.24, -0.36, -34, 70, 0))),
        (18, over(JUMP, hd=(-4, -8, 0), ch=(-34, 12, 2), rh=("w", -0.32, 1.42, 0.06))),
        (28, over(JUMP, lh=("w", 0.24, 1.37, 0.40), rh=("w", -0.37, 1.26, 0.10))),
        (40, dict(hips=(-0.01, 0.92, -0.03), hr=(-42, 6, 0), ch=(-32, 16, 0), hd=(-5, 10, 0), lh=("w", 0.24, 1.38, 0.34), rh=("w", -0.34, 1.34, 0.16),
                  lf=(0.10, 0.05, 0.26, -16, 22, 0), rf=(-0.14, 0.05, -0.14, -50, 40, 0)))], JUMP, lag=dict(ch=0, hd=0))


@clip(times=(12, 15, 36), free="")
def spin_kick(rig, src, act=keyed):
    """All the way round on the rear foot: the shoulders pull, the head looks back over them first, and the lead heel comes
    round last at the height of the head. Turning to the left he shows his face again when it lands."""
    round_ = 360.0
    return on_floor(rig, act(rig, [
        (0, {}),
        (2, dict(hips=(-0.03, 0.80, -0.03), hr=(-34, 8, 0), ch=(-10, 16, 0), lh=(0.10, 0.06, 0.30), rh=(0.0, 0.06, 0.28), rf=(-0.09, 0, -0.06, -40, 16, 0), lf=(0.07, 0.07, 0.24, -10, 26, 0))),
        (4, dict(hips=(-0.03, 0.79, 0.0), hr=(38, 8, 2), ch=(84, 16, 2), hd=(24, 6, 0), rf=(-0.06, 0, 0.0, 10, 24, 0), lf=(0.10, 0.20, 0.02, 34, 44, 0))),
        (6, dict(hips=(-0.03, 0.82, 0.02), hr=(112, 6, 6), ch=(160, 14, 8), hd=(150, 4, 0), rf=(-0.05, 0, 0.03, 80, 26, 0), lf=(-0.08, 0.44, -0.24, 110, 50, 0),
                 lh=(0.12, 0.0, 0.26), rh=(-0.02, 0.02, 0.26))),
        (8, dict(hd=(290, 2, 0), lf=(-0.42, 0.72, -0.14, 180, 34, 10), lk=(-0.7, 0.7, -0.2, 0.6))),
        (9, dict(hips=(-0.02, 0.88, 0.0), hr=(206, 2, 18), ch=(248, 6, 22), rf=(-0.05, 0, 0.03, 170, 24, 0))),
        (10, dict(lf=(-0.60, 1.14, 0.34, 236, 4, 30))),
        (11, dict(hd=(350, 0, 4), lf=(-0.38, 1.34, 0.76, 268, -8, 42))),
        (12, dict(hips=(-0.01, 0.885, -0.03), hr=(264, -4, 32), ch=(292, 0, 40), hd=(354, 2, -8), lf=(-0.02, 1.43, 0.92, 292, -14, 50), lk=(-0.3, 1, 0.2, 1), rf=(-0.05, 0, 0.03, 232, 16, 0),
                  lh=(0.34, -0.14, 0.02), le=(0.6, -0.4, -0.8), rh=(-0.10, 0.10, 0.26), re=(-0.8, -0.7, 0))),
        (15, dict(hips=(0.0, 0.885, -0.03), hr=(282, -4, 30), ch=(312, 2, 36), lf=(0.26, 1.37, 0.86, 312, -14, 48), rf=(-0.05, 0, 0.03, 252, 14, 0), lh=(0.34, -0.06, -0.10))),
        (19, dict(hips=(0.0, 0.86, 0.0), hr=(310, 4, 12), ch=(334, 14, 12), hd=(354, 6, 0), lf=(0.46, 0.82, 0.46, 336, 16, 16), rf=(-0.05, 0, 0.03, 276, 10, 0), rh=(-0.16, 0.06, 0.20))),
        (24, dict(hips=(-0.01, 0.76, 0.0), hr=(318, 12, 0), ch=(330, 26, 0), hd=(354, 4, 0), lf=(0.14, 0, 0.33, 340, 0, 0), lk=(-0.3, 1, 0.2, 0), rf=(-0.05, 0, 0.03, 290, 22, 0),
                  lh=("w", 0.14, 1.14, 0.38), le=(0.6, -1, 0), rh=("w", -0.20, 1.10, 0.18), re=(-0.75, -1, -0.35))),
        (28, dict(rf=(-0.10, 0.05, -0.13, 296, 28, 0), hips=(-0.02, 0.79, -0.02))),
        (32, dict(rf=(-0.13, 0, -0.25, -62 + round_, 20, 0))),
        (36, dict(STAND, hr=(-42 + round_, 3, 0), ch=(-32 + round_, 4, 1), hd=(-6 + round_, 1, 0), lf=(0.09, 0, 0.31, -18 + round_, 0, 0), rf=(-0.13, 0, -0.25, -62 + round_, 18, 0)))],
        STAND, lag=dict(ch=0, hd=0)), False)


# --- Flying bodies ---------------------------------------------------------------------------
# All of them end in ROLLING, where `land` begins.

def tumbled(rig, c, yaw=None, roll=None, pitch=None):
    """The whole body turned about its hips: round its own long axis (yaw), the axis to the other (roll), head over heels
    (pitch: minus is backwards). Each: [(frame, degrees)]. What a full turn adds is gone again at the end."""
    n = len(c)
    a, r, p = [np.zeros(n) if k is None else curve([f for f, _ in k], [[v] for _, v in k], np.arange(n))[:, 0] for k in (yaw, roll, pitch)]
    own = c.hips_r
    # Round the axis of the trunk, wherever it points.
    long = m.apply(m.mix(c.hips_r, c.chest_r, np.full(n, 0.5)), np.array([0.0, 1.0, 0.0]))
    turn = m.about(np.array([0.0, 0.0, 1.0]), np.radians(r)) @ m.about(np.array([1.0, 0.0, 0.0]), np.radians(p)) @ np.stack([m.about(long[f], np.radians(a[f])) for f in range(n)])
    new = c.copy()
    for s in ("l", "r"):
        foot = "foot_" + s
        setattr(new, foot, c.hips + m.apply(turn, getattr(c, foot) - c.hips))
        setattr(new, foot + "_r", turn @ getattr(c, foot + "_r"))
        setattr(new, "knee_" + s, m.apply(turn, getattr(c, "knee_" + s)))
    for k in ("hips_r", "belly_r", "waist_r", "chest_r", "neck_r", "head_r"):
        setattr(new, k, turn @ getattr(c, k))
    if hasattr(c, "stick"):
        new.stick = c.stick
    return new


@clip(free="", loose=0.0)
def launch(rig, src, act=keyed):
    """Hit from below: the chin goes up first, the chest after it, the body is a bow with arms and legs trailing, turns once
    round itself and falls back into the shoulders. 39 ticks after an uppercut."""
    c = act(rig, [
        (0, dict(hips=(-0.02, 0.86, -0.04), hr=(-40, -4, 0), ch=(-32, -16, 2), hd=(-6, -46, 4), lh=("w", 0.26, 1.10, 0.30), rh=("w", -0.32, 1.08, 0.24), le=(0.8, -0.6, -0.3), re=(-0.8, -0.6, -0.3), lg=(0.4, 0), rg=(0.4, 0))),
        (3, dict(hips=(-0.01, 0.93, 0.0), hr=(-36, -14, 0), ch=(-26, -42, 4), hd=(-6, -74, 6), lh=(0.36, -0.30, 0.16), rh=(-0.36, -0.30, 0.14), lg=(0.2, 0), rg=(0.2, 0),
                 lf=(0.09, 0.04, 0.20, -14, 56, 0), rf=(-0.13, 0.02, -0.16, -44, 62, 0))),
        (10, dict(hips=(-0.01, 0.80, -0.02), hr=(-22, -44, 2), ch=(-18, -80, 4), hd=(-10, -104, 4), lh=(0.50, 0.12, 0.10), rh=(-0.50, 0.18, 0.06), le=(0.6, -0.4, -0.6), re=(-0.6, -0.4, -0.6),
                  lf=(0.12, 0.22, 0.42, -8, 60, 0), rf=(-0.13, 0.12, 0.16, -26, 66, 0))),
        (20, dict(hips=(-0.01, 0.55, -0.08), hr=(-16, -66, 3), ch=(-14, -92, 5), hd=(-10, -112, 4), lh=(0.52, 0.22, 0.10), rh=(-0.50, 0.26, 0.10),
                  lf=(0.16, 0.36, 0.62, 2, 30, 0), rf=(-0.12, 0.28, 0.46, -18, 44, 0), lk=(0.25, 1, 0.3, 1), rk=(-0.15, 1, 0.2, 1))),
        (31, dict(hips=(-0.01, 0.28, -0.14), hr=(-14, -66, 3), ch=(-14, -58, 5), hd=(-12, -40, 4), lh=(0.50, 0.02, 0.24), rh=(-0.44, 0.06, 0.26), lf=(0.18, 0.50, 0.56, 6, -20, 0), rf=(-0.12, 0.52, 0.62, -16, -10, 0))),
        (39, dict(ROLLING))], STAND, lag=dict(ch=0, hd=0))
    return tumbled(rig, c, yaw=[(0, 0), (3, 0), (8, 70), (15, 236), (22, 338), (27, 360), (39, 360)])


@clip(free="", loose=0.0)
def fall_fold(rig, src, act=keyed):
    """The flying kick in the belly: the hips are shot away backwards, head, hands and feet come after them, and only
    shortly before the floor he opens. 21 ticks."""
    return act(rig, [
        (0, dict(hips=(-0.02, 0.90, -0.20), hr=(-40, 14, 0), ch=(-28, 26, 2), hd=(-8, 26, 4), lh=(0.26, -0.02, 0.44), rh=(-0.26, -0.02, 0.42), le=(0.8, -0.6, 0), re=(-0.8, -0.6, 0), lg=(0.3, 0), rg=(0.3, 0),
                 lf=(0.09, 0.02, 0.24, -14, 14, 0), rf=(-0.13, 0.01, -0.12, -50, 36, 0))),
        (3, dict(hips=(-0.02, 0.88, -0.33), hr=(-30, 14, 2), ch=(-20, 44, 4), hd=(-6, 50, 4), lh=(0.24, 0.08, 0.52), rh=(-0.24, 0.08, 0.50), lf=(0.10, 0.16, 0.30, -8, 0, 0), rf=(-0.13, 0.12, 0.16, -36, 14, 0))),
        (8, dict(hips=(-0.01, 0.70, -0.34), hr=(-20, -14, 3), ch=(-16, 40, 5), hd=(-8, 52, 5), lh=(0.26, 0.10, 0.52), rh=(-0.26, 0.10, 0.50), lf=(0.12, 0.60, 0.42, -2, -20, 0), rf=(-0.13, 0.50, 0.36, -26, 0, 0),
                 lk=(0.25, 1, 0.5, 1), rk=(-0.25, 1, 0.6, 1))),
        (14, dict(hips=(-0.01, 0.44, -0.24), hr=(-14, -46, 4), ch=(-14, -14, 6), hd=(-10, 14, 5), lh=(0.48, 0.10, 0.28), rh=(-0.44, 0.12, 0.30), lf=(0.18, 0.66, 0.44, 4, -30, 0), rf=(-0.13, 0.58, 0.54, -18, 0, 0))),
        (21, dict(ROLLING))], STAND, lag=dict(ch=0, hd=0))


@clip(free="", loose=0.0)
def fall_spin(rig, src, act=keyed):
    """The heel of the spinning kick at the temple: the head goes, the body is whirled round after it like a top, arms and legs
    flung out, and comes down on its back. 21 ticks."""
    c = act(rig, [
        (0, dict(hips=(-0.02, 0.83, -0.08), hr=(-40, 0, 2), ch=(-14, 2, 18), hd=(30, -6, 34), lh=(0.26, -0.10, 0.34), rh=(-0.28, -0.10, 0.30), le=(0.8, -0.6, 0), re=(-0.8, -0.6, 0), lg=(0.3, 0), rg=(0.3, 0),
                 lf=(0.09, 0.02, 0.30, -14, 8, 0), rf=(-0.13, 0.01, -0.20, -50, 40, 0))),
        (3, dict(hips=(-0.02, 0.84, -0.14), hr=(-34, -4, 6), ch=(2, -4, 26), hd=(56, -10, 40), lh=(0.42, 0.0, 0.26), rh=(-0.40, 0.04, 0.24), lf=(0.10, 0.10, 0.32, -10, 20, 0), rf=(-0.16, 0.08, -0.06, -40, 46, 0))),
        (8, dict(hips=(-0.01, 0.74, -0.20), hr=(-22, -18, 4), ch=(-16, 0, 6), hd=(-8, 4, 6), lh=(0.54, 0.10, 0.12), rh=(-0.52, 0.14, 0.12), le=(0.6, -0.5, -0.5), re=(-0.6, -0.5, -0.5),
                 lf=(0.24, 0.30, 0.42, -4, 20, 0), rf=(-0.24, 0.24, 0.14, -24, 40, 0), lk=(0.25, 1, 0.5, 1), rk=(-0.25, 1, 0.6, 1))),
        (14, dict(hips=(-0.01, 0.46, -0.18), hr=(-14, -48, 4), ch=(-14, -34, 6), hd=(-10, -14, 4), lh=(0.54, 0.12, 0.14), rh=(-0.50, 0.14, 0.18), lf=(0.20, 0.52, 0.46, 4, -10, 0), rf=(-0.16, 0.50, 0.50, -18, 4, 0))),
        (21, dict(ROLLING))], STAND, lag=dict(ch=0, hd=0))
    return tumbled(rig, c, yaw=[(0, 0), (2, 0), (6, 110), (11, 262), (15, 340), (18, 360), (21, 360)])


# Frame of `fall_out` he has reached when the world moves on after a knock-out.
STRUCK = 12


@clip(free="", loose=0.0)
def fall_out(rig, src, act=keyed):
    """The last blow. Until STRUCK the world stands still: he is lifted slowly off his heels, mouth to the sky, the fists
    open. Then he flies, stretched out, half on his side, and drops into the shoulders. 24 ticks of flight."""
    c = act(rig, [
        (0, dict(hips=(-0.02, 0.83, -0.10), hr=(-38, 2, 0), ch=(-22, 2, 6), hd=(16, -26, 14), lh=(0.24, -0.14, 0.30), rh=(-0.26, -0.14, 0.26), le=(0.8, -0.6, -0.2), re=(-0.8, -0.6, -0.2), lg=(0.5, 0), rg=(0.5, 0))),
        (4, dict(hips=(-0.01, 0.85, -0.18), hr=(-30, -10, 2), ch=(-6, -24, 12), hd=(30, -54, 22), lh=(0.40, -0.12, 0.20), rh=(-0.40, -0.08, 0.20), lg=(0.25, 0), rg=(0.25, 0),
                 lf=(0.09, 0.0, 0.30, -14, -14, 0), rf=(-0.13, 0.0, -0.22, -48, 30, 0))),
        (STRUCK, dict(hips=(-0.01, 0.88, -0.27), hr=(-24, -22, 4), ch=(2, -42, 14), hd=(30, -78, 22), lh=(0.50, 0.04, 0.20), rh=(-0.48, 0.12, 0.22), lg=(0.1, 0), rg=(0.1, 0), le=(0.6, -0.5, -0.5), re=(-0.6, -0.5, -0.5),
                      lf=(0.10, 0.07, 0.34, -8, -20, 0), rf=(-0.13, 0.02, -0.12, -42, 50, 0))),
        (STRUCK + 7, dict(hips=(-0.01, 0.80, -0.26), hr=(-14, -54, 4), ch=(-2, -78, 10), hd=(10, -106, 12), lh=(0.50, 0.26, 0.16), rh=(-0.46, 0.34, 0.16), lf=(0.14, 0.52, 0.52, 0, -4, 0), rf=(-0.13, 0.36, 0.36, -26, 40, 0),
                          lk=(0.25, 1, 0.3, 1), rk=(-0.15, 1, 0.3, 1))),
        (STRUCK + 14, dict(hips=(-0.01, 0.52, -0.20), hr=(-12, -78, 3), ch=(-8, -92, 6), hd=(-4, -100, 6), lh=(0.52, 0.22, 0.18), rh=(-0.48, 0.28, 0.20), lf=(0.18, 0.66, 0.60, 6, -20, 0), rf=(-0.12, 0.50, 0.66, -18, 20, 0))),
        (STRUCK + 20, dict(hips=(-0.01, 0.24, -0.17), hr=(-12, -70, 2), ch=(-14, -66, 5), hd=(-12, -44, 4), lh=(0.52, 0.10, 0.22), rh=(-0.46, 0.12, 0.26), lf=(0.18, 0.60, 0.50, 8, -40, 0), rf=(-0.12, 0.62, 0.66, -16, -14, 0))),
        (STRUCK + 24, dict(ROLLING))], STAND, lag=dict(ch=0, hd=0))
    return tumbled(rig, c, yaw=[(0, 0), (STRUCK, 0), (STRUCK + 7, 34), (STRUCK + 14, 40), (STRUCK + 21, 6), (STRUCK + 24, 0)])


@clip(free="", loose=0.0)
def fall_again(rig, src, act=keyed):
    """Struck once more in the air: he shuts like a knife around the blow and opens again on the way down."""
    return act(rig, [
        (0, dict(ROLLING, hips=(-0.01, 0.62, -0.26), hr=(-14, -30, 3), ch=(-12, 26, 6), hd=(-10, 50, 6), lh=(0.26, 0.10, 0.50), rh=(-0.26, 0.10, 0.50), lf=(0.14, 0.80, 0.44, 4, -6, 0), rf=(-0.12, 0.72, 0.50, -18, 4, 0))),
        (3, dict(hips=(-0.01, 0.60, -0.32), hr=(-14, -26, 3), ch=(-12, 34, 6), hd=(-10, 62, 6), lf=(0.14, 0.86, 0.38, 4, -10, 0), rf=(-0.12, 0.80, 0.44, -18, 0, 0))),
        (11, dict(hips=(-0.01, 0.46, -0.20), hr=(-13, -58, 3), ch=(-13, -50, 6), hd=(-12, -44, 5), lh=(0.52, 0.16, 0.20), rh=(-0.48, 0.20, 0.22), lf=(0.18, 0.58, 0.58, 6, -20, 0), rf=(-0.12, 0.50, 0.62, -16, 14, 0))),
        (21, dict(ROLLING))], ROLLING, lag=dict(ch=0, hd=0))


# --- With the stick -----------------------------------------------------------------------------

@clip(free="")
def dash_forward_gandhi(rig, src):
    return dash_forward(rig, src, lathi_act(
        (0, pole((-0.12, -0.26, 0.16), (0.12, 0.66, 0.74))), (6, pole((-0.16, -0.24, 0.12), (0.12, 0.28, 0.95))), (13, pole(("w", -0.20, 0.96, 0.12), (0.12, 0.74, 0.66)))))


@clip(free="")
def dash_back_gandhi(rig, src):
    return dash_back(rig, src, lathi_act(
        (2, pole(("w", -0.19, 0.98, 0.10), (0.10, 0.74, 0.66))), (6, pole(("w", -0.17, 1.04, 0.14), (0.08, 0.88, 0.46))), (13, pole(("w", -0.20, 0.96, 0.08), (0.12, 0.76, 0.64)))))


@clip(times=(8, 11, 27), free="")
def dash_punch_gandhi(rig, src):
    """The lance: the stick lies level at the hip and the run carries it in."""
    return keyed(rig, [
        (0, dict(hips=(-0.01, 0.79, 0.04), hr=(-54, 12, 0), ch=(-52, 24, 2), lf=(0.09, 0.10, 0.42, -12, -12, 0), rf=(-0.12, 0.06, -0.38, -46, 58, 0), **pole((-0.16, -0.24, 0.12), (0.12, 0.34, 0.93)))),
        (4, dict(hips=(-0.02, 0.82, 0.0), hr=(-62, 6, 2), ch=(-66, 14, 4), lf=(0.09, 0.15, 0.54, -8, -20, 0), rf=(-0.12, 0, -0.34, -44, 46, 0), **pole(("w", -0.27, 1.04, -0.12), (0.15, 0.24, 0.96), gap=0.38))),
        (6, pole(("w", -0.22, 1.04, 0.10), (0.14, 0.18, 0.97), gap=0.36)),
        (8, dict(hips=(0.01, 0.72, 0.17), hr=(-30, 16, 0), ch=(-12, 26, 0), hd=(0, 6, 2), lf=(0.10, 0, 0.58, -4, 0, 0), rf=(-0.12, 0, -0.44, -30, 64, 0),
                 **pole(("w", -0.13, 1.02, 0.42), (0.10, 0.16, 0.98), gap=0.33, hold=0.74))),
        (11, dict(hips=(0.01, 0.712, 0.185), ch=(-9, 28, 0), **pole(("w", -0.125, 1.01, 0.44), (0.10, 0.15, 0.98), gap=0.33, hold=0.74))),
        (17, dict(hips=(0.0, 0.775, 0.09), hr=(-38, 9, 0), ch=(-28, 18, 0), rf=(-0.12, 0.04, -0.36, -44, 42, 0), lf=(0.10, 0, 0.56, -8, 0, 0), **pole(("w", -0.19, 1.0, 0.18), (0.12, 0.40, 0.91), gap=0.38, hold=0.66))),
        (22, dict(lf=(0.09, 0.03, 0.36, -13, 0, 0), rf=(-0.12, 0, -0.19, -52, 20, 0), **pole(("w", -0.20, 1.02, 0.10), (0.12, 0.70, 0.70)))),
        (27, ELDER)], ELDER, lag=dict(ch=0, hd=0))


@clip(times=(12, 17, 39), free="")
def flying_kick_gandhi(rig, src):
    return flying_kick(rig, src, lathi_act(
        (0, pole((-0.16, -0.24, 0.12), (0.12, 0.36, 0.92))), (4, pole((-0.16, -0.22, 0.14), (0.10, 0.60, 0.80), gap=0.40)), (9, pole((-0.14, -0.20, 0.17), (0.02, 0.92, 0.38), gap=0.38)),
        (12, pole((-0.14, -0.18, 0.17), (-0.06, 0.99, 0.08), gap=0.38)), (17, pole((-0.14, -0.18, 0.17), (-0.06, 0.99, 0.06), gap=0.38)), (22, pole((-0.14, -0.22, 0.17), (0.08, 0.80, 0.60), gap=0.40)),
        (28, pole(("w", -0.23, 0.76, 0.16), (0.12, 0.66, 0.74)))))


@clip(times=(9, 12, 34), free="")
def uppercut_gandhi(rig, src):
    """The lower end of the stick swings up from the floor like a bat, and he goes up onto his toes with it."""
    return keyed(rig, [
        (0, {}),
        (3, dict(hips=(-0.03, 0.74, -0.04), hr=(-54, 12, 3), ch=(-58, 22, 6), hd=(-6, 0, 2), **pole(("w", -0.26, 0.86, -0.02), (0.14, 0.05, 0.99), gap=0.38))),
        (5, dict(hips=(-0.02, 0.66, 0.0), hr=(-54, 17, 4), ch=(-60, 32, 8), hd=(-6, -6, 2), rf=(-0.12, 0, -0.19, -54, 26, 0), lf=(0.09, 0, 0.27, -12, 0, 0), **pole(("w", -0.24, 0.74, 0.06), (0.14, -0.30, 0.94), gap=0.36))),
        (7, dict(hips=(0.0, 0.78, 0.07), hr=(-34, 7, 0), ch=(-32, 12, 2), **pole(("w", -0.18, 0.96, 0.26), (0.12, 0.10, 0.98), gap=0.34, hold=0.64))),
        (9, dict(hips=(0.01, 0.92, 0.10), hr=(-18, -6, -2), ch=(-4, -10, -4), hd=(0, -14, 0), rf=(-0.11, 0, -0.17, -24, 58, 0), lf=(0.09, 0, 0.27, -8, 30, 0), re=(-0.9, -0.5, 0.2), le=(0.9, -0.5, 0.3),
                 **pole(("w", -0.13, 1.30, 0.38), (0.10, 0.72, 0.69), gap=0.34, hold=0.66))),
        (12, dict(hips=(0.01, 0.935, 0.10), hr=(-14, -9, -2), ch=(4, -16, -5), hd=(0, -20, 0), rf=(-0.10, 0.015, -0.16, -18, 64, 0), lf=(0.09, 0, 0.27, -6, 36, 0), **pole(("w", -0.12, 1.40, 0.34), (0.09, 0.86, 0.50), gap=0.34, hold=0.66))),
        (16, dict(hips=(0.01, 0.90, 0.08), ch=(0, -6, -3), hd=(-2, -6, 0), rf=(-0.11, 0, -0.17, -24, 44, 0), lf=(0.09, 0, 0.27, -8, 12, 0), **pole(("w", -0.13, 1.34, 0.34), (0.10, 0.88, 0.46), gap=0.35))),
        (23, dict(hips=(-0.01, 0.79, 0.02), hr=(-36, 9, 0), ch=(-26, 18, 0), hd=(-5, 5, 0), rf=(-0.12, 0, -0.19, -46, 22, 0), lf=ELDER["lf"], re=ELDER["re"], le=ELDER["le"], **pole(("w", -0.19, 0.98, 0.16), (0.12, 0.64, 0.76)))),
        (34, ELDER)], ELDER, lag=dict(ch=0, hd=0))


@clip(free="")
def chase_start_gandhi(rig, src):
    return chase_start(rig, src, lathi_act(
        (0, pole(("w", -0.13, 1.28, 0.34), (0.10, 0.86, 0.50), gap=0.36)), (4, pole(("w", -0.22, 0.98, 0.16), (0.12, 0.72, 0.68))), (8, pole(("w", -0.22, 1.30, 0.16), (0.10, 0.92, 0.38))), base=ELDER))


@clip(free="")
def chase_gandhi(rig, src):
    return chase(rig, src, lathi_act(
        (0, pole(("w", -0.22, 1.30, 0.16), (0.10, 0.92, 0.38))), (9, pole(("w", -0.24, 1.24, 0.08), (0.10, 0.90, 0.42))), (18, pole(("w", -0.24, 1.14, 0.06), (0.14, 0.72, 0.68))),
        (28, pole(("w", -0.24, 1.14, 0.04), (0.16, 0.66, 0.73))), (40, pole(("w", -0.22, 1.10, 0.08), (0.12, 0.76, 0.64))), base=AIR))


@clip(times=(12, 15, 36), free="")
def spin_kick_gandhi(rig, src):
    """The stick goes round with him, upright at the chest; its directions are keyed for a chest that has turned that far."""
    def along(yaw, tilt):
        return tuple(m.apply(euler(yaw), np.array([0.10, np.cos(np.radians(tilt)), np.sin(np.radians(tilt))])))
    return spin_kick(rig, src, lathi_act(
        (2, pole((-0.13, -0.24, 0.17), along(10, 40))), (4, pole((-0.13, -0.24, 0.17), along(84, 24))), (6, pole((-0.13, -0.24, 0.17), along(160, 18))), (9, pole((-0.13, -0.22, 0.17), along(248, 12))),
        (12, pole((-0.13, -0.20, 0.17), along(320, 4), gap=0.38)), (15, pole((-0.13, -0.20, 0.17), along(330, 4), gap=0.38)), (24, pole(("w", -0.21, 0.94, 0.14), (0.12, 0.70, 0.70)))))


def _loose(*poles):
    """The stick in the right hand only; the left one flies as the common clip has it, in the space of the chest."""
    return [(f, pole(place, way, 0.0, hold=0.72, **more)) for f, place, way, more in poles]


@clip(free="", loose=0.0)
def launch_gandhi(rig, src):
    wide = dict(le=(0.6, -0.4, -0.6), lg=(0.2, 0))
    return launch(rig, src, lathi_act(*_loose(
        (0, (-0.24, -0.26, 0.18), (0.08, 0.86, 0.50), dict(lh=(0.24, -0.20, 0.30))), (3, (-0.32, -0.28, 0.16), (-0.04, 0.96, 0.26), dict(lh=(0.36, -0.30, 0.16))),
        (10, (-0.42, -0.10, 0.20), (-0.06, 0.62, 0.78), dict(lh=(0.50, 0.12, 0.10), **wide)), (20, (-0.42, -0.06, 0.20), (-0.04, 0.34, 0.94), dict(lh=(0.52, 0.22, 0.10), **wide)),
        (31, (-0.40, -0.02, 0.26), (0.0, 0.44, 0.90), dict(lh=(0.50, 0.02, 0.24), **wide))), (39, {k: v for k, v in ROLLING_STICK.items() if k != "rp"}), base=ELDER))


@clip(free="", loose=0.0)
def fall_spin_gandhi(rig, src):
    wide = dict(le=(0.6, -0.5, -0.5), lg=(0.2, 0))
    return fall_spin(rig, src, lathi_act(*_loose(
        (0, (-0.24, -0.22, 0.20), (0.10, 0.74, 0.66), dict(lh=(0.26, -0.10, 0.34), le=(0.8, -0.6, 0))), (3, (-0.32, -0.14, 0.22), (0.0, 0.80, 0.60), dict(lh=(0.42, 0.0, 0.26))),
        (8, (-0.40, -0.08, 0.20), (-0.04, 0.72, 0.68), dict(lh=(0.54, 0.10, 0.12), **wide)), (14, (-0.40, -0.02, 0.24), (0.0, 0.55, 0.83), dict(lh=(0.54, 0.12, 0.14), **wide))),
        (21, {k: v for k, v in ROLLING_STICK.items() if k != "rp"}), base=ELDER))


@clip(free="", loose=0.0)
def fall_fold_gandhi(rig, src):
    wide = dict(le=(0.6, -0.5, -0.5), lg=(0.2, 0))
    return fall_fold(rig, src, lathi_act(*_loose(
        (0, (-0.20, -0.20, 0.24), (0.10, 0.60, 0.80), dict(lh=(0.24, -0.06, 0.44), le=(0.8, -0.6, 0))), (3, (-0.24, -0.16, 0.26), (0.06, 0.40, 0.92), dict(lh=(0.24, 0.06, 0.52))),
        (8, (-0.26, -0.14, 0.26), (0.0, 0.45, 0.89), dict(lh=(0.26, 0.10, 0.52))), (14, (-0.40, -0.02, 0.24), (0.0, 0.50, 0.86), dict(lh=(0.48, 0.10, 0.28), **wide))),
        (21, {k: v for k, v in ROLLING_STICK.items() if k != "rp"}), base=ELDER))


@clip(free="", loose=0.0)
def fall_out_gandhi(rig, src):
    wide = dict(le=(0.6, -0.5, -0.5), lg=(0.15, 0))
    return fall_out(rig, src, lathi_act(*_loose(
        (0, (-0.22, -0.24, 0.18), (0.10, 0.80, 0.58), dict(lh=(0.24, -0.14, 0.30), le=(0.8, -0.6, -0.2))), (4, (-0.32, -0.20, 0.20), (0.0, 0.94, 0.34), dict(lh=(0.40, -0.12, 0.20))),
        (STRUCK, (-0.40, -0.06, 0.22), (-0.04, 0.96, 0.26), dict(lh=(0.50, 0.04, 0.20), **wide)), (STRUCK + 7, (-0.42, 0.02, 0.20), (-0.06, 0.60, 0.80), dict(lh=(0.50, 0.26, 0.16), **wide)),
        (STRUCK + 14, (-0.42, 0.0, 0.22), (-0.04, 0.34, 0.94), dict(lh=(0.52, 0.22, 0.18), **wide)), (STRUCK + 20, (-0.42, 0.0, 0.26), (0.0, 0.42, 0.90), dict(lh=(0.52, 0.10, 0.22), **wide))),
        (STRUCK + 24, {k: v for k, v in ROLLING_STICK.items() if k != "rp"}), base=ELDER))


@clip(free="", loose=0.0)
def fall_again_gandhi(rig, src):
    wide = dict(le=(0.6, -0.5, -0.5), lg=(0.2, 0))
    return fall_again(rig, src, lathi_act(*_loose(
        (0, (-0.24, -0.16, 0.24), (0.04, 0.50, 0.86), dict(lh=(0.26, 0.10, 0.50), le=(0.8, -0.6, 0))), (3, (-0.24, -0.16, 0.24), (0.04, 0.50, 0.86), dict(lh=(0.26, 0.10, 0.50))),
        (11, (-0.40, -0.02, 0.24), (0.0, 0.46, 0.89), dict(lh=(0.52, 0.16, 0.20), **wide))), (21, {k: v for k, v in ROLLING_STICK.items() if k != "rp"}), base=ROLLING_STICK))
