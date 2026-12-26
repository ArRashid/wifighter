"""The clips of Kejriwal Ji: a small careful man who cannot be moved. Broom and placard are held like the stick of
gandhi.py. See clips.py for the common moves and rig.keyed for the words."""
import numpy as np
import clips as common
from clips import LYING, STAND, UPRIGHT, clip, march, over
from gandhi import pole
from rig import keyed, smooth_step

SWEEP = 0.014
MODEST = over(STAND, hips=(-0.02, 0.858, -0.04), hr=(-38, 3, 0), ch=(-28, 10, 1), hd=(-6, 0, 0), lh=("w", 0.11, 1.22, 0.38), rh=("w", -0.13, 1.17, 0.24), lg=(0.75, 0), rg=(0.8, 0),
              lf=(0.09, 0, 0.27, -14, 0, 0), rf=(-0.13, 0, -0.22, -56, 10, 0))
TOOL = over(STAND, rp="easy", le=(0.8, -0.7, 0), re=(-0.9, -0.5, -0.3))
AT_REST = {k: STAND[k] for k in STAND if k != "rp"}


@clip(loop=True, loose=0.6)
def idle_kejriwal(rig, src):
    """Chin forward over the muffler, hands ready but never quite fists; now and then he clears his throat."""
    return keyed(rig, [
        (0, {}),
        (16, dict(hips=(-0.008, 0.842, -0.03), hr=(-36, 4, 1), ch=(-26, 13, 2), hd=(-6, 2, 0))),
        (20, dict(lh=("w", 0.12, 1.18, 0.40), rh=("w", -0.12, 1.13, 0.25))),
        (36, dict(hips=(-0.015, 0.866, -0.035), hr=(-38, 2, 0), ch=(-29, 7, 0), hd=(-6, -3, 1))),
        (41, dict(lh=("w", 0.105, 1.25, 0.37), rh=("w", -0.135, 1.20, 0.235))),
        (54, dict(hips=(-0.034, 0.846, -0.05), hr=(-40, 4, -1), ch=(-31, 12, 0), hd=(-7, 4, -2))),
        (62, dict(rh=("w", -0.10, 1.24, 0.28), hd=(-9, 9, -2), ch=(-31, 15, 0))),
        (66, dict(rh=("w", -0.10, 1.22, 0.29), hd=(-8, 3, -1), ch=(-30, 11, 0))),
        (70, dict(rh=("w", -0.10, 1.24, 0.28), hd=(-9, 9, -2), ch=(-31, 15, 0))),
        (82, dict(hips=(-0.024, 0.864, -0.042), ch=(-29, 8, 1), hd=(-6, -2, 0), rh=("w", -0.13, 1.18, 0.24))),
        (96, {})], MODEST, loop=True)


@clip(times=(20, 23, 45), free="")
def cough(rig, src):
    """It tickles, he fills his chest, holds it - and the cough throws the whole man forward. One small one follows."""
    return keyed(rig, [
        (0, {}),
        (4, dict(hd=(-6, 14, 0), ch=(-30, 14, 1), rh=("w", -0.07, 1.30, 0.24))),
        (8, dict(hips=(-0.025, 0.85, -0.06), hr=(-40, -2, 0), ch=(-30, -6, 0), hd=(-6, -12, 0), rh=("w", -0.10, 1.24, 0.20), rg=(0.3, 0), rp=("w", 0.4, 0, -1), lh=("w", 0.22, 1.20, 0.26), le=(0.9, -0.5, -0.3), lg=(0.3, 0))),
        (15, dict(hips=(-0.03, 0.865, -0.12), hr=(-42, -7, 0), ch=(-34, -17, 0), hd=(-6, -26, 0), rh=("w", -0.12, 1.28, 0.14), lh=("w", 0.30, 1.26, 0.14), lc=(8, -6), rc=(8, -6))),
        (17, dict(lf=(0.09, 0.05, 0.36, -14, -8, 0))),
        (20, dict(hips=(0.0, 0.765, 0.04), hr=(-28, 22, 0), ch=(-14, 48, 0), hd=(-2, 16, 0), rh=("w", -0.22, 1.10, 0.42), re=(-1, -0.2, 0), rp=("w", 0.5, 0.2, 1), rg=(0.05, 0), lh=("w", 0.24, 1.08, 0.46), le=(1, -0.2, 0),
                  lp=("w", -0.5, 0.2, 1), lg=(0.05, 0), lc=(0, 8), rc=(0, 8), lf=(0.09, 0, 0.44, -12, 0, 0), rf=(-0.13, 0, -0.25, -46, 44, 0))),
        (23, dict(hips=(0.0, 0.76, 0.045), ch=(-14, 52, 0), hd=(-2, 24, 0), rh=("w", -0.23, 1.06, 0.42), lh=("w", 0.25, 1.04, 0.46))),
        (27, dict(hips=(-0.01, 0.785, 0.0), hr=(-32, 12, 0), ch=(-20, 28, 0), hd=(-4, 2, 0), rh=("w", -0.12, 1.20, 0.34), rg=(0.8, 0))),
        (31, dict(hips=(-0.01, 0.775, 0.01), ch=(-20, 38, 0), hd=(-4, 22, 0), rh=("w", -0.05, 1.28, 0.42), rp=("w", 0.6, 0, -1), re=(-0.9, -0.7, 0), lh=("w", 0.20, 1.06, 0.34), lg=(0.6, 0), lf=(0.09, 0, 0.44, -14, 0, 0))),
        (38, dict(hips=(-0.02, 0.81, -0.02), hr=(-40, 5, 0), ch=(-29, 14, 1), hd=(-6, 4, 0), lf=(0.09, 0.03, 0.36, -16, 0, 0), rh=("w", -0.11, 1.26, 0.28), lh=("w", 0.12, 1.24, 0.37), le=(0.6, -1, 0), re=(-0.75, -1, -0.3), rp=(1, -0.15, -0.3),
                  rf=(-0.13, 0, -0.25, -58, 26, 0))),
        (45, STAND)], STAND, lag=dict(ch=0.5, hd=1))


