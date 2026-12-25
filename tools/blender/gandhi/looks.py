"""Materials from the painted pictures, made so that the glTF exporter understands them, and studio light."""
import math
import os

import bpy
from mathutils import Euler, Vector

WORK = os.environ.get("GANDHI_WORK", os.path.abspath(__file__ + "/../../../../art_source/work/gandhi").replace("\\", "/"))
TEX = WORK + "/build/tex/"
END = ".png"


def picture(tree, name, data, at):
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.load(TEX + name, check_existing=True)
    node.image.colorspace_settings.name = "Non-Color" if data else "sRGB"
    node.location = at
    return node


def occlusion_group():
    name = "glTF Material Output"
    group = bpy.data.node_groups.get(name)
    if group is None:
        group = bpy.data.node_groups.new(name, "ShaderNodeTree")
        group.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
        group.nodes.new("NodeGroupInput")
    return group


def dress(material, stem, depth=1.0):
    """albedo + normal + orm pictures called <stem>_*.png"""
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    shader = tree.nodes.new("ShaderNodeBsdfPrincipled")
    tree.links.new(shader.outputs[0], out.inputs[0])
    tree.links.new(picture(tree, stem + f"_albedo{END}", False, (-700, 300)).outputs["Color"], shader.inputs["Base Color"])
    orm = picture(tree, stem + f"_orm{END}", True, (-900, 0))
    split = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(orm.outputs["Color"], split.inputs[0])
    tree.links.new(split.outputs["Green"], shader.inputs["Roughness"])
    tree.links.new(split.outputs["Blue"], shader.inputs["Metallic"])
    group = tree.nodes.new("ShaderNodeGroup")
    group.node_tree = occlusion_group()
    tree.links.new(split.outputs["Red"], group.inputs[0])
    bump = tree.nodes.new("ShaderNodeNormalMap")
    bump.inputs["Strength"].default_value = depth
    tree.links.new(picture(tree, stem + f"_normal{END}", True, (-700, -300)).outputs["Color"], bump.inputs["Color"])
    tree.links.new(bump.outputs[0], shader.inputs["Normal"])
    material.use_backface_culling = True


def dress_all(jpeg=False):
    """jpeg: the smaller pictures made by pack.py, for the game file."""
    global END
    END = ".jpg" if jpeg else ".png"
    for name, stem in (("skin_head", "skin_head"), ("skin_body", "skin_body"), ("cloth_khadi", "cloth")):
        m = bpy.data.materials.get(name)
        if m and os.path.exists(TEX + stem + "_albedo.png"):
            dress(m, stem)
            m.use_backface_culling = name != "cloth_khadi"
        elif m:
            shader = m.node_tree.nodes.get("Principled BSDF")
            if shader:
                shader.inputs["Base Color"].default_value = (0.32, 0.16, 0.08, 1) if "skin" in name else (0.8, 0.77, 0.7, 1)
    m = bpy.data.materials["hair"]
    tree = m.node_tree
    tree.nodes.clear()
    out, shader = tree.nodes.new("ShaderNodeOutputMaterial"), tree.nodes.new("ShaderNodeBsdfPrincipled")
    tree.links.new(shader.outputs[0], out.inputs[0])
    pic = picture(tree, "hair.png", False, (-600, 0))
    tree.links.new(pic.outputs["Color"], shader.inputs["Base Color"])
    clip = tree.nodes.new("ShaderNodeMath")
    clip.operation = "ROUND"  # the exporter reads this as alpha mask
    tree.links.new(pic.outputs["Alpha"], clip.inputs[0])
    tree.links.new(clip.outputs[0], shader.inputs["Alpha"])
    shader.inputs["Roughness"].default_value = 0.6
    m.use_backface_culling = False
    m = bpy.data.materials["lens"]
    tree = m.node_tree
    tree.nodes.clear()
    out, shader = tree.nodes.new("ShaderNodeOutputMaterial"), tree.nodes.new("ShaderNodeBsdfPrincipled")
    tree.links.new(shader.outputs[0], out.inputs[0])
    pic = picture(tree, "lens.png", False, (-600, 0))
    tree.links.new(pic.outputs["Color"], shader.inputs["Base Color"])
    tree.links.new(pic.outputs["Alpha"], shader.inputs["Alpha"])
    split = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(picture(tree, "lens_orm.png", True, (-900, 0)).outputs["Color"], split.inputs[0])
    tree.links.new(split.outputs["Green"], shader.inputs["Roughness"])
    tree.links.new(split.outputs["Blue"], shader.inputs["Metallic"])
    m.surface_render_method = "BLENDED"
    m.use_backface_culling = True  # blended faces are not sorted: the far side of the wire would show


def studio(scene, middle, size=1.0, strength=1.0):
    """Key light from the upper left, cool rim from behind, soft fill."""
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.23, 0.25, 0.30, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9 * strength
    for at, power, wide, color in (((-0.9, -1.5, 0.95), 34, 0.55, (1, 0.95, 0.88)), ((1.5, -1.0, 0.2), 8, 1.2, (0.85, 0.92, 1)),
                                   ((0.9, 1.3, 0.9), 26, 0.5, (0.9, 0.95, 1)), ((-1.2, 1.1, 0.5), 14, 0.5, (1, 0.93, 0.85))):
        light = bpy.data.objects.new("light", bpy.data.lights.new("light", "AREA"))
        scene.collection.objects.link(light)
        light.data.energy, light.data.size, light.data.color = power * strength * size ** 2, wide * size, color
        light.location = Vector(middle) + Vector(at) * size
        light.rotation_euler = (Vector(middle) - light.location).to_track_quat("-Z", "Y").to_euler()


def camera(scene, middle, yaw, pitch, roll, wide_cm, shape, shift=(0, 0), away=1.5):
    """yaw: how far the head seems turned to the left of the picture; shift in cm: where the middle lies."""
    cam = scene.camera
    if cam is None:
        cam = scene.camera = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        scene.collection.objects.link(cam)
    rot = Euler((0, 0, math.radians(yaw)), "XYZ").to_matrix() @ Euler((math.radians(90 - pitch), 0, 0), "XYZ").to_matrix() @ Euler((0, 0, math.radians(roll)), "XYZ").to_matrix()
    cam.rotation_euler = rot.to_euler()
    cam.location = Vector(middle) + rot @ Vector((0, 0, away)) - rot @ Vector((shift[0] / 100, shift[1] / 100, 0))
    cam.data.sensor_width = 36
    cam.data.sensor_fit = "HORIZONTAL"
    cam.data.lens = 36 * away / (wide_cm / 100)
    cam.data.clip_start = 0.05
    scene.render.resolution_x, scene.render.resolution_y = shape


def render_setup(scene, samples=16):
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = samples
    scene.eevee.use_raytracing = False
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = 0.0
    scene.render.image_settings.file_format = "PNG"
