class_name Studio
extends Node3D
## The news studio of KAL TAK ("until tomorrow", an invented channel). The set and its light come from Blender (assets/studio/build),
## moving things are shaders. Call `react` with each event of the fight.

const SET: PackedScene = preload("res://assets/studio/set.glb")
const CREW: PackedScene = preload("res://assets/studio/crew.glb")
const SHADERS: Dictionary[String, Shader] = {
	"set": preload("res://view/studio_set.gdshader"),
	"strips": preload("res://view/studio_strips.gdshader"),
	"screens": preload("res://view/studio_screens.gdshader"),
	"floor": preload("res://view/studio_floor.gdshader"),
	"beams": preload("res://view/studio_beams.gdshader"),
	"people": preload("res://view/studio_people.gdshader"),
}
const PICTURE_SET: Texture2D = preload("res://assets/studio/set.png")
const PICTURE_FLOOR: Texture2D = preload("res://assets/studio/floor.png")
const PICTURE_BACKDROP: Texture2D = preload("res://assets/studio/backdrop.png")
const PICTURE_CREW: Texture2D = preload("res://assets/studio/crew.png")
const PICTURE_GUESTS: Texture2D = preload("res://assets/studio/guests.png")
const PICTURE_TEXT: Texture2D = preload("res://assets/studio/text.png")

## Render layers: lights for the fighters must not shine on the floor, and the mirror sees only them.
const LAYER_FIGHT: int = 1
const LAYER_STUDIO: int = 1 << 9
## A camera skips lights on layers it does not see. So the mirror gets one cheap light of its own
## instead of the key light, whose shadow would be drawn twice.
const LAYER_MAIN: int = 1 << 10
const LAYER_MIRROR: int = 1 << 11

const FLOOR: Rect2 = Rect2(-16, -9, 32, 16)
const OPERATOR: Vector3 = Vector3(6.6, 0, -3.15)
const HUSH_TIME: float = 2.6
const FLASH_FADE: float = 3.2
## The usual colours of the picture; `grade` changes them with the mood.
const CONTRAST: float = 1.06
const SATURATION: float = 1.08

enum Line { LIVE, WHO_WINS, BRAWL, BIG_NEWS, DANGAL, OVER, LAST_ROUND, RATINGS }
const IDLE_LINES: Array[int] = [Line.LIVE, Line.WHO_WINS, Line.DANGAL, Line.RATINGS]

## Weak phones can switch the fighters' reflection off before the fight opens.
static var mirror_on: bool = true

var anchor: StudioAnchor = StudioAnchor.new()
## 0 to 1: red light of the last round, white flash, silence during a Super.
var alarm: float = 0.0
var flash: float = 0.0
var hush: float = 0.0

var _look: Environment = Environment.new()
var _materials: Dictionary[String, ShaderMaterial] = {}
var _rims: Array[DirectionalLight3D] = []
var _mirror: StudioMirror
var _alarm_wanted: bool = false
var _hush_left: float = 0.0
var _excited: float = 0.0
var _guest_clock: float = 0.0
var _speaker_left: float = 0.0
var _line: int = Line.LIVE
var _line_age: float = 0.0
var _line_time: float = 6.0
var _wins: Array[int] = [0, 0]


func _ready() -> void:
	for part: String in SHADERS:
		_materials[part] = ShaderMaterial.new()
		_materials[part].shader = SHADERS[part]
	_add_lights()
	_add_world()
	_add_set()
	_add_floor()
	_add_crew()


# --- Reactions --------------------------------------------------------------

