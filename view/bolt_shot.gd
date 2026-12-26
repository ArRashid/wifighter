class_name BoltShot
extends Node3D
## Free electricity: lightning that runs along the floor and stands up as high as a man, new every third tick.
## The shapes are made once; which of them is seen follows from the age of the shot.

const SHAPES: int = 6
const GO: float = 9.0

static var _paint: ShaderMaterial
static var _tall: Array[ArrayMesh] = []
static var _flat: Array[ArrayMesh] = []

var _half: float
var _high: float
var _upright: Array[MeshInstance3D] = []
var _creeping: Array[MeshInstance3D] = []
var _pool: MeshInstance3D
var _pool_paint: StandardMaterial3D = Toon.glow(Color(0.35, 0.62, 1.0, 0.8))
var _gone: float = -1.0
var _age: int = 0


func _init(half: float, high: float) -> void:
	_half = half
	_high = high
	if _tall.is_empty():
		for k: int in SHAPES:
			_tall.append(bolt(1.0, 11, 0.13, 0.026, k + 1))
			_flat.append(bolt(1.0, 9, 0.12, 0.022, k + 20))
	for k: int in 4:
		_upright.append(_add())
	for k: int in 5:
		_creeping.append(_add())
	_pool_paint.albedo_texture = ShotView.soft_spot()
	_pool_paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_pool_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(half * 5.0, 1.7)
	_pool = Toon.add(self, plane, _pool_paint, Vector3(-half * 0.6, 0.02, 0))
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add() -> MeshInstance3D:
	var one: MeshInstance3D = MeshInstance3D.new()
	one.material_override = paint()
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(one)
	return one


func animate(shot: ShotState) -> void:
	_gone = -1.0
	_age = shot.age
	_show(1.0, shot.wait > 0)


## The current is used up: it flickers out.
func leave(delta: float) -> bool:
	_gone = maxf(0.0, _gone) + delta * 60.0
	_age += 1
	_show(1.0 - _gone / GO, false)
	return _gone >= GO


func _show(power: float, hits: bool) -> void:
	var beat: int = _age / 3
	var grown: float = smoothstep(0.0, 5.0, _age)
	for k: int in _upright.size():
		var chance: int = _some(beat * 7 + k * 3)
		_upright[k].visible = power > 0.0 and (chance % 5 != 0 or hits) and (_gone < 0.0 or chance % 2 == 0)
		_upright[k].mesh = _tall[(chance + k) % SHAPES]
		var tall: float = _high * grown * (0.62 + 0.38 * ((chance / 7) % 10) / 10.0) * (1.0 if k < 2 or hits else 0.55)
		_upright[k].position = Vector3(_half * (0.75 - 0.62 * k + 0.25 * ((chance / 3) % 9 - 4) / 4.0), 0.0, 0.12 - 0.09 * k)
		_upright[k].scale = Vector3(tall * 0.8 * (1.0 if chance % 2 == 0 else -1.0), maxf(tall, 0.05), 1.0)
		_upright[k].rotation.z = 0.22 * ((chance / 11) % 9 - 4) / 4.0
	for k: int in _creeping.size():
		var chance: int = _some(beat * 5 + k * 11 + 100)
		_creeping[k].visible = power > 0.0 and chance % 6 != 0
		_creeping[k].mesh = _flat[(chance + k) % SHAPES]
		var long: float = (0.9 + 0.5 * ((chance / 5) % 10) / 10.0) * grown
		_creeping[k].position = Vector3(_half * 0.95, 0.035 + 0.02 * k, 0.34 - 0.17 * k)
		_creeping[k].rotation = Vector3(-0.9, 0.12 * (k - 2), PI * 0.5 - 0.03)
		_creeping[k].scale = Vector3(1.0, maxf(long * 1.5, 0.05), 1.0)
	_pool_paint.albedo_color.a = 0.75 * maxf(0.0, power) * grown * (0.75 + 0.25 * (beat % 2))


## The same number for the same moment on every device and after every jump in time.
static func _some(number: int) -> int:
	return absi((number * 1103515245 + 12345) >> 7) % 9973


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://view/bolt.gdshader")
	return _paint


## A jagged ribbon along y with two branches; x of its UV runs across.
static func bolt(tall: float, steps: int, wild: float, thick: float, seed_: int) -> ArrayMesh:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line: PackedVector2Array = [Vector2.ZERO]
	for k: int in range(1, steps + 1):
		line.append(Vector2(random.randf_range(-wild, wild) * tall * (1.0 if k < steps else 0.4), tall * (k + random.randf_range(-0.3, 0.3) * float(k < steps)) / steps))
	_ribbon(tool, line, thick * tall, 0.25)
	for branch: int in 2:
		var from: int = random.randi_range(2, steps - 3)
		var side: float = 1.0 if branch == 0 else -1.0
		var twig: PackedVector2Array = [line[from]]
		for k: int in 3:
			twig.append(twig[-1] + Vector2(side * random.randf_range(0.03, 0.13), random.randf_range(0.02, 0.10)) * tall)
		_ribbon(tool, twig, thick * tall * 0.6, 0.0)
	return tool.commit()


static func _ribbon(tool: SurfaceTool, line: PackedVector2Array, thick: float, end: float) -> void:
	for k: int in line.size() - 1:
		var a: Vector2 = line[k]
		var b: Vector2 = line[k + 1]
		var wide: Array[Vector2] = []
		for at: int in [k, k + 1]:
			var way: Vector2 = (line[mini(at + 1, line.size() - 1)] - line[maxi(at - 1, 0)]).normalized()
			wide.append(way.orthogonal() * thick * lerpf(1.0, end, float(at) / (line.size() - 1)) * 2.4)
		var points: Array[Vector2] = [a - wide[0], a + wide[0], b - wide[1], b + wide[1]]
		for corner: int in [0, 1, 2, 2, 1, 3]:
			tool.set_uv(Vector2(corner % 2, float(k + corner / 2) / (line.size() - 1)))
			tool.set_normal(Vector3.BACK)
			tool.add_vertex(Vector3(points[corner].x, points[corner].y, 0))
