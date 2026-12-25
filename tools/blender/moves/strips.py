"""Renders clips as strips of frames from the game camera (side view), on the library's mannequin.

Usage: blender -b --python tools/blender/moves/strips.py -- <moves.glb> <mannequin.glb> <out folder>
           [--yaw 0] [--rows 4] [--cols 8] [--prefix name] [--frames 0,4,9] [clip ...]

A red frame number marks the hitting frame of fight_moves.json, which lies beside moves.glb. The thin
post stands at the reach of the rules. Clips of LATHI are drawn with a 1.5 m stick, MIC with a microphone.
"""
import argparse
import json
import math
import os
import sys
import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import motion as m

REACH = {"punch": 0.88, "punch_2": 0.95, "kick": 1.12, "low_punch": 0.84, "low_kick": 1.08, "air_punch": 0.78,
         "air_kick": 0.9, "grab": 0.7, "jhappi": 0.72, "chest": 0.85, "landing_down": 0.8, "lathi": 1.65}
STICK = ("lathi", "dandi", "idle_gandhi", "intro_gandhi", "win_gandhi")
MIC = ("mic_drop",)

p = argparse.ArgumentParser()
p.add_argument("moves"), p.add_argument("mesh"), p.add_argument("out")
p.add_argument("--yaw", type=float, default=0.0), p.add_argument("--rows", type=int, default=4)
p.add_argument("--cols", type=int, default=8), p.add_argument("--prefix", default="strip")
p.add_argument("--frames", default=""), p.add_argument("--cell", type=int, default=230)
p.add_argument("--wide", type=float, default=2.1), p.add_argument("clips", nargs="*")
args = p.parse_args(sys.argv[sys.argv.index("--") + 1:])
args.out = os.path.abspath(args.out)

g = m.Gltf(args.mesh)
skin = g.tree["skins"][0]
joints = [g.names[i] for i in skin["joints"]]
inverse = np.swapaxes(g.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4), 1, 2)
verts, faces, dark, bones, weights = [], [], [], [], []
for part in g.tree["meshes"][next(n["mesh"] for n in g.tree["nodes"] if "mesh" in n)]["primitives"]:
    a = part["attributes"]
    start = sum(len(v) for v in verts)
    verts.append(g.read(a["POSITION"]))
    bones.append(g.read(a["JOINTS_0"]).astype(int))
    weights.append(g.read(a["WEIGHTS_0"]))
    f = g.read(part["indices"]).astype(int).reshape(-1, 3) + start
    dark += [len(faces)] * len(f)
    faces.append(f)
verts, faces, bones, weights = [np.concatenate(x) for x in (verts, faces, bones, weights)]
flat = np.column_stack([verts, np.ones(len(verts))])
weights /= weights.sum(1, keepdims=True)

moves = m.Gltf(args.moves)
info = {}
if os.path.exists(args.moves[:-4] + ".json"):
    info = json.load(open(args.moves[:-4] + ".json"))
own = {n.replace("DEF-", ""): i for i, n in enumerate(moves.names)}
OLD = {"hips": "pelvis", "spine.001": "spine_01", "spine.002": "spine_02", "spine.003": "spine_03", "neck": "neck_01",
       "head": "Head"}
for side in "LR":
    for a, b in {"shoulder": "clavicle", "upper_arm": "upperarm", "forearm": "lowerarm", "hand": "hand", "thigh": "thigh",
                 "shin": "calf", "foot": "foot", "toe": "ball"}.items():
        OLD[f"{a}.{side}"] = f"{b}_{side.lower()}"
    for f in ("index", "middle", "ring", "pinky", "thumb"):
        for k in "123":
            OLD[f"{'' if f == 'thumb' else 'f_'}{f}.0{k}.{side}"] = f"{f}_0{k}_{side.lower()}"
for a, b in OLD.items():
    if a in own:
        own[b] = own[a]
index = [own.get(n, own.get(n.replace("_04_leaf", "_03").replace("_leaf", ""))) for n in joints]


def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "BLENDER_WORKBENCH"
    s.display.shading.light = "STUDIO"
    s.display.shading.color_type = "OBJECT"
    s.display.shading.show_cavity = True
    s.display.shading.show_shadows = False
    s.display.render_aa = "5"
    s.world = bpy.data.worlds.new("w")
    s.world.color = (0.75, 0.77, 0.8)
    s.view_settings.view_transform = "Standard"
    return s


def place(mesh, name, color, at):
    o = bpy.data.objects.new(name, mesh)
    o.color, o.location = color, at
    bpy.context.collection.objects.link(o)
    return o


