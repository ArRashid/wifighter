"""Step 7: materials with the final pictures, glTF export. Args: <out.glb>. Works on s6_joined.blend."""
import sys
sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from common import *

out, = args()
FINAL = TEX + "/final"
group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
group.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
for name, picture in {"face": "face", "hair": "hair", "skin": "skin", "shirt_muffler_cloth": "cloth", "lens": None}.items():
    m = bpy.data.materials.new({"face": "face_skin", "hair": "hair_moustache", "skin": "hands_feet", "lens": "glasses"}.get(name, name))
    m.use_nodes = True
    t = m.node_tree
    s = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
    if picture is None:
        s.inputs["Base Color"].default_value = (0.80, 0.85, 0.90, 1); s.inputs["Alpha"].default_value = 0.035
        s.inputs["Roughness"].default_value = 0.05
        m.surface_render_method = "BLENDED"
        m.use_backface_culling = False
    else:
        def tex(kind, colour=False):
            n = t.nodes.new("ShaderNodeTexImage")
            n.image = bpy.data.images.load(f"{FINAL}/{picture}_{kind}.{'png' if picture == 'hair' and colour else 'jpg'}")
            if not colour:
                n.image.colorspace_settings.name = "Non-Color"
            return n
        a, n, o = tex("albedo", True), tex("normal"), tex("orm")
        t.links.new(a.outputs[0], s.inputs["Base Color"])
        bump = t.nodes.new("ShaderNodeNormalMap"); t.links.new(n.outputs[0], bump.inputs["Color"]); t.links.new(bump.outputs[0], s.inputs["Normal"])
        split = t.nodes.new("ShaderNodeSeparateColor"); t.links.new(o.outputs[0], split.inputs[0])
        t.links.new(split.outputs[1], s.inputs["Roughness"]); t.links.new(split.outputs[2], s.inputs["Metallic"])
        g = t.nodes.new("ShaderNodeGroup"); g.node_tree = group; t.links.new(split.outputs[0], g.inputs[0])
        if picture == "hair":
            cut = t.nodes.new("ShaderNodeMath"); cut.operation = "GREATER_THAN"; cut.inputs[1].default_value = 0.40
            t.links.new(a.outputs[1], cut.inputs[0]); t.links.new(cut.outputs[0], s.inputs["Alpha"])
        m.use_backface_culling = picture in ("face", "skin", "hair")
    o = bpy.data.objects[name + "_part"]
    o.data.materials.clear(); o.data.materials.append(m)
bpy.data.objects["rig"].name = "Armature"
for o in bpy.data.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=False, export_yup=True,
        export_morph=True, export_morph_normal=False, export_morph_tangent=False, export_tangents=False, export_skins=True, export_influence_nb=4,
        export_def_bones=False, export_image_format="AUTO", export_apply=False)
bpy.ops.wm.save_as_mainfile(filepath=WORK + "/s7_export.blend")
import json, os, struct
raw = open(out, "rb").read()
doc = json.loads(raw[20:20 + struct.unpack("<I", raw[12:16])[0]])
print("GLB %.1f MB" % (len(raw) / 1e6), "materials", [(m["name"], m.get("alphaMode"), m.get("alphaCutoff"), m.get("doubleSided"), "occlusionTexture" in m) for m in doc["materials"]])
print("TRIANGLES", sum(doc["accessors"][p["indices"]]["count"] // 3 for m in doc["meshes"] for p in m["primitives"]),
        "verts", sum(doc["accessors"][p["attributes"]["POSITION"]]["count"] for m in doc["meshes"] for p in m["primitives"]), [m.get("extras", {}).get("targetNames") for m in doc["meshes"]], len(doc["skins"]))