@clip(times=(18, 22, 50), free="")
def jhaadu(rig, src):
    """Takes the broom in both fists, swings it back over the right hip and sweeps the whole floor in front of him."""
    keys = {}
    # The rules push him forward until 22: what stands on the floor goes back, two short steps carry him.
    for f in range(0, 24):
        s = min(f, 22)
        lf = (0.09, 0, 0.31 - SWEEP * s, -18, 0, 0) if s <= 4 else (0.11, 0.06 * np.sin(np.pi * (s - 4) / 8), 0.254 + (0.48 - 0.254) * (1 - np.cos(np.pi * (s - 4) / 8)) / 2, -12, 0, 0) if s < 12 \
            else (0.11, 0, 0.48 - SWEEP * (s - 12), -10, 0, 0)
        rf = (-0.13, 0, -0.25 - SWEEP * min(s, 12), -62, 16 + 1.6 * s, 0) if s <= 12 else (-0.15, 0.04 * np.sin(np.pi * (s - 12) / 6), -0.418 + (0.418 - 0.20) * (1 - np.cos(np.pi * (s - 12) / 6)) / 2, -48, 38, 0) if s < 18 \
            else (-0.15, 0, -0.20 - SWEEP * (s - 18), -44, 42, 0)
        keys[f] = dict(lf=lf, rf=rf)
    for f in range(24, 51):
        a, b = min(1.0, (f - 23) / 12), min(1.0, (f - 23) / 27)
        keys[f] = dict(lf=(0.11, 0, 0.34, -10 - 8 * a, 0, 0), rf=(-0.15, 0, -0.256, -44 - 18 * b, 42 - 24 * b, 0))
    for f, more in (
            (0, dict(lt=(0.19, 0), gp=(0.18, 0), rs=(-0.1, 0.9, 0.4, 0))),
            (4, dict(hips=(-0.02, 0.80, -0.05), hr=(-46, 8, 2), ch=(-46, 16, 4), hd=(-6, 6, 0), **pole(("w", -0.20, 1.12, 0.20), (-0.25, 0.75, 0.30), 0.6, gap=0.19, hold=0.18))),
            (9, dict(hips=(-0.04, 0.74, -0.07), hr=(-66, 12, 4), ch=(-88, 20, 8), hd=(-10, 8, 0), **pole(("w", -0.40, 1.04, -0.02), (-0.72, 0.30, -0.62), 1.0, gap=0.19, hold=0.18))),
            (14, dict(hips=(-0.02, 0.60, 0.0), hr=(-52, 20, 4), ch=(-64, 36, 8), hd=(-8, 8, 0), **pole(("w", -0.33, 0.63, 0.22), (-0.86, -0.42, 0.42), 1.0, gap=0.19, hold=0.18))),
            (18, dict(hips=(0.01, 0.53, 0.06), hr=(-26, 26, 2), ch=(-22, 48, 2), hd=(-4, 10, 0), **pole(("w", -0.12, 0.54, 0.58), (-0.06, -0.42, 0.90), 1.0, gap=0.19, hold=0.18))),
            (22, dict(hips=(0.02, 0.525, 0.06), hr=(-10, 26, 0), ch=(8, 48, -2), hd=(2, 10, 0), **pole(("w", 0.10, 0.54, 0.56), (0.52, -0.42, 0.74), 1.0, gap=0.19, hold=0.18))),
            (27, dict(hips=(0.02, 0.56, 0.04), hr=(-8, 22, 0), ch=(18, 42, -4), hd=(0, 8, 0), **pole(("w", 0.20, 0.64, 0.44), (0.86, -0.20, 0.46), 1.0, gap=0.19, hold=0.18))),
            (36, dict(hips=(0.0, 0.72, 0.0), hr=(-28, 12, 0), ch=(-14, 22, 0), hd=(-6, 4, 0), **pole(("w", -0.02, 0.96, 0.36), (0.45, 0.72, 0.45), 0.8, gap=0.19, hold=0.18))),
            (43, dict(lt=(0.19, 0), rs=(0.2, 0.9, 0.4, 0.4), rh=("w", -0.10, 1.18, 0.28), lh=("w", 0.12, 1.24, 0.38))),
            (50, dict({k: v for k, v in AT_REST.items() if k not in ("lf", "rf")}, rs=(0.2, 0.9, 0.4, 0)))):
        keys.setdefault(f, {}).update(more)
    return keyed(rig, sorted(keys.items()), TOOL, lag=dict(ch=0.5, hd=0))