## `event` is one entry of FightSim.events.
func react(event: Array) -> void:
	match event[0]:
		FightSim.Event.ROUND:
			if event[2] == 1:
				_wins = [0, 0]
			var last: bool = _wins.min() >= FightSim.ROUNDS_TO_WIN - 1
			_alarm_wanted = last
			_end_hush()
			_tell(Line.LAST_ROUND if last else Line.LIVE, 5.0)
			anchor.act(&"shout", 2)
		FightSim.Event.HIT:
			if event[4] >= 3:
				_flash(0.35)
				_excite(1.5)
				anchor.act(&"shock")
		FightSim.Event.THROW, FightSim.Event.COUNTER:
			_flash(0.45)
			_excite(2.0)
			_tell(Line.BRAWL, 4.0)
			anchor.act(&"shock")
		FightSim.Event.SHOT:
			anchor.act(&"duck", 2)
		FightSim.Event.REFLECT, FightSim.Event.SHOTS_MEET:
			_flash(0.3)
			anchor.act(&"duck", 2)
		FightSim.Event.SUPER:
			_hush_left = HUSH_TIME
			_flash(0.8)
			_tell(Line.BIG_NEWS, 5.0)
			anchor.act(&"duck", 3)
		FightSim.Event.KNOCK_OUT, FightSim.Event.TIME_UP:
			_end_hush()
			_flash(1.0)
			_excite(4.0)
			_tell(Line.OVER, 6.0)
			anchor.act(&"shock", 3)
		FightSim.Event.FINISH_HIM:
			_end_hush()
			_alarm_wanted = true
			_excite(5.0)
			_tell(Line.BIG_NEWS, 5.0)
			anchor.act(&"shout", 3)
		FightSim.Event.FINISHER:
			_hush_left = HUSH_TIME * 1.6
			_flash(1.0)
		FightSim.Event.ROUND_WON:
			for i: int in 2:
				if event[1] == i or event[1] == 2:
					_wins[i] += 1
			_alarm_wanted = false
		FightSim.Event.MATCH_WON:
			_alarm_wanted = false
			_excite(8.0)
			_tell(Line.OVER, 60.0)
			anchor.act(&"shout", 3)


func _flash(strength: float) -> void:
	flash = maxf(flash, strength)


func _excite(seconds: float) -> void:
	_excited = maxf(_excited, seconds)


func _end_hush() -> void:
	_hush_left = 0.0


func _tell(line: int, seconds: float) -> void:
	_line = line
	_line_age = 0.0
	_line_time = seconds


func _process(delta: float) -> void:
	alarm = move_toward(alarm, 1.0 if _alarm_wanted else 0.0, delta * 1.2)
	flash = move_toward(flash, 0.0, delta * FLASH_FADE * maxf(0.15, flash))
	_hush_left -= delta
	_excited -= delta
	hush = move_toward(hush, 1.0 if _hush_left > 0.0 else 0.0, delta * 6.0)
	anchor.listen(_hush_left > 0.0)
	_guest_clock = fmod(_guest_clock + delta * (11.0 if _excited > 0.0 else 6.5), 8000.0)
	_line_age += delta
	if _line_age > _line_time:
		_tell(IDLE_LINES[(IDLE_LINES.find(_line) + 1) % IDLE_LINES.size()], 6.0)
	_speaker_left -= delta
	var screens: ShaderMaterial = _materials["screens"]
	if _speaker_left <= 0.0:
		_speaker_left = randf_range(1.2, 2.8)
		screens.set_shader_parameter(&"loudest", float(randi_range(1, 6)))
	screens.set_shader_parameter(&"guest_clock", _guest_clock)
	screens.set_shader_parameter(&"headline", float(_line))
	screens.set_shader_parameter(&"headline_age", _line_age)
	for material: ShaderMaterial in _materials.values():
		material.set_shader_parameter(&"alarm", alarm)
		material.set_shader_parameter(&"flash", flash)
		material.set_shader_parameter(&"hush", hush)
	var red: Color = Color("ff3038")
	_rims[0].light_color = Color("b4eef0").lerp(red, alarm * 0.7)
	_rims[1].light_color = Color("ffd0a0").lerp(red, alarm * 0.7)
	var real: Camera3D = get_viewport().get_camera_3d()
	if _mirror != null and real != null:
		real.cull_mask &= ~LAYER_MIRROR
		_mirror.follow(real, get_viewport().get_visible_rect().size)


## Colours by the mood: hard and pale when somebody is beaten, cooler around a Super, warm for the winner.
func grade(sim: FightSim) -> void:
	var contrast: float = CONTRAST
	var color: float = SATURATION
	var step: float = 0.06
	var bright: float = 1.0
	if EffectVeil.impact_of(sim) > 0 and PlaySettings.shaking:
		contrast = 1.5
		bright = 0.78
		color = 0.0
		step = 1.0
	elif sim.phase == FightSim.Phase.FINISH:
		contrast = 1.12
		color = 0.85
	elif sim.phase == FightSim.Phase.ROUND_END or sim.phase == FightSim.Phase.MATCH_END:
		var fresh: bool = sim.phase == FightSim.Phase.ROUND_END and sim.phase_tick < 50
		contrast = 1.14 if fresh else 1.05
		color = 0.6 if fresh else 1.18
	elif CameraShots.star_of(sim) >= 0:
		contrast = 1.14
		color = 1.2
		step = 0.2
	_look.adjustment_brightness = bright
	_look.adjustment_contrast = lerpf(_look.adjustment_contrast, contrast, step)
	_look.adjustment_saturation = lerpf(_look.adjustment_saturation, color, step)


