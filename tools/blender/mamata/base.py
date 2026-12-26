"""Step 1: MakeHuman body with the build of a sturdy small woman of 70 (built 1.70 m tall like the others, finish.py makes her smaller), rig, and pictures of the raw face."""
import json
import sys
sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from common import *

HumanService, TargetService = mpfb("humanservice", "HumanService"), mpfb("targetservice", "TargetService")
bpy.ops.wm.read_factory_settings  # the add-on must stay on
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
info = TargetService.get_default_macro_info_dict()
info.update(gender=0.0, age=0.74, muscle=0.46, weight=0.60, height=0.607, proportions=0.45, cupsize=0.42, firmness=0.45)
info["race"] = {"caucasian": 0.62, "asian": 0.28, "african": 0.10}
body = HumanService.create_human(macro_detail_dict=info)
TargetService.bake_targets(body)
# Sturdy, soft belly, short neck: before the skeleton is fitted.
folder = mpfb("locationservice", "LocationService").get_mpfb_data("targets")
for name, amount in {"neck/neck-double-incr": 0.35, "neck/neck-scale-horiz-incr": 0.15, "neck/neck-scale-vert-decr": 0.35,
        "stomach/stomach-pregnant-incr": 0.10, "stomach/stomach-tone-decr": 0.3, "torso/torso-scale-horiz-incr": 0.20,
        "hands/l-hand-scale-incr": 0.10, "hands/r-hand-scale-incr": 0.10, "head/head-round": 0.45, "head/head-fat-incr": 0.25}.items():
    TargetService.load_target(body, f"{folder}/{name}.target.gz", weight=amount, name=name.replace("/", "_"))
TargetService.bake_targets(body)
rig = HumanService.add_builtin_rig(body, "game_engine")
eyes = HumanService.add_mhclo_asset(mpfb("locationservice", "LocationService").get_user_data() + "/eyes/low-poly/low-poly.mhclo",
        body, asset_type="Eyes", subdiv_levels=0, material_type="MAKESKIN")
body.name, rig.name, eyes.name = "body", "rig", "eyes"
print("BODY", len(body.data.vertices), body.dimensions, [m.name for m in body.modifiers], body.parent, body.matrix_world)
print("GROUPS", [g.name for g in body.vertex_groups][:200])
print("BONES", [b.name for b in rig.data.bones])
skin = bpy.data.materials.new("raw")
skin.use_nodes = True
skin.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (0.45, 0.25, 0.16, 1)
skin.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.6
body.data.materials.clear(); body.data.materials.append(skin)
lights()
for n in ("head", "neck_01", "upperarm_l", "lowerarm_l", "hand_l", "spine_03", "pelvis", "thigh_l", "calf_l", "foot_l", "ball_l"):
    print("BODY", n, [round(c, 3) for c in rig.data.bones[n].head_local])
print("BODY eyes", np.mean(points(eyes.data), axis=0).round(4))
bpy.ops.wm.save_as_mainfile(filepath=WORK + "/s1_base.blend")
