"""How Mamata Ji stands and walks. Her special moves are in tools/blender/moves2. The sari allows only short steps, so
her feet stand closer than those of the others and she makes more of them. See clips.py and rig.keyed for the words."""
from clips import STAND, clip, march, over
from rig import keyed

DIDI = over(STAND, hips=(-0.015, 0.878, -0.015), hr=(-34, 4, 0), ch=(-26, 8, 1), hd=(-6, 0, 0), lh=("w", 0.12, 1.27, 0.37), rh=("w", -0.13, 1.22, 0.25), lg=(0.9, 0), rg=(0.9, 0),
            lf=(0.085, 0, 0.21, -12, 2, 0), rf=(-0.11, 0, -0.17, -46, 14, 0))


@clip(loop=True, loose=0.7)
def idle_mamata(rig, src):
    """Never quiet: she steps from foot to foot, chin forward, and in between the finger tells him what will happen."""
    keys = [(0, {})]
    for k in range(4):
        f, side = 24 * k, 1 if k % 2 == 0 else -1
        keys += [(f + 7, dict(hips=(-0.015 + 0.024 * side, 0.850, -0.015 + 0.018 * side), hr=(-34 + 3 * side, 6, 2.5 * side), ch=(-26 + 4 * side, 12, 1 - 2 * side), hd=(-6, 2, side))),
                 (f + 17, dict(hips=(-0.015 + 0.008 * side, 0.886, -0.012), hr=(-34, 3, 0), ch=(-26, 6, 1), hd=(-6, -2, 0)))]
    keys += [(9, dict(lh=("w", 0.125, 1.235, 0.39), rh=("w", -0.125, 1.19, 0.25))), (20, dict(lh=("w", 0.115, 1.29, 0.365), rh=("w", -0.135, 1.24, 0.24))),
             (34, dict(lh=("w", 0.13, 1.24, 0.36))), (44, dict(rh=("w", -0.13, 1.21, 0.26), rg=(0.9, 0), lh=("w", 0.115, 1.28, 0.38)))]
    # The finger: up, three wags, back into the fist.
    keys += [(52, dict(rh=("w", -0.17, 1.42, 0.30), rg=(1, 1), rp=("w", 0.2, 0, 1))), (57, dict(rh=("w", -0.09, 1.44, 0.31))), (62, dict(rh=("w", -0.19, 1.43, 0.30))),
             (67, dict(rh=("w", -0.09, 1.44, 0.31))), (72, dict(rh=("w", -0.17, 1.41, 0.31), rg=(1, 1), rp=("w", 0.2, 0, 1))), (84, dict(rh=("w", -0.13, 1.24, 0.26), rg=(0.9, 0), rp=STAND["rp"]))]
    whole = {}
    for f, key in keys + [(96, {})]:
        whole.setdefault(f, {}).update(key)
    return keyed(rig, sorted(whole.items()), DIDI, loop=True)


def _march(rig, n, contact, starts, speed, lean, swing):
    base = over(DIDI, hips=(-0.015, 0.87, 0.0), hr=(-24, 4, 0), ch=(-18, 8, 0), lf=(0.075, 0, 0.0, -6, 0, 0), rf=(-0.08, 0, 0.0, -20, 0, 0))
    keys = march(rig, n, contact, starts, 0.01, speed, lean, base, low=0.842, high=0.874, height=0.055, roll=4, turn=8)
    for f, side in ((starts[0] + 2, 1), (starts[1] + 2, -1)):
        keys[f % n].update(lh=(0.17, -0.10 - 0.03 * side, 0.24 - swing * side), rh=(-0.17, -0.10 + 0.03 * side, 0.22 + swing * side))
    return keyed(rig, sorted(keys.items()), base, loop=True)


@clip(loop=True, free="")
def walk_forward_mamata(rig, src):
    """She does not walk, she marches: small steps, many of them, the arms pump."""
    return _march(rig, 16, 9, (0, 8), 0.052, 7, 0.10)


@clip(loop=True, free="")
def walk_back_mamata(rig, src):
    return _march(rig, 18, 10, (4, 13), -0.041, 1, 0.04)