def solid(points, polys, smooth=True):
    mesh = bpy.data.meshes.new("x")
    mesh.vertices.add(len(points))
    mesh.vertices.foreach_set("co", np.asarray(points, "f").ravel())
    mesh.loops.add(polys.size)
    mesh.loops.foreach_set("vertex_index", polys.ravel().astype("i"))
    mesh.polygons.add(len(polys))
    mesh.polygons.foreach_set("loop_start", np.arange(0, polys.size, 3, dtype="i"))
    mesh.polygons.foreach_set("use_smooth", np.full(len(polys), smooth))
    mesh.update()
    return mesh


def rod(a, b, wide):
    """A three-sided stick between two places."""
    a, b = np.array(a, float), np.array(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    s = np.cross(d, [0.3, 0.5, 0.8])
    s /= np.linalg.norm(s)
    t = np.cross(d, s)
    ring = [wide * (s * math.cos(k * 2.0944) + t * math.sin(k * 2.0944)) for k in range(3)]
    polys = [[k, (k + 1) % 3, k + 3] for k in range(3)] + [[(k + 1) % 3, (k + 1) % 3 + 3, k + 3] for k in range(3)]
    return solid([a + r for r in ring] + [b + r for r in ring], np.array(polys + [[2, 1, 0], [3, 4, 5]]), False)


yaw = math.radians(args.yaw)
view = np.array([[0, 0, 1.0], [0, 1, 0], [-1, 0, 0]]) @ m.about([0, 1.0, 0], yaw)
clips = args.clips or moves.moves()
high = 2.25
for page in range(0, len(clips), args.rows):
    s = scene()
    rows = clips[page:page + args.rows]
    for r, name in enumerate(rows):
        turns, places = moves.play(name, 60.0)
        n = len(turns)
        hit = info.get(name, {}).get("hit", -1)
        if args.frames:
            pick = [min(int(x), n - 1) for x in args.frames.split(",")]
        else:
            pick = sorted(set(np.round(np.linspace(0, n - 1, args.cols)).astype(int)))
            if hit > 0:
                pick[int(np.argmin([abs(x - hit) if 0 < x < n - 1 else 999 for x in pick]))] = hit
        for c, f in enumerate(pick):
            at = np.array([c * args.wide, -r * high, 0.0])
            world = np.tile(np.eye(4), (len(joints), 1, 1))
            world[:, :3, :3], world[:, :3, 3] = turns[f, index], places[f, index]
            mats = world @ inverse
            points = np.einsum("vk,vkij,vj->vi", weights, mats[bones], flat)[:, :3] @ view.T
            for part in sorted(set(dark)):
                shade = (0.85, 0.5, 0.25, 1) if part == 0 else (0.25, 0.25, 0.3, 1)
                place(solid(points, faces[np.array(dark) == part]), "body", shade, at)
            hand = own["hand_r"]
            axis = turns[f, hand] @ np.array([0, 0.574, 0.819])
            grip = places[f, hand] + turns[f, hand] @ np.array([0, 0.09, 0]) \
                + turns[f, hand] @ moves.rest()[0][hand].T @ np.array([0, -0.03, 0])
            if name in STICK:
                place(rod(view @ (grip - 0.35 * axis), view @ (grip + 1.15 * axis), 0.018), "stick", (0.35, 0.2, 0.05, 1), at)
            if name in MIC and (hit < 0 or f <= hit + 1):
                place(rod(view @ (grip - 0.06 * axis), view @ (grip + 0.13 * axis), 0.028), "mic", (0.05, 0.05, 0.05, 1), at)
            if name in REACH and args.yaw == 0:
                x = REACH[name]
                place(rod([x, 0, -0.6], [x, 1.7, -0.6], 0.008), "reach", (0.1, 0.5, 0.2, 1), at)
            text = bpy.data.curves.new("t", "FONT")
            text.body, text.size = (name + " " if c == 0 else "") + str(f), 0.15
            place(text, "t", (0.8, 0, 0, 1) if f == hit else (0, 0, 0, 1), at + [-0.95 + 0.05, 1.98, 1.0])
        place(rod([-1.2, -0.012, 0], [args.wide * args.cols, -0.012, 0], 0.012), "floor", (0.3, 0.35, 0.4, 1),
              (0, -r * high, 0))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    s.collection.objects.link(cam)
    s.camera = cam
    wide, tall = args.wide * args.cols, high * len(rows)
    cam.data.type, cam.data.ortho_scale = "ORTHO", max(wide, tall)
    cam.location = (wide / 2 - args.wide / 2 + 0.1, high - 0.08 - tall / 2, 10)
    s.render.resolution_x = int(args.cell * args.cols)
    s.render.resolution_y = int(args.cell * args.cols * tall / wide)
    s.render.filepath = os.path.join(args.out, f"{args.prefix}_{page // args.rows + 1:02d}.png")
    bpy.ops.render.render(write_still=True)
