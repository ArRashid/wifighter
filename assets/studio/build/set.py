"""Builds the studio and bakes its light, so that the phone has no light to compute for it.

blender -b --python set.py -- <assets/studio folder> [picture size] [samples]
Writes set.glb (set, strips, screens, beams), set.png (colour and light) and floor.png (light on the floor).
All places are given as in Godot: x right, y up, z towards the camera.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
SIZE = int(ARGS[1]) if len(ARGS) > 1 else 2048
SAMPLES = int(ARGS[2]) if len(ARGS) > 2 else 128
## The back wall is a part of a circle around this point.
MIDDLE_Z, RADIUS = 6.0, 14.0
FLOOR = (-16.0, 16.0, -9.0, 7.0)
S, C, RAD = math.sin, math.cos, math.radians
TEAL, GOLD, WHITE = 0.0, 0.5, 1.0
GLOW = {TEAL: (0.03, 0.85, 0.8), GOLD: (1.0, 0.5, 0.06), WHITE: (0.95, 0.95, 0.92)}


def v(x, y, z):
    return Vector((x, -z, y))


def ring(angle, y, r=RADIUS):
    return v(r * S(RAD(angle)), y, MIDDLE_Z - r * C(RAD(angle)))


class Form:
    """A mesh in the making, with one material per face and a colour and picture place per corner."""

    def __init__(self, name):
        self.name = name
        self.mesh = bmesh.new()
        self.color = self.mesh.loops.layers.float_color.new("Color")
        self.uv = self.mesh.loops.layers.uv.new("UVMap")
        self.materials = []
        ## Pieces of the picture: [detail, [(corners of a face, their places in metres)]]
        self.charts = []
        self.detail = 1.0

    def chart(self):
        self.charts.append([self.detail, []])
        return self.charts[-1][1]

    def face(self, places, material, smooth=False, color=(0, 0, 0, 1), uvs=None, chart=None, flat=None):
        face = self.mesh.faces.new([self.mesh.verts.new(p) for p in places])
        if material not in self.materials:
            self.materials.append(material)
        face.material_index = self.materials.index(material)
        face.smooth = smooth
        for k, loop in enumerate(face.loops):
            loop[self.color] = color
            if uvs:
                loop[self.uv].uv = uvs[k]
        if flat is None:
            one = (places[1] - places[0]).normalized()
            up = one.cross((places[2] - places[0]).cross(one)).normalized()
            flat = [((p - places[0]).dot(one), (p - places[0]).dot(up)) for p in places]
        (self.chart() if chart is None else chart).append((list(face.loops), flat))

    def pack(self, size, gap=3):
        """Lays all pieces side by side on one picture, as large as they fit."""
        pieces = []
        for detail, faces in self.charts:
            xs = [p[0] for _l, flat in faces for p in flat]
            ys = [p[1] for _l, flat in faces for p in flat]
            wide, high = max(xs) - min(xs), max(ys) - min(ys)
            pieces.append((detail, faces, min(xs), min(ys), wide, high, wide < high))
        low, best = 10.0, None
        for density in [low * 1.02 ** k for k in range(200)]:
            boxes = sorted(((min(p[4], p[5]) * density * p[0] + gap * 2, max(p[4], p[5]) * density * p[0] + gap * 2, k)
                    for k, p in enumerate(pieces)), reverse=True)
            x, y, row, places = 0.0, 0.0, 0.0, {}
            for high, wide, k in boxes:
                if x + wide > size:
                    x, y, row = 0.0, y + row, 0.0
                row = max(row, high)
                places[k] = (x, y)
                x += wide
                if x > size:
                    y = size
            if y + row > size:
                break
            best = density, places
        density, places = best
        for k, (detail, faces, x0, y0, wide, high, turned) in enumerate(pieces):
            for loops, flat in faces:
                for loop, (px, py) in zip(loops, flat):
                    a, b = (px - x0) * density * detail + gap, (py - y0) * density * detail + gap
                    a, b = (b, a) if turned else (a, b)
                    loop[self.uv].uv = ((places[k][0] + a) / size, (places[k][1] + b) / size)
        print("PICTURE", round(density), "points a metre")

    def box(self, at, size, material, turn=0.0, tilt=0.0, open_bottom=False):
        spin = Matrix.Rotation(turn, 3, "Z") @ Matrix.Rotation(tilt, 3, "X")
        x, y, z = size[0] / 2, size[2] / 2, size[1] / 2
        c = [Vector(at) + spin @ Vector((a * x, b * y, d * z)) for d in (-1, 1) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        sides = [(4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        if not open_bottom:
            sides.append((3, 2, 1, 0))
        for side in sides:
            self.face([c[k] for k in side], material)

    def rod(self, a, b, r, material, sides=6, r2=None, caps=False):
        a, b = Vector(a), Vector(b)
        way = (b - a).normalized()
        one = way.orthogonal().normalized()
        two = way.cross(one)
        rings = [[p + (one * C(math.tau * k / sides) + two * S(math.tau * k / sides)) * q for k in range(sides)] for p, q in ((a, r), (b, r2 or r))]
        chart, long, edge = self.chart(), (b - a).length, math.tau * max(r, r2 or r) / sides
        for k in range(sides):
            n = (k + 1) % sides
            self.face([rings[0][k], rings[0][n], rings[1][n], rings[1][k]], material, sides > 5, chart=chart,
                    flat=[(k * edge, 0), (k * edge + edge, 0), (k * edge + edge, long), (k * edge, long)])
        if caps:
            self.face(rings[1], material)
            self.face(rings[0][::-1], material)

    def arc(self, a0, a1, y0, y1, r, material, step=3.0, color=(0, 0, 0, 1), r2=None):
        """A bent wall that is looked at from the middle of the circle."""
        count = max(1, round((a1 - a0) / step))
        long = RAD(a1 - a0) * r / count
        high = math.hypot(y1 - y0, (r2 or r) - r)
        chart = self.chart()
        for k in range(count):
            # Long walls are cut into pieces that fit on the picture.
            if k and k % max(1, int(9.0 / long)) == 0:
                chart = self.chart()
            s, t = k / count, (k + 1) / count
            a, b = a0 + (a1 - a0) * s, a0 + (a1 - a0) * t
            places = [ring(a, y0, r), ring(b, y0, r), ring(b, y1, r2 or r), ring(a, y1, r2 or r)]
            uvs = [(s, 0), (t, 0), (t, 1), (s, 1)]
            self.face(places, material, True, color, uvs, chart, [(k * long, 0), (k * long + long, 0), (k * long + long, high), (k * long, high)])

    def block(self, a0, a1, y0, y1, near, far, material, step=3.0):
        """A bent bar: front, top, bottom and ends."""
        self.arc(a0, a1, y0, y1, near, material, step)
        self.arc(a0, a1, y1, y1, near, material, step, r2=far)
        self.arc(a0, a1, y0, y0, far, material, step, r2=near)
        self.face([ring(a0, y0, far), ring(a0, y0, near), ring(a0, y1, near), ring(a0, y1, far)], material)
        self.face([ring(a1, y0, near), ring(a1, y0, far), ring(a1, y1, far), ring(a1, y1, near)], material)

    def disc(self, middle, rx, rz, y0, y1, a0, a1, material, count=32, top=None, inner=None, taper=1.0, color=(0, 0, 0, 1)):
        """A round step or desk; angles from the front, `inner` leaves a hole."""
        def at(k, q, y):
            a = RAD(a0 + (a1 - a0) * k / count)
            return v(middle[0] + S(a) * rx * q, y, middle[1] + C(a) * rz * q)
        side, edge = self.chart(), RAD(a1 - a0) * (rx + rz) / 2 / count
        lid = self.chart() if top is not None else None
        for k in range(count):
            s, t = k / count, (k + 1) / count
            self.face([at(k, taper, y0), at(k + 1, taper, y0), at(k + 1, 1, y1), at(k, 1, y1)], material, True, color, [(s, 0), (t, 0), (t, 1), (s, 1)],
                    side, [(k * edge, 0), (k * edge + edge, 0), (k * edge + edge, abs(y1 - y0)), (k * edge, abs(y1 - y0))])
            if top is not None:
                if inner:
                    self.face([at(k, 1, y1), at(k + 1, 1, y1), at(k + 1, inner, y1), at(k, inner, y1)], top, True, chart=lid,
                            flat=[p.xy[:] for p in (at(k, 1, y1), at(k + 1, 1, y1), at(k + 1, inner, y1), at(k, inner, y1))])
                else:
                    self.face([at(k, 1, y1), at(k + 1, 1, y1), v(middle[0], y1, middle[1])], top, True, chart=lid,
                            flat=[p.xy[:] for p in (at(k, 1, y1), at(k + 1, 1, y1), v(middle[0], y1, middle[1]))])

    def done(self):
        mesh = bpy.data.meshes.new(self.name)
        bmesh.ops.remove_doubles(self.mesh, verts=self.mesh.verts, dist=0.0004)
        self.mesh.to_mesh(mesh)
        self.mesh.free()
        for material in self.materials:
            mesh.materials.append(material)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        mesh.calc_loop_triangles()
        print("TRIANGLES", self.name, len(mesh.loop_triangles))
        return obj


def paint(name, color, rough=0.7):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = rough
    return material


def shine(name, color, power):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    nodes.clear()
    light, out = nodes.new("ShaderNodeEmission"), nodes.new("ShaderNodeOutputMaterial")
    light.inputs[0].default_value = (*color, 1)
    light.inputs[1].default_value = power
    material.node_tree.links.new(light.outputs[0], out.inputs[0])
    return material


PLUM = paint("plum", (0.085, 0.05, 0.15))
SLATE = paint("slate", (0.125, 0.105, 0.19))
FACET = paint("facet", (0.2, 0.16, 0.29))
BLACK = paint("black", (0.022, 0.024, 0.032))
STEEL = paint("steel", (0.32, 0.34, 0.39))
DARK_STEEL = paint("dark steel", (0.11, 0.115, 0.135))
PALE = paint("pale", (0.55, 0.58, 0.66))
GLASS = paint("glass", (0.03, 0.085, 0.1))
AMBER = paint("amber", (0.6, 0.27, 0.02))
PAPER = paint("paper", (0.75, 0.74, 0.7))
CARPET = paint("carpet", (0.05, 0.115, 0.13))
LAMPS = {k: shine(f"glow{k}", GLOW[k], p) for k, p in ((TEAL, 6.5), (GOLD, 6.5), (WHITE, 7.0))}
SCREEN = shine("screen", (0.1, 0.3, 0.32), 1.1)
NOTHING = bpy.data.materials.new("beam")


def strip_arc(form, a0, a1, y, height, r, kind):
    form.arc(a0, a1, y, y + height, r, LAMPS[kind], 3.0, (kind, 0, 0, 1))


def build_wall(form, strips, screens):
    form.arc(-66, 66, 0, 2.3, RADIUS, SLATE)
    form.arc(-66, 66, 2.3, 8.0, RADIUS + 0.05, PLUM)
    # A folded wall of large diamonds: every side catches the strips above and below differently.
    half, low, high, deep = 2.75, 0.16, 2.12, RADIUS - 0.24
    for k in range(-12, 12):
        a = k * half * 2 + half
        left, right, top, foot = ring(a - half, 1.14), ring(a + half, 1.14), ring(a, high), ring(a, low)
        tip = ring(a, 1.14, deep)
        for one, two in ((left, foot), (foot, right), (right, top), (top, left)):
            form.face([one, two, tip], FACET)
        for side in (-1, 1):
            edge = ring(a + side * half, 1.14, RADIUS - 0.03)
            for y, end in ((high, top), (low, foot)):
                corner = ring(a + side * half, y, RADIUS - 0.13)
                order = [end, edge, corner] if (side > 0) == (y == high) else [end, corner, edge]
                form.face(order, FACET)
    form.block(-66, 66, 0.0, 0.14, RADIUS - 0.3, RADIUS, DARK_STEEL)
    form.block(-66, 66, 2.14, 2.34, RADIUS - 0.34, RADIUS, DARK_STEEL)
    strip_arc(strips, -66, 66, 0.142, 0.03, RADIUS - 0.24, TEAL)
    strip_arc(strips, -66, 66, 2.215, 0.035, RADIUS - 0.345, GOLD)
    # The main screen, then three guests on each side.
    form.block(-14.1, 14.1, 2.36, 4.98, RADIUS - 0.18, RADIUS, BLACK)
    screens.arc(-13.7, 13.7, 2.46, 4.88, RADIUS - 0.2, SCREEN, 2.0, (0, 0, 0, 1))
    for side in (-1, 1):
        for k in range(3):
            middle = side * (20.1 + k * 9.7)
            form.block(middle - 4.55, middle + 4.55, 2.52, 4.42, RADIUS - 0.3, RADIUS, BLACK)
            number = (3 - k) if side < 0 else (4 + k)
            screens.arc(middle - 4.35, middle + 4.35, 2.6, 4.34, RADIUS - 0.32, SCREEN, 2.9, (number / 8.0, 0, 0, 1))
        # Upright light bars between the parts.
        for angle in (15.2, 45.2):
            form.block(side * angle - 0.55, side * angle + 0.55, 0.0, 5.3, RADIUS - 0.75, RADIUS, DARK_STEEL, 2.0)
            for edge in (-0.6, 0.6):
                a = side * angle + edge
                strips.face([ring(a - 0.07, 0.2, 13.24), ring(a + 0.07, 0.2, 13.24), ring(a + 0.07, 5.2, 13.24), ring(a - 0.07, 5.2, 13.24)],
                        LAMPS[TEAL], False, (TEAL, 0, 0, 1), [(0, 0), (0, 1), (1, 1), (1, 0)])
        # Wings: tall panels that step towards the camera.
        for k in range(4):
            a = side * (48.4 + k * 4.6)
            form.block(a - 1.9, a + 1.9, 2.5, 6.4, RADIUS - 0.25 - 0.12 * k, RADIUS, SLATE if k % 2 else GLASS)
            strips.face([ring(a - 1.95, 2.6, 13.6 - 0.12 * k), ring(a - 1.85, 2.6, 13.6 - 0.12 * k), ring(a - 1.85, 6.3, 13.6 - 0.12 * k), ring(a - 1.95, 6.3, 13.6 - 0.12 * k)],
                    LAMPS[TEAL], False, (TEAL, 0, 0, 1), [(0, 0), (0, 1), (1, 1), (1, 0)])
    form.block(-46, 46, 5.12, 5.42, RADIUS - 0.6, RADIUS, DARK_STEEL)
    strip_arc(strips, -44.5, 44.5, 5.17, 0.05, RADIUS - 0.62, WHITE)
    for y in (5.9, 6.5, 7.1):
        form.block(-66, 66, y, y + 0.1, RADIUS - 0.14, RADIUS, SLATE, 6.0)


def build_desk(form, strips, screens):
    form.disc((0, -5.4), 3.7, 2.0, 0, 0.17, -100, 100, DARK_STEEL, 40, CARPET)
    form.disc((0, -5.4), 3.2, 1.6, 0.17, 0.34, -100, 100, DARK_STEEL, 40, CARPET)
    strips.disc((0, -5.4), 3.712, 2.012, 0.125, 0.155, -88, 88, LAMPS[WHITE], 36, color=(WHITE, 0, 0, 1))
    strips.disc((0, -5.4), 3.212, 1.612, 0.295, 0.325, -88, 88, LAMPS[GOLD], 36, color=(GOLD, 0, 0, 1))
    middle = (0, -5.5)
    form.disc(middle, 2.0, 1.12, 0.34, 0.46, -88, 88, BLACK, 30, taper=0.97)
    form.disc(middle, 2.02, 1.14, 0.46, 1.27, -88, 88, GLASS, 30, taper=0.93)
    form.disc(middle, 2.2, 1.3, 1.31, 1.38, -92, 92, PALE, 34, PALE, inner=0.52)
    form.disc(middle, 2.12, 1.23, 1.27, 1.31, -92, 92, BLACK, 34)
    form.disc(middle, 2.2 * 0.52, 1.3 * 0.52, 1.38, 1.31, -92, 92, PALE, 20)
    strips.disc(middle, 2.14, 1.25, 1.275, 1.3, -88, 88, LAMPS[GOLD], 30, color=(GOLD, 0, 0, 1))
    strips.disc(middle, 2.0, 1.12, 0.462, 0.482, -86, 86, LAMPS[TEAL], 30, color=(TEAL, 0, 0, 1))
    for a in (-60, -34, 34, 60):
        x, z = S(RAD(a)) * 2.02, -5.5 + C(RAD(a)) * 1.13
        form.box(v(x, 0.88, z), (0.05, 0.74, 0.05), PALE, math.atan2(S(RAD(a)) / 2.02, C(RAD(a)) / 1.13))
    # A small screen in the front of the desk carries the logo.
    screens.disc(middle, 2.05, 1.17, 0.66, 1.1, -27, 27, SCREEN, 8, taper=0.965, color=(7 / 8.0, 0, 0, 1))
    # Things on the desk.
    top = 1.38
    form.box(v(-0.72, top + 0.012, -4.62), (0.34, 0.02, 0.24), STEEL, 0.25)
    form.box(v(-0.70, top + 0.12, -4.5), (0.34, 0.22, 0.014), DARK_STEEL, 0.25, 0.3)
    for k in range(4):
        form.box(v(0.55 + 0.05 * k, top + 0.006 + 0.004 * k, -4.6 + 0.02 * k), (0.21, 0.004, 0.29), PAPER, 0.2 * k - 0.3)
    form.rod(v(1.02, top, -4.75), v(1.02, top + 0.11, -4.75), 0.042, AMBER, 10, caps=True)
    for x in (-0.16, 0.16):
        form.rod(v(x * 1.3, top, -4.42), v(x, top + 0.24, -4.55), 0.008, BLACK, 5)
        form.rod(v(x, top + 0.24, -4.55), v(x * 0.85, top + 0.31, -4.64), 0.024, BLACK, 8, caps=True)


def truss(form, places, size, material, up=Vector((0, 0, 1))):
    """Three pipes with a zigzag between them."""
    rows = []
    for k, p in enumerate(places):
        way = (places[min(k + 1, len(places) - 1)] - places[max(k - 1, 0)]).normalized()
        side = way.cross(up).normalized()
        rise = side.cross(way)
        rows.append([p + side * size * 0.5, p - side * size * 0.5, p - rise * size * 0.8])
    for k in range(len(rows) - 1):
        for c in range(3):
            form.rod(rows[k][c], rows[k + 1][c], size * 0.075, material, 6)
            a, b = (c, (c + 1) % 3) if k % 2 else ((c + 1) % 3, c)
            form.rod(rows[k][a], rows[k + 1][b], size * 0.04, material, 4)


def lamp(form, strips, beams, at, to, size=1.0, beam=True, kind=WHITE):
    """A spotlight with its fork, flaps and glowing lens, and its beam of light."""
    at, to = Vector(at), Vector(to)
    way = (to - at).normalized()
    side = way.cross(Vector((0, 0, 1))).normalized()
    up = side.cross(way)
    r = 0.13 * size
    form.rod(at - way * 0.2 * size, at - way * 0.05 * size, r * 0.75, BLACK, 10, r, True)
    form.rod(at - way * 0.05 * size, at + way * 0.17 * size, r, DARK_STEEL, 10, r * 1.08)
    for k in (-1, 1):
        form.rod(at + side * k * r * 1.2, at + side * k * r * 1.2 + Vector((0, 0, 0.27 * size)), 0.014, STEEL, 4)
        for flap in (side * k, up * k):
            across = flap.cross(way)
            a, b = at + way * 0.17 * size + flap * r * 1.05, at + way * 0.34 * size + flap * r * 1.6
            form.face([a - across * r * 0.8, a + across * r * 0.8, b + across * r * 1.2, b - across * r * 1.2], BLACK)
            form.face([b - across * r * 1.2, b + across * r * 1.2, a + across * r * 0.8, a - across * r * 0.8], BLACK)
    form.rod(at + side * r * 1.2 + Vector((0, 0, 0.27 * size)), at - side * r * 1.2 + Vector((0, 0, 0.27 * size)), 0.014, STEEL, 4)
    form.rod(at + Vector((0, 0, 0.27 * size)), at + Vector((0, 0, 0.42 * size)), 0.02, STEEL, 5)
    lens = [at + way * 0.165 * size + (side * C(math.tau * k / 12) + up * S(math.tau * k / 12)) * r * 0.98 for k in range(12)]
    if (lens[1] - lens[0]).cross(lens[2] - lens[1]).dot(way) < 0:
        lens = lens[::-1]
    strips.face(lens, LAMPS[kind], False, (kind, 1, 0, 1), [(0.5, 0.5)] * 12)
    if beam:
        # Flat towards the camera, because the camera always looks along z.
        flat = Vector((way.x, 0, way.z)).normalized()
        cross = Vector((-flat.z, 0, flat.x))
        a, b = at + way * 0.2 * size, at + way * 5.2
        shade = ((at.x * 0.37) % 1.0, kind, 0, 1)
        beams.face([a - cross * r, a + cross * r, b + cross * 0.95, b - cross * 0.95], NOTHING, False, shade, [(0, 0), (1, 0), (1, 1), (0, 1)])


def build_rig(form, strips, beams):
    r = 10.6
    form.detail = 0.4
    truss(form, [ring(a * 3.0, 5.25, r) for a in range(-15, 16)], 0.36, STEEL)
    truss(form, [v(x * 0.9, 6.35, -5.6) for x in range(-13, 14)], 0.36, DARK_STEEL)
    for side in (-1, 1):
        base = ring(side * 43, 0, r)
        truss(form, [base + Vector((0, 0, 0.1 + 0.52 * k)) for k in range(11)], 0.34, STEEL, Vector((0, 1, 0)))
        form.box(base + Vector((0, 0, 0.05)), (0.8, 0.1, 0.8), BLACK)
        for y in (3.9, 4.6):
            at = base + Vector((-side * 0.3, -0.1, y))
            lamp(form, strips, beams, at, v(side * 1.5, 0.5, -2.6), 0.9, y > 4, TEAL)
    for a in (-38, -29, -20, -11, -3.7, 3.7, 11, 20, 29, 38):
        at = ring(a, 4.72, r)
        lamp(form, strips, beams, at, v(at.x * 0.55, 0.0, -2.6 if abs(a) > 5 else -3.6), 1.15, abs(a) not in (3.7, 29), WHITE if abs(a) != 20 else TEAL)
    for x in (-8.1, -5.4, -2.7, 2.7, 5.4, 8.1):
        lamp(form, strips, beams, v(x, 5.85, -5.6), v(x * 0.8, 1.5, -8), 1.0, False)
    # A clock of light hangs over the desk: a ring with twelve marks.
    count, wide, deep_ = 48, 3.3, 1.55
    def dial(k, q, y):
        a = math.tau * k / count
        return v(S(a) * wide * q, y, -5.0 + C(a) * deep_ * q)
    for k in range(count):
        form.face([dial(k, 1.0, 5.5), dial(k + 1, 1.0, 5.5), dial(k + 1, 1.0, 5.72), dial(k, 1.0, 5.72)], DARK_STEEL)
        form.face([dial(k + 1, 0.93, 5.5), dial(k, 0.93, 5.5), dial(k, 0.93, 5.72), dial(k + 1, 0.93, 5.72)], DARK_STEEL)
        mark = k % 4 == 0
        strips.face([dial(k + 1, 1.0, 5.5), dial(k, 1.0, 5.5), dial(k, 0.93, 5.5), dial(k + 1, 0.93, 5.5)], LAMPS[GOLD if mark else TEAL], False,
                (GOLD if mark else TEAL, 0, 0, 1), [(k / count, 0)] * 4)
        strips.face([dial(k, 1.004, 5.57), dial(k + 1, 1.004, 5.57), dial(k + 1, 1.004, 5.64), dial(k, 1.004, 5.64)], LAMPS[GOLD if mark else TEAL], False,
                (GOLD if mark else TEAL, 0, 0, 1), [(k / count, 0)] * 4)
    for k in (6, 18, 30, 42):
        form.rod(dial(k, 0.965, 5.72), dial(k, 0.965, 7.6), 0.018, STEEL, 4)
    # Red alarm lamps, dark until the last round.
    for a in (-41.5, -15.5, 15.5, 41.5):
        p = ring(a, 4.98, r - 0.32)
        form.rod(p, p - Vector((0, 0, 0.05)), 0.09, BLACK, 10, caps=True)
        strips.rod(p - Vector((0, 0, 0.05)), p - Vector((0, 0, 0.2)), 0.075, LAMPS[GOLD], 10, 0.05)
        for face in list(strips.mesh.faces)[-10:]:
            for loop in face.loops:
                loop[strips.color] = (GOLD, 0.5, 0, 1)


def build_camera(form, strips, side):
    """A big studio camera on its column."""
    form.detail = 0.8
    at = v(side * 5.75, 0, -2.6)
    aim = (v(side * 0.8, 0, 0.6) - at).normalized()
    cross = Vector((-aim.y, aim.x, 0))
    turn = math.atan2(aim.x, -aim.y)
    turn = math.atan2(-aim.x, aim.y)
    def p(ahead, right, y):
        return at + aim * ahead + cross * right + Vector((0, 0, y))
    for k in range(3):
        a = math.tau * k / 3 + 0.4
        foot = at + Vector((C(a) * 0.42, S(a) * 0.42, 0.07))
        form.rod(at + Vector((0, 0, 0.2)), foot + Vector((0, 0, 0.05)), 0.045, DARK_STEEL, 6)
        form.rod(foot + Vector((0.03, 0, 0)), foot - Vector((0.03, 0, 0)), 0.07, BLACK, 8, caps=True)
    form.rod(p(0, 0, 0.12), p(0, 0, 0.75), 0.13, DARK_STEEL, 12, 0.11, True)
    form.rod(p(0, 0, 0.75), p(0, 0, 1.12), 0.07, STEEL, 10)
    ring_places = [p(C(math.tau * k / 14) * 0.27, S(math.tau * k / 14) * 0.27, 0.86) for k in range(15)]
    for a, b in zip(ring_places, ring_places[1:]):
        form.rod(a, b, 0.016, BLACK, 5)
    form.box(p(0, 0, 1.17), (0.2, 0.1, 0.3), BLACK, turn)
    form.box(p(-0.02, 0, 1.4), (0.25, 0.34, 0.52), DARK_STEEL, turn)
    form.box(p(-0.02, 0, 1.59), (0.2, 0.05, 0.4), BLACK, turn)
    form.box(p(0.38, 0, 1.4), (0.25, 0.25, 0.34), BLACK, turn)
    form.rod(p(0.55, 0, 1.4), p(0.7, 0, 1.4), 0.1, DARK_STEEL, 12, 0.13)
    form.box(p(-0.2, 0, 1.72), (0.3, 0.2, 0.16), BLACK, turn)
    # Handles for the operator.
    for k in (-1, 1):
        form.rod(p(-0.2, 0.1 * k, 1.2), p(-0.68, 0.22 * k, 1.12), 0.013, STEEL, 5)
        form.rod(p(-0.6, 0.2 * k, 1.13), p(-0.74, 0.235 * k, 1.11), 0.021, BLACK, 6)
    light = p(0.1, 0, 1.64)
    strips.box(light, (0.09, 0.05, 0.05), LAMPS[GOLD], turn)
    for face in list(strips.mesh.faces)[-6:]:
        for loop in face.loops:
            loop[strips.color] = (GOLD, 0.25, 0, 1)
    # The cable on the floor.
    last = p(-0.3, 0, 0.02)
    for k in range(1, 9):
        nxt = last + Vector((side * 0.32, 0.18 + 0.2 * S(k * 1.3), 0))
        form.rod(last, nxt, 0.018, BLACK, 4)
        last = nxt
    place = p(-1.02, 0, 0)
    print("OPERATOR", side, [round(place.x, 3), round(-place.y, 3)], "turn", round(math.degrees(math.atan2(aim.x, -aim.y)), 1))


def build_side(form, screens):
    """Things between the cameras and the wall: a monitor for the guests and flight cases."""
    for side in (-1, 1):
        x, z = side * 7.6, -4.3
        form.rod(v(x, 0, z), v(x, 1.2, z), 0.035, STEEL, 8)
        form.box(v(x, 0.03, z), (0.6, 0.06, 0.5), BLACK)
        form.box(v(x, 1.55, z), (1.15, 0.7, 0.08), BLACK, side * 0.5)
        # It shows the logo to the audience.
        turn, wide = side * 0.5, 1.07
        right = Vector((C(turn), S(turn), 0))
        front = v(x, 1.55, z) + Vector((S(turn), -C(turn), 0)) * 0.043
        a, b = front - right * wide / 2, front + right * wide / 2
        low, high = Vector((0, 0, -0.31)), Vector((0, 0, 0.31))
        screens.face([a + low, b + low, b + high, a + high], SCREEN, False, (7 / 8.0, 0, 0, 1), [(0, 0), (1, 0), (1, 1), (0, 1)])
        for k, (dx, h) in enumerate(((0.0, 0.5), (0.0, 0.42))):
            y = 0.25 if k == 0 else 0.72
            form.box(v(side * 9.2 + dx, y, -3.7), (0.95 - 0.12 * k, h, 0.6), DARK_STEEL, side * 0.4)
            for edge in (-1, 1):
                form.box(v(side * 9.2 + dx, y + edge * (h / 2 - 0.02), -3.7), (0.97 - 0.12 * k, 0.03, 0.62), STEEL, side * 0.4)


def area(at, to, size, power, color):
    light = bpy.data.lights.new("area", "AREA")
    light.size, light.energy, light.color = size, power, color
    obj = bpy.data.objects.new("area", light)
    bpy.context.collection.objects.link(obj)
    obj.location = at
    obj.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()


def bake(obj, name, size, margin):
    image = bpy.data.images.new(name, size, size, float_buffer=True)
    for material in obj.data.materials:
        nodes = material.node_tree.nodes
        node = nodes.new("ShaderNodeTexImage")
        node.image = image
        nodes.active = node
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR", "DIRECT", "INDIRECT"}, margin=margin)
    scene = bpy.context.scene
    scene.view_settings.view_transform = "Standard"
    scene.render.image_settings.file_format = "PNG"
    image.save_render(f"{OUT}/{name}.png", scene=scene)


def main():
    for old in list(bpy.data.objects):
        bpy.data.objects.remove(old)
    form, strips, screens, beams = Form("set"), Form("strips"), Form("screens"), Form("beams")
    build_wall(form, strips, screens)
    build_desk(form, strips, screens)
    build_rig(form, strips, beams)
    for side in (-1, 1):
        build_camera(form, strips, side)
    build_side(form, screens)
    form.pack(2048)
    stage, glow, walls, light = form.done(), strips.done(), screens.done(), beams.done()
    floor = bmesh.new()
    x0, x1, z0, z1 = FLOOR
    layer = floor.loops.layers.uv.new("UVMap")
    face = floor.faces.new([floor.verts.new(v(*p)) for p in ((x0, 0, z1), (x1, 0, z1), (x1, 0, z0), (x0, 0, z0))])
    for loop, uv in zip(face.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop[layer].uv = uv
    mesh = bpy.data.meshes.new("floor")
    floor.to_mesh(mesh)
    ground = bpy.data.objects.new("floor", mesh)
    bpy.context.collection.objects.link(ground)
    mesh.materials.append(paint("ground", (0.5, 0.5, 0.5)))
    light.hide_render = True

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    # The graphics card is many times faster; without one the processor does it.
    card = bpy.context.preferences.addons["cycles"].preferences
    for kind in ("OPTIX", "CUDA"):
        try:
            card.compute_device_type = kind
            card.get_devices()
            break
        except TypeError:
            continue
    cards = [d for d in card.devices if d.type != "CPU"]
    for d in card.devices:
        d.use = d in cards
    scene.cycles.device = "GPU" if cards else "CPU"
    print("BAKES ON", [d.name for d in cards] or "CPU")
    scene.cycles.samples = SAMPLES
    scene.cycles.max_bounces = 5
    scene.world = scene.world or bpy.data.worlds.new("w")
    scene.world.use_nodes = True
    sky = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    sky.inputs[0].default_value = (0.6, 0.62, 1.0, 1)
    sky.inputs[1].default_value = 0.12
    area(v(0, 7.5, 1.5), v(0, 0, 0), 5.0, 420, (1.0, 0.95, 0.88))
    area(v(0, 6.6, -2.6), v(0, 1, -5), 1.6, 110, (1.0, 0.94, 0.86))
    for side in (-1, 1):
        area(v(side * 8, 7.0, 0), v(side * 7, 2, -6), 2.5, 120, (0.5, 0.85, 1.0))

    bpy.ops.wm.save_as_mainfile(filepath=os.environ.get("SET_BLEND", OUT + "/build/set.blend"))
    if SIZE > 0:
        bake(stage, "set", SIZE, 3)
        bake(ground, "floor", 512, 2)
    bpy.data.objects.remove(ground)
    stage.data.color_attributes.remove(stage.data.color_attributes["Color"])
    bpy.ops.export_scene.gltf(filepath=OUT + "/set.glb", export_format="GLB", export_materials="NONE", export_animations=False,
            export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_lights=False, export_cameras=False)


main()
