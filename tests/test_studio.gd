extends TestCase
## The studio builds, stays light, keeps the stage free, and reacts to the fight.

const MAX_TRIANGLES: int = 60000
const MAX_MATERIALS: int = 8

var _studio: Studio


func after_each() -> void:
	_studio.queue_free()
	await tree.process_frame


func _build() -> void:
	_studio = Studio.new()
	tree.root.add_child(_studio)


func _run(seconds: float) -> void:
	for i: int in ceili(seconds * 20.0):
		_studio._process(0.05)


func test_is_light() -> void:
	_build()
	var triangles: int = 0
	var materials: Dictionary[Material, bool] = {}
	for node: Node in _studio.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		triangles += part.mesh.get_faces().size() / 3
		materials[part.material_override] = true
		equal(part.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s casts no shadow" % part.name)
	check(triangles > 10000 and triangles < MAX_TRIANGLES, "%d triangles" % triangles)
	check(materials.size() <= MAX_MATERIALS, "%d materials" % materials.size())
	check(not materials.has(null), "every part has a material")
	var shadows: int = 0
	for light: Node in _studio.find_children("*", "Light3D", true, false):
		shadows += int((light as Light3D).shadow_enabled)
	equal(shadows, 1, "lights with shadows")


func test_nothing_stands_before_the_fighters() -> void:
	_build()
	for node: Node in _studio.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if part.name == &"floor" or part.get_parent() is Skeleton3D:
			continue
		var place: Transform3D = part.global_transform
		var worst: float = -100.0
		for corner: Vector3 in part.mesh.get_faces():
			var at: Vector3 = place * corner
			if absf(at.x) < 8.0:
				worst = maxf(worst, at.z)
		check(worst < -1.2, "%s reaches z = %.2f" % [part.name, worst])
	check(_studio.anchor.global_position.z < -3.0, "anchor stands behind")


func test_silence_during_a_super() -> void:
	_build()
	_run(0.5)
	equal(_studio.hush, 0.0, "guests argue")
	_studio.react([FightSim.Event.SUPER, 0])
	equal(_studio.anchor.doing(), &"duck", "anchor ducks")
	_run(0.5)
	equal(_studio.hush, 1.0, "guests are silent")
	_run(3.5)
	equal(_studio.hush, 0.0, "guests argue again")


func test_red_light_only_in_the_last_round() -> void:
	_build()
	_studio.react([FightSim.Event.ROUND, 0, 1])
	_run(2.0)
	equal(_studio.alarm, 0.0, "first round")
	_studio.react([FightSim.Event.ROUND_WON, 0])
	_studio.react([FightSim.Event.ROUND, 0, 2])
	_run(2.0)
	equal(_studio.alarm, 0.0, "second round")
	_studio.react([FightSim.Event.ROUND_WON, 1])
	_studio.react([FightSim.Event.ROUND, 0, 3])
	_run(2.0)
	equal(_studio.alarm, 1.0, "last round")


func test_strong_reaction_is_not_interrupted() -> void:
	_build()
	_studio.react([FightSim.Event.SHOT, 0, 0])
	_studio.react([FightSim.Event.HIT, 0, 1, 90, 3, 0])
	equal(_studio.anchor.doing(), &"duck", "still ducks")
	check(_studio.flash > 0.0, "wall flashes")
	_run(4.0)
	equal(_studio.flash, 0.0, "flash fades")


## All events of a whole fight, in the form the rules send them.
func test_understands_every_event() -> void:
	_build()
	var sim: FightSim = FightSim.new(Fighters.MODI, Fighters.GANDHI, false)
	var seen: Dictionary[int, bool] = {}
	for tick: int in 12000:
		var turn: int = tick % 97
		var first: int = FightInput.RIGHT if turn < 40 else (1 << (4 + tick / 97 % 5) if turn % 12 < 3 else 0)
		sim.step(first, FightInput.LEFT if turn < 30 else 0)
		for event: Array in sim.events:
			seen[event[0]] = true
			_studio.react(event)
		if sim.phase == FightSim.Phase.MATCH_END:
			break
	check(seen.has(FightSim.Event.HIT) and seen.has(FightSim.Event.ROUND_WON), "a real fight: %s" % [seen.keys()])
