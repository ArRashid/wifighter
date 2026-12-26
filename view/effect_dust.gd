class_name DustPuff
extends CPUParticles3D
## Dust from the floor: under a dash, a landing, a fall. Used again and again.

enum Kind { STEP, LANDING, FALL }

const AMOUNT: Array[int] = [12, 10, 20]
const SIZE: Array[float] = [0.34, 0.3, 0.44]
const SPEED: Array[float] = [2.4, 1.6, 2.8]

static var _paint: StandardMaterial3D
static var _growing: Curve
static var _fading: Gradient

var _left: float = 0.0


func _init() -> void:
	if _paint == null:
		_paint = Toon.glow(Color(0.74, 0.72, 0.8, 0.13))
		_paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_paint.albedo_texture = ShotView.soft_spot()
		_paint.vertex_color_use_as_albedo = true
		_growing = Curve.new()
		_growing.add_point(Vector2(0, 0.35))
		_growing.add_point(Vector2(1, 1))
		_fading = Gradient.new()
		_fading.set_color(0, Color.WHITE)
		_fading.set_color(1, Color(1, 1, 1, 0))
	emitting = false
	one_shot = true
	explosiveness = 0.9
	lifetime = 0.5
	mesh = QuadMesh.new()
	(mesh as QuadMesh).material = _paint
	layers = Studio.LAYER_MAIN
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	gravity = Vector3(0, 0.25, 0)
	damping_min = 2.5
	damping_max = 3.5
	angle_max = 360.0
	scale_amount_curve = _growing
	color_ramp = _fading
	hide()


## `way`: where the dust flies, 0 for both sides.
func puff(x: float, kind: Kind, way: float) -> void:
	position = Vector3(x, 0.15, 0.1)
	amount = AMOUNT[kind]
	direction = Vector3(way, 0.28, 0.12) if way != 0.0 else Vector3(0, 0.3, 0.4)
	spread = 22.0 if way != 0.0 else 85.0
	flatness = 0.75
	emission_box_extents = Vector3(0.55 if kind == Kind.FALL else 0.22, 0.05, 0.25)
	initial_velocity_min = SPEED[kind] * 0.1
	initial_velocity_max = SPEED[kind]
	scale_amount_min = SIZE[kind] * 0.3
	scale_amount_max = SIZE[kind]
	_left = lifetime + 0.05
	show()
	restart()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0 and visible:
		hide()