@clip(times=(31, 36, 59), free="")
def dharna(rig, src):
    """Down he sits, legs crossed, and will not move: the placard goes up and down like at every gate in Delhi.
    Then the patience is over: up from the floor and the board comes down in front of him."""
    legs = dict(lf=(-0.13, 0.105, 0.25, -70, 24, 66), rf=(0.12, 0.085, 0.17, 70, 24, -66), lk=(1, 0.10, 0.55, 1), rk=(-1, 0.10, 0.55, 1))
    hold = dict(gap=0.17, hold=0.16)
    return keyed(rig, [
        (0, dict(lt=(0.17, 0), gp=(0.16, 0), rs=(-0.1, 0.9, 0.4, 0), lk=(0.3, 0.3, 1, 0), rk=(-0.7, 0.3, 0.8, 0))),
        (4, dict(hips=(-0.01, 0.52, -0.10), hr=(-30, 16, 0), ch=(-22, 26, 0), hd=(-6, 0, 0), lf=(0.02, 0.03, 0.27, -44, 14, 30), rf=(0.0, 0.03, 0.06, 0, 40, -30), lk=(0.8, 0.3, 0.8, 0.8), rk=(-0.9, 0.3, 0.7, 0.8),
                 **pole(("w", -0.14, 0.86, 0.30), (-0.05, 0.98, 0.15), 0.6, **hold))),
        (8, dict(hips=(0, 0.112, -0.12), hr=(-14, -2, 0), ch=(-10, 9, 0), hd=(-6, -2, 0), **legs, **pole(("w", -0.10, 0.45, 0.26), (0.02, 1.0, 0.06), 1.0, **hold))),
        (11, dict(ch=(-10, 0, 0), hd=(-6, -10, 0), **pole(("w", -0.10, 0.66, 0.25), (0.05, 1.0, 0.04), 1.0, **hold))),
        (15, dict(ch=(-12, 8, 0), hd=(-6, 2, 0), **pole(("w", -0.10, 0.48, 0.27), (-0.02, 1.0, 0.10), 1.0, **hold))),
        (18, dict(hips=(0, 0.112, -0.12), ch=(-8, 0, 0), hd=(-6, -10, 0), **pole(("w", -0.10, 0.67, 0.25), (-0.05, 1.0, 0.04), 1.0, **hold))),
        (21, dict(hips=(0, 0.112, -0.10), hr=(-14, 12, 0), ch=(-10, 28, 0), hd=(-6, 4, 0), **legs, **pole(("w", -0.12, 0.52, 0.28), (0.0, 0.98, -0.05), 1.0, **hold))),
        (26, dict(hips=(-0.01, 0.42, -0.02), hr=(-24, 22, 0), ch=(-22, 26, 0), hd=(-6, -8, 0), lf=(0.04, 0.06, 0.30, -30, 10, 20), rf=(-0.06, 0.03, -0.04, -14, 34, -14), lk=(0.6, 0.4, 0.8, 0.6), rk=(-0.7, 0.4, 0.8, 0.6),
                  **pole(("w", -0.16, 1.00, 0.26), (0.0, 0.98, -0.14), 1.0, le=(1, -0.5, 0.2), **hold))),
        (28, dict(hips=(-0.01, 0.76, 0.02), hr=(-28, -2, 0), ch=(-30, -8, 0), hd=(-6, -6, 0), lf=(0.09, 0.05, 0.40, -14, -6, 0), rf=(-0.13, 0, -0.20, -46, 40, 0), lk=(0.3, 0.3, 1, 0), rk=(-0.7, 0.3, 0.8, 0),
                  **pole(("w", -0.12, 1.60, 0.14), (0.0, 0.84, -0.54), 1.0, le=(1, -0.3, 0.3), **hold))),
        (31, dict(hips=(0.01, 0.755, 0.14), hr=(-14, 14, 0), ch=(-4, 28, 0), hd=(-2, 6, 0), lf=(0.09, 0, 0.46, -10, 0, 0), rf=(-0.13, 0, -0.20, -34, 54, 0), **pole(("w", -0.08, 1.20, 0.60), (0.0, 0.10, 0.99), 1.0, **hold))),
        (36, dict(hips=(0.01, 0.735, 0.145), ch=(-4, 36, 0), hd=(-2, 10, 0), **pole(("w", -0.08, 1.05, 0.60), (0.0, -0.18, 0.98), 1.0, **hold))),
        (43, dict(hips=(0.0, 0.77, 0.08), hr=(-26, 10, 0), ch=(-18, 24, 0), hd=(-4, 6, 0), lf=(0.09, 0, 0.46, -14, 0, 0), rf=(-0.13, 0, -0.20, -46, 36, 0), **pole(("w", -0.11, 1.08, 0.42), (0.05, 0.62, 0.78), 0.8, **hold))),
        (49, dict(lf=(0.09, 0.03, 0.38, -16, 0, 0))),
        (52, dict(lt=(0.17, 0), rs=(0.05, 0.9, 0.4, 0.4), rh=("w", -0.12, 1.22, 0.28), lh=("w", 0.11, 1.28, 0.38), rf=(-0.13, 0, -0.20, -56, 28, 0), lf=(0.09, 0, 0.31, -18, 0, 0))),
        (59, dict(AT_REST, rs=(0.05, 0.9, 0.4, 0), rf=(-0.13, 0, -0.20, -62, 18, 0), lk=(0.3, 0.3, 1, 0), rk=(-0.7, 0.3, 0.8, 0)))], TOOL, lag=dict(ch=0.3, hd=0))


