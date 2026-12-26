class_name FightWorld
extends Node3D
## Shows the state of a fight in 3D. Never changes it.

var studio: Studio = Studio.new()
var camera: FightCamera = FightCamera.new()
var fighters: Array[FighterModel] = []
var effects: FightEffects = FightEffects.new()

var _shots: Dictionary[int, ShotView] = {}
var _mark: MeshInstance3D
var _clock: float = 0.0


func setup(sim: FightSim) -> void:
	add_child(studio)
	for i: int in 2:
		var same: bool = i == 1 and sim.defs[0].id == sim.defs[1].id
		fighters.append(FighterModel.new(sim.defs[i].id, same))
		add_child(fighters[i])
	add_child(camera)
	add_child(effects)
	for i: int in 2:
		camera.eyes[i] = _eyes_of(fighters[i])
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
	camera.shake(strength)


## Each event comes once, also in a friend battle. Tells the studio as well.
func react(sim: FightSim, event: Array) -> void:
	studio.react(event)
	effects.react(sim, event, camera.global_basis)


func show_state(sim: FightSim, delta: float) -> void:
	_clock += delta
	for i: int in 2:
		fighters[i].show_state(sim, i, _clock, delta)
	for i: int in 2:
		fighters[i].touch(sim, i, fighters[1 - i], delta)
	_show_shots(sim, delta)
	_show_mark(sim)
	camera.show_state(sim, delta)
	effects.show_state(sim, fighters, camera, delta)
	studio.grade(sim)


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


## Height of his eyes when he stands.
func _eyes_of(model: FighterModel) -> float:
	var head: int = model.skeleton.find_bone(&"Head") if model.skeleton != null else -1
	return 1.55 if head < 0 else model.skeleton.get_bone_global_rest(head).origin.y + 0.07
