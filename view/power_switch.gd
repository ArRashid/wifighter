class_name PowerSwitch
extends Node3D
## The big switch of "Free Bijli": an iron box on a post behind him with a lever as long as an arm. Comes out of the
## floor, is pulled down, sparks, and sinks again. Everything follows from the frame of the clip `bijli`, whose hand
## goes the same way: `lever` in tools/blender/moves/kejriwal.py.

const PLACE: Vector3 = Vector3(-0.02, 0.0, -0.80)
const PIVOT: float = 0.95
const ARM: float = 0.52
## [frame, angle of the lever]: 0 is straight up, 90 towards him.
const LEVER: Array[Vector2] = [Vector2(28, -8), Vector2(33, 8), Vector2(36, -4), Vector2(39, 12), Vector2(42, 2), Vector2(50, 100), Vector2(53, 96), Vector2(56, 100)]
const DOWN: float = 49.0

var _body: Node3D = Node3D.new()
var _lever: Node3D = Node3D.new()
var _lamp: StandardMaterial3D
var _arcs: Array[MeshInstance3D] = []
var _flash: MeshInstance3D


func _init() -> void:
	add_child(_body)
	_body.position = PLACE
	var iron: Material = FighterProps.paint(&"switch box", Color("59636f"), 0.45, 0.55)
	var dark: Material = FighterProps.paint(&"machine iron", Color("3b4048"), 0.45, 0.7)
	var copper: Material = FighterProps.paint(&"copper", Color("c9763d"), 0.3, 0.9)
	Toon.add(_body, Toon.box(Vector3(0.34, 0.05, 0.40)), dark, Vector3(0.10, 0.025, 0))
	Toon.add(_body, Toon.box(Vector3(0.10, 0.72, 0.12)), dark, Vector3(0.14, 0.38, 0))
	Toon.add(_body, Toon.box(Vector3(0.16, 0.56, 0.40)), iron, Vector3(0.14, 0.95, 0))
	Toon.add(_body, Toon.box(Vector3(0.012, 0.50, 0.34)), FighterProps.paint(&"switch plate", Color("e8d9a8"), 0.6), Vector3(0.055, 0.95, 0))
	# Warning stripes above and below.
	for y: float in [0.735, 1.165]:
		for k: int in 5:
			Toon.add(_body, Toon.box(Vector3(0.014, 0.045, 0.034)), FighterProps.paint(&"stripe %d" % (k % 2), Color("f2b51d") if k % 2 == 0 else Color("22252b"), 0.6), Vector3(0.054, y, -0.136 + 0.068 * k))
	# Two forks of copper: open above, closed in front.
	for fork: Vector3 in [Vector3(0.03, PIVOT + 0.17, -0.02), Vector3(0.03, PIVOT - 0.02, 0.17), Vector3(0.03, PIVOT, 0)]:
		for side: float in [-0.022, 0.022]:
			Toon.add(_body, Toon.box(Vector3(0.05, 0.05, 0.008) if fork.z < 0.1 else Vector3(0.05, 0.008, 0.05)), copper, fork + (Vector3(0, 0, side) if fork.z < 0.1 else Vector3(0, side, 0)))
	_lamp = StandardMaterial3D.new()
	_lamp.emission_enabled = true
	Toon.add(_body, Toon.ball(0.045), _lamp, Vector3(0.14, 1.26, 0))
	_lever.position = Vector3(0.0, PIVOT, 0)
	_body.add_child(_lever)
	Toon.add(_lever, Toon.box(Vector3(0.018, ARM * 0.86, 0.034)), copper, Vector3(0.02, ARM * 0.42, 0))
	Toon.add(_lever, FighterProps.turned([Vector2(0, -0.11), Vector2(0.022, -0.105), Vector2(0.026, 0.0), Vector2(0.022, 0.105), Vector2(0, 0.11)], 14), FighterProps.paint(&"switch grip", Color("c22f28"), 0.4), Vector3(-0.07, ARM, 0), Vector3.ONE, Vector3(0, 0, 90))
	Toon.add(_lever, Toon.box(Vector3(0.10, 0.02, 0.02)), copper, Vector3(0.0, ARM, 0))
	for k: int in 3:
		var arc: MeshInstance3D = MeshInstance3D.new()
		arc.mesh = BoltShot.bolt(0.55, 9, 0.10, 0.012, 40 + k)
		arc.material_override = BoltShot.paint()
		arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(arc)
		_arcs.append(arc)
	_flash = HandThings.glint()
	(_flash.material_override as ShaderMaterial).set_shader_parameter(&"tint", Color(0.55, 0.8, 1.0))
	add_child(_flash)


## Middle of the red grip, seen from this node.
func grip() -> Vector3:
	return _body.transform * (_lever.transform * Vector3(-0.07, ARM, 0))


func show_at(frame: float, clock: float) -> void:
	var up: float = smoothstep(1.0, 11.0, frame) * (1.0 - smoothstep(84.0, 98.0, frame))
	_body.visible = up > 0.01
	_body.position = PLACE + Vector3(0, -1.75 * (1.0 - up), 0)
	_lever.rotation.x = deg_to_rad(_angle(frame))
	var on: bool = frame >= DOWN
	_lamp.albedo_color = Color("5dff7c") if on else Color("ff4133")
	_lamp.emission = _lamp.albedo_color
	_lamp.emission_energy_multiplier = 1.6 if on or int(frame / 4.0) % 2 == 0 else 0.3
	var live: float = smoothstep(DOWN, DOWN + 2.0, frame) * (1.0 - smoothstep(78.0, 86.0, frame))
	for k: int in _arcs.size():
		var step: int = int(clock * 26.0) + k * 5
		_arcs[k].visible = live > 0.1 and step % 3 != 0
		_arcs[k].position = Vector3(-0.02, 0.72 + 0.17 * k, -0.2 + 0.12 * ((step * 7) % 5) / 5.0)
		_arcs[k].rotation = Vector3(1.2 + 0.4 * sin(step * 1.7), 0, 0.3 * sin(step * 2.3))
	var bang: float = exp(-(frame - DOWN) * 0.17) if on else 0.0
	_flash.visible = bang > 0.02
	_flash.position = PLACE + Vector3(-0.05, PIVOT, 0.17)
	_flash.scale = Vector3.ONE * (0.4 + 6.0 * bang)
	(_flash.material_override as ShaderMaterial).set_shader_parameter(&"turn", frame * 0.3)


func _angle(frame: float) -> float:
	if frame <= LEVER[0].x:
		return LEVER[0].y
	for k: int in range(1, LEVER.size()):
		if frame <= LEVER[k].x:
			return lerpf(LEVER[k - 1].y, LEVER[k].y, smoothstep(LEVER[k - 1].x, LEVER[k].x, frame))
	return LEVER[-1].y