# His narrow chest is higher under the hand than that of the others.
BELLY = 0.045


@clip(loop=True, free="")
def walk_forward_kejriwal(rig, src):
    """Short quick steps close to the floor, shoulders up in the muffler, both hands ready to explain something."""
    n = 20
    base = over(MODEST, hips=(-0.02, 0.84, -0.01), hr=(-30, 6, 0), ch=(-22, 15, 0), hd=(-6, -1, 0), lc=(8, 0), rc=(8, 0), lf=(0.075, 0, 0.0, -10, 0, 0), rf=(-0.085, 0, 0.0, -26, 0, 0))
    keys = march(rig, n, 11, (0, 10), 0.02, 0.048, 7, base, low=0.808, high=0.846, height=0.045, roll=3, turn=5)
    for f, side in ((3, 1), (13, -1)):
        keys[f].update(lh=("w", 0.12, 1.14, 0.29 - 0.05 * side), rh=("w", -0.13, 1.10, 0.22 + 0.05 * side))
    return keyed(rig, sorted(keys.items()), base, loop=True)


def hand_higher(rig, keys, old=None, **more):
    """rig.keyed for the common moves on the floor, the left hand lying higher."""
    def up(key):
        hand = key.get("lh")
        return over(key, lh=(*hand[:2], hand[2] + BELLY, hand[3])) if hand and hand[:2] == LYING["lh"][:2] else key
    return keyed(rig, [(f, up(key)) for f, key in keys], up(old), **more)


@clip(free="", loose=0.0)
def land_kejriwal(rig, src):
    return common.land(rig, src, hand_higher)


@clip(loop=True, free="", loose=0.0)
def lie_kejriwal(rig, src):
    return common.lie(rig, src, hand_higher)


@clip(free="", loose=0.0)
def get_up_kejriwal(rig, src):
    return common.get_up(rig, src, hand_higher)


# Where the grip of the big switch is while it goes down, seen from him: view/power_switch.gd knows the same way.
PIVOT, ARM = (0.95, -0.80), 0.52


def lever(angle, x=-0.12):
    """Wrist on the grip. 0 degrees: straight up, 90: to him."""
    a = np.radians(angle)
    return ("w", x, PIVOT[0] + ARM * np.cos(a) + 0.02, PIVOT[1] + ARM * np.sin(a) + 0.07)


