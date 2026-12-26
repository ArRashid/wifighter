"""Puts the pictures on the parts and renders. Args: <folder/prefix> <view>... ; view: yaw or body<yaw> or key:<shape key>."""
import sys
sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from common import *


def material(name, picture, alpha=None, roughness=None):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    shader, end = t.nodes.new("ShaderNodeBsdfPrincipled"), t.nodes.new("ShaderNodeOutputMaterial")
    t.links.new(shader.outputs[0], end.inputs[0])
    if picture is None:
        return m, shader
    def tex(kind, colour):
        n = t.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(f"{TEX}/{picture}_{kind}.png", check_existing=True)
        n.image.reload()
        if not colour:
            n.image.colorspace_settings.name = "Non-Color"
        return n
    a = tex("albedo", True)
    t.links.new(a.outputs[0], shader.inputs["Base Color"])
    n, bump = tex("normal", False), t.nodes.new("ShaderNodeNormalMap")
    t.links.new(n.outputs[0], bump.inputs["Color"]); t.links.new(bump.outputs[0], shader.inputs["Normal"])
    o, split = tex("orm", False), t.nodes.new("ShaderNodeSeparateColor")
    t.links.new(o.outputs[0], split.inputs[0])
    t.links.new(split.outputs[1], shader.inputs["Roughness"]); t.links.new(split.outputs[2], shader.inputs["Metallic"])
    if alpha:
        cut = t.nodes.new("ShaderNodeMath"); cut.operation = "GREATER_THAN"; cut.inputs[1].default_value = 0.42
        t.links.new(a.outputs[1], cut.inputs[0]); t.links.new(cut.outputs[0], shader.inputs["Alpha"])
    return m, shader


def dress():
    use = {}
    use["face"] = material("face", "face")[0]
    use["hair"] = material("hair", "hair", alpha=True)[0]
    lens, s = material("lens", None)
    s.inputs["Base Color"].default_value = (0.75, 0.8, 0.85, 1); s.inputs["Alpha"].default_value = 0.06; s.inputs["Roughness"].default_value = 0.06
    lens.surface_render_method = "BLENDED"
    use["lens"] = lens
    import os
    for name in ("skin", "cloth"):
        if os.path.exists(f"{TEX}/{name}_albedo.png"):
            use[name] = material("shirt_muffler_cloth" if name == "cloth" else name, name)[0]
        else:
            m, s = material(name, None); s.inputs["Base Color"].default_value = (0.42, 0.22, 0.13, 1) if name == "skin" else (0.7, 0.68, 0.62, 1)
            use[name] = m
    where = {"head": "face", "eyeballs": "face", "teeth": "face", "hair": "hair", "frame": "hair", "lens": "lens", "arms": "skin", "feet": "skin", "sandals": "skin"}
    for o in bpy.data.objects:
        if o.type == "MESH" and o.name not in ("body", "eyes"):
            o.data.materials.clear(); o.data.materials.append(use[where.get(o.name, "cloth")])


if __name__ == "__main__":
    prefix, views = args()[0], args()[1:]
    dress()
    for n in ("body", "eyes"):
        if n in bpy.data.objects:
            bpy.data.objects[n].hide_render = True
    target = Vector((0, -0.075, 1.535))
    for view in views:
        for o in bpy.data.objects:
            if o.type == "MESH" and o.data.shape_keys:
                for k in o.data.shape_keys.key_blocks[1:]:
                    k.value = 1.0 if view.startswith("key:") and view[4:] == k.name else 0.0
        if view.startswith("body"):
            a = math.radians(float(view[4:]))
            camera(Vector((0, 0, 0.86)) + Vector((math.sin(a), -math.cos(a), 0.05)) * 5.2, (0, 0, 0.86), 88, (520, 1000))
        elif view.startswith("zoom:"):  # zoom:x,y,z,distance,yaw
            x, y, z, far, yaw = (float(v) for v in view[5:].split(","))
            a = math.radians(yaw)
            camera(Vector((x, y, z)) + Vector((math.sin(a), -math.cos(a), 0.15)) * far, (x, y, z), 60, (700, 700))
        else:
            a = math.radians(float(view) if not view.startswith("key:") else -20)
            camera(target + Vector((math.sin(a), -math.cos(a), -0.12)) * 2.0, target, 190, (800, 800))
        render(f"{prefix}{view.replace(':', '_').replace(',', '_')}.jpg", 32)
