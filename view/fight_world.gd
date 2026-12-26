class_name FightWorld
extends Node3D
## Shows the state of a fight in 3D. Never changes it.

const CAMERA_HEIGHT: float = 1.35

var studio: Studio = Studio.new()
var camera: Camera3D
var fighters: Array[FighterModel] = []

var _shots: Dictionary[int, ShotView] = {}
var _mark: MeshInstance3D
var _clock: float = 0.0
var _kick: float = 0.0


func setup(sim: FightSim) -> void:
	add_child(studio)
	for i: int in 2:
		var same: bool = i == 1 and sim.defs[0].id == sim.defs[1].id
		fighters.append(FighterModel.new(sim.defs[i].id, same))
		add_child(fighters[i])
	camera = Camera3D.new()
	camera.fov = 34.0
	add_child(camera)
	_mark = Toon.add(self, Toon.ring(0.62, 0.78), Toon.glow(Color(1, 0.15, 0.2, 0.85)), Vector3(0, 0.03, 0))
	# The mouth of whoever speaks moves. Voices are never repeated after a jump back in time.
	var voices: Node = get_tree().get_first_node_in_group(&"voices") if is_inside_tree() else null
	if voices != null and voices.has_signal(&"said"):
		voices.connect(&"said", _on_said)
	show_state(sim, 1.0)


func _on_said(_text: String, who: int, seconds: float) -> void:
	if who >= 0 and who < fighters.size():
		fighters[who].talk(seconds)


func shake(strength: float) -> void:
	_kick = maxf(_kick, strength)


## Light where a blow lands. Tells the studio as well.
func react(sim: FightSim, event: Array) -> void:
	studio.react(event)
	match event[0]:
		FightSim.Event.HIT:
			_flash_at(sim, event[1], event[2], 1.3 if event[4] >= 3 else 0.7)
		FightSim.Event.THROW, FightSim.Event.COUNTER:
			_flash_at(sim, event[1], 1 - event[1], 1.3)
		FightSim.Event.BLOCK:
			_flash_at(sim, event[1], event[2], 0.8, true)
		FightSim.Event.SHOTS_MEET:
			add_child(HitFlash.new(Vector3(event[2] / 1000.0, 0.9, 0.5), 1.3, 1.0))


func _flash_at(sim: FightSim, from: int, to: int, power: float, shield: bool = false) -> void:
	var attacker: FighterState = sim.fighters[from]
	var target: FighterState = sim.fighters[to]
	var way: float = 1.0 if target.x >= attacker.x else -1.0
	var high: float = 1.2
	if attacker.act == FighterState.Act.MOVE and sim.defs[from].moves.has(attacker.move):
		high = clampf((sim.defs[from].moves[attacker.move] as Move).high / 1000.0, 0.35, 1.5)
	var at: Vector3 = Vector3(target.x / 1000.0 - way * 0.22, target.y / 1000.0 + high, 0.45)
	add_child(HitFlash.new(at, power, way, shield))


func show_state(sim: FightSim, delta: float) -> void:
	_clock += delta
	for i: int in 2:
		fighters[i].show_state(sim, i, _clock, delta)
	for i: int in 2:
		fighters[i].touch(sim, i, fighters[1 - i], delta)
	_show_shots(sim, delta)
	_show_mark(sim)
	_move_camera(sim, delta)


func _show_shots(sim: FightSim, delta: float) -> void:
	var before: Dictionary[int, ShotView] = _shots
	_shots = {}
	for k: int in sim.shots.size():
		var shot: ShotState = sim.shots[k]
		var key: int = shot.maker * 100 + shot.move * 2 + shot.with_power
		while _shots.has(key):
			key += 1000
		var view: ShotView = before.get(key)
		before.erase(key)
		if view == null:
			var move: Move = sim.shot_move(shot)
			view = ShotView.new(move.shot, move.shot_half / 1000.0, move.high / 1000.0, move.shot_hits, move.low / 1000.0)
			add_child(view)
		view.animate(shot, _clock, delta)
		_shots[key] = view
	# What is over may need a moment to go. If the fight jumps back in time, it is simply used again.
	for key: int in before:
		if before[key].leave(delta):
			before[key].queue_free()
		else:
			_shots[key] = before[key]


## Shows where the plane is going to land, so it can be blocked or left in time.
func _show_mark(sim: FightSim) -> void:
	_mark.visible = false
	for i: int in 2:
		if sim.is_away(i):
			var fighter: FighterState = sim.fighters[i]
			_mark.visible = true
			var at: int = fighter.target_x if fighter.tick >= FightSim.LANDING_LOCK else sim.fighters[1 - i].x
			_mark.position.x = at / 1000.0
			_mark.scale = Vector3.ONE * (1.0 + 0.12 * sin(_clock * 20.0))


func _move_camera(sim: FightSim, delta: float) -> void:
	var a: FighterState = sim.fighters[0]
	var b: FighterState = sim.fighters[1]
	var middle: float = (a.x + b.x) / 2000.0
	var apart: float = absf(a.x - b.x) / 1000.0
	var distance: float = clampf(4.6 + apart * 0.95, 5.6, 10.0)
	var height: float = CAMERA_HEIGHT
	var i: int = _star_of(sim)
	if i < 0 and _is_knock_out(sim):
		distance = clampf(3.4 + apart * 0.9, 4.4, 9.0)
		height = 1.1
	elif i < 0 and sim.freeze > 0 and sim.phase == FightSim.Phase.FIGHT:
		# A short step closer while a hit holds the world.
		distance -= 0.4
	if i >= 0:
		var finisher: bool = sim.phase == FightSim.Phase.FINISHER
		middle = lerpf(middle, sim.fighters[i].x / 1000.0, 0.0 if finisher else 0.75)
		distance = clampf(3.6 + apart * 0.9, 4.6, 9.0) if finisher else 4.2
		height = 1.2
		var close: Array = FighterLooks.of(sim.defs[i].id).get("close", [])
		if finisher and not close.is_empty() and sim.phase_tick >= close[0] and sim.phase_tick <= close[1]:
			middle = sim.fighters[i].x / 1000.0
			distance = 2.3
			height = 1.62
	var target: Vector3 = Vector3(middle, height, distance)
	camera.position = camera.position.lerp(target, 1.0 - exp(-(9.0 if i >= 0 else 7.0) * delta))
	_kick = move_toward(_kick, 0.0, delta * 0.7)
	camera.h_offset = sin(_clock * 77.0) * _kick
	camera.v_offset = cos(_clock * 63.0) * _kick


## The moment after somebody was beaten.
func _is_knock_out(sim: FightSim) -> bool:
	return sim.phase in [FightSim.Phase.FINISH, FightSim.Phase.ROUND_END] and sim.phase_tick < 60 \
			and (sim.fighters[0].health <= 0 or sim.fighters[1].health <= 0)


## The fighter the camera moves close to: during a Super's start and the finisher.
func _star_of(sim: FightSim) -> int:
	for i: int in 2:
		var fighter: FighterState = sim.fighters[i]
		if sim.phase == FightSim.Phase.FINISHER and fighter.act == FighterState.Act.WIN:
			return i
		if fighter.act == FighterState.Act.MOVE and fighter.move == Move.Id.SUPER \
				and sim.freeze > 0 and fighter.tick <= 1:
			return i
	return -1
