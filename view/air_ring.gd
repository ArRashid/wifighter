class_name AirRing
extends Node3D
## "Cholbe na!": a shield of air in front of the raised hand while she can catch a hit, and three rings that run from her
## hand as far as the rules reach. Follows from the frame of the clip `cholbe_na`.

## Frames: the shield stands, is gone, the hand strikes, the rings are gone.
const TIMES: Array[float] = [2.0, 13.0, 15.0, 31.0]

var _shield: MeshInstance3D
var _rings: Array[MeshInstance3D] = []
var _dust: Puffs = Puffs.new(10, Color(0.85, 0.88, 0.95, 0.5))
var _flash: MeshInstance3D = HandThings.glint()

static var _shell: ArrayMesh


func _init() -> void:
	_shield = _add()
	for k: int in 3:
		_rings.append(_add())
	add_child(_dust)
	add_child(_flash)


func _add() -> MeshInstance3D:
	var one: MeshInstance3D = bowl()
	add_child(one)
	return one


## One shell of air, also used by the sound wave of the Mic Drop.
static func bowl() -> MeshInstance3D:
	if _shell == null:
		_shell = _build_shell()
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = preload("res://view/air_ring.gdshader")
	var one: MeshInstance3D = MeshInstance3D.new()
	one.mesh = _shell
	one.material_override = paint
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.layers = Studio.LAYER_STUDIO
	return one


## A flat bowl, open to the back: radius 1, 0.35 deep, its tip in the origin.
static func _build_shell() -> ArrayMesh:
	const RINGS: int = 9
	const AROUND: int = 36
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in RINGS + 1:
		for a: int in AROUND + 1:
			var far: float = float(r) / RINGS
			var turn: float = TAU * a / AROUND
			tool.set_uv(Vector2(float(a) / AROUND, far))
			tool.set_normal(Vector3(cos(turn) * far * 0.7, sin(turn) * far * 0.7, 1).normalized())
			tool.add_vertex(Vector3(cos(turn) * far, sin(turn) * far, -0.35 * far * far))
	for r: int in RINGS:
		for a: int in AROUND:
			var at: int = r * (AROUND + 1) + a
			for corner: int in [at, at + AROUND + 1, at + 1, at + 1, at + AROUND + 1, at + AROUND + 2]:
				tool.add_index(corner)
	return tool.commit()


## `hand`: the middle of her palm. `reach`: how far the blow goes, in metres from her middle.
func show_at(frame: float, hand: Vector3, size: float, reach: float, gold: bool) -> void:
	var tint: Color = Color(1.0, 0.74, 0.28) if gold else Color(0.55, 0.82, 1.0)
	var stands: float = smoothstep(TIMES[0], TIMES[0] + 2.0, frame) * (1.0 - smoothstep(TIMES[1] - 2.0, TIMES[1], frame))
	_shield.position = hand + Vector3(0, -0.08, 0.14) * size
	_shield.scale = Vector3.ONE * maxf(0.01, 0.62 * size * (0.6 + 0.4 * stands))
	light(_shield, stands * 1.15, frame, tint)
	for k: int in _rings.size():
		var part: float = clampf((frame - TIMES[2] - 1.6 * k) / (TIMES[3] - TIMES[2] - 3.2), 0.0, 1.0)
		var out: float = 1.0 - pow(1.0 - part, 3.0)
		_rings[k].position = Vector3(lerpf(hand.x, 0.0, out), lerpf(hand.y, 1.12 * size, out), lerpf(hand.z * 0.9, reach + 0.12 - 0.10 * k, out))
		# As high as the box of the rules when it is all the way out.
		_rings[k].scale = Vector3(0.9, 0.9, 1.0) * maxf(0.01, lerpf(0.16, 0.92 - 0.16 * k, out))
		light(_rings[k], (1.0 - part) * smoothstep(0.0, 0.04, part) * 1.6, frame, tint)
	var since: float = frame - TIMES[2]
	_dust.ring(since / 18.0, Vector3(0, 0.02, 0.45 * size), 0.85, 0.36, 0.8)
	_flash.visible = since >= 0.0 and since < 9.0
	_flash.position = hand + Vector3(0, 0, 0.12)
	_flash.scale = Vector3.ONE * (0.5 + 7.0 * exp(-maxf(since, 0.0) * 0.35))
	(_flash.material_override as ShaderMaterial).set_shader_parameter(&"tint", tint)


## The last and loudest "Hamba!": rings from her mouth that blow the other over. `since`: frames from the shout.
func shout(since: float, mouth: Vector3, size: float) -> void:
	_shield.visible = false
	_flash.visible = false
	for k: int in _rings.size():
		var part: float = clampf((since - 4.0 * k) / 24.0, 0.0, 1.0)
		var out: float = 1.0 - pow(1.0 - part, 2.0)
		_rings[k].position = mouth + Vector3(0, -0.25 * out, 0.12 + 3.4 * out) * size
		_rings[k].scale = Vector3(0.9, 0.9, 1.1) * maxf(0.01, lerpf(0.08, 0.95, out)) * size
		light(_rings[k], (1.0 - part) * smoothstep(0.0, 0.06, part) * 1.0, since, Color(0.62, 0.86, 1.0))
	_dust.ring((since - 6.0) / 30.0, Vector3(0, 0.02, 1.3) * size, 1.5, 0.45, 0.7)


static func light(one: MeshInstance3D, power: float, frame: float, tint: Color) -> void:
	one.visible = power > 0.01
	var paint: ShaderMaterial = one.material_override
	paint.set_shader_parameter(&"power", power)
	paint.set_shader_parameter(&"ticks", frame)
	paint.set_shader_parameter(&"tint", tint)
