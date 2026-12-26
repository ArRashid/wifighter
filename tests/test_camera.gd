extends TestCase
## The camera shows both fighters while they fight, stays at the side, and depends on the state only.

const WIDE: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 720)]
## Joints lie inside the body: they have to keep this part of the picture away from its edge.
const EDGE: float = 0.012

var _world: FightWorld
var _before: Vector2i
var _shaking: bool = PlaySettings.shaking


func after_each() -> void:
	PlaySettings.shaking = _shaking
	if _world != null:
		_world.queue_free()
		tree.root.size = _before
	await tree.process_frame


func _open(sim: FightSim, screen: Vector2i) -> void:
	_before = tree.root.size
	tree.root.size = screen
	if _world != null:
		_world.free()
	_world = FightWorld.new()
	tree.root.add_child(_world)
	_world.setup(sim)


## The worst place of a joint in the picture: above 0 it is outside.
func _outside(sim: FightSim) -> float:
	var screen: Vector2 = tree.root.get_visible_rect().size
	var worst: float = -1.0
	for i: int in 2:
		var bones: Skeleton3D = _world.fighters[i].skeleton
		if sim.is_away(i) or bones == null:
			continue
		for bone: int in bones.get_bone_count():
			var place: Vector3 = bones.global_transform * bones.get_bone_global_pose(bone).origin
			if place.y < 0.0:
				continue # Loose cloth under the floor, nobody sees it.
			var at: Vector2 = _world.camera.unproject_position(place) / screen
			worst = maxf(worst, maxf(absf(at.x - 0.5), absf(at.y - 0.5)) - 0.5 + EDGE)
	return worst


## Whole fights of two computers with everything they can do.
func test_both_stay_in_the_picture() -> void:
	var pairs: Array[Array] = [[Fighters.MODI, Fighters.GANDHI], [Fighters.RAHUL, Fighters.KEJRIWAL]]
	for k: int in pairs.size():
		for screen: Vector2i in WIDE:
			var sim: FightSim = FightSim.new(pairs[k][0], pairs[k][1])
			_open(sim, screen)
			var ratio: Vector2 = tree.root.get_visible_rect().size
			check(absf(ratio.x / ratio.y - screen.x / float(screen.y)) < 0.02, "picture is %s" % ratio)
			var first: Computer = Computer.new(Computer.Level.HARD, 0, 5 + k)
			var second: Computer = Computer.new(Computer.Level.MEDIUM, 1, 9 + k)
			var worst: float = -1.0
			var when: String = ""
			var turned: float = 0.0
			for tick: int in 2600:
				sim.step(first.input(sim), second.input(sim))
				for event: Array in sim.events:
					if event[0] == FightSim.Event.HIT:
						_world.shake(0.08)
				_world.show_state(sim, 1.0 / 60.0)
				if sim.phase != FightSim.Phase.FIGHT or _world.camera.shot != &"fight":
					continue
				var now: float = _outside(sim)
				if now > worst:
					worst = now
					when = "tick %d, x %d and %d, y %d and %d, acts %d and %d" % [sim.tick, sim.fighters[0].x, sim.fighters[1].x,
							sim.fighters[0].y, sim.fighters[1].y, sim.fighters[0].act, sim.fighters[1].act]
				if sim.freeze == 0 and sim.phase_tick > 30:
					turned = maxf(turned, absf(_world.camera.global_basis.z.x))
			check(worst <= 0.0, "%s at %s leaves by %.3f: %s" % [pairs[k], screen, worst, when])
			check(turned < sin(deg_to_rad(9.0)), "view from the side: %.1f degrees" % rad_to_deg(asin(turned)))


func test_far_apart_and_high_up() -> void:
	for screen: Vector2i in WIDE:
		var sim: FightSim = FightSim.new(Fighters.MODI, Fighters.RAHUL, true)
		sim.fighters[0].x = -3000
		sim.fighters[1].x = 3000
		_open(sim, screen)
		var worst: float = -1.0
		for tick: int in 160:
			sim.step(FightInput.UP if tick > 20 else 0, FightInput.UP if tick > 60 else 0)
			_world.show_state(sim, 1.0 / 60.0)
			worst = maxf(worst, _outside(sim))
		check(worst <= 0.0, "%s leaves by %.3f" % [screen, worst])


## A fight that was wound back gives the same shot again, whatever was shown in between.
func test_same_state_gives_the_same_shot() -> void:
	var sim: FightSim = FightSim.new(Fighters.MODI, Fighters.KEJRIWAL)
	var first: Computer = Computer.new(Computer.Level.HARD, 0, 3)
	var second: Computer = Computer.new(Computer.Level.HARD, 1, 4)
	var eyes: Array[float] = [1.5, 1.6]
	var other: FightSim = FightSim.new(Fighters.MODI, Fighters.KEJRIWAL)
	var seen: Dictionary[StringName, bool] = {}
	for tick: int in 9000:
		if tick % 900 == 200:
			sim.fill_bars(0)
			sim.fill_bars(1)
		sim.step(first.input(sim), second.input(sim))
		var pose: CameraPose = CameraShots.of(sim, eyes)
		seen[pose.shot] = true
		other.restore(sim.save())
		var again: CameraPose = CameraShots.of(other, eyes)
		if pose.shot != again.shot or pose.to_numbers() != again.to_numbers():
			check(false, "differs at tick %d" % sim.tick)
			break
		for number: float in pose.to_numbers():
			check(is_finite(number), "%s has a broken number" % pose.shot)
		if pose.cut and sim.phase == FightSim.Phase.FIGHT:
			check(sim.freeze > 0, "%s cuts while they can act" % pose.shot)
		if sim.phase == FightSim.Phase.MATCH_END:
			break
	for shot: StringName in [&"intro_first", &"intro_second", &"intro_later", &"fight", &"super", &"knock_out", &"winner"]:
		check(seen.has(shot), "%s is shown: %s" % [shot, seen.keys()])


## After the close-up of a Super the view is back before anybody can act.
func test_back_from_the_super_in_time() -> void:
	var sim: FightSim = FightSim.new(Fighters.GANDHI, Fighters.MODI, true)
	sim.fill_bars(0)
	sim.step(FightInput.SUPER, 0)
	var eyes: Array[float] = [1.5, 1.6]
	equal(CameraShots.of(sim, eyes).shot, &"super", "close to him")
	while sim.freeze > 1:
		sim.step(0, 0)
	var last: CameraPose = CameraShots.of(sim, eyes)
	sim.step(0, 0)
	var next: CameraPose = CameraShots.of(sim, eyes)
	equal(next.shot, &"fight", "the fight goes on")
	check(last.place().origin.distance_to(next.place().origin) < 0.2, "no jump")


func test_calm_without_shaking() -> void:
	var sim: FightSim = FightSim.new(Fighters.RAHUL, Fighters.GANDHI)
	var first: Computer = Computer.new(Computer.Level.HARD, 0, 3)
	var second: Computer = Computer.new(Computer.Level.EASY, 1, 4)
	var eyes: Array[float] = [1.5, 1.6]
	for tick: int in 5000:
		sim.step(first.input(sim), second.input(sim))
		var pose: CameraPose = CameraShots.of(sim, eyes, true)
		if pose.cut or pose.yaw != 0.0 or pose.roll != 0.0 or pose.lift < -2.0:
			check(false, "%s is not calm" % pose.shot)
			break