@clip(times=(62, 65, 104), free="l")
def bijli(rig, src):
    """The big switch stands behind him. He turns round to the camera, takes the grip, pulls - it is stuck - hangs his
    whole weight on it, and when it is down he throws the current at the other. 45 ticks of this the world stands still."""
    turned = dict(hr=(-78, 2, 0), ch=(-104, 0, -4), hd=(-112, -2, 0))
    return keyed(rig, [
        (0, {}),
        (6, dict(hips=(-0.03, 0.85, -0.08), hr=(-60, 3, 0), ch=(-66, 4, 0), hd=(-70, 0, 0), rf=(-0.15, 0.05, -0.34, -80, 10, 0), rh=("w", -0.30, 1.14, 0.02), lh=("w", 0.10, 1.16, 0.30))),
        (12, dict(hips=(-0.03, 0.875, -0.17), **turned, rf=(-0.17, 0, -0.43, -112, 0, 0), lf=(0.09, 0, 0.21, -40, 8, 0), rh=("w", -0.24, 1.36, -0.46), re=(-0.5, -0.9, -0.6), rg=(0.1, 0), rp=("w", 0, 0, -1),
                  lh=("w", -0.10, 1.10, 0.20), le=(0.6, -0.9, -0.2), lg=(0.4, 0))),
        (18, dict(hips=(-0.03, 0.88, -0.20), rh=lever(-8), rg=(0.4, 0), hd=(-116, -8, 0))),
        (21, dict(rg=(0.95, 0), rh=lever(-8), lh=("w", -0.26, 1.02, 0.22), lp=("w", 0.6, 0.6, 0), hd=(-92, 2, 6))),
        # A look to the camera: ready?
        (28, dict(hips=(-0.035, 0.87, -0.19), hr=(-78, 2, 0), ch=(-100, 0, -2), hd=(-84, 0, 8), rh=lever(-8), lh=("w", -0.32, 1.20, 0.24), lg=(1, 0))),
        # Stuck.
        (33, dict(hips=(-0.03, 0.83, -0.16), ch=(-96, 6, 4), hd=(-108, 10, 0), rh=lever(8))),
        (36, dict(hips=(-0.03, 0.86, -0.19), ch=(-102, 1, -2), hd=(-108, 2, 0), rh=lever(-4), lh=("w", -0.22, 1.24, 0.0))),
        (39, dict(hips=(-0.03, 0.82, -0.15), ch=(-94, 8, 5), hd=(-108, 14, 0), rh=lever(12), lh=("w", -0.24, 1.20, -0.02))),
        (42, dict(hips=(-0.03, 0.875, -0.20), hr=(-82, -4, 0), ch=(-104, -6, -6), hd=(-110, -8, 0), rh=lever(2), re=(-0.6, -0.1, -0.9), lh=("w", -0.24, 1.28, -0.02), lf=(0.09, 0, 0.21, -44, 16, 0))),
        # The body goes first, so the arm stays long.
        (46, dict(hips=(0.0, 0.80, 0.04))),
        (50, dict(hips=(0.02, 0.67, 0.16), hr=(-66, 14, 4), ch=(-74, 32, 10), hd=(-84, 20, 0), rh=lever(100), re=(-0.3, 0.7, -0.8), lh=("w", 0.06, 0.88, 0.46), le=(0.8, -0.6, -0.1), rf=(-0.17, 0, -0.43, -96, 12, 0), lf=(0.09, 0, 0.21, -30, 0, 0), rg=(0.95, 0))),
        (53, dict(hips=(0.02, 0.68, 0.15), ch=(-74, 30, 10), rh=lever(100))),
        (55, dict(rh=("w", -0.36, 1.02, -0.32), rg=(0.2, 0), re=(-0.8, 0.1, -0.5), lh=("w", 0.26, 1.18, 0.40), le=(1, -0.5, 0))),
        (58, dict(hips=(-0.03, 0.80, -0.04), hr=(-52, 2, 0), ch=(-60, -6, 0), hd=(-14, -4, 0), rh=("w", -0.46, 1.38, -0.14), re=(-1, -0.3, -0.3), rg=(0.05, 0), rp=("w", 0, 0, 1), lh=("w", 0.24, 1.42, 0.24), le=(1, -0.5, 0),
                  lp=("w", 0, 0, 1), lg=(0.05, 0), rf=(-0.15, 0.03, -0.34, -72, 24, 0), lf=(0.09, 0.05, 0.34, -16, -6, 0))),
        (62, dict(hips=(0.02, 0.735, 0.10), hr=(-14, 18, 0), ch=(-4, 40, 0), hd=(-2, 0, 0), rh=("w", -0.16, 1.0, 0.66), re=(-1, -0.2, 0), rp=("w", 0.1, -0.7, 0.8), lh=("w", 0.16, 1.02, 0.68), le=(1, -0.2, 0), lp=("w", -0.1, -0.7, 0.8),
                  lf=(0.09, 0, 0.44, -10, 0, 0), rf=(-0.13, 0, -0.25, -36, 48, 0))),
        (65, dict(hips=(0.02, 0.728, 0.11), ch=(-4, 43, 0), rh=("w", -0.17, 0.97, 0.665), lh=("w", 0.17, 0.99, 0.685))),
        (82, dict(hips=(0.02, 0.745, 0.09), hr=(-16, 15, 0), ch=(-6, 34, 0), hd=(-4, -6, 3), rh=("w", -0.19, 1.05, 0.65), lh=("w", 0.19, 1.07, 0.67), lf=(0.09, 0, 0.44, -10, 0, 0), rf=(-0.13, 0, -0.25, -38, 46, 0))),
        (93, dict(hips=(0, 0.80, 0.02), hr=(-34, 7, 0), ch=(-24, 16, 1), hd=(-6, 2, 0), rh=("w", -0.14, 1.18, 0.36), lh=("w", 0.12, 1.24, 0.44), re=(-0.75, -1, -0.3), le=(0.6, -1, 0), rg=(0.7, 0), lg=(0.7, 0), rp=(1, -0.15, -0.3), lp=(-1, -0.15, -0.3),
                  lf=(0.09, 0.03, 0.37, -14, 0, 0), rf=(-0.13, 0, -0.25, -54, 28, 0))),
        (104, STAND)], STAND, lag=dict(ch=0.5, hd=0.5))


