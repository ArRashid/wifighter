class_name WaveShot
extends Node3D
## "MITRON!": sound that can be seen. Bowls of pressed air run before the bright arcs, sparks and dust stay behind.
## Follows from the age of the shot. The front of the arcs is where the rules hit.

const GO: float = 12.0
const WARM: Color = Color(1.0, 0.62, 0.20)

var _half: float
var _middle: float
var _arcs: MeshInstance3D
var _bowls: Array[MeshInstance3D] = []
var _sparks: Puffs = Puffs.new(18, Color(1.0, 0.62, 0.18, 0.9), true)
var _dust: Puffs = Puffs.new(10, Color(0.92, 0.84, 0.72, 0.5))
var _bang: MeshInstance3D = HandThings.glint()
var _age: float = 0.0
var _gone: float = 0.0


func _init(half: float, low: float, high: float) -> void:
	_half = half
	_middle = (low + high) * 0.5
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = preload("res://view/shot_wave.gdshader")
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * half * 4.6
	_arcs = Toon.add(self, quad, paint, Vector3(-half * 1.2, high - 0.2, 0.05))
	_arcs.layers = Studio.LAYER_STUDIO
	for k: int in 3:
		var bowl: MeshInstance3D = AirRing.bowl()
		# Open to the back of the shot.
		bowl.rotation.y = PI * 0.5
		add_child(bowl)
		_bowls.append(bowl)
	add_child(_sparks)
	add_child(_dust)
	add_child(_bang)


func animate(shot: ShotState) -> void:
	_age = shot.age
	_gone = 0.0
	_show(absf(shot.speed) / 1000.0 * _age, shot.wait > 0)


func _show(way: float, hits: bool) -> void:
	var grown: float = smoothstep(0.0, 6.0, _age)
	var left: float = 1.0 - _gone / GO
	_arcs.visible = _gone <= 0.0
	_arcs.scale = Vector3.ONE * lerpf(0.45, 1.0, grown)
	for k: int in _bowls.size():
		# One after the other runs from the back to the front and gets wider.
		var part: float = fposmod(_age * 0.075 + k / 3.0, 1.0)
		var wide: float = lerpf(0.35, 1.25, part) * _half * (1.45 if hits else 1.2)
		_bowls[k].position = Vector3(lerpf(-_half * 2.6, _half * 0.7, part) + _gone * 0.02, _middle, 0)
		_bowls[k].scale = Vector3(1.15, 1.15, 0.9) * maxf(0.01, wide * grown * (1.0 + _gone * 0.05))
		AirRing.light(_bowls[k], sin(PI * minf(1.0, part * 1.15)) * grown * left * (1.0 if _gone <= 0.0 else 0.6), _age, WARM)
	for k: int in _sparks.count():
		var part: float = fposmod(k * 0.618 + (_age + _gone) * 0.05, 1.0)
		var wild: float = sin(k * 12.9898) * 1.7
		_sparks.put(k, Vector3(-_half - part * 1.3, _middle + (0.25 + 0.35 * part) * sin(k * 2.4 + wild) + 0.05 * sin(_age * 0.4 + k), 0.30 * cos(k * 3.7)),
				0.045 + 0.05 * absf(wild) * 0.5, grown * left * (1.0 - part) * smoothstep(0.0, 0.1, part))
	for k: int in _dust.count():
		# The floor below is swept.
		var part: float = fposmod(k / float(_dust.count()) + way * 0.45, 1.0)
		_dust.put(k, Vector3(-0.1 - part * 1.1, 0.06 + 0.14 * part, 0.30 * sin(k * 4.3)), 0.22 + 0.40 * part, grown * left * smoothstep(0.0, 0.15, part) * (1.0 - part) * 0.8)
	var bang: float = exp(-_age * 0.40)
	_bang.visible = bang > 0.03 and _gone <= 0.0
	_bang.position = Vector3(-way, _middle, 0.12)
	_bang.scale = Vector3.ONE * (1.0 + 8.0 * bang)
	(_bang.material_override as ShaderMaterial).set_shader_parameter(&"turn", _age * 0.15)


func leave(delta: float) -> bool:
	_gone += delta * 60.0
	_show(0.0, true)
	return _gone >= GO
