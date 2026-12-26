class_name EffectVeil
extends MeshInstance3D
## Darkness and speed lines behind a Super, and the impact picture of a knock-out.
## What it shows follows from the state alone. One flat piece, hidden most of the time.

## Ticks of the impact picture: white, then black.
const IMPACT: Array[int] = [3, 6]
const TINTS: Dictionary[StringName, Color] = {
	Fighters.MODI: Color(1.0, 0.62, 0.2), Fighters.GANDHI: Color(0.95, 0.9, 0.75), Fighters.RAHUL: Color(0.45, 0.7, 1.0),
	Fighters.KEJRIWAL: Color(0.5, 0.95, 0.75), Fighters.MAMATA: Color(0.55, 0.85, 1.0),
}

var _paint: ShaderMaterial = ShaderMaterial.new()


func _init() -> void:
	_paint.shader = preload("res://view/effect_veil.gdshader")
	# First of all transparent things, or it would cover those before it.
	_paint.render_priority = -100
	mesh = QuadMesh.new()
	material_override = _paint
	extra_cull_margin = 1000.0
	layers = Studio.LAYER_MAIN
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()


## Tick of the impact picture that is due: 0 none, 1 white, 2 black.
static func impact_of(sim: FightSim) -> int:
	if sim.phase_tick >= 1 or sim.freeze <= 0 or sim.phase not in [FightSim.Phase.FINISH, FightSim.Phase.ROUND_END]:
		return 0
	if sim.fighters[0].health > 0 and sim.fighters[1].health > 0:
		return 0
	var time: int = FightSim.KNOCK_OUT_STOP - sim.freeze
	return 1 if time < IMPACT[0] else (2 if time < IMPACT[1] else 0)


## Drawn, but neither dark nor with lines.
func warm_up() -> void:
	for number: StringName in [&"dark", &"lines", &"impact"]:
		_paint.set_shader_parameter(number, 0.0)
	show()


func show_state(sim: FightSim, camera: Camera3D) -> void:
	var star: int = CameraShots.star_of(sim)
	var impact: int = impact_of(sim) if PlaySettings.shaking else 0
	visible = star >= 0 or impact > 0
	if not visible:
		return
	var who: int = star
	if impact > 0:
		who = 0 if sim.fighters[0].health <= 0 else 1
	var at: Vector3 = Vector3(sim.fighters[who].x / 1000.0, 1.25, 0)
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var place: Vector2 = camera.unproject_position(at) / screen
	_paint.set_shader_parameter(&"middle", place)
	_paint.set_shader_parameter(&"wide", screen.x / screen.y)
	_paint.set_shader_parameter(&"far", -camera.to_local(Vector3(at.x, 1.25, 0)).z + 1.1)
	_paint.set_shader_parameter(&"impact", float(impact))
	if impact > 0:
		return
	var time: float = FightSim.SUPER_STOP - sim.freeze
	var on: float = smoothstep(0.0, 5.0, time) * smoothstep(0.0, 12.0, float(sim.freeze))
	_paint.set_shader_parameter(&"dark", 0.72 * on)
	_paint.set_shader_parameter(&"lines", (0.5 if PlaySettings.shaking else 0.0) * on)
	_paint.set_shader_parameter(&"beat", floorf(time / 3.0))
	_paint.set_shader_parameter(&"tint", TINTS.get(sim.defs[star].id, Color.WHITE))
