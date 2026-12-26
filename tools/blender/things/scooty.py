"""Builds the electric scooter of Mamata Ji and her helmet: own shapes, no brand, one mesh of colours for each moving part.

blender -b --python tools/blender/things/scooty.py -- assets/things/scooty.glb [picture.png]
She looks along -y here (+z in Godot), metres, for a body with hips at 0.92 m. SEAT, grips and board fit `RIDE` in ../moves2/mamata.py.
Parts: body, bar (turns with the handlebar), wheel_front, wheel_rear, helmet (its origin is the joint of the head).
"""
import math
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
S, C = math.sin, math.cos
MINT, CREAM, BLACK, TYRE = (0.10, 0.42, 0.42), (0.80, 0.74, 0.60), (0.025, 0.025, 0.03), (0.018, 0.018, 0.020)
STEEL, LIGHT, RED, AMBER = (0.55, 0.57, 0.60), (0.95, 0.94, 0.85), (0.60, 0.02, 0.02), (0.85, 0.30, 0.02)
FRONT, REAR, RADIUS = Vector((0, -0.64, 0.205)), Vector((0, 0.53, 0.205)), 0.205
bpy.ops.wm.read_factory_settings(use_empty=True)
pieces = {}


def keep(part, form, color, smooth=True, subdivide=0, thick=0.0, bevel=0.0):
    mesh = bpy.data.meshes.new(part)
    bmesh.ops.recalc_face_normals(form, faces=form.faces)
    form.to_mesh(mesh)
    form.free()
    obj = bpy.data.objects.new(part, mesh)
    bpy.context.collection.objects.link(obj)
    if thick:
        m = obj.modifiers.new("thick", "SOLIDIFY")
        m.thickness, m.offset = thick, 0.0
    if bevel:
        m = obj.modifiers.new("bevel", "BEVEL")
        m.width, m.segments = bevel, 2
    if subdivide:
        m = obj.modifiers.new("fine", "SUBSURF")
        m.levels = subdivide
    bpy.context.view_layer.update()
    done = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(obj)
    colors = done.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for face in done.polygons:
        face.use_smooth = smooth
        c = color(face.center) if callable(color) else color
        for k in face.loop_indices:
            colors.data[k].color = (*c, 1)
    obj = bpy.data.objects.new(part, done)
    bpy.context.collection.objects.link(obj)
    pieces.setdefault(part, []).append(obj)


def loft(part, sections, color, power=2.6, around=16, subdivide=1):
    """Sections across the way: (y, z, half width, half height)."""
    form = bmesh.new()
    rings = []
    for y, z, w, h in sections:
        ring = []
        for k in range(around):
            a = math.tau * k / around
            c, s = C(a), S(a)
            ring.append(form.verts.new((w * math.copysign(abs(c) ** (2 / power), c), y, z + h * math.copysign(abs(s) ** (2 / power), s))))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(around):
            form.faces.new((a[k], a[(k + 1) % around], b[(k + 1) % around], b[k]))
    form.faces.new(rings[0])
    form.faces.new(rings[-1])
    keep(part, form, color, True, subdivide)


def tube(part, points, radius, color, sides=8, ends=True):
    form = bmesh.new()
    points = [Vector(q) for q in points]
    radius = radius if isinstance(radius, (list, tuple)) else [radius] * len(points)
    rings, side = [], None
    for k, q in enumerate(points):
        way = (points[min(k + 1, len(points) - 1)] - points[max(k - 1, 0)]).normalized()
        side = way.orthogonal().normalized() if side is None else (side - way * side.dot(way)).normalized()
        other = way.cross(side)
        rings.append([form.verts.new(q + (side * C(a) + other * S(a)) * radius[k]) for a in [math.tau * n / sides for n in range(sides)]])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            form.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    if ends:
        form.faces.new(rings[0])
        form.faces.new(rings[-1])
    keep(part, form, color)


