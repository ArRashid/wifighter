class_name FighterShape
extends RefCounted
## Real size of a body, measured once from its mesh: the trunk, so that arms stay outside of it,
## the thighs, so that cloth lies on them,
## and the soles, so that he stands on them.

## From the hips up; each part is an oval as deep and wide as the body is there.
const TRUNK: Array[StringName] = [&"Hips", &"Spine", &"Chest", &"UpperChest"]


class Part:
	var bone: int
	## From the skeleton's directions at rest into those of the bone.
	var rest: Basis
	var low: float
	var high: float
	var wide: float
	var front: float
	var back: float


## Measured bodies, by the name of the model's file.
static var _known: Dictionary[String, FighterShape] = {}

var trunk: Array[Part] = []
## Radius of the thighs, 0 if unknown.
var thigh: float = 0.0
## Heel and ball seen from the foot, tip seen from the toes. Empty if unknown.
var soles: Dictionary[StringName, PackedVector3Array] = {}
## How far the toes of a flat foot come up against the clips, in radians.
var toes_up: Dictionary[StringName, float] = {}


static func of(path: String, skeleton: Skeleton3D) -> FighterShape:
	if not _known.has(path):
		_known[path] = FighterShape.new(skeleton)
	return _known[path]


func _init(skeleton: Skeleton3D) -> void:
	var points: Dictionary[int, PackedVector3Array] = {}
	var wanted: PackedInt32Array = []
	for bone: StringName in TRUNK + ([&"LeftUpperLeg", &"RightUpperLeg", &"LeftFoot", &"RightFoot", &"LeftToes", &"RightToes"] as Array[StringName]):
		if skeleton.find_bone(bone) >= 0:
			wanted.append(skeleton.find_bone(bone))
			points[skeleton.find_bone(bone)] = PackedVector3Array()
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		_collect(mesh, skeleton, wanted, points)
	for side: StringName in FighterModel.SIDES:
		_find_sole(skeleton, side, points)
	var legs: PackedFloat32Array = []
	for bone: StringName in [&"LeftUpperLeg", &"RightUpperLeg"] as Array[StringName]:
		for point: Vector3 in points.get(skeleton.find_bone(bone), PackedVector3Array()):
			legs.append(Vector2(point.x, point.z).length())
	thigh = _most(legs, 0.8)
	var shoulder: float = skeleton.get_bone_global_rest(skeleton.find_bone("LeftUpperArm")).origin.y
	for k: int in TRUNK.size():
		var bone: int = skeleton.find_bone(TRUNK[k])
		if bone < 0:
			continue
		var rest: Transform3D = skeleton.get_bone_global_rest(bone)
		var part: Part = Part.new()
		part.bone = bone
		part.rest = rest.basis.orthonormalized()
		part.low = 0.0 if k > 0 else -0.08 * skeleton.motion_scale
		var above: int = skeleton.find_bone(TRUNK[k + 1]) if k + 1 < TRUNK.size() else -1
		part.high = skeleton.get_bone_global_rest(above).origin.y - rest.origin.y if above >= 0 else shoulder - 0.09 * skeleton.motion_scale - rest.origin.y
		var sides: PackedFloat32Array = []
		var front: PackedFloat32Array = []
		var back: PackedFloat32Array = []
		for local: Vector3 in points[bone]:
			var point: Vector3 = part.rest * local
			# Not the shoulders, they would make the chest too wide.
			if point.y < part.low - 0.02 or point.y > part.high + 0.02:
				continue
			sides.append(absf(point.x))
			(front if point.z > 0.0 else back).append(absf(point.z))
		if sides.size() < 12 or front.is_empty() or back.is_empty() or part.high <= part.low:
			continue
		part.wide = _most(sides, 0.92)
		part.front = _most(front, 0.9)
		part.back = _most(back, 0.9)
		if above < 0:
			part.high += 0.10 * skeleton.motion_scale
		trunk.append(part)