# --- Before and after the fight ----------------------------------------------------------

PLAIN = over(UPRIGHT, hips=(0, 0.895, -0.05), ch=(-20, 7, 0), hd=(-8, 0, 0), lh=("w", 0.21, 0.90, 0.12), rh=("w", -0.22, 0.90, 0.06), lf=(0.10, 0, 0.13, -4, 0, 0), rf=(-0.11, 0, 0.03, -30, 0, 0))
AT_MOUTH = dict(rh=("w", -0.055, 1.37, 0.25), re=(-0.9, -0.7, 0), rp=("w", 0.5, 0, -1), rd=("w", 0.5, 0.9, 0, 0.5), rg=(0.9, 0))


def coughs(first, count, yaw=-14):
    keys = []
    for k in range(count):
        f = first + 11 * k
        keys += [(f, dict(ch=(-20, 2, 0), hd=(yaw, -8, 0), hips=(0, 0.895, -0.055), **AT_MOUTH)),
                 (f + 4, dict(ch=(-18, 24, 0), hd=(yaw, 22, 0), hips=(0, 0.862, -0.085), rh=("w", -0.045, 1.27, 0.36)))]
    return keys


def to_camera(keys, degrees, begin, end):
    """The same keys, the man turned round to the camera; the feet stay."""
    out = []
    for f, key in keys:
        a = degrees * smooth_step((f - begin) / (end - begin))
        c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
        new = dict(key)
        for k, v in key.items():
            if k in ("hr", "ch", "hd"):
                new[k] = (v[0] + a * (0.6 if k == "hr" else 1), *v[1:])
            elif k in ("lh", "rh", "lp", "rp", "ld", "rd") and v[0] == "w":
                new[k] = ("w", c * v[1] + s * v[3], v[2], c * v[3] - s * v[1], *v[4:])
        out.append((f, new))
    return out


