"""Step 1: MakeHuman body with the build of a broad man of 70, rig, and pictures of the raw face."""
import json
import sys
sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from common import *

HumanService, TargetService = mpfb("humanservice", "HumanService"), mpfb("targetservice", "TargetService")
bpy.ops.wm.read_factory_settings  # the add-on must stay on
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
info = TargetService.get_default_macro_info_dict()
info.update(gender=1.0, age=0.82, muscle=0.5, weight=0.72, height=0.44, proportions=0.45)
info["race"] = {"caucasian": 0.75, "asian": 0.1, "african": 0.15}
body = HumanService.create_human(macro_detail_dict=info)
TargetService.bake_targets(body)
# Broad chest, solid belly, short strong neck, big hands: before the skeleton is fitted.
folder = mpfb("locationservice", "LocationService").get_mpfb_data("targets")
for name, amount in {"neck/neck-double-incr": 0.4, "neck/neck-scale-horiz-incr": 0.45, "neck/neck-scale-vert-decr": 0.45,
        "neck/neck-scale-depth-incr": 0.3, "torso/torso-scale-depth-incr": 0.3, "torso/torso-scale-horiz-incr": 0.2,
        "stomach/stomach-pregnant-incr": 0.34, "stomach/stomach-tone-decr": 0.4, "torso/torso-vshape-decr": 0.2,
        "hands/l-hand-scale-incr": 0.3, "hands/r-hand-scale-incr": 0.3, "head/head-round": 0.35, "head/head-fat-incr": 0.25}.items():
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
bpy.ops.wm.save_as_mainfile(filepath=WORK + "/s1_base.blend")
