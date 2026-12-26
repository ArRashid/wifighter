"""Builds one marcher of the Dandi March crowd from MakeHuman (CC0) parts, in white khadi.

blender -b --python marchers.py -- <out folder> <number> [picture size, 512]
Writes <number>.npz (points, weights, movements) and <number>.png (painted with soft light).
With CROWD=fans or CROWD=press it builds somebody of casts.py instead.
Needs the MPFB add-on and the MakeHuman system assets, like `assets/studio/build/people.py`.
"""
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "..", "studio", "build")]
import casts  # noqa: E402
import gait  # noqa: E402
import people as p  # noqa: E402

BONES = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head"] + [
    f"{name}_{side}" for side in "lr" for name in ("clavicle", "upperarm", "lowerarm", "hand", "thigh", "calf", "foot", "ball")]
KHADI, CREAM, GREY = (0.80, 0.77, 0.69), (0.74, 0.68, 0.55), (0.66, 0.65, 0.61)
OLD_M, MID_M, YOUNG_M = "old_caucasian_male", "middleage_caucasian_male", "young_caucasian_male"
OLD_F, MID_F, YOUNG_F = "old_caucasian_female", "middleage_caucasian_female", "young_caucasian_female"
#: looks: MakeHuman values. face: targets. wear: kurta or bare chest with shawl, dhoti or trousers, sari.
CAST = [
    dict(male=1, age=0.62, weight=0.42, muscle=0.5, height=0.55, skin=MID_M, tone=(0.60, 0.42, 0.31), wear="kurta", legs="dhoti", cap=1,
         moustache=(0.036, 0.0075), hair=(0.03, 0.028, 0.026), how=dict(arms="swing"),
         face={"nose/nose-scale-horiz-incr": 0.5, "head/head-square": 0.5}),
    dict(male=1, age=0.93, weight=0.28, muscle=0.35, height=0.45, skin=OLD_M, tone=(0.52, 0.35, 0.25), wear="kurta", legs="dhoti", cap=1, shawl=1,
         moustache=(0.040, 0.0095), hair=(0.62, 0.61, 0.59), cloth=CREAM, how=dict(arms="stick", bent=11, sway=0.8, lift=0.85),
         face={"nose/nose-hump-incr": 0.7, "head/head-oval": 0.6}),
    dict(male=0, age=0.52, weight=0.5, muscle=0.4, height=0.5, skin=MID_F, tone=(0.66, 0.47, 0.36), wear="sari", border=(0.05, 0.16, 0.32), veil=1,
         hair=(0.02, 0.018, 0.016), how=dict(arms="swing", sway=0.75, lift=0.6), face={"head/head-round": 0.5}),
    dict(male=1, age=0.48, weight=0.36, muscle=0.55, height=0.72, skin=YOUNG_M, tone=(0.44, 0.29, 0.21), wear="kurta", legs="trousers", cap=1,
         hair=(0.02, 0.018, 0.016), how=dict(arms="flag"), face={"head/head-rectangular": 0.6, "chin/chin-width-incr": 0.4}),
    dict(male=1, age=0.7, weight=0.82, muscle=0.4, height=0.42, skin=OLD_M, tone=(0.68, 0.49, 0.37), wear="kurta", legs="dhoti", cap=1, glasses=1,
         hair=(0.3, 0.29, 0.28), how=dict(arms="swing", sway=1.15, lift=0.8), face={"head/head-round": 0.9, "nose/nose-volume-incr": 0.5}),
    dict(male=0, age=0.86, weight=0.45, muscle=0.35, height=0.36, skin=OLD_F, tone=(0.52, 0.36, 0.27), wear="sari", border=(0.36, 0.05, 0.06), veil=1,
         hair=(0.55, 0.54, 0.53), cloth=GREY, how=dict(arms="stick", bent=9, sway=0.7, lift=0.55), face={"head/head-oval": 0.5}),
    dict(male=1, age=0.45, weight=0.45, muscle=0.6, height=0.6, skin=YOUNG_M, tone=(0.62, 0.43, 0.32), wear="kurta", legs="trousers", cap=0,
         moustache=(0.028, 0.005), hair=(0.018, 0.016, 0.014), cloth=CREAM, how=dict(arms="cheer"), face={"head/head-triangular": 0.5}),
    dict(male=1, age=0.76, weight=0.36, muscle=0.5, height=0.6, skin=OLD_M, tone=(0.40, 0.26, 0.19), wear="bare", legs="dhoti", cap=1, shawl=1,
         moustache=(0.034, 0.008), hair=(0.35, 0.34, 0.33), how=dict(arms="swing", bent=4), face={"nose/nose-scale-horiz-incr": 0.8}),
    dict(male=0, age=0.5, weight=0.38, muscle=0.45, height=0.6, skin=YOUNG_F, tone=(0.50, 0.33, 0.24), wear="sari", border=(0.62, 0.30, 0.04), veil=0,
         hair=(0.018, 0.016, 0.014), how=dict(arms="cheer", sway=0.8, lift=0.62), face={"head/head-invertedtriangular": 0.4}),
    dict(male=1, age=0.58, weight=0.55, muscle=0.6, height=0.66, skin=MID_M, tone=(0.56, 0.39, 0.29), wear="kurta", legs="dhoti", cap=1, vest=(0.30, 0.25, 0.19),
         beard=1, hair=(0.06, 0.055, 0.05), how=dict(arms="swing", sway=1.1), face={"chin/chin-width-incr": 0.6}),
]
ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, ME = os.path.abspath(ARGS[0]), int(ARGS[1])
SIZE = int(ARGS[2]) if len(ARGS) > 2 else 512
WHO = casts.SETS.get(os.environ.get("CROWD"), CAST)[ME]
S = math.sin


class Marcher:
    def __init__(self):
        info = p.TargetService.get_default_macro_info_dict()
        info.update(gender=WHO["male"], age=WHO["age"], weight=WHO["weight"], muscle=WHO["muscle"], height=WHO["height"],
                    race={"caucasian": 0.6, "asian": 0.22, "african": 0.18})
        self.body = p.HumanService.create_human(macro_detail_dict=info)
        for name, amount in WHO["face"].items():
            p.TargetService.load_target(self.body, p.LocationService.get_mpfb_data("targets") + f"/{name}.target.gz", weight=amount, name=name)
        p.TargetService.bake_targets(self.body)
        self.rig = p.HumanService.add_builtin_rig(self.body, "game_engine")
        p.HumanService.set_character_skin(f"{p.DATA}/skins/{WHO['skin']}/{WHO['skin']}.mhmat", self.body, skin_type="MAKESKIN")
        p.tint(self.body, tuple(c * 1.35 for c in WHO["tone"]), 0.8)
        self.eyes = p.HumanService.add_mhclo_asset(f"{p.DATA}/eyes/low-poly/low-poly.mhclo", self.body, asset_type="Eyes", subdiv_levels=0, material_type="MAKESKIN")
        bpy.context.view_layer.update()
        self.rest = {b.name: b.head_local.copy() for b in self.rig.data.bones}
        self.size = self.rest["head"].z / 1.51
        self.points = [v.co.copy() for v in self.body.data.vertices]
        self.groups = {g.name: g.index for g in self.body.vertex_groups}
        self.high, self.low, self.solid = [], [], []
        points = [self.eyes.matrix_world @ v.co for v in self.eyes.data.vertices]
        self.eye = sum(points, Vector()) / len(points)
        self.apart = max(q.x for q in points) - 0.014 * self.size
        self.hips = self.rest["pelvis"].z
        self.waist = self.hips + 0.13 * self.size
        self.knee = self.rest["calf_l"].z
        self.wide = self.rest["upperarm_l"].x

    def inside(self, name):
        k = self.groups[name]
        return {v.index for v in self.body.data.vertices if any(g.group == k and g.weight > 0.5 for g in v.groups)}

    def cut(self, name, group, keep, away, fine=0, folds=None, planes=()):
        """A piece of the body or of its cloth helpers. away(point, normal) -> metres outward.
        planes: (point, direction) pairs; what lies beyond them is cut off in a clean line."""
        chosen = self.inside(group)
        obj = p.link(self.body.copy())
        obj.data = self.body.data.copy()
        obj.name = name
        for m in list(obj.modifiers):
            obj.modifiers.remove(m)
        if obj.data.shape_keys:
            obj.shape_key_clear()
        form = bmesh.new()
        form.from_mesh(obj.data)
        form.verts.ensure_lookup_table()
        bmesh.ops.delete(form, geom=[f for f in form.faces if not all(v.index in chosen for v in f.verts) or not keep(f.calc_center_median())], context="FACES")
        bmesh.ops.delete(form, geom=[v for v in form.verts if not v.link_faces], context="VERTS")
        form.normal_update()
        for at, way in planes:
            bmesh.ops.bisect_plane(form, geom=form.verts[:] + form.edges[:] + form.faces[:], plane_co=at, plane_no=way, clear_outer=True, dist=1e-5)
        form.normal_update()
        if not callable(away):
            much = away
            away = lambda q, n: much
        for v, way in [(v, v.normal * away(v.co, v.normal)) for v in form.verts]:
            v.co += way
        form.to_mesh(obj.data)
        form.free()
        for face in obj.data.polygons:
            face.use_smooth = True
        self.add(obj, fine, folds)
        return obj

    def add(self, obj, fine=0, folds=None, bone=None, only_high=False, share=1.0):
        """Registers a piece: the fine one gives the picture, the plain one is later made small."""
        bpy.context.view_layer.update()
        if bone:
            obj.data.transform(obj.matrix_world)
            obj.parent = None
            obj.matrix_world = Matrix()
            obj.vertex_groups.clear()
            obj.vertex_groups.new(name=bone).add(range(len(obj.data.vertices)), 1.0, "REPLACE")
        obj["share"] = share
        if not only_high:
            low = p.link(obj.copy())
            low.data = obj.data.copy()
            low["share"] = share
            self.low.append(low)
        if fine:
            form = bmesh.new()
            form.from_mesh(obj.data)
            bmesh.ops.subdivide_edges(form, edges=form.edges, cuts=fine, use_grid_fill=True, smooth=0.6)
            form.normal_update()
            if folds:
                for v, way in [(v, v.normal * folds(v.co)) for v in form.verts]:
                    v.co += way
            form.to_mesh(obj.data)
            form.free()
            for face in obj.data.polygons:
                face.use_smooth = True
        self.high.append(obj)
        return obj

    @staticmethod
    def bright_eyes(material):
        """The eyes lie deep and in shadow; they must stay readable from afar."""
        tree = material.node_tree
        shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
        if shader.inputs["Base Color"].links:
            tree.links.new(shader.inputs["Base Color"].links[0].from_socket, shader.inputs["Emission Color"])
            shader.inputs["Emission Strength"].default_value = 0.45
        return material

    def trim(self, obj, *planes):
        """Takes away what another piece covers, only for the picture: two layers in one place give stains."""
        form = bmesh.new()
        form.from_mesh(obj.data)
        for at, way in planes:
            bmesh.ops.bisect_plane(form, geom=form.verts[:] + form.edges[:] + form.faces[:], plane_co=at, plane_no=way, clear_outer=True, dist=1e-5)
        form.to_mesh(obj.data)
        form.free()

    def dress(self, obj, material):
        for thing in (obj, self.low[-1]):
            thing.data.materials.clear()
            thing.data.materials.append(material)
            for face in thing.data.polygons:
                face.material_index = 0


