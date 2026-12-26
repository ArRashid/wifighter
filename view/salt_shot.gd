class_name SaltShot
extends Node3D
## A handful of salt that breaks over the floor like a wave: grains that rise in front and fall behind, crystals that
## glitter, a thin mist. Follows from the age of the shot; when it is over the salt splashes up.

const GRAINS: int = 220
const GO: float = 24.0
const WHITE: Color = Color(0.93, 0.97, 1.0)

static var _grain: BoxMesh

var _half: float
var _high: float
var _grains: MultiMesh = MultiMesh.new()
var _mist: Puffs = Puffs.new(20, Color(0.90, 0.95, 1.0, 0.62))
var _bands: Array[MeshInstance3D] = []
var _stars: Array[MeshInstance3D] = []
var _age: float = 0.0
var _gone: float = 0.0
var _gold: bool = false


func _init(half: float, high: float) -> void:
	_half = half
	_high = high
	if _grain == null:
		_grain = BoxMesh.new()
		_grain.size = Vector3.ONE
		var white: StandardMaterial3D = StandardMaterial3D.new()
		white.albedo_color = Color(0.95, 0.97, 1.0)
		white.roughness = 0.2
		white.emission_enabled = true
		white.emission = Color(0.42, 0.45, 0.50)
		_grain.material = white
	_grains.transform_format = MultiMesh.TRANSFORM_3D
	_grains.mesh = _grain
	_grains.instance_count = GRAINS
	var all: MultiMeshInstance3D = MultiMeshInstance3D.new()
	all.multimesh = _grains
	all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	all.custom_aabb = AABB(Vector3(-3, -1, -2), Vector3(6, 4, 4))
	add_child(all)
	add_child(_mist)
	for k: int in 2:
		var band: MeshInstance3D = Puffs.trail(1.5 - 0.5 * k, high * (0.75 - 0.25 * k), Color(0.75, 0.90, 1.0), 0.4)
		band.position = Vector3(half * 0.4, high * (0.35 + 0.28 * k), 0.06 - 0.2 * k)
		add_child(band)
		_bands.append(band)
	for k: int in 3:
		var star: MeshInstance3D = HandThings.glint()
		add_child(star)
		_stars.append(star)


func animate(shot: ShotState) -> void:
	_age = shot.age
	_gone = 0.0
	_gold = shot.with_power == 1
	_show()


## Always the same number between 0 and 1 for the same grain.
static func _any(k: int, n: float) -> float:
	return fposmod(sin(k * 12.9898 + n * 78.233) * 43758.5453, 1.0)


func _show() -> void:
	var grown: float = smoothstep(-2.0, 7.0, _age)
	var over: float = clampf(_gone / GO, 0.0, 1.0)
	for k: int in GRAINS:
		var part: float = fposmod(_any(k, 1.0) + _age * (0.045 + 0.02 * _any(k, 2.0)), 1.0)
		var tall: float = _high * (0.45 + 0.75 * _any(k, 3.0)) * grown
		# Up in front, over, and down behind: a wave that breaks.
		var at: Vector3 = Vector3(_half * (0.9 - 0.5 * _any(k, 4.0)) - part * part * (0.5 + 0.8 * _any(k, 5.0)) + 0.14 * sin(part * PI), 0.015 + tall * 4.0 * part * (1.0 - part), (_any(k, 6.0) - 0.5) * 0.62)
		if _gone > 0.0:
			var t: float = _gone / 60.0
			at += Vector3((_any(k, 7.0) - 0.25) * 2.6, 1.2 + 2.6 * _any(k, 8.0), (_any(k, 9.0) - 0.5) * 1.6) * t + Vector3(0, -6.5 * t * t, 0)
			at.y = maxf(at.y, 0.012)
		var size: float = (0.034 if k % 7 == 0 else 0.011 + 0.010 * _any(k, 10.0)) * (1.0 - smoothstep(0.6, 1.0, over)) * maxf(0.2, grown)
		var turn: float = _age * 0.3 + k
		_grains.set_instance_transform(k, Transform3D(Basis(Vector3(0.6, 0.64, 0.48), turn).scaled(Vector3.ONE * maxf(size, 0.0005)), at))
	for k: int in _mist.count():
		var part: float = fposmod(k * 0.618 + _age * 0.05, 1.0)
		var curl: float = part * 4.2
		_mist.put(k, Vector3(_half * 0.5 - part * 1.35 + 0.10 * sin(curl), 0.08 + _high * 0.62 * sin(minf(part * 2.6, 1.0) * PI * 0.5) * (1.0 - part * 0.75) + over * 0.35, 0.24 * sin(k * 2.7)),
				(0.20 + 0.36 * part) * (1.0 + over), grown * smoothstep(0.0, 0.12, part) * (1.0 - part) * (1.0 - over))
	for k: int in _bands.size():
		_bands[k].visible = _gone <= 0.0
		var paint: ShaderMaterial = _bands[k].material_override
		paint.set_shader_parameter(&"tint", Color(1.0, 0.80, 0.42) if _gold else Color(0.72, 0.88, 1.0))
		paint.set_shader_parameter(&"power", grown * (1.0 if _gold else 0.7))
	for k: int in _stars.size():
		var beat: float = fposmod(_age * 0.11 + k * 0.37, 1.0)
		var round: int = int(floorf(_age * 0.11 + k * 0.37)) * 3 + k
		_stars[k].visible = over < 0.5
		_stars[k].position = Vector3(_half * (0.8 - 2.2 * _any(round, 1.0)), 0.08 + _high * 0.85 * _any(round, 2.0) + over * 0.5, 0.15)
		_stars[k].scale = Vector3.ONE * maxf(0.01, sin(PI * beat) * (1.5 + 1.2 * _any(round, 3.0)) * grown)
		(_stars[k].material_override as ShaderMaterial).set_shader_parameter(&"tint", Color(1.0, 0.86, 0.5) if _gold else WHITE)


func leave(delta: float) -> bool:
	_gone += delta * 60.0
	_show()
	return _gone >= GO
