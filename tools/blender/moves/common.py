"""Paths and the skeleton, shared by the scripts of this folder."""
import glob
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.abspath(f"{HERE}/../../..").replace("\\", "/")
# A copy of the project has no sources of its own: WIFIGHTER_ART names the folder then.
ART = os.environ.get("WIFIGHTER_ART", f"{ROOT}/art_source").replace("\\", "/")
DOWNLOADS = f"{ART}/downloads"
ONE = f"{DOWNLOADS}/ual1/x/Animation Library[Standard]/Godot/AnimationLibrary_Godot_Standard.glb"
TWO = f"{DOWNLOADS}/ual2/x/Universal Animation Library 2 [Standard]/Unreal-Godot/UAL2_Standard.glb"
CAPTURES = [f"{DOWNLOADS}/cmu/bvh", f"{ART}/work/animation/cmu"]
OUT = f"{ROOT}/assets/characters/fight_moves"


def ready():
    import motion as m
    from rig import Rig
    from sources import Sources
    rig = Rig(m.Body(TWO))
    return rig, Sources(rig, ONE, TWO, CAPTURES)