UP, DOWN = Vector((0, 0, 1)), Vector((0, 0, -1))


def level(h, way):
    return Vector((0, 0, h)), way


def slope(me, steep, value, way):
    """The line (x / wide) * steep - (z - waist) / (shoulder - waist) = value as a plane."""
    high = me.rest["upperarm_l"].z - me.waist
    normal = Vector((steep / me.wide, 0, -1 / high)).normalized()
    return Vector((0, 0, me.waist - value * high)), normal * way


def cloth(name, color, border=None):
    """Hand-woven: small knots and uneven threads."""
    material = p.plain(name, color, 0.95)
    tree = material.node_tree
    shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    place = tree.nodes.new("ShaderNodeNewGeometry")
    grain = tree.nodes.new("ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value = 38
    grain.inputs["Detail"].default_value = 6
    ramp = tree.nodes.new("ShaderNodeMix")
    ramp.data_type = "RGBA"
    ramp.inputs["A"].default_value = (*[c * 0.86 for c in color], 1)
    ramp.inputs["B"].default_value = (*[min(1, c * 1.10) for c in color], 1)
    tree.links.new(place.outputs["Position"], grain.inputs["Vector"])
    tree.links.new(grain.outputs["Fac"], ramp.inputs["Factor"])
    tree.links.new(ramp.outputs["Result"], shader.inputs["Base Color"])
    return material


def around(q, x=0.0, y=-0.02):
    return math.atan2(q.x - x, -(q.y - y))


def crumple(size, much, seed=0.0):
    """Soft folds that hang down."""
    def give(q):
        a = noise.noise(Vector((q.x * 17 / size, q.y * 17 / size, q.z * 4.5 / size + seed)))
        b = noise.noise(Vector((q.x * 34 / size + 7, q.y * 34 / size, q.z * 11 / size + seed)))
        return (a * 1.3 + b * 0.6) * much
    return give


def pleats(size, count, much, top, low):
    """Folds around the body that open towards the hem."""
    rough = crumple(size, much * 0.5, 3.0)

    def give(q):
        fall = min(1.0, max(0.0, (top - q.z) / (top - low)))
        a = around(q)
        return rough(q) + much * (0.25 + 0.75 * fall) * 1.25 * S(a * count + 1.6 * S(a * 2) + 1.2 * noise.noise(Vector((q.x * 6, q.y * 6, 0))))
    return give


def kurta(me, material):
    z = me.size
    wrist = me.rest["hand_l"].x - 0.035 * z
    top = me.rest["neck_01"].z - 0.012 * z
    belly = 0.012 * z

    def loose(q, n):
        arm = max(0.0, min(1.0, (abs(q.x) - me.wide * 0.95) / (0.25 * z)))
        low = max(0.0, min(1.0, (me.rest["spine_03"].z - q.z) / (0.3 * z)))
        return belly * (0.35 + 1.15 * low * (1 - arm)) + arm * 0.012 * z
    # The upper part and the sleeves.
    shirt = me.cut("kurta", "helper-tights", lambda c: c.z > me.waist - 0.15 * z and abs(c.x) < wrist + 0.08 * z and c.z < top + 0.08 * z and (abs(c.x) < me.wide * 1.05 or c.z > me.knee + 0.2 * z),
                   loose, 2, crumple(z, 0.0075 * z, ME),
                   (level(me.waist - 0.05 * z, DOWN), level(top, UP), (Vector((wrist, 0, 0)), Vector((1, 0, 0))), (Vector((-wrist, 0, 0)), Vector((-1, 0, 0)))))
    me.dress(shirt, material)
    # Below the belt it hangs free, over the legs to the knee.
    hem = me.knee + 0.045 * z
    tail = me.cut("kurta tail", "helper-skirt", lambda c: c.z > hem - 0.1 * z, lambda q, n: 0.0125 * z + 0.030 * z * max(0.0, me.waist - q.z) / 0.5, 2,
                  pleats(z, 9, 0.0085 * z, me.waist, hem), (level(hem, DOWN), level(me.waist - 0.015 * z, UP)))
    me.dress(tail, material)
    me.trim(tail, level(me.waist - 0.052 * z, UP))
    for obj in me.high:
        if obj.name.startswith(("legs", "fall")):
            me.trim(obj, level(hem + 0.02 * z, UP))
    line = p.plain("button line", tuple(c * 0.72 for c in KHADI), 0.9)
    points = []
    for k in range(9):
        h = top - 0.03 * z - k * 0.027 * z
        spot = front(shirt, 0.004, h)
        if spot:
            points.append(spot + Vector((0, -0.002, 0)))
    if len(points) > 2:
        me.add(tube("line", points, [0.0028] * len(points), line), bone="spine_03", only_high=True)


def shirt(me, material):
    """Ends at the hips, sleeves turned up to the middle of the forearm; tie and press card on it."""
    z = me.size
    sleeve = me.rest["lowerarm_l"].x + 0.09 * z
    top, hem = me.rest["neck_01"].z - 0.008 * z, me.hips - 0.045 * z

    def loose(q, n):
        low = max(0.0, min(1.0, (me.rest["spine_03"].z - q.z) / (0.3 * z)))
        return 0.012 * z * (0.45 + 0.9 * low) if abs(q.x) < me.wide else 0.011 * z
    body = me.cut("shirt", "helper-tights", lambda c: c.z > hem - 0.08 * z and abs(c.x) < sleeve + 0.08 * z and c.z < top + 0.08 * z and (abs(c.x) < me.wide * 1.05 or c.z > me.waist),
                  loose, 2, crumple(z, 0.0075 * z, ME),
                  (level(hem, DOWN), level(top, UP), (Vector((sleeve, 0, 0)), Vector((1, 0, 0))), (Vector((-sleeve, 0, 0)), Vector((-1, 0, 0)))))
    me.dress(body, material)
    for obj in me.high:
        if obj.name.startswith("legs"):
            me.trim(obj, level(hem + 0.02 * z, UP))
    if WHO.get("tie"):
        spots = [front(body, 0, top - 0.02 * z - k * 0.035 * z) for k in range(9)]
        spots = [q + Vector((0, -0.004, 0)) for q in spots if q]
        me.add(tube("tie", spots, [0.011 * z] + [0.012 * z + 0.0016 * z * k for k in range(len(spots) - 2)] + [0.004 * z], p.plain("tie", WHO["tie"], 0.7), 1), bone="spine_03", only_high=True)


def card(me):
    """A blank press card on a ribbon."""
    z = me.size
    things = [o for o in me.high if o.name.split(".")[0] in ("vest", "shirt", "kurta")]
    at = lambda x, h: min((q for q in (front(o, x, h) for o in things) if q), key=lambda q: q.y, default=None)
    ribbon = p.plain("ribbon", (0.05, 0.16, 0.50), 0.8)
    neck, low = me.rest["neck_01"].z, me.waist + 0.05 * z
    for side in (-1, 1):
        points = [at(side * 0.055 * z * (1 - k / 6), neck - 0.03 * z + (low + 0.05 * z - neck + 0.03 * z) * k / 6) for k in range(7)]
        points = [q + Vector((0, -0.004, 0)) for q in points if q]
        me.add(tube("ribbon", points, [0.005 * z] * len(points), ribbon, 1), bone="spine_02", only_high=True)
    spot = at(0, low) + Vector((0, -0.012 * z, 0))
    me.add(box("card", spot, (0.036 * z, 0.004 * z, 0.05 * z), p.plain("card", (0.86, 0.85, 0.80), 0.6)), bone="spine_02", share=1.5)
    me.add(box("photo", spot + Vector((0, -0.005 * z, 0.012 * z)), (0.016 * z, 0.001, 0.018 * z), p.plain("photo", (0.10, 0.16, 0.26), 0.6)), bone="spine_02", only_high=True)


def box(name, at, half, material, turn=None):
    """Half lengths; `turn` is a rotation matrix."""
    mesh = bpy.data.meshes.new(name)
    form = bmesh.new()
    bmesh.ops.create_cube(form, size=2)
    form.to_mesh(mesh)
    form.free()
    mesh.materials.append(material)
    obj = p.link(bpy.data.objects.new(name, mesh))
    obj.matrix_world = Matrix.LocRotScale(Vector(at), turn, Vector(half))
    return obj


def front(obj, x, z, back=False):
    way = Vector((0, -1 if back else 1, 0))
    ok, place, _n, _k = obj.ray_cast(Vector((x, 0, z)) - way * 2, way)
    return place if ok else None


def tube(name, points, widths, material, sides=2):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = 1.0
    curve.bevel_resolution = sides
    line = curve.splines.new("POLY")
    line.points.add(len(points) - 1)
    for q, place, width in zip(line.points, points, widths):
        q.co = (*place, 1)
        q.radius = width
    curve.use_fill_caps = True
    obj = p.link(bpy.data.objects.new(name, curve))
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(obj)
    obj = p.link(bpy.data.objects.new(name, mesh))
    mesh.materials.clear()
    mesh.materials.append(material)
    for face in mesh.polygons:
        face.use_smooth = True
    return obj


def legs(me, material, long):
    """Dhoti: wide around each thigh, narrow below the knee, bare calves. Trousers: to the ankle."""
    z = me.size
    low = me.knee - 0.19 * z if long == "dhoti" else me.rest["foot_l"].z + 0.035 * z
    axis = {s: (me.rest[f"thigh_{s}"], me.rest[f"calf_{s}"], me.rest[f"foot_{s}"]) for s in "lr"}

    def wide(q, n):
        if long == "dhoti":
            return z * (0.016 + 0.022 * max(0.0, 1 - abs(q.z - me.knee - 0.06 * z) / (0.24 * z)))
        return z * (0.014 + 0.013 * max(0.0, min(1.0, (me.knee + 0.1 * z - q.z) / (0.3 * z))))

    def folds(q):
        s = "l" if q.x > 0 else "r"
        a, b = (axis[s][0], axis[s][1]) if q.z > me.knee else (axis[s][1], axis[s][2])
        t = (a.z - q.z) / max(0.01, a.z - b.z)
        middle = a.lerp(b, t)
        turn = around(q, middle.x, middle.y)
        slant = q.z * (16 if long == "dhoti" else 3) / z
        return crumple(z, 0.008 * z, ME + 9)(q) + (0.0075 if long == "dhoti" else 0.004) * z * S(turn * (7 if long == "dhoti" else 5) + slant)
    obj = me.cut("legs", "helper-tights", lambda c: low - 0.08 * z < c.z < me.waist and abs(c.x) < me.wide * 1.7, wide, 2, folds, (level(low, DOWN),))
    me.dress(obj, material)
    if long == "dhoti":
        # The gathered end that hangs between the legs.
        form = bmesh.new()
        rows, cols = 7, 7
        top, bottom = me.hips + 0.02 * z, low + 0.02 * z
        grid = []
        for r in range(rows):
            t = r / (rows - 1)
            row = []
            for c in range(cols):
                x = (c / (cols - 1) - 0.5) * (0.06 + 0.075 * t) * z
                y = -0.135 * z + 0.015 * z * t + 0.012 * z * S(c * math.pi)
                row.append(form.verts.new((x, y + (0.012 * z if c % 2 else 0), top + (bottom - top) * t - 0.02 * z * abs(c / 3 - 1) * t)))
            grid.append(row)
        for r in range(rows - 1):
            for c in range(cols - 1):
                form.faces.new((grid[r][c], grid[r + 1][c], grid[r + 1][c + 1], grid[r][c + 1]))
        mesh = bpy.data.meshes.new("fall")
        form.to_mesh(mesh)
        form.free()
        fall = p.link(bpy.data.objects.new("fall", mesh))
        for name in ("pelvis", "thigh_l", "thigh_r"):
            fall.vertex_groups.new(name=name)
        for v in mesh.vertices:
            t = (top - v.co.z) / (top - bottom)
            side = min(1.0, max(0.0, v.co.x / (0.06 * z) + 0.5))
            hold = 1 - 0.75 * min(1.0, t * 1.4)
            for name, weight in (("pelvis", hold), ("thigh_l", (1 - hold) * side), ("thigh_r", (1 - hold) * (1 - side))):
                fall.vertex_groups[name].add([v.index], weight, "REPLACE")
        for face in mesh.polygons:
            face.use_smooth = True
        me.add(fall)
        me.dress(fall, material)


def sari(me, material, border):
    z = me.size
    hem = me.rest["foot_l"].z + 0.035 * z
    top = me.rest["neck_01"].z - 0.03 * z
    blouse = me.cut("blouse", "helper-tights", lambda c: me.waist - 0.03 * z < c.z < top + 0.08 * z and abs(c.x) < me.wide + 0.25 * z, 0.004 * z, 1, crumple(z, 0.004 * z),
                    (level(top, UP), (Vector((me.wide + 0.13 * z, 0, 0)), Vector((1, 0, 0))), (Vector((-me.wide - 0.13 * z, 0, 0)), Vector((-1, 0, 0)))))
    me.dress(blouse, cloth("blouse", tuple(c * 0.86 for c in KHADI)))
    skirt = me.cut("skirt", "helper-skirt", lambda c: c.z > hem - 0.1 * z, lambda q, n: 0.012 * z + 0.012 * z * max(0.0, (me.waist - q.z)), 2,
                   pleats(z, 11, 0.011 * z, me.waist, hem), (level(hem, DOWN),))
    me.dress(skirt, material)
    edge = me.cut("skirt edge", "helper-skirt", lambda c: hem - 0.1 * z < c.z < hem + 0.2 * z, lambda q, n: 0.0135 * z + 0.012 * z * max(0.0, me.waist - q.z), 2,
                  pleats(z, 11, 0.011 * z, me.waist, hem), (level(hem, DOWN), level(hem + 0.06 * z, UP)))
    me.dress(edge, border)
    me.low.pop()
    # The end of the sari goes from the right hip over the breast and the left shoulder.
    high = me.rest["upperarm_l"].z
    line = lambda c: (c.x / me.wide) * 1.05 - (c.z - me.waist) / (high - me.waist)
    over = lambda q, n: z * (0.017 + 0.006 * S(q.z * 30))
    on = lambda c: me.waist - 0.05 * z < c.z < top + 0.08 * z and -me.wide * 1.0 < c.x < me.wide * 1.7
    ends = (level(top + 0.004 * z, UP), (Vector((me.wide * 1.2, 0, 0)), Vector((1, 0, 0))))
    cover = me.cut("pallu", "helper-tights", lambda c: on(c) and line(c) > -1.2, over, 2, crumple(z, 0.008 * z, 5), (*ends, slope(me, 1.05, -0.78, -1)))
    me.dress(cover, material)
    trim = me.cut("pallu edge", "helper-tights", lambda c: on(c) and -1.2 < line(c) < -0.2, lambda q, n: over(q, n) + 0.002 * z, 2, crumple(z, 0.008 * z, 5),
                  (*ends, slope(me, 1.05, -0.80, -1), slope(me, 1.05, -0.64, 1)))
    me.dress(trim, border)
    me.low.pop()


def shawl(me, material, border):
    """Over the left shoulder, across the back and the chest."""
    z = me.size
    top = me.rest["neck_01"].z + 0.005 * z
    high = me.rest["upperarm_l"].z
    line = lambda c: (c.x / me.wide) * 0.9 - (c.z - me.waist) / (high - me.waist)
    on = lambda c: me.waist - 0.15 * z < c.z < top + 0.08 * z and -me.wide * 1.0 < c.x < me.wide * 2.2 and (abs(c.x) < me.wide or c.z > me.waist)
    ends = (level(top, UP), level(me.waist - 0.07 * z, DOWN), (Vector((me.wide * 1.6, 0, 0)), Vector((1, 0, 0))))
    away = 0.027 * z if WHO["wear"] == "kurta" else 0.014 * z
    band = me.cut("shawl", "helper-tights", lambda c: on(c) and -0.9 < line(c) < 1.4, away, 2, crumple(z, 0.013 * z, 2), (*ends, slope(me, 0.9, -0.45, -1), slope(me, 0.9, 0.95, 1)))
    me.dress(band, material)
    trim = me.cut("shawl edge", "helper-tights", lambda c: on(c) and -0.9 < line(c) < 0.1, away + 0.002 * z, 2, crumple(z, 0.013 * z, 2), (*ends, slope(me, 0.9, -0.46, -1), slope(me, 0.9, -0.38, 1)))
    me.dress(trim, border)
    me.low.pop()


def head(me):
    z = me.size
    skin = next(m for m in me.body.data.materials)
    eye = me.eye
    hair = p.plain("hair", WHO["hair"], 0.8)
    brow = p.plain("brow", tuple(min(0.5, c * 1.1 + 0.01) for c in WHO["hair"]), 0.9)
    face = front(me.body, 0, eye.z).y
    # Hair is a close cap of its own: loose strands would need see-through pictures.
    back = lambda c: (c.y - face) / (0.20 * z)
    line = eye.z + (0.072 if WHO["male"] else 0.066) * z

    def hairy(c):
        if c.z < me.rest["head"].z + 0.01 * z:
            return False
        if back(c) < 0.52:
            return c.z > line - 0.018 * z * max(0.0, abs(c.x) / (0.07 * z) - 0.5) - max(0.0, back(c) - 0.36) * 0.35 * z
        if abs(c.x) > 0.066 * z and c.z < eye.z + 0.018 * z and back(c) < 0.66:
            return False
        return c.z > eye.z - 0.065 * z
    rough = lambda q: 0.0035 * z * S(around(q, 0, eye.y + 0.09 * z) * 60 + 9 * noise.noise(q * 30)) * 0.6 + 0.004 * z * noise.noise(q * 45)
    top = me.cut("hair", "body", hairy, lambda q, n: z * (0.007 if WHO.get("cap") else 0.011 + 0.006 * max(0.0, n.z)), 2, rough)
    me.dress(top, hair)
    for side in (-1, 1):
        points, widths = [], []
        for k in range(7):
            t = k / 6
            x = side * (0.013 + 0.042 * t) * z
            h = eye.z + (0.0185 + 0.0075 * S(math.pi * min(1, t * 1.15) * 0.75)) * z
            spot = front(me.body, x, h)
            points.append(spot + Vector((0, 0.0005, 0)))
            widths.append((0.0046 if WHO["male"] else 0.0032) * z * (1 - 0.75 * t ** 2) * (0.7 if k == 0 else 1))
        me.add(tube("brow", points, widths, brow), bone="head", only_high=True)
        # Dark lids make the eyes readable from far away.
        rim = [front(me.body, side * (me.apart + dx * z), eye.z + dz * z) for dx, dz in ((-0.013, 0.001), (-0.006, 0.0065), (0.002, 0.0075), (0.010, 0.005), (0.015, 0.0))]
        me.add(tube("lid", rim, [0.0008 * z, 0.0012 * z, 0.0013 * z, 0.0012 * z, 0.0008 * z], p.plain("lid", (0.03, 0.02, 0.015), 0.8)), bone="head", only_high=True)
    nose = min((front(me.body, 0, eye.z - k * 0.002) for k in range(8, 32)), key=lambda q: q.y)
    base = nose.z - 0.0165 * z
    if "moustache" in WHO or WHO.get("beard"):
        width, thick = WHO.get("moustache", (0.034, 0.007))
        points, widths = [], []
        for k in range(-6, 7):
            t = k / 6
            points.append(front(me.body, t * width * z, base - abs(t) ** 1.5 * 0.010 * z) + Vector((0, -0.002, 0)))
            widths.append(thick * z * (1 - abs(t) ** 3 * 0.75) * (0.8 if k == 0 else 1))
        me.add(tube("moustache", points, widths, brow), bone="head", share=0.25)
    if WHO.get("beard"):
        mouth = base - 0.026 * z
        def bearded(c):
            side = abs(c.x) / (0.075 * z)
            if back(c) > 0.62 or c.z < mouth - 0.068 * z:
                return False
            return c.z < mouth - 0.012 * z + max(0.0, side - 0.35) * 0.085 * z and not (abs(c.x) < 0.03 * z and c.z > mouth - 0.010 * z)
        beard = me.cut("beard", "body", bearded, lambda q, n: z * 0.007, 2, rough)
        me.dress(beard, brow)
    if not WHO["male"]:
        me.add(ball("bindi", front(me.body, 0, eye.z + 0.024 * z), (0.0052 * z, 0.0025 * z, 0.0052 * z), p.plain("bindi", (0.45, 0.01, 0.02))), bone="head", only_high=True)
        behind = front(me.body, 0, eye.z + 0.01 * z, True)
        me.add(ball("bun", behind + Vector((0, 0.022 * z, -0.02 * z)), (0.046 * z, 0.036 * z, 0.042 * z), hair), bone="head", share=0.5)
    if WHO.get("glasses"):
        frame = p.plain("frame", (0.02, 0.018, 0.015), 0.4)
        for side in (-1, 1):
            ring = [Vector((side * me.apart + math.cos(a) * 0.021 * z, front(me.body, side * me.apart, eye.z).y - 0.010 * z, eye.z - 0.002 + math.sin(a) * 0.019 * z))
                    for a in [math.tau * k / 14 for k in range(15)]]
            me.add(tube("ring", ring, [0.0018 * z] * 15, frame, 1), bone="head", only_high=True)
            me.add(tube("side", [ring[0] if side > 0 else ring[7], Vector((side * 0.077 * z, eye.y + 0.08 * z, eye.z + 0.006))], [0.002 * z] * 2, frame, 1), bone="head", only_high=True)
    if WHO.get("cap"):
        cap(me)
    if WHO.get("blind"):
        blindfold(me)
    if WHO.get("headset"):
        black = p.plain("headset", (0.02, 0.02, 0.022), 0.5)
        middle = Vector((0, me.eye.y + 0.085 * z, eye.z + 0.005 * z))
        ring = [middle + Vector((math.cos(a) * 0.092 * z, 0, S(a) * 0.128 * z)) for a in [math.pi * k / 12 for k in range(13)]]
        me.add(tube("band", ring, [0.008 * z] * 13, black, 1), bone="head", share=0.6)
        for side in (-1, 1):
            me.add(ball("ear", middle + Vector((side * 0.088 * z, 0, 0)), (0.022 * z, 0.038 * z, 0.042 * z), black), bone="head", share=0.4)
    if WHO.get("veil"):
        veil(me)


def ball(name, at, size, material):
    mesh = bpy.data.meshes.new(name)
    form = bmesh.new()
    bmesh.ops.create_uvsphere(form, u_segments=12, v_segments=8, radius=1)
    form.to_mesh(mesh)
    form.free()
    mesh.materials.append(material)
    for face in mesh.polygons:
        face.use_smooth = True
    obj = p.link(bpy.data.objects.new(name, mesh))
    obj.matrix_world = Matrix.LocRotScale(at, None, Vector(size))
    return obj


def skull(me, turn, h):
    """How far the head reaches in a direction at a height, from its middle."""
    middle = Vector((0, me.eye.y + 0.090 * me.size, h))
    way = Vector((S(turn), -math.cos(turn), 0))
    ok, place, _n, _k = me.body.ray_cast(middle + way * 0.4, -way)
    return middle, way, ((place - middle).length if ok else 0.08 * me.size)


def blindfold(me):
    """A folded cloth over both eyes, tied behind the head, its two ends flying."""
    z = me.size
    form = bmesh.new()
    sides, rows = 30, []
    for up, out in ((-0.026, 0.006), (-0.020, 0.0125), (0.0, 0.0145), (0.021, 0.0125), (0.028, 0.006)):
        row = []
        for k in range(sides):
            turn = math.tau * k / sides
            h = me.eye.z + (up - 0.002) * z + 0.012 * z * (1 + math.cos(turn)) * -0.5 + 0.010 * z
            middle, way, far = skull(me, turn, h)
            back = max(0.0, -math.cos(turn))
            narrow = 1 - 0.45 * back
            wave = 0.0022 * z * S(turn * 9 + up * 260)
            spot = middle + way * (far + out * z + wave)
            spot.z = me.eye.z + up * z * narrow + 0.006 * z * back
            row.append(form.verts.new(spot))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(sides):
            form.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    middle, way, far = skull(me, math.pi, me.eye.z)
    knot = middle + way * (far + 0.018 * z)
    for side in (-1, 1):
        strip = []
        for k in range(5):
            q = knot + Vector((side * (0.008 + 0.012 * k) * z, (0.01 + 0.032 * k) * z, (-0.018 * k - 0.004 * k * k) * z))
            half = (0.008 + 0.004 * k) * z
            strip.append((form.verts.new(q + Vector((0, 0, half))), form.verts.new(q - Vector((0, 0, half)))))
        for (a, b), (c, d) in zip(strip, strip[1:]):
            form.faces.new((a, b, d, c))
    mesh = bpy.data.meshes.new("blindfold")
    form.to_mesh(mesh)
    form.free()
    for face in mesh.polygons:
        face.use_smooth = True
    obj = p.link(bpy.data.objects.new("blindfold", mesh))
    white = cloth("blindfold", (0.84, 0.82, 0.76))
    me.add(obj, bone="head", share=1.6)
    me.dress(obj, white)
    me.add(ball("knot", knot, (0.017 * z, 0.014 * z, 0.015 * z), white), bone="head", share=0.3)


def cap(me):
    """The folded white cap: a low boat, open below, with a crease along the top."""
    z = me.size
    low = me.eye.z + 0.050 * z
    sides = 28
    form = bmesh.new()
    rows = []
    for level, (up, out) in enumerate([(0.0, 0.012), (0.030, 0.0145), (0.034, 0.0095), (0.068, 0.009), (0.086, 0.0)]):
        row = []
        for k in range(sides):
            turn = math.tau * k / sides
            middle, way, far = skull(me, turn, low + 0.004 * z)
            ahead = -way.y
            tilt = 0.016 * z * ahead
            spot = middle + way * (far + out * z)
            if level == 4:
                spot.x *= 0.22
                spot.y = middle.y + (spot.y - middle.y) * 0.90
            elif level == 3:
                spot.x *= 0.86
            lift = up * z * (1.0 + 0.10 * ahead * ahead)
            row.append(form.verts.new((spot.x, spot.y, low + tilt + lift - 0.004 * z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(sides):
            form.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    form.faces.new(rows[-1])
    bmesh.ops.triangulate(form, faces=[f for f in form.faces if len(f.verts) > 4])
    mesh = bpy.data.meshes.new("cap")
    form.to_mesh(mesh)
    form.free()
    for face in mesh.polygons:
        face.use_smooth = True
    obj = p.link(bpy.data.objects.new("cap", mesh))
    me.add(obj, bone="head", share=1.3)
    me.dress(obj, cloth("cap", (0.86, 0.85, 0.80)))


def veil(me):
    """The end of the sari over the back of the head, falling on the shoulders."""
    z = me.size
    white = cloth("veil", WHO.get("cloth", KHADI))
    edge = cloth("veil edge", WHO["border"])
    cols, rows = 13, 9
    top = me.eye.z + 0.135 * z
    low = me.rest["upperarm_l"].z + 0.005 * z
    form = bmesh.new()
    grid = []
    for r in range(rows):
        t = r / (rows - 1)
        row = []
        for c in range(cols):
            s = c / (cols - 1) * 2 - 1
            if t < 0.6:
                # An arch over the head: from the hairline to the nape.
                u = t / 0.6
                turn = math.pi - 1.92 * (1 - 0.05 * u) * s
                h = me.eye.z + (0.05 - 0.10 * u) * z
                middle, way, far = skull(me, turn, max(h, me.eye.z - 0.03 * z))
                crown = 1 - u
                spot = middle + way * (far + 0.022 * z)
                spot.z = h
            else:
                u = (t - 0.6) / 0.4
                turn = math.pi - (1.85 + 0.10 * u) * s
                middle, way, far = skull(me, turn, me.eye.z - 0.03 * z)
                out = (0.022 + 0.050 * u) * z
                spot = middle + Vector((way.x * (1 + 0.55 * u), way.y, 0)) * (far + out)
                spot.z = me.eye.z - 0.05 * z + (low - me.eye.z + 0.05 * z) * u
            row.append(form.verts.new(spot))
        grid.append(row)
    for r in range(rows - 1):
        for c in range(cols - 1):
            form.faces.new((grid[r][c], grid[r + 1][c], grid[r + 1][c + 1], grid[r][c + 1]))
    # The roof: rings that close over the crown, open at the forehead.
    before = grid[0]
    for step in range(1, 5):
        a = step / 4 * math.pi / 2
        ring = []
        for c in range(cols):
            q = before[c].co if step == 1 else None
            base = grid[0][c].co
            middle = Vector((0, me.eye.y + 0.075 * z, 0))
            flat = math.cos(a)
            spot = Vector((base.x * flat, middle.y + (base.y - middle.y) * (0.25 + 0.75 * flat if base.y < middle.y else flat), base.z + (top + 0.012 * z - base.z) * S(a)))
            ring.append(form.verts.new(spot))
        for c in range(cols - 1):
            form.faces.new((before[c], before[c + 1], ring[c + 1], ring[c]))
        before = ring
    bmesh.ops.remove_doubles(form, verts=form.verts, dist=0.002)
    bmesh.ops.recalc_face_normals(form, faces=form.faces)
    form.normal_update()
    if sum((f.calc_center_median() - Vector((0, me.eye.y + 0.09 * z, me.eye.z))).dot(f.normal) for f in form.faces) < 0:
        bmesh.ops.reverse_faces(form, faces=form.faces)
    mesh = bpy.data.meshes.new("veil")
    form.to_mesh(mesh)
    form.free()
    for face in mesh.polygons:
        face.use_smooth = True
    obj = p.link(bpy.data.objects.new("veil", mesh))
    for name in ("head", "spine_03"):
        obj.vertex_groups.new(name=name)
    for v in mesh.vertices:
        hold = min(1.0, max(0.0, (v.co.z - low) / (me.eye.z - 0.06 * z - low)))
        obj.vertex_groups["head"].add([v.index], hold, "REPLACE")
        obj.vertex_groups["spine_03"].add([v.index], 1 - hold, "REPLACE")
    rim = me.add(obj, 2, crumple(z, 0.006 * z, 4), share=1.2)
    me.dress(obj, white)
    # The coloured edge around the face.
    line = [obj.matrix_world @ v.co for v in ()]
    del rim, line, edge


def hand_line(me, s="r"):
    """Along the closed hand from the little finger to the thumb, and its middle."""
    a, b = me.rest[f"index_01_{s}"], me.rest[f"pinky_01_{s}"]
    way = (a - b).normalized()
    fingers = (me.rest[f"middle_01_{s}"] - me.rest[f"hand_{s}"]).normalized()
    palm = fingers.cross(way).normalized()
    inner = palm if (palm.x > 0) == (s == "r") else -palm
    return way, me.rest[f"middle_01_{s}"] + inner * 0.028 * me.size + fingers * 0.004 * me.size


def carried(me):
    z = me.size
    arms = WHO["how"]["arms"]
    if arms in ("plate", "phone", "mic", "boom", "tv", "photo"):
        tools(me, arms)
    if arms not in ("stick", "flag"):
        return
    way, at = hand_line(me)
    WHO["how"].update(grip=way, at=at)
    WHO["how"]["grip_l"], WHO["how"]["at_l"] = hand_line(me, "l")
    wood = p.plain("wood", (0.24, 0.13, 0.06), 0.7)
    if arms == "stick":
        points = [at + way * t * z for t in (-0.98, -0.45, 0.05, 0.40)]
        points = [q + Vector((0.006, 0.004, 0)) * S(k * 2.2) for k, q in enumerate(points)]
        me.add(tube("stick", points, [0.010 * z, 0.0115 * z, 0.013 * z, 0.014 * z], wood, 0), bone="hand_r", share=3.0)
        return
    me.add(tube("pole", [at + way * t * z for t in (-0.42, 0.55, 1.52)], [0.013 * z, 0.0125 * z, 0.011 * z], wood, 0), bone="hand_r", share=3.0)
    # The flag of the freedom movement: saffron, white, green, and the spinning wheel. It blows to the back.
    back = Vector((0, 1, 0))
    back = (back - way * back.dot(way)).normalized()
    side = way.cross(back)
    form = bmesh.new()
    cols, rows = 9, 7
    grid = [[form.verts.new(at + way * (1.50 - 0.50 * r / (rows - 1)) * z + back * (0.012 + 0.74 * c / (cols - 1)) * z + side * 0.0) for c in range(cols)] for r in range(rows)]
    colors = [p.plain("saffron", (0.80, 0.25, 0.03), 0.9), p.plain("white", (0.85, 0.84, 0.79), 0.9), p.plain("green", (0.03, 0.27, 0.08), 0.9)]
    for r in range(rows - 1):
        for c in range(cols - 1):
            form.faces.new((grid[r][c], grid[r + 1][c], grid[r + 1][c + 1], grid[r][c + 1])).material_index = r // 2
    mesh = bpy.data.meshes.new("flag")
    form.to_mesh(mesh)
    form.free()
    for color in colors:
        mesh.materials.append(color)
    flag = p.link(bpy.data.objects.new("flag", mesh))
    me.add(flag, bone="hand_r", share=9.0)
    middle = at + way * 1.25 * z + back * 0.38 * z
    blue = p.plain("wheel", (0.03, 0.06, 0.28), 0.8)
    for turn in (1, -1):
        off = side * 0.003 * turn
        ring = [middle + off + (way * math.cos(a) + back * S(a)) * 0.062 * z for a in [math.tau * k / 24 for k in range(25)]]
        me.add(tube("wheel", ring, [0.0055 * z] * 25, blue, 1), bone="hand_r", only_high=True)
        for k in range(4):
            a = math.pi * k / 4
            q = (way * math.cos(a) + back * S(a)) * 0.062 * z
            me.add(tube("spoke", [middle + off - q, middle + off + q], [0.003 * z] * 2, blue, 1), bone="hand_r", only_high=True)


def hand_axes(me, s):
    """Across the closed hand to the thumb, along the fingers, and out of the palm."""
    way, _ = hand_line(me, s)
    fingers = (me.rest[f"middle_01_{s}"] - me.rest[f"hand_{s}"]).normalized()
    palm = fingers.cross(way).normalized()
    palm = palm if (palm.x > 0) == (s == "r") else -palm
    return way, (fingers - way * fingers.dot(way)).normalized(), palm


def tools(me, arms):
    """What the fans and the press carry. Only soft colours of plastic and steel, no name on anything."""
    z = me.size
    how = WHO["how"]
    axes = {s: hand_axes(me, s) for s in "lr"}
    how["axes"] = {s: axes[s][:2] for s in "lr"}
    steel, black = p.plain("steel", (0.70, 0.72, 0.75), 0.4), p.plain("black", (0.022, 0.022, 0.026), 0.6)
    way, at = hand_line(me)
    if arms == "plate":
        left, spot = hand_line(me, "l")
        _w, fingers, palm = axes["l"]
        # The left hand holds the rim, the flat side looks out of the palm.
        middle = spot + fingers * 0.155 * z
        turn = Matrix((left, fingers, palm)).transposed()
        for name, out, wide, thick in (("plate", 0.0, 0.150, 0.007), ("rim", 0.007, 0.153, 0.004)):
            mesh = bpy.data.meshes.new(name)
            form = bmesh.new()
            if name == "plate":
                bmesh.ops.create_cone(form, cap_ends=True, segments=18, radius1=wide * z, radius2=wide * 0.93 * z, depth=thick * 2 * z)
            else:
                bmesh.ops.create_circle(form, cap_ends=False, segments=36, radius=wide * z)
                ring = [v.co.copy() for v in form.verts]
                form.clear()
                verts = [(form.verts.new(q), form.verts.new(q * 0.86)) for q in ring]
                for k in range(len(verts)):
                    a, b = verts[k], verts[(k + 1) % len(verts)]
                    form.faces.new((a[0], b[0], b[1], a[1]))
            form.to_mesh(mesh)
            form.free()
            mesh.materials.append(steel if name == "plate" else p.plain("rim", (0.92, 0.93, 0.95), 0.3))
            obj = p.link(bpy.data.objects.new(name, mesh))
            for face in (1, -1) if name == "rim" else (1,):
                one = obj if face == 1 else p.link(obj.copy())
                if face == -1:
                    one.data = obj.data.copy()
                one.matrix_world = Matrix.LocRotScale(middle + palm * out * z * face * 1.1, turn, None)
                me.add(one, bone="hand_l", only_high=name == "rim", share=1.0)
        me.add(tube("spoon", [at + way * t * z for t in (-0.05, 0.06, 0.15)], [0.006 * z, 0.005 * z, 0.006 * z], steel, 0), bone="hand_r", share=1.0)
        me.add(ball("bowl", at + way * 0.175 * z, (0.024 * z, 0.024 * z, 0.024 * z), steel), bone="hand_r", share=0.6)
    elif arms == "phone":
        _w, fingers, palm = axes["r"]
        turn = Matrix((palm, fingers, way)).transposed()
        middle = at + way * 0.055 * z + fingers * 0.02 * z
        me.add(box("phone", middle, (0.007 * z, 0.043 * z, 0.088 * z), black, turn), bone="hand_r", share=1.5)
        light = p.plain("screen", (0.45, 0.75, 1.0), 0.4)
        for side in (1, -1):
            me.add(box("screen", middle + palm * 0.0075 * z * side, (0.0008, 0.038 * z, 0.080 * z), light, turn), bone="hand_r", only_high=True)
    elif arms == "mic":
        foam = p.plain("foam", WHO["foam"], 0.95)
        me.add(tube("mic", [at + way * t * z for t in (-0.09, 0.0, 0.10)], [0.012 * z, 0.014 * z, 0.017 * z], black, 1), bone="hand_r", share=1.2)
        turn = Matrix((axes["r"][1], axes["r"][2], way)).transposed()
        me.add(box("mic box", at + way * 0.105 * z, (0.034 * z, 0.034 * z, 0.026 * z), p.plain("mic box", (0.90, 0.90, 0.88), 0.7), turn), bone="hand_r", share=0.8)
        me.add(ball("foam", at + way * 0.165 * z, (0.040 * z, 0.040 * z, 0.046 * z), foam), bone="hand_r", share=0.8)
    elif arms == "boom":
        how.update(grip=way, at=at)
        how["grip_l"], how["at_l"] = hand_line(me, "l")
        me.add(tube("pole", [at + way * t * z for t in (-0.45, 0.4, 1.12)], [0.012 * z, 0.011 * z, 0.009 * z], black, 0), bone="hand_r", share=3.0)
        fur = p.plain("fur", (0.34, 0.33, 0.32), 1.0)
        points = [at + way * (1.08 + 0.05 * k) * z for k in range(8)]
        me.add(tube("fur", points, [(0.030 + 0.034 * S(math.pi * min(1, (k + 0.6) / 7.6))) * z + 0.004 * z * (k % 2) for k in range(8)], fur, 2), bone="hand_r", share=0.9)
    elif arms == "tv":
        shoulder = me.rest["upperarm_r"]
        middle = Vector((shoulder.x * 0.78, shoulder.y - 0.10 * z, shoulder.z + 0.185 * z))
        how["lens"] = middle + Vector((-0.045, -0.20, -0.06)) * z
        grey = p.plain("camera", (0.075, 0.08, 0.09), 0.5)
        me.add(box("camera", middle, (0.052 * z, 0.19 * z, 0.078 * z), grey), bone="spine_03", share=1.2)
        me.add(box("camera back", middle + Vector((0, 0.235, -0.005)) * z, (0.048 * z, 0.05 * z, 0.062 * z), black), bone="spine_03", share=0.8)
        me.add(tube("lens", [middle + Vector((0, y, 0)) * z for y in (-0.18, -0.25, -0.26, -0.33)], [0.040 * z, 0.040 * z, 0.052 * z, 0.056 * z], black, 1), bone="spine_03", share=1.2)
        me.add(ball("glass", middle + Vector((0, -0.325, 0)) * z, (0.046 * z, 0.012 * z, 0.046 * z), p.plain("glass", (0.10, 0.22, 0.42), 0.2)), bone="spine_03", share=0.6)
        me.add(tube("handle", [middle + Vector((0, y, h)) * z for y, h in ((0.12, 0.07), (0.10, 0.125), (-0.10, 0.125), (-0.13, 0.07))], [0.012 * z] * 4, black, 1), bone="spine_03", share=1.0)
        me.add(ball("lamp", middle + Vector((-0.035, -0.17, 0.095)) * z, (0.014 * z,) * 3, p.plain("lamp", (0.95, 0.04, 0.03))), bone="spine_03", share=0.3)
        me.add(box("light", middle + Vector((0, -0.15, 0.15)) * z, (0.045 * z, 0.018 * z, 0.032 * z), p.plain("light", (0.95, 0.95, 0.88))), bone="spine_03", share=0.6)
    elif arms == "photo":
        face = front(me.body, 0, me.eye.z).y
        middle = Vector((0, face - 0.055 * z, me.eye.z - 0.008 * z))
        how["lens"] = middle
        me.add(box("camera", middle, (0.068 * z, 0.030 * z, 0.045 * z), black), bone="head", share=1.0)
        me.add(box("flash", middle + Vector((0, 0, 0.068)) * z, (0.030 * z, 0.026 * z, 0.026 * z), p.plain("flash", (0.92, 0.92, 0.90))), bone="head", share=0.8)
        me.add(tube("lens", [middle + Vector((0, y, -0.004)) * z for y in (-0.02, -0.10, -0.105, -0.15)], [0.036 * z, 0.036 * z, 0.043 * z, 0.045 * z], black, 1), bone="head", share=1.2)
        me.add(ball("glass", middle + Vector((0, -0.147, -0.004)) * z, (0.037 * z, 0.010 * z, 0.037 * z), p.plain("glass", (0.12, 0.24, 0.45), 0.2)), bone="head", share=0.6)


def curl_hands(me):
    """Closes the hands a little; fists around a stick. Done once, the fingers do not move later."""
    who = p.Person.__new__(p.Person)
    who.rig = me.rig
    who.rest = {b.name: b.matrix_local.copy() for b in me.rig.data.bones}
    who.clear()
    arms = WHO["how"]["arms"]
    for side, flip in (("l", 1), ("r", -1)):
        hold = (arms in ("stick", "plate", "phone", "mic") and side == "r") or arms in ("flag", "boom")
        opened = (arms == "cheer" and side == "r") or arms == "both"
        curl = (0.5, 1.15, 1.2, 1.2, 1.2) if hold else ((0.05, 0.05, 0.05, 0.08, 0.1) if opened else (0.25, 0.45, 0.55, 0.6, 0.65))
        fingers = (who.rest[f"middle_01_{side}"].translation - who.rest[f"hand_{side}"].translation).normalized()
        across = who.rest[f"index_01_{side}"].translation - who.rest[f"pinky_01_{side}"].translation
        palm = fingers.cross(across).normalized() * flip
        if palm.x * flip > 0:
            palm = -palm
        for finger, amount in zip(("thumb", "index", "middle", "ring", "pinky"), curl):
            for k in (1, 2, 3):
                bone = me.rig.pose.bones[f"{finger}_0{k}_{side}"]
                axis = bone.matrix.col[1].to_3d().normalized().cross(palm)
                if axis.length > 0.05:
                    who.turn(bone.name, Quaternion(axis.normalized(), amount * (0.6 if finger == "thumb" else 1.0)))
    moves = {b.name: b.matrix @ who.rest[b.name].inverted() for b in me.rig.pose.bones}
    names = {g.index: g.name for g in me.body.vertex_groups}
    for v in me.body.data.vertices:
        total, place = 0.0, Vector()
        for g in v.groups:
            if names.get(g.group) in moves:
                total += g.weight
                place += (moves[names[g.group]] @ v.co) * g.weight
        if total > 0.01:
            v.co = place / total
    who.clear()
    me.body.data.update()


def build():
    me = Marcher()
    z = me.size
    curl_hands(me)
    white = cloth("khadi", WHO.get("cloth", KHADI))
    if WHO["wear"] == "sari":
        sari(me, white, cloth("border", WHO["border"]))
    else:
        legs(me, cloth("trousers", WHO["pants"]) if "pants" in WHO else white, WHO["legs"])
        if WHO["wear"] == "kurta":
            kurta(me, white)
        elif WHO["wear"] == "shirt":
            shirt(me, white)
        else:
            belt = me.cut("belt", "helper-tights", lambda c: me.hips - 0.05 * z < c.z < me.waist + 0.08 * z and abs(c.x) < me.wide * 1.2, 0.024 * z, 2, crumple(z, 0.012 * z, 8), (level(me.hips + 0.03 * z, DOWN), level(me.waist + 0.012 * z, UP)))
            me.dress(belt, white)
        if WHO.get("shawl"):
            shawl(me, cloth("shawl", tuple(min(0.86, c * 1.08) for c in KHADI)), cloth("shawl edge", (0.38, 0.30, 0.22)))
        if WHO.get("vest"):
            low = me.waist - 0.09 * z
            vest = me.cut("vest", "helper-tights", lambda c: low - 0.1 * z < c.z < me.rest["neck_01"].z + 0.06 * z and abs(c.x) < me.wide * 1.25 and (abs(c.x) < me.wide or c.z > me.waist)
                          and not (c.y < -0.02 and abs(c.x) < 0.02 * z + 0.05 * max(0.0, c.z - me.rest["spine_03"].z)), 0.034 * z, 2, crumple(z, 0.006 * z, 6), (level(low, DOWN), level(me.rest["neck_01"].z - 0.022 * z, UP),
                          (Vector((me.wide * 1.02, 0, 0)), Vector((1, 0, 0))), (Vector((-me.wide * 1.02, 0, 0)), Vector((-1, 0, 0)))))
            me.dress(vest, cloth("vest", WHO["vest"]))
    if WHO.get("card"):
        card(me)
    # Skin that can be seen. What cloth covers is left out.
    knee = me.knee - 0.12 * z if WHO.get("legs") == "dhoti" else (me.knee if WHO["wear"] == "sari" else me.rest["foot_l"].z + 0.09 * z)
    wrist = me.rest["hand_l"].x - 0.07 * z
    elbow = me.wide + 0.10 * z
    neck = me.rest["neck_01"].z - 0.05 * z
    elbow = me.rest["lowerarm_l"].x + 0.06 * z if WHO["wear"] == "shirt" else elbow
    arm = lambda c: abs(c.x) > (wrist if WHO["wear"] == "kurta" else elbow) and c.z > me.knee + 0.1
    trunk = lambda c: (WHO["wear"] == "bare" and c.z > me.waist - 0.03 * z) or (WHO["wear"] == "sari" and me.waist - 0.05 * z < c.z)
    chin = me.rest["head"].z - 0.01 * z
    skin = me.body.data.materials[0]
    for name, keep, share in (("face", lambda c: c.z > chin - 0.022 * z, 1.0), ("skin", lambda c: c.z <= chin + 0.006 * z and (c.z > neck or arm(c) or trunk(c)), 1.0), ("feet", lambda c: c.z < knee, 1.0)):
        shoes = name == "feet" and WHO.get("shoes")
        me.cut(name, "body", keep, 0.007 * z if shoes else 0.0)
        if shoes:
            me.dress(me.high[-1], p.plain("shoes", shoes, 0.6))
        me.high[-1]["share"] = me.low[-1]["share"] = share
        me.high[-1]["part"] = me.low[-1]["part"] = name
        if name == "skin":
            me.trim(me.high[-1], level(chin - 0.022 * z, UP))
        if name == "face":
            me.trim(me.high[-1], level(chin - 0.022 * z, DOWN))
        del skin
        skin = None
    eyes = p.link(me.eyes.copy())
    eyes.data = me.eyes.data.copy()
    for m in list(eyes.modifiers):
        eyes.modifiers.remove(m)
    me.white = me.add(eyes, bone="head", only_high=True)
    head(me)
    carried(me)
    return me


#: Triangles of a person: the head gets most, it is what one looks at.
BUDGET = {"face": 640, "skin": 300, "feet": 200, "hair": 90, "kurta": 330, "kurta tail": 190, "legs": 300, "blouse": 130, "skirt": 330,
          "pallu": 190, "shawl": 210, "vest": 140, "cap": 130, "veil": 200, "belt": 60, "bun": 40, "beard": 70, "moustache": 24, "fall": 40, "stick": 22, "pole": 20, "flag": 96,
          "shirt": 330, "blindfold": 170, "knot": 24, "card": 12, "band": 60, "ear": 40, "plate": 72, "spoon": 16, "bowl": 40, "phone": 12, "mic": 40, "foam": 70, "fur": 90, "camera": 12,
          "camera back": 12, "lens": 60, "glass": 30, "handle": 40, "lamp": 16, "light": 12, "flash": 12}


def small(me):
    """Makes the pieces small and joins them; gives them a new picture layout with a big face."""
    total = 0
    for obj in me.low:
        name = obj.get("part", obj.name.split(".")[0])
        form = bmesh.new()
        form.from_mesh(obj.data)
        bmesh.ops.triangulate(form, faces=form.faces)
        form.to_mesh(obj.data)
        form.free()
        want, have = BUDGET.get(name, 100), len(obj.data.polygons)
        if have > want:
            m = obj.modifiers.new("small", "DECIMATE")
            m.ratio = want / have
            m.use_symmetry = False
            bpy.context.view_layer.objects.active = obj
            with bpy.context.temp_override(object=obj, active_object=obj, selected_objects=[obj]):
                bpy.ops.object.modifier_apply(modifier="small")
        mark = obj.data.attributes.new("kind", "INT", "FACE")
        kind = {"face": 1, "beard": 1, "blindfold": 1}.get(name, {"flag": 2, "stick": 6, "pole": 6, "skirt": 3, "kurta tail": 3, "fall": 3, "legs": 4, "veil": 5}.get(name, 0))
        for item in mark.data:
            item.value = kind
        print("PART", ME, name, have, "->", len(obj.data.polygons))
        total += len(obj.data.polygons)
    print("TRIANGLES", ME, total)
    for obj in bpy.context.view_layer.objects:
        obj.select_set(False)
    for obj in me.low:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = me.low[0]
    bpy.ops.object.join()
    low = me.low[0]
    while low.data.uv_layers:
        low.data.uv_layers.remove(low.data.uv_layers[0])
    low.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    big = [{1: 2.1, 6: 0.3}.get(item.value, 1.0) for item in low.data.attributes["kind"].data]
    uv = low.data.uv_layers[0].data
    for face in low.data.polygons:
        if big[face.index] != 1.0:
            for k in face.loop_indices:
                uv[k].uv = uv[k].uv * big[face.index]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin=0.006)
    bpy.ops.object.mode_set(mode="OBJECT")
    return low


def paint(me, low):
    """The fine person, softly lit from above, is painted on the small one."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 8
    world = bpy.data.worlds.new("sky")
    scene.world = world
    world.use_nodes = True
    tree = world.node_tree
    ground = tree.nodes["Background"]
    place, split, ramp = tree.nodes.new("ShaderNodeNewGeometry"), tree.nodes.new("ShaderNodeSeparateXYZ"), tree.nodes.new("ShaderNodeMapRange")
    place = tree.nodes.new("ShaderNodeTexCoord")
    ramp.inputs["From Min"].default_value, ramp.inputs["From Max"].default_value = -1, 1
    ramp.inputs["To Min"].default_value, ramp.inputs["To Max"].default_value = 0.28, 1.12
    tree.links.new(place.outputs["Generated"], split.inputs[0])
    tree.links.new(split.outputs["Z"], ramp.inputs[0])
    tree.links.new(ramp.outputs[0], ground.inputs["Strength"])
    ground.inputs["Color"].default_value = (1, 1, 1, 1)
    image = bpy.data.images.new("paint", SIZE, SIZE)
    material = bpy.data.materials.new("low")
    material.use_nodes = True
    node = material.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    material.node_tree.nodes.active = node
    low.data.materials.clear()
    low.data.materials.append(material)
    for face in low.data.polygons:
        face.material_index = 0
    for obj in bpy.context.view_layer.objects:
        obj.select_set(False)
        obj.hide_render = obj not in me.high and obj is not low
    for obj in me.high:
        obj.hide_set(False)
        obj.select_set(True)
        for m in obj.data.materials:
            m = me.bright_eyes(m) if obj is me.white else m
            shader = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if shader:
                shader.inputs["Specular IOR Level"].default_value = 0.0
                shader.inputs["Alpha"].default_value = 1.0
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    low.visible_shadow = low.visible_diffuse = False
    bake = scene.render.bake
    bake.use_pass_direct = bake.use_pass_indirect = bake.use_pass_diffuse = True
    bake.use_pass_glossy = bake.use_pass_transmission = bake.use_pass_emit = False
    bpy.ops.object.bake(type="COMBINED", use_selected_to_active=True, cage_extrusion=0.022, max_ray_distance=0.05, margin=6, use_clear=True)
    # Folds stay readable where no light gets in, and what lies hidden between two layers becomes cloth.
    lit = np.empty(SIZE * SIZE * 4, np.float32)
    image.pixels.foreach_get(lit)
    bake.use_pass_direct = bake.use_pass_indirect = False
    bake.use_pass_color = True
    bpy.ops.object.bake(type="DIFFUSE", use_selected_to_active=True, cage_extrusion=0.022, max_ray_distance=0.05, margin=6, use_clear=True)
    plain = np.empty(SIZE * SIZE * 4, np.float32)
    image.pixels.foreach_get(plain)
    lit, plain = lit.reshape(-1, 4), plain.reshape(-1, 4)
    linear = lambda c: np.where(c < 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    screen = lambda c: np.where(c < 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - 0.055)
    empty = plain[:, :3].sum(1) < 0.02
    lit[:, :3] = screen(np.maximum(linear(lit[:, :3]), linear(plain[:, :3]) * 0.42))
    lit[empty, :3] = screen(np.array(WHO.get("cloth", KHADI)) * 0.6)
    lit[:, 3] = 1
    image.pixels.foreach_set(lit.ravel())
    image.filepath_raw = os.path.join(OUT, f"{ME}.png")
    image.file_format = "PNG"
    image.save()


def write(me, low):
    mesh = low.data
    mesh.calc_loop_triangles()
    names = {g.index: g.name for g in low.vertex_groups}
    turn = lambda v: (-v[1], v[2], -v[0])  # The game: forward is +x, up is +y.
    weights = np.zeros((len(mesh.vertices), len(BONES)))
    for v in mesh.vertices:
        for g in v.groups:
            name = names[g.group]
            finger = name.split("_")[0] in ("thumb", "index", "middle", "ring", "pinky")
            name = "hand_" + name[-1] if finger else name
            if name in BONES:
                weights[v.index, BONES.index(name)] += g.weight
    empty = weights.sum(1) < 0.01
    print("LOOSE", ME, int(empty.sum()))
    kinds = {}
    for face in mesh.polygons:
        for k in face.vertices:
            kinds[k] = max(kinds.get(k, 0), mesh.attributes["kind"].data[face.index].value)
    uv = mesh.uv_layers[0].data
    joints = {name: me.rest[name] for name in BONES}
    parents = {}
    for name in BONES:
        up = me.rig.data.bones[name].parent
        while up and up.name not in BONES:
            up = up.parent
        parents[name] = up.name if up else None
    body = gait.Body(joints, parents)
    moves = np.zeros((2, gait.FRAMES, len(BONES), 3, 4), np.float32)
    change = Matrix(((0, -1, 0, 0), (0, 0, 1, 0), (-1, 0, 0, 0), (0, 0, 0, 1)))
    for way in (gait.WALK, gait.RUN):
        short = max(gait.pose(body, way, f / gait.FRAMES, WHO["how"]) for f in range(gait.FRAMES))
        print("SHORT", ME, way, round(short * 1000), "mm")
        for f in range(gait.FRAMES):
            gait.pose(body, way, f / gait.FRAMES, WHO["how"])
            for b, name in enumerate(BONES):
                moves[way, f, b] = np.array(change @ body.now[name] @ change.inverted())[:3]
    np.savez(os.path.join(OUT, f"{ME}.npz"), points=np.array([turn(v.co) for v in mesh.vertices], np.float32),
             normals=np.array([turn(v.normal) for v in mesh.vertices], np.float32), weights=weights.astype(np.float32),
             kinds=np.array([kinds.get(k, 0) for k in range(len(mesh.vertices))]), corners=np.array([t.vertices for t in mesh.loop_triangles]),
             uv=np.array([[uv[k].uv[:] for k in t.loops] for t in mesh.loop_triangles], np.float32), moves=moves,
             pole=np.array(turn(hand_line(me)[1]), np.float32), line=np.array(turn(hand_line(me)[0]), np.float32), size=me.size)


random.seed(ME)
if WHO.get("dog"):
    import dog  # noqa: E402
    BUDGET.update({"dog": 1000, "ear": 50, "collar": 60, "mic": 24, "mic box": 12, "foam": 70})
    animal = dog.build(sys.modules[__name__], WHO)
    low_one = small(animal)
    paint(animal, low_one)
    dog.write(animal, low_one, os.path.join(OUT, f"{ME}.npz"), gait.FRAMES, len(BONES))
    print("READY", ME)
    sys.exit()
marcher = build()
low_one = small(marcher)
paint(marcher, low_one)
write(marcher, low_one)
print("EYES", [(m.name, [n.type for n in m.node_tree.nodes]) for m in marcher.white.data.materials])
if len(ARGS) > 3:
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, f"{ME}.blend"))
print("READY", ME)
