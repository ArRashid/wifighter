class_name HitFlash
extends Node3D
## Light and flying sparks where a blow lands. Removes itself.

const TIME: float = 0.26
const FIRE: Color = Color(1.0, 0.55, 0.12)
const SHIELD: Color = Color(0.25, 0.65, 1.0)

static var _shader: Shader = preload("res://view/hit_flash.gdshader")

var _age: float = 0.0
var _paint: ShaderMaterial


## `power` 0.6 for a light blow, 1.3 for a heavy one. `way`: 1 when the blow goes to the right.
func _init(at: Vector3, power: float, way: float, shield: bool = false) -> void:
	position = at
	_paint = ShaderMaterial.new()
	_paint.shader = _shader
	_paint.set_shader_parameter(&"tint", SHIELD if shield else FIRE)
	_paint.set_shader_parameter(&"seed", randf() * TAU)
	_paint.set_shader_parameter(&"shield", shield)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 1.15 * power
	Toon.add(self, quad, _paint)
	add_child(_sparks(power, way, SHIELD if shield else FIRE))


func _process(delta: float) -> void:
	_age += delta
	_paint.set_shader_parameter(&"age", minf(_age / TIME, 1.0))
	if _age > 0.7:
		queue_free()


func _sparks(power: float, way: float, color: Color) -> CPUParticles3D:
	var sparks: CPUParticles3D = CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = int(18 * power)
	sparks.lifetime = 0.4
	sparks.direction = Vector3(way, 0.5, 0.2)
	sparks.spread = 55.0
	sparks.gravity = Vector3(0, -7, 0)
	sparks.initial_velocity_min = 1.5 * power
	sparks.initial_velocity_max = 5.0 * power
	sparks.particle_flag_align_y = true
	sparks.scale_amount_min = 0.4
	var fading: Curve = Curve.new()
	fading.add_point(Vector2(0, 1))
	fading.add_point(Vector2(1, 0))
	sparks.scale_amount_curve = fading
	var streak: BoxMesh = BoxMesh.new()
	streak.size = Vector3(0.012, 0.13, 0.012)
	streak.material = Toon.glow(color.lightened(0.45))
	sparks.mesh = streak
	sparks.emitting = true
	return sparks
