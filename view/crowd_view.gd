class_name CrowdView
extends Node3D
## The people of the Dandi March: ten marchers in white khadi, drawn as one mesh. They walk or run as
## fast as the rules move them; place, step and visibility follow from the state of the shot alone.
## Made by assets/crowd/build.

const MESH: ArrayMesh = preload("res://assets/crowd/crowd_mesh.res")
const MOVES: Texture2D = preload("res://assets/crowd/crowd_moves.res")
const PICTURE: Texture2D = preload("res://assets/crowd/crowd.png")
const SHADER: Shader = preload("res://assets/crowd/crowd.gdshader")
## Metres of one cycle of two steps, walking and running, as in assets/crowd/build/gait.py.
const STRIDE_WALK: float = 1.44
const STRIDE_RUN: float = 2.80
## Ticks between two hits, see FightSim._resolve_shots.
const HIT_WAIT: int = 9
## Ticks in which one of them comes and goes. Short, for a half seen body is drawn in dots.
const COME: float = 5.0
const GO: float = 6.0
## Ahead, behind the fighters, and where in the step everybody is. All stay behind the fighters,
## so that one always sees who is hit.
const PLACES: Array[Vector3] = [
	Vector3(0.62, -0.42, 0.00), Vector3(0.12, -0.50, 0.37), Vector3(0.30, -0.98, 0.62), Vector3(-0.08, -1.45, 0.18),
	Vector3(-0.42, -0.40, 0.81), Vector3(-0.28, -0.95, 0.09), Vector3(0.66, -1.42, 0.52), Vector3(-0.92, -0.62, 0.45),
	Vector3(-0.66, -1.38, 0.71), Vector3(-1.10, -1.12, 0.27),
]

var _paint: ShaderMaterial = ShaderMaterial.new()
var _people: PackedVector4Array = []
var _dust: CPUParticles3D
var _dust_paint: StandardMaterial3D = Toon.glow(Color(0.80, 0.70, 0.56, 0.0))
var _run: float = 1.0
var _cycle: float = 0.0
var _speed: float = 0.0
## Ticks since the shot is over, below 0 while it runs.
var _gone: float = -1.0
var _age: float = 0.0


func _init() -> void:
	_paint.shader = SHADER
	_paint.set_shader_parameter(&"picture", PICTURE)
	_paint.set_shader_parameter(&"moves", MOVES)
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = MESH
	body.material_override = _paint
	add_child(body)
	_people.resize(PLACES.size())
	_dust = _build_dust()
	add_child(_dust)


## `total` is how often the shot can hit. Also used after a jump in time, then it just goes on from there.
func show_state(shot: ShotState, total: int, delta: float) -> void:
	_gone = -1.0
	_age = shot.age
	_dust.emitting = true
	_speed = absf(shot.speed) * 0.06
	# Slow ticks come only after hits, so the way behind them is known without remembering it.
	var slow: float = clampf(HIT_WAIT * (total - shot.hits) - shot.wait, 0.0, shot.age)
	_cycle = absf(shot.speed) / 1000.0 * ((shot.age - slow) / STRIDE_RUN + slow * 0.25 / STRIDE_WALK)
	_run = move_toward(_run, 0.0 if shot.wait > 0 else 1.0, delta * 7.0)
	_show()


## The shot is over: they run on and fade. True when nothing is left.
func leave(delta: float) -> bool:
	_gone = maxf(_gone, 0.0) + delta * 60.0
	_dust.emitting = false
	_run = move_toward(_run, 1.0, delta * 7.0)
	position.x += lerpf(_speed * 0.25, _speed, _run) * delta
	_cycle += lerpf(_speed * 0.25 / STRIDE_WALK, _speed / STRIDE_RUN, _run) * delta
	_show()
	return _gone > GO + 10.0


## How far one of them can be seen, 0 to 1. The first come and go first.
func seen(k: int) -> float:
	var late: float = (0.7 - PLACES[k].x) * 2.5
	var part: float = smoothstep(0.0, COME, _age - late)
	if _gone >= 0.0:
		part *= 1.0 - smoothstep(0.0, GO, _gone - late)
	return part


func _show() -> void:
	for k: int in PLACES.size():
		_people[k] = Vector4(PLACES[k].x, PLACES[k].y, _cycle + PLACES[k].z, seen(k))
	_paint.set_shader_parameter(&"people", _people)
	_paint.set_shader_parameter(&"run", _run)
	_paint.set_shader_parameter(&"wind", _cycle)
	_dust_paint.albedo_color.a = 0.28 * seen(5)


## Dry ground under twenty feet.
func _build_dust() -> CPUParticles3D:
	var paint: StandardMaterial3D = _dust_paint
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.albedo_texture = ShotView.soft_spot()
	paint.vertex_color_use_as_albedo = true
	var puff: QuadMesh = QuadMesh.new()
	puff.size = Vector2(0.62, 0.42)
	puff.material = paint
	var dust: CPUParticles3D = CPUParticles3D.new()
	dust.mesh = puff
	dust.amount = 28
	dust.lifetime = 0.7
	# Not yet born ones would be drawn as black spots.
	dust.preprocess = 0.7
	dust.local_coords = false
	# Not in the mirror of the floor.
	dust.layers = Studio.LAYER_STUDIO
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.position = Vector3(-0.35, 0.24, -0.75)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.9, 0.04, 0.55)
	dust.direction = Vector3.UP
	dust.spread = 50.0
	dust.gravity = Vector3.ZERO
	dust.initial_velocity_min = 0.15
	dust.initial_velocity_max = 0.5
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.3
	var fade: Gradient = Gradient.new()
	fade.offsets = [0.0, 0.25, 1.0]
	fade.colors = [Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)]
	dust.color_ramp = fade
	return dust
