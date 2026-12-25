"""Step 1: the raw MakeHuman body of an old thin man, with eyes, teeth, tongue, skeleton and face targets.

blender -b --python base.py    (BLENDER_USER_RESOURCES must hold MPFB and the MakeHuman assets)
Writes work/gandhi/build/base.blend. Everything personal happens later, in sculpt.py.
"""
import importlib
import os

import bpy

WORK = os.environ.get("GANDHI_WORK", os.path.abspath(__file__ + "/../../../../art_source/work/gandhi").replace("\\", "/"))
bpy.ops.wm.read_homefile(use_empty=True)
NAME = next(a for a in bpy.context.preferences.addons.keys() if "mpfb" in a)


def service(name):
    return getattr(importlib.import_module(f"{NAME}.services.{name.lower()}"), name)


Human, Target, Location = service("HumanService"), service("TargetService"), service("LocationService")
DATA = Location.get_user_data()
TARGETS = Location.get_mpfb_data("targets")

info = Target.get_default_macro_info_dict()
info.update(gender=1.0, age=0.93, muscle=0.40, weight=0.16, height=0.40, proportions=0.45, cupsize=0.5, firmness=0.5)
info["race"] = {"caucasian": 0.66, "asian": 0.14, "african": 0.20}
body = Human.create_human(macro_detail_dict=info)
SHAPES = {
    "head/head-age-incr": 0.5, "head/head-oval": 0.4, "ears/{s}-ear-scale-incr": 0.6, "ears/{s}-ear-wing-incr": 0.5,
    "ears/{s}-ear-lobe-incr": 0.6, "cheek/{s}-cheek-volume-decr": 0.6, "cheek/{s}-cheek-bones-incr": 0.3,
    "nose/nose-hump-incr": 0.2, "nose/nose-volume-incr": 0.3,
    "torso/torso-muscle-pectoral-decr": 0.4,
}
for path, weight in SHAPES.items():
    for side in ("l", "r") if "{s}" in path else ("",):
        Target.load_target(body, f"{TARGETS}/{path.format(s=side)}.target.gz", weight=weight)
Target.bake_targets(body)
rig = Human.add_builtin_rig(body, "game_engine")
for folder, name, kind in (("eyes", "high-poly", "Eyes"), ("teeth", "teeth_base", "Teeth"), ("tongue", "tongue01", "Tongue")):
    part = Human.add_mhclo_asset(f"{DATA}/{folder}/{name}/{name}.mhclo", body, asset_type=kind, subdiv_levels=0,
            material_type="MAKESKIN")
    part.name = kind.lower()
units = TARGETS + "/expression/units/caucasian/"
for file in sorted(os.listdir(units)):
    if file.endswith(".target.gz"):
        name = file[:-len(".target.gz")]
        Target.load_target(body, units + file, weight=0.0, name="u:" + name)
body.name = "body"
rig.name = "rig"
for obj in bpy.data.objects:
    print("OBJ", obj.name, obj.type, len(obj.data.vertices) if obj.type == "MESH" else "", [m.type for m in obj.modifiers],
          tuple(round(v, 3) for v in obj.dimensions), tuple(obj.scale))
print("KEYS", len(body.data.shape_keys.key_blocks))
print("BONES", [b.name for b in rig.data.bones])
print("GROUPS", [g.name for g in body.vertex_groups])
bpy.ops.wm.save_as_mainfile(filepath=WORK + "/build/base.blend")