@clip(free="")
def sab_mile(rig, src):
    """The finisher, 260 ticks: throws the muffler round, points at the other, at the camera, at everybody - all in it
    together - coughs, and folds his hands: what can one do?"""
    neck = dict(lh=("w", 0.09, 1.38, 0.16), le=(1, -0.6, 0), lp=("w", -0.2, 0, -1), lg=(0.7, 0), re=(-1, 0.1, 0.2), rg=(0.8, 0))
    return keyed(rig, [
        (0, {}),
        (12, dict(hips=(-0.01, 0.87, -0.04), hr=(-32, 2, 0), ch=(-26, 6, 0), hd=(-8, 8, 0), lh=("w", 0.16, 1.16, 0.28), rh=("w", -0.18, 1.14, 0.22))),
        (11, dict(rf=STAND["rf"])), (17, dict(rf=(-0.12, 0.05, -0.10, -46, 14, 0))),
        (24, dict(PLAIN, lf=(0.09, 0, 0.31, -12, 0, 0), rf=(-0.11, 0, 0.03, -34, 0, 0), rh=("w", -0.10, 1.32, 0.20), **neck)),
        (29, dict(lf=(0.10, 0.03, 0.22, -8, 0, 0))), (34, dict(lf=PLAIN["lf"])),
        # Once round the neck: out in front, over the shoulder, behind.
        (36, dict(rh=("w", -0.40, 1.44, 0.34), hd=(-20, -4, -4), ch=(-26, 2, 0), rp=("w", 0.5, 0, 1))),
        (46, dict(rh=("w", 0.06, 1.52, 0.32), hd=(-6, -10, 4), ch=(-10, 2, 0))),
        (54, dict(rh=("w", 0.24, 1.55, 0.04), hd=(4, 4, 8), ch=(2, 4, 0), hips=(0.01, 0.895, -0.05))),
        (64, dict(rh=("w", 0.05, 1.36, 0.22), hd=(-10, 8, 0), ch=(-18, 6, 0), rp=("w", 0.4, 0, -1))),
        (70, dict(rh=("w", -0.10, 1.30, 0.22), lh=("w", 0.09, 1.30, 0.20), hd=(-10, 12, 0))),
        # You!
        (82, dict(rh=("w", -0.10, 1.40, 0.54), re=(-0.8, -0.8, 0), rg=(1, 1), rp=("w", 0.3, -1, 0), hd=(4, 0, 0), ch=(4, 9, -2), hips=(0, 0.88, 0.0), lh=("w", 0.20, 1.04, 0.20), le=(0.8, -0.6, -0.5), lg=(0.5, 0))),
        (94, dict(rh=("w", -0.10, 1.38, 0.55), hd=(2, 6, 3))),
        # You there!
        (106, dict(rh=("w", -0.64, 1.42, 0.24), re=(-0.4, -1, -0.2), hd=(-72, 0, 4), ch=(-42, 5, 2), hips=(-0.015, 0.895, -0.04), rp=("w", 0, -1, 0.2))),
        (118, dict(rh=("w", -0.65, 1.39, 0.25), hd=(-70, 7, -3))),
        # And all of you up there.
        (132, dict(lh=("w", 0.42, 1.70, 0.30), le=(0.9, -0.6, 0), lg=(1, 1), lp=("w", 0, -0.6, 0.6), hd=(24, -20, 0), ch=(2, -6, -3), rh=("w", -0.28, 1.10, 0.22), rg=(0.6, 0), re=(-0.8, -0.7, -0.3))),
        (143, dict(lh=("w", 0.20, 1.72, 0.44), hd=(-6, -18, 0), ch=(-14, -5, 0))),
        (154, dict(lh=("w", 0.02, 1.62, 0.46), hd=(-34, -8, 0), ch=(-24, 0, 0))),
        (164, dict(lh=("w", 0.19, 1.02, 0.18), lg=(0.4, 0), le=(0.8, -0.5, -0.6), rh=("w", -0.07, 1.32, 0.27), hd=(-16, 4, 0), ch=(-20, 6, 0))),
        *coughs(172, 3),
        (212, dict(ch=(-18, 6, 0), hd=(-10, 0, 0), hips=(0, 0.895, -0.05), rh=("w", -0.12, 1.24, 0.28), rd=("w", 0, 0.9, 0, 0))),
        # Folded hands, a small shake of the head.
        (226, dict(lh=("w", 0.018, 1.20, 0.27), rh=("w", -0.018, 1.20, 0.27), le=(1, -0.55, 0), re=(-1, -0.55, 0), ld=("w", 0, 1, 0.25, 1), rd=("w", 0, 1, 0.25, 1), lp=("w", -1, 0, 0), rp=("w", 1, 0, 0), lg=(0, 0), rg=(0, 0), hd=(-22, 6, 0))),
        (236, dict(hd=(-6, 10, 2))), (246, dict(hd=(-24, 10, -2))), (259, dict(hd=(-14, 12, 0)))], STAND)


@clip(free="")
def win_kejriwal(rig, src):
    """Two thumbs up, and once more with feeling; then the cough gets him."""
    both = dict(le=(0.8, -0.8, 0), re=(-0.8, -0.8, 0), lp=("w", -1, 0, 0.1), rp=("w", 1, 0, 0.1), ld=("w", 0, 0.1, 1, 1), rd=("w", 0, 0.1, 1, 1), lg=(1, 0), rg=(1, 0))
    c = keyed(rig, to_camera([
        (0, {}),
        (10, dict(hips=(-0.01, 0.83, -0.04), hr=(-34, 6, 0), ch=(-28, 18, 0), hd=(-6, 12, 0), lh=("w", 0.18, 1.0, 0.28), rh=("w", -0.20, 0.98, 0.22))),
        (15, dict(rf=(-0.12, 0.05, -0.08, -46, 14, 0))),
        (21, dict(PLAIN, lf=(0.09, 0, 0.31, -12, 0, 0), rf=(-0.11, 0, 0.03, -34, 0, 0), lh=("w", 0.20, 1.34, 0.44), rh=("w", -0.20, 1.34, 0.44), ch=(-14, -2, 0), hd=(-8, -8, 0), **both)),
        (28, dict(lh=("w", 0.20, 1.27, 0.46), rh=("w", -0.20, 1.27, 0.46), hd=(-8, 4, 0), ch=(-14, 5, 0), hips=(0, 0.875, -0.05))),
        (28, dict(lf=(0.09, 0, 0.31, -12, 0, 0))), (34, dict(lf=(0.10, 0.03, 0.22, -8, 0, 0))), (39, dict(lf=PLAIN["lf"])),
        (42, dict(lh=("w", 0.24, 1.42, 0.45), rh=("w", -0.24, 1.42, 0.45), hd=(-26, -8, 4), ch=(-18, -4, 0), hips=(0, 0.90, -0.05))),
        (54, dict(lh=("w", 0.23, 1.34, 0.47), rh=("w", -0.23, 1.34, 0.47), hd=(4, -2, -3), ch=(-10, 3, 0))),
        (68, dict(lh=("w", 0.24, 1.41, 0.45), rh=("w", -0.24, 1.41, 0.45), hd=(-12, -6, 3), ch=(-14, -2, 0))),
        (76, dict(lh=("w", 0.23, 1.36, 0.45), le=(0.8, -0.8, 0), rh=("w", -0.16, 1.33, 0.36), hd=(-12, 2, 0), rd=("w", 0, 0.1, 1, 0.3))),
        *coughs(84, 3),
        (124, dict(ch=(-16, 2, 0), hd=(-12, -4, 0), hips=(0, 0.895, -0.05), lh=("w", 0.23, 1.36, 0.45), **{k: v for k, v in both.items() if k[0] == "r"}, rh=("w", -0.18, 1.26, 0.38))),
        (134, dict(lh=("w", 0.24, 1.42, 0.45), rh=("w", -0.24, 1.42, 0.45), hd=(-14, -6, 3), ch=(-15, -3, 0))),
        (150, dict(lh=("w", 0.235, 1.39, 0.455), rh=("w", -0.235, 1.39, 0.455), hd=(-12, -2, 0)))], -38, 8, 21), STAND)
    # Thumbs out while they are shown.
    t = np.arange(len(c))
    c.thumb_l = np.interp(t, [12, 19, 150], [0, 1, 1])
    c.thumb_r = np.interp(t, [12, 19, 74, 80, 118, 124, 150], [0, 1, 1, 0, 0, 1, 1])
    return c


