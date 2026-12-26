"""Joins the marchers into one mesh, one picture and one table of movements for `pack.gd`.

blender -b --python pack.py -- <folder of marchers.py> <picture for the game> [columns, 5]
"""
import json
import os
import sys

import bpy
import numpy as np

IN, PICTURE = sys.argv[sys.argv.index("--") + 1:][:2]
COLUMNS, ROWS = int((sys.argv[sys.argv.index("--") + 1:] + ["5"])[2]), 2
count = len([name for name in os.listdir(IN) if name.endswith(".npz")])
points, normals, uvs, bones, weights, colors, corners, moves, stats = [], [], [], [], [], [], [], [], []
start = 0
sheet = None
for me in range(count):
    data = np.load(os.path.join(IN, f"{me}.npz"))
    tris, uv = data["corners"], data["uv"]
    # A point of the mesh becomes one point of the game for each of its places in the picture.
    key = np.concatenate([tris.reshape(-1, 1), np.round(uv.reshape(-1, 2) * 8192)], axis=1).astype(np.int64)
    unique, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    v = unique[:, 0]
    place = data["points"][v]
    order = np.argsort(-data["weights"][v], axis=1)[:, :4]
    w = np.take_along_axis(data["weights"][v], order, axis=1)
    w /= w.sum(1, keepdims=True)
    bone_count = data["weights"].shape[1]
    kind = data["kinds"][v]
    size = float(data["size"])
    loose = np.zeros(len(v))
    hem = (kind == 3) | (kind == 4)
    top = 0.95 * size
    loose[hem] = np.clip((top - place[hem, 1]) / (0.8 * size), 0, 1) * np.where(kind[hem] == 3, 1.0, 0.35)
    veil = kind == 5
    loose[veil] = np.clip((1.55 * size - place[veil, 1]) / 0.3, 0, 1) * 0.4
    flag = kind == 2
    if flag.any():
        way = place[flag] - data["pole"]
        way -= np.outer(way @ data["line"], data["line"])
        loose[flag] = np.linalg.norm(way, axis=1) / (0.75 * size)
    points.append(place)
    normals.append(data["normals"][v])
    uv = uv.reshape(-1, 2)[first]
    uvs.append(np.stack([(me % COLUMNS + uv[:, 0]) / COLUMNS, (me // COLUMNS + 1 - uv[:, 1]) / ROWS], axis=1))
    bones.append(order + me * bone_count)
    weights.append(w)
    colors.append(np.stack([np.full(len(v), me), np.where(flag, 1, 0), np.clip(loose, 0, 1) * 255, np.zeros(len(v))], axis=1))
    # The other way round: the game wants clockwise faces.
    corners.append(back.reshape(-1, 3)[:, ::-1] + start)
    start += len(v)
    moves.append(data["moves"])
    stats.append([me, len(v), len(tris)])
    image = bpy.data.images.load(os.path.join(IN, f"{me}.png"))
    wide, high = image.size
    pixels = np.empty(wide * high * 4, np.float32)
    image.pixels.foreach_get(pixels)
    if sheet is None:
        sheet = np.zeros((high * ROWS, wide * COLUMNS, 4), np.float32)
    row = ROWS - 1 - me // COLUMNS
    sheet[row * high:(row + 1) * high, (me % COLUMNS) * wide:(me % COLUMNS + 1) * wide] = pixels.reshape(high, wide, 4)
sheet[..., 3] = 1
out = bpy.data.images.new("crowd", sheet.shape[1], sheet.shape[0])
out.pixels.foreach_set(sheet.ravel())
out.filepath_raw = PICTURE
out.file_format = "PNG"
out.save()
moves = np.concatenate(moves, axis=2)  # gait, frame, bone, 3, 4
moves = np.concatenate([moves, moves[:, :1]], axis=1).astype(np.float16)
parts = {"points": np.concatenate(points).astype(np.float32), "normals": np.concatenate(normals).astype(np.float32),
         "uvs": np.concatenate(uvs).astype(np.float32), "bones": np.concatenate(bones).astype(np.uint8),
         "weights": np.round(np.concatenate(weights) * 255).astype(np.uint8), "colors": np.round(np.concatenate(colors)).astype(np.uint8),
         "corners": np.concatenate(corners).astype(np.int32), "moves": moves}
for name, part in parts.items():
    part.tofile(os.path.join(IN, name + ".bin"))
with open(os.path.join(IN, "pack.json"), "w") as file:
    json.dump({"rows": int(moves.shape[0] * moves.shape[1]), "columns": int(moves.shape[2] * 3), "vertices": start}, file)
print("PACK", stats, "all", start, sum(s[2] for s in stats), moves.shape)
