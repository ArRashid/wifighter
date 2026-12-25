"""Builds believable people for the studio from MakeHuman (CC0) parts, with clothes and gestures.

Needs the MPFB add-on and the MakeHuman system assets. Used by guests.py and crew.py.
People look along -y, metres, z up.
"""
import importlib
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

NAME = next(a for a in bpy.context.preferences.addons.keys() if "mpfb" in a)
HumanService = importlib.import_module(NAME + ".services.humanservice").HumanService
TargetService = importlib.import_module(NAME + ".services.targetservice").TargetService
LocationService = importlib.import_module(NAME + ".services.locationservice").LocationService
DATA = LocationService.get_user_data()
FACES = ("mouth-open", "mouth-corner-puller", "mouth-depression", "mouth-pursing", "mouth-retraction",
         "eye-left-closure", "eye-right-closure", "eye-left-opened-up", "eye-right-opened-up")


def link(obj):
    bpy.context.collection.objects.link(obj)
    return obj


def plain(name, color, rough=0.6, metal=0.0):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    return material


def tint(obj, color, keep=0.0, gain=1.0):
    """Recolours a picture: `keep` is how much of its own colour stays."""
    for material in obj.data.materials:
        tree = material.node_tree
        shader = next((n for n in tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if shader is None or not shader.inputs["Base Color"].links:
            continue
        source = shader.inputs["Base Color"].links[0].from_socket
        grey = tree.nodes.new("ShaderNodeHueSaturation")
        grey.inputs["Saturation"].default_value = keep
        grey.inputs["Value"].default_value = gain
        mix = tree.nodes.new("ShaderNodeVectorMath")
        mix.operation = "MULTIPLY"
        mix.inputs[1].default_value = color
        tree.links.new(source, grey.inputs["Color"])
        tree.links.new(grey.outputs["Color"], mix.inputs[0])
        tree.links.new(mix.outputs[0], shader.inputs["Base Color"])


class Person:
    def __init__(self, looks, skin, skin_color, parts, faces=True):
        info = TargetService.get_default_macro_info_dict()
        info.update(looks)
        info["race"] = looks.get("race", {"caucasian": 0.62, "asian": 0.23, "african": 0.15})
        self.body = HumanService.create_human(macro_detail_dict=info)
        TargetService.bake_targets(self.body)
        self.rig = HumanService.add_builtin_rig(self.body, "game_engine")
        HumanService.set_character_skin(f"{DATA}/skins/{skin}/{skin}.mhmat", self.body, skin_type="MAKESKIN")
        tint(self.body, skin_color, 0.95)
        self.parts = {}
        for kind, name in parts.items():
            self.parts[kind] = self._wear(kind, name)
        self.tongue = None
        if faces:
            units = LocationService.get_mpfb_data("targets") + "/expression/units/caucasian/"
            for face in FACES:
                TargetService.load_target(self.body, units + face + ".target.gz", weight=0.0, name=face)
        bpy.context.view_layer.update()
        self.rest = {b.name: b.matrix_local.copy() for b in self.rig.data.bones}
        self.size = self.rest["head"].translation.z / 1.51

    def _wear(self, kind, name):
        folder = {"hair": "hair", "eyes": "eyes", "eyebrows": "eyebrows", "teeth": "teeth"}.get(kind, "clothes")
        kinds = {"hair": "Hair", "eyes": "Eyes", "eyebrows": "Eyebrows", "teeth": "Teeth"}
        return HumanService.add_mhclo_asset(f"{DATA}/{folder}/{name}/{name}.mhclo", self.body,
                asset_type=kinds.get(kind, "Clothes"), subdiv_levels=0, material_type="MAKESKIN")

    # --- Accessories, made in the rest pose -------------------------------

    def head(self):
        """Middle between the eyes, on the skin."""
        points = [self.parts["eyes"].matrix_world @ v.co for v in self.parts["eyes"].data.vertices]
        middle = sum(points, Vector()) / len(points)
        self.eye = max(p.x for p in points) - 0.014 * self.size
        return middle

    def touch(self, x, z, obj=None, back=False):
        """The front (or back) surface at x, z."""
        obj = obj or self.body
        graph = bpy.context.evaluated_depsgraph_get()
        way = Vector((0, -1 if back else 1, 0))
        ok, place, _n, _i = obj.evaluated_get(graph).ray_cast(Vector((x, 0, z)) - way * 2.0, way)
        return place if ok else Vector((x, 0, z))

    def hold(self, obj, bone):
        world = obj.matrix_world.copy()
        obj.parent = self.rig
        obj.parent_type = "BONE"
        obj.parent_bone = bone
        bpy.context.view_layer.update()
        obj.matrix_world = world
        self.parts[obj.name] = obj
        return obj

    def tube(self, name, points, widths, material, bone="head", flat=1.0):
        curve = bpy.data.curves.new(name, "CURVE")
        curve.dimensions = "3D"
        curve.bevel_depth = 1.0
        curve.bevel_resolution = 2
        line = curve.splines.new("POLY")
        line.points.add(len(points) - 1)
        for p, place, width in zip(line.points, points, widths):
            p.co = (*place, 1)
            p.radius = width
        obj = link(bpy.data.objects.new(name, curve))
        bpy.context.view_layer.update()
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        bpy.data.objects.remove(obj)
        obj = link(bpy.data.objects.new(name, mesh))
        mesh.materials.clear()
        mesh.materials.append(material)
        for face in mesh.polygons:
            face.use_smooth = True
        return self.hold(obj, bone)

    def shape(self, name, kind, at, size, material, bone="head", turn=(0, 0, 0)):
        mesh = bpy.data.meshes.new(name)
        form = bmesh.new()
        if kind == "ball":
            bmesh.ops.create_uvsphere(form, u_segments=16, v_segments=10, radius=1)
        elif kind == "box":
            bmesh.ops.create_cube(form, size=2)
        else:
            bmesh.ops.create_cone(form, cap_ends=True, segments=16, radius1=1, radius2=1, depth=2)
        form.to_mesh(mesh)
        form.free()
        mesh.materials.append(material)
        for face in mesh.polygons:
            face.use_smooth = kind != "box"
        obj = link(bpy.data.objects.new(name, mesh))
        obj.matrix_world = Matrix.LocRotScale(Vector(at), Quaternion() @ Matrix.Rotation(0, 3, "X").to_quaternion()
                if turn == (0, 0, 0) else (Matrix.Rotation(turn[2], 3, "Z") @ Matrix.Rotation(turn[1], 3, "Y")
                @ Matrix.Rotation(turn[0], 3, "X")).to_quaternion(), Vector(size))
        return self.hold(obj, bone)

    def moustache(self, color, width=0.034, thick=0.007, curl=0.0, drop=0.008):
        eyes = self.head()
        nose = min((self.touch(0, eyes.z - k * 0.002) for k in range(8, 32)), key=lambda p: p.y)
        base = nose.z - 0.0165 * self.size
        points, widths = [], []
        for k in range(-6, 7):
            t = k / 6.0
            x = t * width
            z = base - abs(t) ** 1.5 * drop + max(0.0, abs(t) - 0.6) * curl
            place = self.touch(x, z)
            points.append(place + Vector((0, -0.002 - max(0.0, abs(t) - 0.8) * curl * 0.3, 0)))
            widths.append(thick * (1.0 - abs(t) ** 3 * 0.75) * (0.8 if k == 0 else 1.0))
        self.tube("moustache", points, widths, plain("moustache", color, 0.9))

    def glasses(self, frame, lens=None, radius=0.022, square=1.0):
        eyes = self.head()
        material = plain("frame", frame, 0.3)
        front = self.touch(0, eyes.z).y - 0.006
        for side in (-1, 1):
            middle = Vector((side * (self.eye + 0.002), front, eyes.z - 0.002))
            ring = []
            for k in range(17):
                a = math.tau * k / 16
                ring.append(middle + Vector((math.cos(a) * radius * 1.1, abs(math.cos(a)) * 0.002, math.sin(a) * radius * square)))
            self.tube(f"ring{side}", ring, [0.0021] * 17, material)
            self.tube(f"arm{side}", [middle + Vector((side * radius * 1.1, 0, 0.004)),
                    Vector((side * 0.078, eyes.y + 0.085, eyes.z + 0.006))], [0.002, 0.002], material)
            if lens:
                self.shape(f"lens{side}", "can", middle, (radius * 1.08, radius * square * 0.98, 0.001),
                        plain("lens", lens, 0.12), turn=(math.pi / 2, 0, 0))
        self.tube("bridge", [Vector((-(self.eye - radius), front, eyes.z)), Vector((0, front - 0.002, eyes.z + 0.005)),
                Vector((self.eye - radius, front, eyes.z))], [0.002] * 3, material)

    def shell(self, source, name, inside, away, material):
        """A second layer of cloth over a part of the clothes: vest, sari, jacket."""
        old = self.parts[source]
        obj = link(old.copy())
        obj.data = old.data.copy()
        obj.name = name
        form = bmesh.new()
        form.from_mesh(obj.data)
        bmesh.ops.delete(form, geom=[f for f in form.faces if not inside(f.calc_center_median())], context="FACES")
        form.normal_update()
        for v in form.verts:
            v.co += v.normal * away
        form.to_mesh(obj.data)
        form.free()
        obj.data.materials.clear()
        obj.data.materials.append(material)
        thick = obj.modifiers.new("thick", "SOLIDIFY")
        thick.thickness = away * 0.8
        self.parts[name] = obj
        return obj

    # --- Pose -------------------------------------------------------------

    def clear(self):
        for bone in self.rig.pose.bones:
            bone.rotation_mode = "QUATERNION"
            bone.matrix_basis = Matrix()
        bpy.context.view_layer.update()

    def turn(self, name, rotation):
        """Turns a bone around its own joint, in body axes."""
        bone = self.rig.pose.bones[name]
        old = bone.matrix.copy()
        place = Matrix.Translation(old.translation)
        bone.matrix = place @ rotation.to_matrix().to_4x4() @ place.inverted() @ old
        bpy.context.view_layer.update()

    def lean(self, forward=0.0, side=0.0, twist=0.0, bones=("spine_01", "spine_02", "spine_03")):
        for name in bones:
            self.turn(name, Quaternion((0, 0, 1), twist / len(bones)) @ Quaternion((1, 0, 0), forward / len(bones))
                    @ Quaternion((0, 1, 0), side / len(bones)))

    def look(self, yaw=0.0, pitch=0.0, roll=0.0):
        self.lean(pitch, roll, yaw, ("neck_01", "head"))

    def place(self, name):
        return self.rig.pose.bones[name].matrix.translation.copy()

    def arm(self, side, target, elbow=(0.4, 0.5, -1.0), fingers=(0, -1, 0), palm=(0, 0, -1), curl=(0.2,) * 5):
        """`target` is relative to the shoulder in arm lengths, x away from the body. curl: thumb to little finger."""
        flip = 1 if side == "l" else -1
        mirror = Vector((flip, 1, 1))
        upper, lower, hand = f"upperarm_{side}", f"lowerarm_{side}", f"hand_{side}"
        one = (self.rest[lower].translation - self.rest[upper].translation).length
        two = (self.rest[hand].translation - self.rest[lower].translation).length
        start = self.place(upper)
        way = Vector(target) * mirror * (one + two)
        far = min(way.length, (one + two) * 0.985)
        way.normalize()
        hint = Vector(elbow) * mirror
        hint = (hint - way * hint.dot(way)).normalized()
        angle = math.acos(max(-1.0, min(1.0, (one * one + far * far - two * two) / (2 * one * far))))
        joint = start + (way * math.cos(angle) + hint * math.sin(angle)) * one
        end = start + way * far
        self.turn(upper, (self.place(lower) - start).rotation_difference(joint - start))
        self.turn(lower, (self.place(hand) - joint).rotation_difference(end - joint))
        # The hand: fingers and palm as asked, and the forearm takes a part of the twist.
        fingers, palm = (Vector(fingers) * mirror).normalized(), (Vector(palm) * mirror).normalized()
        for share in (0.55, 1.0):
            f0 = (self.place(f"middle_01_{side}") - self.place(hand)).normalized()
            across = self.place(f"index_01_{side}") - self.place(f"pinky_01_{side}")
            n0 = f0.cross(across).normalized() * flip
            wanted = self._frame(fingers, palm) @ self._frame(f0, n0).transposed()
            q = wanted.to_quaternion()
            if share < 1.0:
                axis = (end - joint).normalized()
                along = Vector((q.x, q.y, q.z)).dot(axis)
                twist = 2 * math.atan2(along, q.w)
                twist = (twist + math.pi) % math.tau - math.pi
                self.turn(lower, Quaternion(axis, twist * share))
            else:
                self.turn(hand, q)
        for finger, amount in zip(("thumb", "index", "middle", "ring", "pinky"), curl):
            for k in (1, 2, 3):
                name = f"{finger}_0{k}_{side}"
                bone = self.rig.pose.bones[name]
                line = bone.matrix.col[1].to_3d().normalized()
                axis = line.cross(palm)
                if axis.length > 0.05:
                    self.turn(name, Quaternion(axis.normalized(), amount * (0.6 if finger == "thumb" else 1.0)))

    @staticmethod
    def _frame(y, z):
        z = (z - y * z.dot(y)).normalized()
        return Matrix((y.cross(z), y, z)).transposed()

    def face(self, **weights):
        keys = self.body.data.shape_keys.key_blocks
        for face in FACES:
            keys[face].value = weights.get(face.replace("-", "_"), 0.0)

    def key(self, frame):
        for bone in self.rig.pose.bones:
            bone.keyframe_insert("rotation_quaternion", frame=frame)
            if bone.name in ("Root", "pelvis"):
                bone.keyframe_insert("location", frame=frame)


FIST = (0.7, 1.35, 1.4, 1.4, 1.4)
POINT = (0.8, 0.02, 1.4, 1.45, 1.45)
OPEN = (0.0, 0.08, 0.1, 0.12, 0.15)
SOFT = (0.2, 0.3, 0.4, 0.45, 0.5)
