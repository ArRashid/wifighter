class_name CrowdView
extends Node3D
## A crowd drawn as one mesh: the ten marchers of the Dandi March, the six blindfolded fans of the Andhbhakt attack,
## or the six reporters and the dog of the Godi Media attack. They walk or run as fast as the rules move them; place,
## step and visibility follow from the state of the shot alone.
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
## So many of the ten fans come for one special.
const FANS: int = 6
## Reporters: two with microphones in front, the long pole, the camera, two with flashes, and the dog before all of them.
const PRESS_PLACES: Array[Vector3] = [
	Vector3(0.12, -0.44, 0.00), Vector3(-0.10, -0.80, 0.40), Vector3(-0.66, -1.10, 0.15), Vector3(-0.52, -0.52, 0.70),
	Vector3(0.42, -1.12, 0.30), Vector3(-1.02, -0.86, 0.85), Vector3(-0.02, 0.44, 0.00),
]
## Who has a flash: number, where it is seen from him, and how often it goes off, in ticks.
const FLASHES: Array[Array] = [[4, Vector3(0.24, 1.60, 0.05), 13], [5, Vector3(0.24, 1.66, 0.05), 17], [3, Vector3(0.36, 1.62, 0.18), 23]]
## Reporters stay a moment around him when the shot is over; everybody else runs on.
const PRESS_STAYS: float = 20.0

static var _kept: Dictionary[Move.Shot, Array] = {}

var kind: Move.Shot
var _places: Array[Vector3] = PLACES
var _stays: float = 0.0
var _flashes: Array[MeshInstance3D] = []
var _petals: CPUParticles3D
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


func _init(shot_kind: Move.Shot = Move.Shot.CROWD) -> void:
	kind = shot_kind
	var files: Array = files_of(kind)
	_paint.shader = SHADER
	_paint.set_shader_parameter(&"picture", files[2])
	_paint.set_shader_parameter(&"moves", files[1])
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = files[0]
	body.material_override = _paint
	add_child(body)
	if kind == Move.Shot.MEDIA:
		_places = PRESS_PLACES
		_stays = PRESS_STAYS
		for row: Array in FLASHES:
			var flash: MeshInstance3D = HandThings.glint()
			(flash.material_override as ShaderMaterial).set_shader_parameter(&"tint", Color(0.92, 0.96, 1.0))
			add_child(flash)
			_flashes.append(flash)
	elif kind == Move.Shot.BHAKT:
		_places = PLACES.slice(0, FANS)
		_petals = _build_petals()
		add_child(_petals)
	# The table in the shader has ten places; who is not there is not seen.
	_people.resize(PLACES.size())
	_dust = _build_dust()
	add_child(_dust)


## Mesh, movements and picture. Loaded once; FighterProps asks for them before the fight, so that nothing stops later.
static func files_of(which: Move.Shot) -> Array:
	if which == Move.Shot.CROWD:
		return [MESH, MOVES, PICTURE]
	if not _kept.has(which):
		var name: String = "press" if which == Move.Shot.MEDIA else "fans"
		_kept[which] = [load("res://assets/crowd/%s_mesh.res" % name), load("res://assets/crowd/%s_moves.res" % name), load("res://assets/crowd/%s.png" % name)]
	return _kept[which]


## `total` is how often the shot can hit. Also used after a jump in time, then it just goes on from there.
func show_state(shot: ShotState, total: int, delta: float) -> void:
	_gone = -1.0
	_age = shot.age
	_dust.emitting = true
	if _petals != null:
		_petals.emitting = true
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
	if _petals != null:
		_petals.emitting = false
	_run = move_toward(_run, 0.0 if _gone < _stays else 1.0, delta * 7.0)
	var slow: float = 0.08 if _gone < _stays else 0.25
	position.x += lerpf(_speed * slow, _speed, _run) * delta
	_cycle += lerpf(_speed * 0.25 / STRIDE_WALK, _speed / STRIDE_RUN, _run) * delta
	_show()
	return _gone > _stays + GO + 10.0