## Shoes and feet are built at other angles than the ones the clips were made with. Here the foot is put
## as flat as in a clip, then turned until heel and toes touch the floor together.
func _find_sole(skeleton: Skeleton3D, side: StringName, points: Dictionary[int, PackedVector3Array]) -> void:
	var foot: int = skeleton.find_bone(side + "Foot")
	var toes: int = skeleton.find_bone(side + "Toes")
	if foot < 0 or toes < 0 or points[foot].size() < 8 or points[toes].size() < 8:
		return
	var flat: Basis = Basis(Vector3.RIGHT, FighterClips.FLAT)
	var from_foot: Basis = flat * skeleton.get_bone_global_rest(foot).basis.orthonormalized()
	var from_toes: Basis = flat * skeleton.get_bone_global_rest(toes).basis.orthonormalized()
	var joint: Vector3 = flat * (skeleton.get_bone_global_rest(toes).origin - skeleton.get_bone_global_rest(foot).origin)
	var tip: Vector3 = Vector3(0, INF, 0)
	for point: Vector3 in points[toes]:
		if (from_toes * point).y - (from_toes * point).z * 0.2 < (from_toes * tip).y - (from_toes * tip).z * 0.2 or tip.y == INF:
			tip = point
	var heel: Vector3
	var ball: Vector3
	var up: float = 0.0
	# Turning changes which point is the lowest, so it is done some times.
	for k: int in 6:
		var turn: Basis = Basis(Vector3.RIGHT, -up)
		var low: Vector2 = Vector2(INF, INF)
		for point: Vector3 in points[foot]:
			var place: Vector3 = turn * from_foot * point
			if place.z < 0.0 and place.y < low.x:
				low.x = place.y
				heel = point
			elif place.z > 0.05 * skeleton.motion_scale and place.y < low.y:
				low.y = place.y
				ball = point
		var front: Vector3 = turn * joint
		if low.x == INF or low.y == INF:
			return
		var gap: float = low.x - (front.y + (from_toes * tip).y)
		up = clampf(up + gap / (front.z - (turn * from_foot * heel).z), -0.5, 0.5)
	toes_up[side] = up
	soles[side] = [heel, ball, tip]


## How deep a point of the skeleton is inside the trunk, in metres; negative outside.
## `out` tells the way to the skin.
func depth(skeleton: Skeleton3D, point: Vector3, margin: float, out: Array[Vector3]) -> float:
	var worst: float = -1.0
	for part: Part in trunk:
		var bone: Transform3D = skeleton.get_bone_global_pose(part.bone)
		var into: Basis = bone.basis.orthonormalized() * part.rest.inverse()
		var local: Vector3 = into.inverse() * (point - bone.origin)
		if local.y < part.low or local.y > part.high:
			continue
		var deep: float = (part.front if local.z > 0.0 else part.back) + margin
		var wide: float = part.wide + margin
		var share: float = Vector2(local.x / wide, local.z / deep).length()
		var inside: float = (1.0 - share) * Vector2(local.x, local.z).length() / maxf(share, 0.05)
		if inside > worst:
			worst = inside
			out[0] = into * Vector3(local.x, 0, local.z).normalized() if share > 0.01 else into * Vector3.BACK
	return worst


## Height of the lowest point of the trunk, however it lies.
func lowest(skeleton: Skeleton3D) -> float:
	var least: float = INF
	for part: Part in trunk:
		var bone: Transform3D = skeleton.get_bone_global_pose(part.bone)
		var into: Basis = bone.basis.orthonormalized() * part.rest.inverse()
		var down: Vector3 = into.inverse() * Vector3.DOWN
		var out: float = Vector2(down.x * part.wide, down.z * (part.front if down.z > 0.0 else part.back)).length()
		least = minf(least, bone.origin.y + minf(into.y.y * part.low, into.y.y * part.high) - out)
	return least


## Half the depth of the chest or belly, whichever is more.
func girth() -> float:
	var most: float = 0.0
	for part: Part in trunk:
		most = maxf(most, part.front)
	return most


## Points that follow one of the wanted bones more than any other, seen from that bone.
func _collect(mesh: MeshInstance3D, skeleton: Skeleton3D, wanted: PackedInt32Array, points: Dictionary[int, PackedVector3Array]) -> void:
	var skin: Skin = mesh.skin
	if skin == null or not mesh.mesh is ArrayMesh:
		return
	var bone_of: PackedInt32Array = []
	for k: int in skin.get_bind_count():
		var name: StringName = skin.get_bind_name(k)
		bone_of.append(skeleton.find_bone(name) if not name.is_empty() else skin.get_bind_bone(k))
	for surface: int in mesh.mesh.get_surface_count():
		var arrays: Array = mesh.mesh.surface_get_arrays(surface)
		var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_BONES] == null or places.is_empty():
			continue
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var each: int = bones.size() / places.size()
		# Every third point is enough.
		for v: int in range(0, places.size(), 3):
			var best: int = v * each
			for k: int in range(v * each + 1, (v + 1) * each):
				if weights[k] > weights[best]:
					best = k
			var bone: int = bone_of[bones[best]]
			if wanted.has(bone):
				points[bone].append(skin.get_bind_pose(bones[best]) * places[v])


static func _most(values: PackedFloat32Array, share: float) -> float:
	if values.is_empty():
		return 0.0
	values.sort()
	return values[int((values.size() - 1) * share)]
