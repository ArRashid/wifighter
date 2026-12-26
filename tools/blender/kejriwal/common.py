"""Paths and small helpers shared by the scripts that build Kejriwal Ji.

Run every script with tools/blender/modi/run.sh <script> [args]; people look along -y, metres, z up.
"""
import importlib
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..")).replace("\\", "/")
WORK = ROOT + "/art_source/work/kejriwal"
TEX = WORK + "/tex"
os.makedirs(TEX, exist_ok=True)


def mpfb(service, name):
    addon = next(a for a in bpy.context.preferences.addons.keys() if "mpfb" in a)
    return getattr(importlib.import_module(f"{addon}.services.{service}"), name)


def args():
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def points(mesh, key=None):
    data = np.empty(len(mesh.vertices) * 3)
    (mesh.vertices if key is None else key.data).foreach_get("co", data)
    return data.reshape(-1, 3)


def set_points(mesh, co):
    mesh.vertices.foreach_set("co", np.asarray(co, float).ravel())
    mesh.update()


def camera(at, target, lens=85, size=(640, 640)):
    scene = bpy.context.scene
    cam = scene.camera
    if cam is None:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        scene.collection.objects.link(cam)
        scene.camera = cam
    cam.location = at
    cam.rotation_euler = (Vector(target) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    cam.data.clip_start = 0.01
    scene.render.resolution_x, scene.render.resolution_y = size
    bpy.context.view_layer.update()
    return cam


def render(path, samples=24):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = samples
    scene.view_settings.view_transform = "AgX"
    scene.render.filepath = path
    scene.render.image_settings.file_format = "PNG" if path.endswith("png") else "JPEG"
    bpy.ops.render.render(write_still=True)


def lights(at=(0, 0, 1.55), power=1.0):
    """Key, fill and rim, like a portrait studio."""
    world = bpy.context.scene.world or bpy.data.worlds.new("w")
    bpy.context.scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.6, 0.7, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.45
    for name, place, watt, size, color in (("key", (-0.9, -1.6, 0.9), 34, 0.7, (1, 0.96, 0.9)),
            ("fill", (1.5, -1.3, 0.2), 12, 1.2, (0.85, 0.92, 1)), ("rim", (0.9, 1.4, 1.0), 40, 0.5, (1, 1, 1))):
        data = bpy.data.lights.new(name, "AREA")
        data.energy, data.size, data.color = watt * power, size, color
        lamp = bpy.data.objects.new(name, data)
        bpy.context.scene.collection.objects.link(lamp)
        lamp.location = Vector(at) + Vector(place)
        lamp.rotation_euler = (-Vector(place)).to_track_quat("-Z", "Y").to_euler()