## How far one of them can be seen, 0 to 1. The first come and go first.
func seen(k: int) -> float:
	if k >= _places.size():
		return 0.0
	var late: float = (0.7 - _places[k].x) * 2.5
	var part: float = smoothstep(0.0, COME, _age - late)
	if _gone >= 0.0:
		part *= 1.0 - smoothstep(0.0, GO, _gone - _stays - late)
	return part


## Reporters come running from behind him and close in; the first is where the rules hit from the start.
func _place(k: int) -> Vector3:
	var at: Vector3 = _places[k]
	if kind == Move.Shot.MEDIA:
		var open: float = 1.0 - smoothstep(0.0, 16.0, _age)
		at += Vector3(-0.55 * open * float(k > 0), 0, -0.9 * open * float(k > 0 and k < 6))
		if _gone >= 0.0:
			# Everybody wants to be nearer.
			at.x += 0.22 * smoothstep(0.0, 14.0, _gone)
	return at


func _show() -> void:
	for k: int in _people.size():
		var at: Vector3 = _place(k) if k < _places.size() else Vector3.ZERO
		_people[k] = Vector4(at.x, at.y, _cycle + at.z * float(kind != Move.Shot.MEDIA) + _step_of(k), seen(k))
	_flash(_age + maxf(_gone, 0.0))
	_paint.set_shader_parameter(&"people", _people)
	_paint.set_shader_parameter(&"run", _run)
	_paint.set_shader_parameter(&"wind", _cycle)
	_dust_paint.albedo_color.a = 0.28 * seen(5)


func _step_of(k: int) -> float:
	const STEPS: Array[float] = [0.0, 0.40, 0.15, 0.70, 0.30, 0.85, 0.0]
	return STEPS[k] if kind == Move.Shot.MEDIA and k < STEPS.size() else 0.0


## White light of the cameras, by the age of the shot alone.
func _flash(age: float) -> void:
	for n: int in _flashes.size():
		var row: Array = FLASHES[n]
		var since: float = fposmod(age + n * 5.0, row[2])
		var light: float = exp(-since * 0.55) * seen(row[0])
		var at: Vector3 = _place(row[0])
		_flashes[n].visible = light > 0.05 and age > 3.0
		_flashes[n].position = Vector3(at.x, 0, at.y) + row[1]
		_flashes[n].scale = Vector3.ONE * (1.5 + 8.0 * light)
		(_flashes[n].material_override as ShaderMaterial).set_shader_parameter(&"turn", n * 0.8 + floorf(age / row[2]))


## Marigold flowers that the fans throw over everybody.
func _build_petals() -> CPUParticles3D:
	var petals: CPUParticles3D = CPUParticles3D.new()
	# A flat drop with few corners looks round enough.
	var leaf: SphereMesh = SphereMesh.new()
	leaf.radius = 0.026
	leaf.height = 0.014
	leaf.radial_segments = 6
	leaf.rings = 1
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 0.9
	paint.emission_enabled = true
	paint.emission = Color(0.35, 0.16, 0.0)
	leaf.material = paint
	petals.mesh = leaf
	petals.amount = 60
	petals.lifetime = 0.8
	petals.local_coords = false
	petals.layers = Studio.LAYER_STUDIO
	petals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	petals.position = Vector3(-0.2, 1.75, -0.5)
	petals.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	petals.emission_box_extents = Vector3(0.9, 0.12, 0.6)
	petals.direction = Vector3(1, 0.75, 0.2)
	petals.spread = 30.0
	petals.gravity = Vector3(0, -3.6, 0)
	petals.initial_velocity_min = 1.6
	petals.initial_velocity_max = 4.4
	petals.particle_flag_rotate_y = true
	petals.angle_max = 360.0
	petals.angular_velocity_min = -420.0
	petals.angular_velocity_max = 420.0
	petals.scale_amount_min = 0.7
	petals.scale_amount_max = 1.4
	var colors: Gradient = Gradient.new()
	colors.colors = [Color("f08a12"), Color("f8c21a")]
	petals.color_initial_ramp = colors
	return petals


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