# --- Building ---------------------------------------------------------------

func _add_lights() -> void:
	# Key: warm, from the front and above, the only one with shadows.
	var key: DirectionalLight3D = _light(Vector3(-46, 32, 0), Color("fff0dc"), 0.95, LAYER_FIGHT | LAYER_STUDIO)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 14.0
	key.shadow_blur = 1.6
	key.shadow_opacity = 0.85
	if mirror_on:
		_light(Vector3(-46, 32, 0), Color("fff0dc"), 1.1, LAYER_FIGHT).layers = LAYER_MIRROR
	# Rims: from behind on both sides, so the bodies stand out from the wall.
	_rims.append(_light(Vector3(-28, 148, 0), Color("b4eef0"), 2.3, LAYER_FIGHT))
	_rims.append(_light(Vector3(-24, -142, 0), Color("ffd0a0"), 1.7, LAYER_FIGHT))


func _light(turn: Vector3, color: Color, energy: float, on_layers: int) -> DirectionalLight3D:
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = turn
	light.light_color = color
	light.light_energy = energy
	light.light_cull_mask = on_layers
	light.layers = LAYER_MAIN
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(light)
	return light


func _add_world() -> void:
	var world: WorldEnvironment = WorldEnvironment.new()
	var look: Environment = _look
	look.background_mode = Environment.BG_COLOR
	look.background_color = Color("07050e")
	look.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	look.ambient_light_color = Color("b4b2dc")
	look.ambient_light_energy = 0.42
	look.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	look.tonemap_exposure = 1.05
	look.tonemap_white = 1.6
	look.glow_enabled = true
	look.glow_intensity = 0.55
	look.glow_strength = 0.9
	look.glow_bloom = 0.0
	look.glow_hdr_threshold = 0.95
	look.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	look.adjustment_enabled = true
	look.adjustment_contrast = CONTRAST
	look.adjustment_saturation = SATURATION
	world.environment = look
	add_child(world)


func _add_set() -> void:
	var parts: Node3D = SET.instantiate() as Node3D
	add_child(parts)
	_materials["set"].set_shader_parameter(&"picture", PICTURE_SET)
	_materials["screens"].set_shader_parameter(&"guests", PICTURE_GUESTS)
	_materials["screens"].set_shader_parameter(&"text", PICTURE_TEXT)
	for part: String in ["set", "strips", "screens", "beams"]:
		_dress(parts.get_node(part) as MeshInstance3D, _materials[part])


func _add_floor() -> void:
	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = FLOOR.size
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.name = "floor"
	ground.mesh = mesh
	ground.position = Vector3(FLOOR.get_center().x, 0, FLOOR.get_center().y)
	add_child(ground)
	var material: ShaderMaterial = _materials["floor"]
	_dress(ground, material)
	material.set_shader_parameter(&"light_map", PICTURE_FLOOR)
	material.set_shader_parameter(&"backdrop", PICTURE_BACKDROP)
	if mirror_on:
		_mirror = StudioMirror.new(LAYER_FIGHT | LAYER_MIRROR)
		add_child(_mirror)
		material.set_shader_parameter(&"mirror", _mirror.get_texture())
		material.set_shader_parameter(&"use_mirror", 1.0)


func _add_crew() -> void:
	var people: Node3D = CREW.instantiate() as Node3D
	var material: ShaderMaterial = _materials["people"]
	material.set_shader_parameter(&"picture", PICTURE_CREW)
	var moving: ShaderMaterial = material.duplicate() as ShaderMaterial
	moving.set_shader_parameter(&"sway", 0.009)
	_materials["operators"] = moving
	for side: int in [-1, 1]:
		var operator: MeshInstance3D = people.get_node("cameraman" if side < 0 else "camerawoman") as MeshInstance3D
		operator.owner = null
		people.remove_child(operator)
		add_child(operator)
		operator.position = OPERATOR * Vector3(side, 1, 1)
		operator.rotation_degrees.y = -57.0 * side
		_dress(operator, moving)
	anchor.position = Vector3(0, 0.34, -5.75)
	anchor.add_child(people)
	add_child(anchor)
	_dress(people.find_child("anchor", true, false) as MeshInstance3D, material)
	anchor.setup(people.find_child("AnimationPlayer", true, false) as AnimationPlayer)


func _dress(part: MeshInstance3D, material: ShaderMaterial) -> void:
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.layers = LAYER_STUDIO
