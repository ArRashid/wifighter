"""Bakes the clips of the powers of version 1.2: one command, no manual steps. Rig, words and checks are those of ../moves.

Usage: python tools/blender/moves2/bake.py [clip ...]   (any Python with numpy)
Writes assets/characters/fight_moves_2.glb and .json. With clip names only those are baked, into art_source/work/powers5/some.glb.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "moves")]
import common  # noqa: E402
import check  # noqa: E402
import clips  # noqa: E402
import motion as m  # noqa: E402
from rig import followed  # noqa: E402

OLD = set(clips.CLIPS)
import mamata  # noqa: E402,F401
import modi  # noqa: E402,F401

check.RUNS.update(mamata.RUNS)
check.FREE += mamata.FREE


def main():
    names = sys.argv[1:]
    rig, src = common.ready()
    out = f"{common.ROOT}/assets/characters/fight_moves_2" if not names else f"{common.ART}/work/powers5/some"
    poses, faults = {}, 0
    for name in names or [n for n in clips.CLIPS if n not in OLD]:
        controls = clips.CLIPS[name](rig, src)
        controls = followed(rig, controls, *clips.FREE[name], loop=name in clips.LOOPS)
        poses[name] = rig.solve(controls)
        faults += check.report(rig, name, controls, poses[name], clips)
    m.write(out + ".glb", rig.body, poses)
    with open(out + ".json", "w", newline="\n") as f:
        f.write("{\n" + ",\n".join(f'\t"{k}": {json.dumps(clips.TIMES[k])}' for k in poses if k in clips.TIMES) + "\n}\n")
    print(f"{len(poses)} clips, {faults} faults, {os.path.getsize(out + '.glb') / 1e6:.2f} MB: {out}.glb")


main()
