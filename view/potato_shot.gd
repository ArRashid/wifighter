class_name PotatoShot
extends Node3D
## A thrown potato, or the stream of gold ones out of the Sona Machine. What did not hit yet flies, what is used up
## bursts into pieces. Places follow from the age of the shot; only the pieces have a life of their own.

const GRAVITY: float = 9.0
const LIFE: float = 24.0

## Many: the box is as long as the stream.
var _many: bool
var _gold: bool
var _half: float
var _middle: float
var _potatoes: Array[MeshInstance3D] = []
var _trail: Array[MeshInstance3D] = []
var _pieces: MultiMeshInstance3D
var _gone: float = -1.0
var _age: float = 0.0
var _speed: float = 0.0


func _init(many: bool, half: float, low: float, high: float) -> void:
	_many = many
	_half = half
	_middle = (low + high) * 0.5
	for k: int in 9 if many else 1:
		_potatoes.append(HandThings.potato(many))
		add_child(_potatoes[k])
		var paint: ShaderMaterial = ShaderMaterial.new()
		paint.shader = preload("res://view/shot_trail.gdshader")
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(0.75, 0.15) if many else Vector2(0.62, 0.19)
		var trail: MeshInstance3D = Toon.add(self, quad, paint)
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trail.append(trail)
	_pieces = _build_pieces()
	add_child(_pieces)


func animate(shot: ShotState, with_gold: bool, clock: float, total: int) -> void:
	_gone = -1.0
	_age = shot.age
	_speed = absf(shot.speed) * 0.06
	_gold = with_gold or _many
	_pieces.visible = false
	for k: int in _potatoes.size():
		var potato: MeshInstance3D = _potatoes[k]
		potato.visible = not _many or k < shot.hits + 3
		_trail[k].visible = potato.visible
		if _many:
			potato.position = _place(k)
			# While it hits, the first ones sink into him one after the other.
			if shot.hits < total:
				potato.position.x -= 0.25 * (total - shot.hits) / float(total)
		else:
			# Leaves the hand high and drops a little on its way.
			potato.position = Vector3(0.0, _middle + 0.36 * exp(-_age * 0.12), 0.0)
			potato.material_override = HandThings.potato_paint(_gold)
		potato.rotation = Vector3(k * 1.3, k * 0.7, -(_age * 0.42 + k + clock * 3.0))
		potato.scale = Vector3.ONE * (1.45 if _gold and not _many else 1.2)
		_trail[k].position = potato.position + Vector3(-0.32 if _many else -0.27, 0, -0.01)
		(_trail[k].material_override as ShaderMaterial).set_shader_parameter(&"tint", Color(1.0, 0.72, 0.15) if _gold else Color(0.85, 0.78, 0.66))
		(_trail[k].material_override as ShaderMaterial).set_shader_parameter(&"power", (1.0 if _gold else 0.42) * smoothstep(0.0, 4.0, _age))


## A swarm: spread over the box, it leaves the pipe of the machine behind him and widens on the way.
func _place(k: int) -> Vector3:
	var open: float = smoothstep(0.0, 9.0, _age)
	var along: float = (k * 0.618 - floorf(k * 0.618)) * 2.0 - 1.0
	var high: float = _middle + 0.10 + 0.36 * sin(k * 2.4) * open
	return Vector3(along * _half * 1.15 + 0.12, lerpf(0.98, high, open) + 0.05 * sin(_age * 0.3 + k * 2.0), lerpf(-0.75, 0.22 * cos(k * 3.1), open))


## Used up: it breaks. True when nothing is left.
func leave(delta: float) -> bool:
	if _gone < 0.0:
		_gone = 0.0
		_pieces.visible = true
		_pieces.position = Vector3(0.1, _potatoes[0].position.y, 0.05)
	_gone += delta * 60.0
	for k: int in _potatoes.size():
		_potatoes[k].visible = false
		_trail[k].visible = false
	_show_pieces()
	return _gone > LIFE


func _build_pieces() -> MultiMeshInstance3D:
	var pieces: MultiMeshInstance3D = MultiMeshInstance3D.new()
	pieces.multimesh = MultiMesh.new()
	pieces.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	pieces.multimesh.mesh = HandThings.potato_mesh()
	pieces.multimesh.instance_count = 22 if _many else 12
	pieces.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	pieces.visible = false
	return pieces


func _show_pieces() -> void:
	_pieces.material_override = HandThings.potato_paint(_gold)
	var t: float = _gone / 60.0
	for k: int in _pieces.multimesh.instance_count:
		var turn: float = k * 2.4
		var speed: Vector3 = Vector3(-0.9 + 1.5 * cos(turn), 1.7 + 1.3 * sin(turn * 1.7), 1.2 * sin(turn))
		var at: Vector3 = speed * t + Vector3(0, -GRAVITY * 0.5 * t * t, 0)
		var size: float = (0.32 + 0.22 * sin(k * 5.0)) * (1.0 - smoothstep(LIFE * 0.55, LIFE, _gone))
		_pieces.multimesh.set_instance_transform(k, Transform3D(Basis.from_euler(Vector3(turn + _gone * 0.3, k, _gone * 0.2)).scaled(Vector3.ONE * maxf(0.001, size)), at))
