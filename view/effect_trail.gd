class_name LimbTrail
extends MeshInstance3D
## A short band of light behind the fist or foot of a basic blow. Follows from the state: which move,
## which tick. Special moves have effects of their own.

const LONG: int = 10
const HANDS: Array[StringName] = [&"RightHand", &"LeftHand"]
const FEET: Array[StringName] = [&"RightFoot", &"LeftFoot"]
const PUNCHES: Array[Move.Id] = [Move.Id.PUNCH, Move.Id.PUNCH_2, Move.Id.PUNCH_3, Move.Id.LOW_PUNCH, Move.Id.AIR_PUNCH, Move.Id.DASH_PUNCH]
const KICKS: Array[Move.Id] = [Move.Id.KICK, Move.Id.KICK_2, Move.Id.LOW_KICK, Move.Id.AIR_KICK, Move.Id.DASH_KICK]
const STRONG: Array[Move.Id] = [Move.Id.PUNCH_3, Move.Id.KICK_2, Move.Id.DASH_KICK]

static var _paint: StandardMaterial3D

var _band: ImmediateMesh = ImmediateMesh.new()
## Places of both fists or feet, newest first, and of the one that hits.
var _paths: Array[PackedVector3Array] = [[], []]
var _tips: PackedVector3Array = []
var _bones: Dictionary[StringName, int] = {}
var _move: int = 0


func _init() -> void:
	if _paint == null:
		_paint = Toon.glow(Color(1, 1, 1, 0.99))
		_paint.vertex_color_use_as_albedo = true
		_paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		# Bright in the middle, soft at both edges.
		var soft: GradientTexture1D = GradientTexture1D.new()
		soft.width = 32
		soft.gradient = Gradient.new()
		soft.gradient.set_color(0, Color.BLACK)
		soft.gradient.set_color(1, Color.BLACK)
		soft.gradient.add_point(0.5, Color.WHITE)
		_paint.albedo_texture = soft
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh = _band
	material_override = _paint
	layers = Studio.LAYER_MAIN
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 2.0


func show_state(fighter: FighterState, move: Move, skeleton: Skeleton3D, still: bool) -> void:
	if skeleton == null or still:
		return # While the world stands still, so does the band.
	var limbs: Array[StringName] = _limbs_of(fighter, move)
	if fighter.move != _move or fighter.act != FighterState.Act.MOVE:
		_paths = [[], []]
	_move = fighter.move
	if limbs.is_empty():
		_tips.resize(maxi(0, _tips.size() - 2))
	else:
		_follow(limbs, skeleton, fighter.face)
	_draw_band(fighter.move in STRONG)


## A band too small to be seen.
func warm_up(at: Vector3) -> void:
	_band.clear_surfaces()
	_band.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 3:
		_band.surface_set_color(Color.BLACK)
		_band.surface_set_uv(Vector2.ZERO)
		_band.surface_add_vertex(at + Vector3(k * 0.001, k % 2 * 0.001, 0))
	_band.surface_end()
	show()


func _limbs_of(fighter: FighterState, move: Move) -> Array[StringName]:
	if fighter.act != FighterState.Act.MOVE or move == null:
		return []
	if fighter.tick < move.startup - 6 or fighter.tick > move.startup + move.active + 2:
		return []
	if fighter.move in PUNCHES:
		return HANDS
	if fighter.move in KICKS:
		return FEET
	return []


## The one stretched furthest to the opponent is the one that hits; of the feet it is also the higher one.
func _follow(limbs: Array[StringName], skeleton: Skeleton3D, face: int) -> void:
	var best: float = -INF
	for k: int in 2:
		var at: Vector3 = _place(skeleton, limbs[k])
		_paths[k].insert(0, at)
		if _paths[k].size() > LONG:
			_paths[k].resize(LONG)
		var reach: float = at.x * face + (at.y if limbs == FEET else 0.0)
		if reach > best:
			best = reach
			_tips = _paths[k].duplicate()


func _place(skeleton: Skeleton3D, bone: StringName) -> Vector3:
	if not _bones.has(bone):
		_bones[bone] = skeleton.find_bone(bone)
	return skeleton.global_transform * skeleton.get_bone_global_pose(_bones[bone]).origin if _bones[bone] >= 0 else Vector3.ZERO


## Always turned to the camera, which looks along z.
func _draw_band(strong: bool) -> void:
	_band.clear_surfaces()
	visible = _tips.size() > 2 and _tips[0].distance_to(_tips[-1]) > 0.12
	if not visible:
		return
	var tint: Color = Color(1.0, 0.6, 0.2) if strong else Color(0.7, 0.85, 1.0)
	var wide: float = 0.17 if strong else 0.11
	var last: int = _tips.size() - 1
	var side: Vector3 = Vector3.UP
	_band.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k: int in last + 1:
		var along: Vector3 = _tips[maxi(k - 1, 0)] - _tips[mini(k + 1, last)]
		var across: Vector3 = Vector3(-along.y, along.x, 0)
		if across.length() > 0.004:
			side = across.normalized()
		var left: float = 1.0 - k / float(last)
		for edge: int in [-1, 1]:
			_band.surface_set_color(Color(tint * left * (1.0 if strong else 0.6), 1.0))
			_band.surface_set_uv(Vector2(0.5 + edge * 0.5, 0.5))
			_band.surface_add_vertex(_tips[k] + side * edge * wide * (0.35 + 0.65 * left))
	_band.surface_end()