@clip(free="")
def intro_kejriwal(rig, src):
    """Pulls the muffler tight, pushes the glasses up with one finger, nods, hands up. 90 ticks."""
    return keyed(rig, [
        (0, dict(hd=(-10, 8, 0))),
        (9, dict(lh=("w", 0.09, 1.36, 0.17), rh=("w", -0.09, 1.36, 0.17), le=(1, -0.6, 0), re=(-1, -0.6, 0), lp=("w", -0.2, 0, -1), rp=("w", 0.2, 0, -1), lg=(0.8, 0), rg=(0.8, 0), hd=(-12, -4, 0))),
        (15, dict(lh=("w", 0.20, 1.31, 0.23), rh=("w", -0.20, 1.31, 0.23), hd=(-12, -12, 5), ch=(-22, 1, 0))),
        (20, dict(lh=("w", 0.13, 1.36, 0.19), rh=("w", -0.13, 1.36, 0.19), hd=(-10, -4, -4))),
        (26, dict(lh=("w", 0.21, 1.30, 0.23), rh=("w", -0.21, 1.30, 0.23), hd=(-12, -12, -5), ch=(-22, 0, 0))),
        (33, dict(lh=("w", 0.18, 1.06, 0.22), le=(0.8, -0.5, -0.6), hd=(-14, 6, 0), ch=(-20, 9, 0))),
        (42, dict(rh=("w", -0.10, 1.49, 0.29), re=(-1, -0.5, 0.1), rp=("w", 0.5, 0, -1), rd=("w", 0.4, 0.8, -0.35, 1), rg=(0.9, 1), hd=(-18, 12, 0), lh=("w", 0.20, 0.96, 0.14), lg=(0.4, 0))),
        (48, dict(rh=("w", -0.09, 1.54, 0.26), hd=(-18, -4, 0), ch=(-20, 3, 0))),
        (54, dict(rh=("w", -0.12, 1.48, 0.34), hd=(-14, -2, 0))),
        (66, dict(hips=(-0.01, 0.87, -0.04), hr=(-32, 4, 0), ch=(-26, 8, 0), hd=(-7, 6, 0), rh=("w", -0.16, 1.22, 0.26), rd=("w", 0.4, 0.8, -0.35, 0), re=(-0.75, -1, -0.3), rp=(1, -0.15, -0.3), rg=(1, 0), lh=("w", 0.14, 1.20, 0.34), le=(0.6, -1, 0),
                  lp=(-1, -0.15, -0.3), lg=(1, 0), lf=(0.10, 0, 0.13, -6, 0, 0), rf=(-0.11, 0, 0.03, -34, 8, 0))),
        (71, dict(lf=(0.095, 0.045, 0.24, -12, -4, 0))),
        (76, dict(lf=(0.09, 0, 0.31, -18, 0, 0), hips=(-0.02, 0.835, 0.0), rf=(-0.11, 0, 0.03, -42, 22, 0))),
        (80, dict(rf=(-0.125, 0.045, -0.13, -54, 28, 0))),
        (84, dict(rf=(-0.13, 0, -0.25, -62, 16, 0), hips=(-0.02, 0.83, -0.04))),
        (92, STAND)], PLAIN)