def ball(part, at, size, color, seg=16):
    form = bmesh.new()
    bmesh.ops.create_uvsphere(form, u_segments=seg, v_segments=max(6, seg // 2 + 2), radius=1)
    bmesh.ops.transform(form, matrix=Matrix.Translation(at) @ Matrix.Diagonal((*size, 1)), verts=form.verts)
    keep(part, form, color)


def box(part, at, half, color, turn=0.0, bevel=0.006):
    form = bmesh.new()
    bmesh.ops.create_cube(form, size=2)
    bmesh.ops.transform(form, matrix=Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "X") @ Matrix.Diagonal((*half, 1)), verts=form.verts)
    keep(part, form, color, False, 0, 0, bevel)


def lathe(part, at, points, color, around=28):
    """Points (radius, x) turned around the axle."""
    form = bmesh.new()
    rings = [[form.verts.new(Vector(at) + Vector((x, C(a) * r, S(a) * r))) for a in [math.tau * k / around for k in range(around)]] for r, x in points]
    for a, b in zip(rings, rings[1:]):
        for k in range(around):
            form.faces.new((a[k], a[(k + 1) % around], b[(k + 1) % around], b[k]))
    keep(part, form, color)


def wheel(part, at):
    lathe(part, at, [(0.150, -0.030), (0.172, -0.043), (0.196, -0.036), (0.205, -0.018), (0.205, 0.018), (0.196, 0.036), (0.172, 0.043), (0.150, 0.030)], TYRE)
    lathe(part, at, [(0.150, -0.030), (0.140, -0.034), (0.132, -0.022), (0.132, 0.022), (0.140, 0.034), (0.150, 0.030)], STEEL)
    lathe(part, at, [(0.001, -0.040), (0.045, -0.038), (0.052, -0.020), (0.052, 0.020), (0.045, 0.038), (0.001, 0.040)], BLACK)
    for k in range(5):
        a = math.tau * k / 5
        for x in (-0.018, 0.018):
            way = lambda r, turn: Vector(at) + Vector((x, C(a + turn) * r, S(a + turn) * r))
            tube(part, [way(0.045, -0.25), way(0.09, 0.05), way(0.136, 0.12)], [0.013, 0.010, 0.012], CREAM, 6)


# --- The body: a round tail, a flat board, a shield --------------------------------------
loft("body", [(0.03, 0.42, 0.075, 0.13), (0.10, 0.45, 0.125, 0.19), (0.24, 0.475, 0.155, 0.185), (0.42, 0.52, 0.160, 0.150), (0.60, 0.57, 0.135, 0.105), (0.74, 0.615, 0.080, 0.055), (0.79, 0.63, 0.040, 0.026)],
     lambda q: CREAM if q.z < 0.455 + 0.22 * max(0.0, q.y - 0.05) else MINT)
loft("body", [(-0.03, 0.665, 0.070, 0.022), (0.04, 0.690, 0.115, 0.040), (0.20, 0.700, 0.140, 0.045), (0.36, 0.715, 0.145, 0.045), (0.52, 0.745, 0.130, 0.042), (0.66, 0.760, 0.090, 0.028), (0.71, 0.757, 0.040, 0.012)], BLACK, 2.4)
# The board where the feet stand, with ribs.
loft("body", [(-0.40, 0.225, 0.14, 0.030), (-0.30, 0.215, 0.175, 0.035), (-0.08, 0.215, 0.180, 0.035), (0.08, 0.235, 0.150, 0.045), (0.16, 0.27, 0.11, 0.05)], CREAM, 3.4)
for k in range(5):
    box("body", (0, -0.27 + 0.065 * k, 0.2515), (0.135, 0.013, 0.004), BLACK, 0, 0.002)
# The shield in front of her knees, bent around them.
form = bmesh.new()
path = [(-0.335, 0.215, 0.150), (-0.400, 0.34, 0.185), (-0.430, 0.48, 0.205), (-0.425, 0.63, 0.200), (-0.395, 0.77, 0.165), (-0.355, 0.875, 0.110)]
grid = [[form.verts.new((w * u, y + 0.13 * w / 0.2 * abs(u) ** 2.2, z)) for u in [k / 4 - 1 for k in range(9)]] for y, z, w in path]
for a, b in zip(grid, grid[1:]):
    for k in range(8):
        form.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
keep("body", form, lambda q: CREAM if abs(q.x) < 0.052 and q.y < -0.3 else MINT, True, 1, 0.022)
tube("body", [(0, -0.37, 0.30), (0, -0.385, 0.60), (0, -0.335, 0.90)], [0.05, 0.045, 0.035], BLACK, 10)
box("body", (0, -0.452, 0.565), (0.030, 0.008, 0.030), STEEL)
# Mudguards and fork.
for at, begin, end, wide in ((FRONT, 0.10, 0.72, 0.068), (REAR, 0.12, 0.62, 0.075)):
    form = bmesh.new()
    rows = []
    for k in range(11):
        a = math.pi * (begin + (end - begin) * k / 10) if at is REAR else math.pi * (0.24 + 0.68 * k / 10)
        r = RADIUS + 0.028
        rows.append([form.verts.new(at + Vector((wide * u, C(a) * (r - 0.032 * u * u) * (1 if at is REAR else -1), S(a) * (r - 0.032 * u * u)))) for u in (-1, -0.6, 0, 0.6, 1)])
    for a, b in zip(rows, rows[1:]):
        for k in range(4):
            form.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    keep("body", form, MINT if at is FRONT else BLACK, True, 1, 0.010)
for side in (-1, 1):
    tube("body", [FRONT + Vector((side * 0.062, 0, 0)), FRONT + Vector((side * 0.062, 0.07, 0.20)), (side * 0.045, -0.44, 0.52)], [0.016, 0.018, 0.018], STEEL)
    tube("body", [REAR + Vector((side * 0.066, 0, 0)), REAR + Vector((side * 0.080, -0.12, 0.05)), (side * 0.07, 0.22, 0.30)], [0.018, 0.022, 0.026], BLACK)
    tube("body", [REAR + Vector((side * 0.07, 0.03, 0.02)), (side * 0.10, 0.50, 0.45)], [0.020, 0.020], RED)
    ball("body", (side * 0.105, -0.425, 0.70), (0.022, 0.020, 0.026), AMBER, 10)
    ball("body", (side * 0.098, 0.735, 0.615), (0.018, 0.022, 0.018), AMBER, 10)
box("body", (0, 0.795, 0.630), (0.050, 0.014, 0.020), RED)
box("body", (0, 0.800, 0.520), (0.075, 0.004, 0.045), LIGHT)
tube("body", [(0, 0.70, 0.60), (0, 0.79, 0.52)], 0.012, BLACK)
tube("body", [(-0.115, 0.44, 0.745), (-0.115, 0.68, 0.80), (0, 0.76, 0.81), (0.115, 0.68, 0.80), (0.115, 0.44, 0.745)], 0.012, STEEL)
# --- The handlebar ------------------------------------------------------------------------
loft("bar", [(-0.455, 0.935, 0.045, 0.040), (-0.43, 0.94, 0.090, 0.066), (-0.36, 0.955, 0.108, 0.070), (-0.29, 0.965, 0.085, 0.050), (-0.26, 0.965, 0.040, 0.025)], MINT)
ball("bar", (0, -0.440, 0.937), (0.062, 0.030, 0.052), LIGHT)
box("bar", (0, -0.305, 1.012), (0.050, 0.035, 0.006), BLACK, 0.35)
for side in (-1, 1):
    tube("bar", [(side * 0.07, -0.345, 0.965), (side * 0.17, -0.345, 0.985), (side * 0.345, -0.315, 0.990)], [0.018, 0.013, 0.013], STEEL)
    tube("bar", [(side * 0.215, -0.338, 0.989), (side * 0.335, -0.317, 0.990), (side * 0.35, -0.314, 0.990)], [0.0195, 0.0195, 0.023], BLACK, 10)
    tube("bar", [(side * 0.17, -0.365, 0.985), (side * 0.24, -0.395, 0.975), (side * 0.32, -0.385, 0.970)], [0.007, 0.006, 0.007], STEEL, 6)
    tube("bar", [(side * 0.16, -0.345, 0.99), (side * 0.20, -0.36, 1.10), (side * 0.235, -0.365, 1.14)], 0.006, BLACK, 6)
    ball("bar", (side * 0.255, -0.365, 1.165), (0.052, 0.014, 0.036), BLACK, 14)
    ball("bar", (side * 0.255, -0.357, 1.165), (0.045, 0.010, 0.030), (0.45, 0.60, 0.70), 14)
wheel("wheel_front", FRONT)
wheel("wheel_rear", REAR)
# --- The helmet: an open one, seen from the joint of the head -----------------------------
form = bmesh.new()
bmesh.ops.create_uvsphere(form, u_segments=26, v_segments=16, radius=1)
bmesh.ops.transform(form, matrix=Matrix.Translation((0, 0.012, 0.088)) @ Matrix.Diagonal((0.122, 0.148, 0.138, 1)), verts=form.verts)
gone = [f for f in form.faces if (q := f.calc_center_median()).z < (0.085 if q.y < -0.045 else 0.005 + 0.40 * max(0.0, -q.y - 0.01))]
bmesh.ops.delete(form, geom=gone, context="FACES")
keep("helmet", form, lambda q: CREAM if abs(q.x) < 0.030 else MINT, True, 0, 0.018)
form = bmesh.new()
rows = [[form.verts.new((0.128 * S(a) * (1 + 0.02 * r), 0.012 - (0.150 + 0.028 * r) * C(a), 0.098 - 0.012 * r)) for a in [math.radians(d) for d in range(-52, 53, 13)]] for r in range(3)]
for a, b in zip(rows, rows[1:]):
    for k in range(8):
        form.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
keep("helmet", form, BLACK, True, 1, 0.007)
for side in (-1, 1):
    tube("helmet", [(side * 0.112, 0.0, 0.03), (side * 0.085, -0.035, -0.035), (0, -0.055, -0.062)], 0.0065, BLACK, 6)

total = 0
shiny = bpy.data.materials.new("scooty")
for name, parts in pieces.items():
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = parts[0]
    obj.name = obj.data.name = name
    obj.data.materials.clear()
    obj.data.materials.append(shiny)
    for face in obj.data.polygons:
        face.material_index = 0
    at = {"wheel_front": FRONT, "wheel_rear": REAR, "bar": Vector((0, -0.34, 0.93))}.get(name)
    if at:
        obj.data.transform(Matrix.Translation(-at))
        obj.location = at
    obj.data.calc_loop_triangles()
    total += len(obj.data.loop_triangles)
    print("PART", name, len(obj.data.loop_triangles))
print("TRIANGLES", total)
bpy.ops.export_scene.gltf(filepath=ARGS[0], export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
if len(ARGS) > 1:
    shiny.use_nodes = True
    tree = shiny.node_tree
    shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    color = tree.nodes.new("ShaderNodeVertexColor")
    tree.links.new(color.outputs[0], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = 0.35
    bpy.data.objects["helmet"].location = (0, -0.1, 1.45)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.world = bpy.data.worlds.new("w")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.55, 0.65, 1)
    lamp = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    lamp.data.energy, lamp.rotation_euler = 3.0, (0.7, -0.6, 0.2)
    bpy.context.collection.objects.link(lamp)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = 900, 700
    cam.location = (-2.6, -1.9, 1.5)
    cam.rotation_euler = (Vector((0, 0.05, 0.72)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = ARGS[1]
    bpy.ops.render.render(write_still=True)
