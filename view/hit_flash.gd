class_name HitFlash
extends Node3D
## Light and flying sparks where a blow lands. Made once and used again: see FightEffects.

enum Kind { LIGHT, KICK, LAUNCH, HEAVY, BLOCK, COUNTER }

## Size in metres, seconds, sparks, their speed, colour.
const LOOKS: Dictionary[Kind, Array] = {
	Kind.LIGHT: [0.75, 0.2, 7, 2.6, Color(1.0, 0.72, 0.3)],
	Kind.KICK: [1.15, 0.26, 12, 3.8, Color(1.0, 0.5, 0.12)],
	Kind.LAUNCH: [1.75, 0.34, 16, 5.0, Color(1.0, 0.7, 0.18)],
	Kind.HEAVY: [1.9, 0.36, 24, 6.0, Color(1.0, 0.42, 0.12)],
	Kind.BLOCK: [1.0, 0.24, 8, 2.8, Color(0.25, 0.65, 1.0)],
	Kind.COUNTER: [1.7, 0.36, 18, 5.0, Color(0.78, 0.3, 1.0)],
}
const SPARKS_LAST: float = 0.42

static var _shader: Shader = preload("res://view/hit_flash.gdshader")
static var _fading: Curve

var kind: Kind = Kind.LIGHT
## 1 is the usual size; sparks and light follow it.
var size: float = 1.0

var _age: float = 9.0
var _time: float = 0.3
var _paint: ShaderMaterial = ShaderMaterial.new()
var _glow: StandardMaterial3D = Toon.glow(Color.WHITE)
var _star: MeshInstance3D
var _sparks: CPUParticles3D = CPUParticles3D.new()


func _init() -> void:
	_paint.shader = _shader
	_star = Toon.add(self, QuadMesh.new(), _paint)
	_star.layers = Studio.LAYER_MAIN
	_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_sparks()
	hide()


## `way`: 1 when the blow goes to the right.
func burst(at: Vector3, how: Kind, way: float, view: Basis = Basis.IDENTITY, how_big: float = 1.0) -> void:
	var look: Array = LOOKS[how]
	kind = how
	size = how_big
	_age = 0.0
	_time = look[1]
	position = at
	basis = view
	_star.scale = Vector3.ONE * (look[0] as float) * size
	_paint.set_shader_parameter(&"kind", int(how))
	_paint.set_shader_parameter(&"tint", look[4])
	_paint.set_shader_parameter(&"way", way)
	_paint.set_shader_parameter(&"seed", randf() * TAU)
	_paint.set_shader_parameter(&"age", 0.0)
	_glow.albedo_color = (look[4] as Color).lightened(0.45)
	_sparks.amount = look[2]
	_sparks.scale_amount_min = 0.4 * size
	_sparks.scale_amount_max = size
	_sparks.direction = Vector3(way * 0.25, 1, 0.1) if how == Kind.LAUNCH else Vector3(way, 0.5, 0.2)
	_sparks.spread = 28.0 if how == Kind.LAUNCH else 55.0
	_sparks.initial_velocity_min = (look[3] as float) * 0.35
	_sparks.initial_velocity_max = look[3]
	_star.show()
	show()
	_sparks.restart()


func is_free() -> bool:
	return not visible


func color() -> Color:
	return LOOKS[kind][4]


## 1 when it lands, 0 when it is over.
func strength() -> float:
	return clampf(1.0 - _age / _time, 0.0, 1.0) if visible else 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	if _age < _time:
		_paint.set_shader_parameter(&"age", _age / _time)
	else:
		_star.hide()
	if _age > maxf(_time, SPARKS_LAST):
		hide()


func _build_sparks() -> void:
	if _fading == null:
		_fading = Curve.new()
		_fading.add_point(Vector2(0, 1))
		_fading.add_point(Vector2(1, 0))
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.explosiveness = 1.0
	_sparks.lifetime = SPARKS_LAST - 0.02
	_sparks.gravity = Vector3(0, -7, 0)
	_sparks.particle_flag_align_y = true
	_sparks.scale_amount_min = 0.4
	_sparks.scale_amount_curve = _fading
	_sparks.layers = Studio.LAYER_MAIN
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var streak: BoxMesh = BoxMesh.new()
	streak.size = Vector3(0.012, 0.13, 0.012)
	streak.material = _glow
	_sparks.mesh = streak
	add_child(_sparks)
