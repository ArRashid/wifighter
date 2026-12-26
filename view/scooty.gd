class_name Scooty
extends Node3D
## The electric scooter: shoots up from behind, carries her, brakes on the other and drives off alone behind his back.
## Follows from the frames of the clips `scooty` and `scooty_hit`. Built by tools/blender/things/scooty.py.

const CLIPS: Array[StringName] = [&"scooty", &"scooty_hit"]
## Frames: under her, she is off, it is gone. For `scooty_hit` the first is before the clip.
const TIMES: Dictionary[StringName, Array] = {&"scooty": [7.0, 33.0, 52.0], &"scooty_hit": [-1.0, 17.0, 36.0]}
const FRONT_WHEEL: Vector3 = Vector3(0, 0.205, 0.64)
const FAR: float = 5.5

static var _paint: StandardMaterial3D

var helmet: Node3D
var _body: Node3D = Node3D.new()
var _bar: Node3D
var _wheels: Array[Node3D] = []
var _trails: Array[MeshInstance3D] = []
var _smoke: Puffs = Puffs.new(12, Color(0.88, 0.88, 0.90, 0.6))
var _lamp: MeshInstance3D = HandThings.glint()


func _init() -> void:
	add_child(_body)
	var scene: Node3D = (load("res://assets/things/scooty.glb") as PackedScene).instantiate()
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		part.get_parent().remove_child(part)
		part.owner = null
		part.material_override = _shiny()
		if part.name == &"helmet":
			helmet = part
			continue
		_body.add_child(part)
		if String(part.name).begins_with("wheel"):
			_wheels.append(part)
		elif part.name == &"bar":
			_bar = part
	scene.free()
	for k: int in 3:
		var trail: MeshInstance3D = Puffs.trail(1.9 - 0.4 * k, 0.34, Color(0.45, 0.95, 0.90), 0.5)
		# Its front looks along z here.
		trail.rotation.y = -PI * 0.5
		trail.position = Vector3(-0.12 + 0.12 * k, 0.35 + 0.34 * k, -0.35)
		_body.add_child(trail)
		_trails.append(trail)
	_lamp.position = Vector3(0, 0.937, 0.50)
	_body.add_child(_lamp)
	add_child(_smoke)


static func _shiny() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.roughness = 0.32
		_paint.metallic_specular = 0.6
		_paint.rim_enabled = true
		_paint.rim = 0.3
	return _paint


## The helmet stays on her head until she stands again.
func wears(clip: StringName, frame: float) -> float:
	if clip not in CLIPS:
		return 0.0
	var times: Array = TIMES[clip]
	return smoothstep(0.0, 4.0, frame if clip == &"scooty" else 9.0) * (1.0 - smoothstep(times[1] + 6.0, times[1] + 11.0, frame))


func show_at(clip: StringName, frame: float, clock: float, gold: bool) -> void:
	var times: Array = TIMES[clip]
	var comes: float = clampf(frame / times[0], 0.0, 1.0) if times[0] > 0.0 else 1.0
	var goes: float = clampf((frame - times[1]) / (times[2] - times[1]), 0.0, 1.0)
	var at: Vector3 = Vector3(0, 0, -3.4 * pow(1.0 - comes, 1.6))
	# Alone it goes round the far side of the other.
	at += Vector3(1.15 * smoothstep(0.0, 0.45, goes), 0, FAR * pow(goes, 1.5))
	_body.visible = goes < 1.0 and (frame > 0.2 or clip == &"scooty_hit")
	_body.scale = Vector3.ONE * maxf(0.01, smoothstep(0.0, 0.25, comes) * (1.0 - smoothstep(0.82, 1.0, goes)))
	var nose: float = 0.0
	var brakes: float = 0.0
	if clip == &"scooty_hit":
		# Both brakes: the rear wheel leaves the floor and falls back.
		nose = 0.30 * sin(PI * clampf(frame / 9.0, 0.0, 1.0)) - 0.06 * sin(PI * clampf((frame - 9.0) / 5.0, 0.0, 1.0))
		brakes = frame / 20.0
	elif frame > 30.0:
		brakes = (frame - 30.0) / 18.0
	var turn: Basis = Basis(Vector3.UP, 0.55 * sin(PI * minf(1.0, goes * 2.2))) * Basis(Vector3.RIGHT, nose) * Basis(Vector3.BACK, -0.30 * sin(PI * minf(1.0, goes * 2.2)))
	_body.position = at + FRONT_WHEEL - turn * FRONT_WHEEL
	_body.rotation = turn.get_euler()
	_bar.rotation = Vector3(0, 0.35 * sin(PI * minf(1.0, goes * 2.2)) + 0.03 * sin(clock * 31.0), 0)
	var rolls: bool = clip == &"scooty" and frame < 31.0 or goes > 0.0
	for wheel: Node3D in _wheels:
		wheel.rotation.x = clock * 27.0 if rolls else frame * 0.3
	for k: int in _trails.size():
		_trails[k].visible = clip == &"scooty" and frame > 4.0 and frame < 34.0
		var paint: ShaderMaterial = _trails[k].material_override
		paint.set_shader_parameter(&"tint", Color(1.0, 0.62, 0.18) if gold else Color(0.45, 0.95, 0.90))
		paint.set_shader_parameter(&"power", (1.2 if gold else 0.65) * smoothstep(4.0, 10.0, frame) * (1.0 - smoothstep(28.0, 34.0, frame)))
	_lamp.scale = Vector3.ONE * (2.6 + 0.5 * sin(clock * 40.0))
	for k: int in _smoke.count():
		if brakes > 0.0 and brakes < 1.0:
			# Rubber on the floor.
			var out: float = 1.0 - pow(1.0 - brakes, 2.0)
			_smoke.put(k, Vector3(0.16 * sin(k * 2.4), 0.10 + (0.10 + 0.25 * absf(sin(k * 1.7))) * out, (0.55 if k % 2 == 0 else -0.5) + 0.45 * out * sin(k * 3.1)), 0.25 + 0.55 * out, 0.6 * (1.0 - brakes) * smoothstep(0.0, 0.1, brakes))
		else:
			var part: float = fposmod(k / 12.0 + frame * 0.06, 1.0)
			var rides: bool = clip == &"scooty" and frame < 30.0
			_smoke.put(k, at + Vector3(0.12 * sin(k * 2.0), 0.08 + 0.22 * part, -0.65 - 1.1 * part), 0.18 + 0.42 * part, 0.7 * (1.0 - part) * float(rides) * smoothstep(0.0, 4.0, frame))
