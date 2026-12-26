"""Bakes all fight moves: one command, no manual steps.

Usage: blender -b --python tools/blender/moves/bake.py [-- clip ...]
Writes assets/characters/fight_moves.glb and fight_moves.json (times of the blows, and how long things are held), then prints the checks of check.py.
With clip names only those are baked, into art_source/work/motion5/some.glb, to look at them.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common
import check
import clips
import gandhi  # noqa: F401, adds its clips to clips.CLIPS
import rahul  # noqa: F401
import kejriwal  # noqa: F401
import running  # noqa: F401
import mamata  # noqa: F401
import motion as m
from rig import followed


def thinned(stick):
    """[frame, height of the right fist on the stick, share of the left one], only where the line between two of them bends."""
    keep = [0]
    for f in range(1, len(stick) - 1):
        a, rest = keep[-1], range(keep[-1] + 1, f + 1)
        if any(abs(stick[a] + (stick[f + 1] - stick[a]) * (k - a) / (f + 1 - a) - stick[k]).max() > 0.012 for k in rest):
            keep.append(f)
    return [[f, *(round(float(x), 3) for x in stick[f])] for f in keep + [len(stick) - 1]]


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:] if "blender" not in sys.argv[0].lower() else []
    rig, src = common.ready()
    out = common.OUT if not names else f"{common.ART}/work/motion5/some"
    poses, faults, sticks = {}, 0, {}
    for name in names or clips.CLIPS:
        controls = clips.CLIPS[name](rig, src)
        if getattr(controls, "stick", None) is not None:
            sticks[name] = thinned(controls.stick)
        controls = followed(rig, controls, *clips.FREE[name], loop=name in clips.LOOPS)
        pose = rig.solve(controls)
        faults += check.report(rig, name, controls, pose, clips)
        poses[name] = pose
    m.write(out + ".glb", rig.body, poses)
    with open(out + ".json", "w", newline="\n") as f:
        times = {k: dict(clips.TIMES.get(k, {}), **({"stick": sticks[k]} if k in sticks else {})) for k in poses}
        f.write("{\n" + ",\n".join(f'\t"{k}": {json.dumps(v)}' for k, v in times.items() if v) + "\n}\n")
    print(f"{len(poses)} clips, {faults} faults, {os.path.getsize(out + '.glb') / 1e6:.2f} MB: {out}.glb")


main()
