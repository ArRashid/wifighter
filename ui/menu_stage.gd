class_name MenuStage
extends Node3D
## The living picture behind the menu: the studio with the two chosen fighters.

## A fighter shows off this long after being chosen.
const POSE_TICKS: int = 150

var camera: Camera3D = Camera3D.new()
## Moves the fighters to the right of the picture, to leave room for the menu: 0 to 1.
var aside: float = 1.0
var low: float = 0.0

var _sim: FightSim
var _studio: Studio = Studio.new()
var _models: Array[FighterModel] = [null, null]
## All that were needed so far: "side fighter color" -> model
var _made: Dictionary[String, FighterModel] = {}
var _posing: Array[int] = [0, 0]
var _clock: float = 0.0
var _aside_now: float = 0.0
var _low_now: float = 0.0


func _ready() -> void:
	add_child(_studio)
	camera.fov = 32.0
	add_child(camera)
	show_fighters(MatchSetup.fighters)


func show_fighters(ids: Array[StringName]) -> void:
	_sim = FightSim.new(ids[0], ids[1], true)
	for i: int in 2:
		_sim.fighters[i].x = -720 if i == 0 else 720
		var second: bool = i == 1 and ids[0] == ids[1]
		var key: String = "%d %s %s" % [i, ids[i], second]
		if not _made.has(key):
			_made[key] = FighterModel.new(ids[i], second)
			add_child(_made[key])
		if _models[i] != null:
			_models[i].hide()
		_models[i] = _made[key]
		_models[i].show()
	_posing = [0, 0]


## The fighter celebrates for a moment.
func pose(i: int) -> void:
	_posing[i] = POSE_TICKS


func _physics_process(_delta: float) -> void:
	_sim.step(0, 0)
	for i: int in 2:
		if _posing[i] > 0:
			_posing[i] -= 1
			_sim.fighters[i].act = FighterState.Act.WIN if _posing[i] > 0 else FighterState.Act.IDLE
			_sim.fighters[i].tick = POSE_TICKS - _posing[i]


func _process(delta: float) -> void:
	_clock += delta
	for i: int in 2:
		_models[i].show_state(_sim, i, _clock, delta)
	_aside_now = lerpf(_aside_now, aside, 1.0 - exp(-6.0 * delta))
	_low_now = lerpf(_low_now, low, 1.0 - exp(-6.0 * delta))
	var turn: float = sin(_clock * 0.22) * 0.09
	var far: float = lerpf(6.2, 5.6, _aside_now) + _low_now * 1.6
	var aim: Vector3 = Vector3(0, 1.0 - _low_now * 0.8, 0)
	camera.look_at_from_position(aim + Vector3(sin(turn) * far, 0.32 + 0.05 * sin(_clock * 0.31), cos(turn) * far), aim)
	camera.h_offset = -1.25 * _aside_now
