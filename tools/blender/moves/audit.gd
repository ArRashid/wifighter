extends SceneTree
## Measures the picture of a whole fight in the game itself, tick by tick, and prints one table: sliding and
## sinking feet, jerks when one clip follows another, still pictures, the stick, and where each blow is when it hits.
##
## godot --headless --path . --script tools/blender/moves/audit.gd

const FRAME: float = 1.0 / 60.0
const JOINTS: Array[StringName] = [&"Hips", &"UpperChest", &"Head", &"LeftHand", &"RightHand", &"LeftLowerArm", &"RightLowerArm", &"LeftLowerLeg", &"RightLowerLeg"]
const TICKS: int = 3600
## Heel and ball seen from the foot, tip seen from the toes: points of the finished meshes.
const SOLES: Dictionary[String, Array] = {
	"modiLeft": [Vector3(-0.0216, -0.0066, -0.0939), Vector3(-0.0513, 0.1021, -0.0446), Vector3(-0.0055, 0.0872, -0.0183)],
	"modiRight": [Vector3(0.0390, 0.0214, -0.0818), Vector3(0.0026, 0.0803, -0.0517), Vector3(0.0042, 0.0872, -0.0182)],
	"gandhiLeft": [Vector3(-0.0289, 0.0092, -0.0847), Vector3(-0.0493, 0.0997, -0.0440), Vector3(0.0012, 0.0801, -0.0135)],
	"gandhiRight": [Vector3(0.0023, -0.0213, -0.0975), Vector3(0.0458, 0.0846, -0.0508), Vector3(0.0116, 0.0799, -0.0141)],
}

var _sums: Dictionary[String, float] = {}
var _most: Dictionary[String, Array] = {}


func _initialize() -> void:
	await process_frame
	_fight()
	for id: StringName in Fighters.ALL:
		_reach(id)
	_walks()
	_time()
	quit()


func _add(what: String, value: float = 1.0) -> void:
	_sums[what] = _sums.get(what, 0.0) + value


func _worst(what: String, value: float, where: String) -> void:
	if not _most.has(what) or _most[what][0] < value:
		_most[what] = [value, where]


## A minute of random play: the same buttons for every version of the picture.
func _fight() -> void:
	var sim: FightSim = FightSim.new(Fighters.MODI, Fighters.GANDHI, true)
	sim.endless_power = true
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 21
	var models: Array[FighterModel] = []
	for k: int in 2:
		models.append(FighterModel.new(sim.defs[k].id, false))
		root.add_child(models[k])
	var held: Array[int] = [0, 0]
	var before: Array[Dictionary] = [{}, {}]
	var speeds: Array[Dictionary] = [{}, {}]
	var clips: Array[StringName] = [&"", &""]
	var since: Array[int] = [99, 99]
	var was: Array[StringName] = [&"", &""]
	for tick: int in TICKS:
		if tick % 10 == 0:
			for k: int in 2:
				held[k] = 0
				var dice: float = random.randf()
				var ahead: int = FightInput.RIGHT if sim.fighters[k].face > 0 else FightInput.LEFT
				var back: int = FightInput.LEFT if sim.fighters[k].face > 0 else FightInput.RIGHT
				if dice < 0.35:
					held[k] = ahead
				elif dice < 0.5:
					held[k] = back
				elif dice < 0.6:
					held[k] = FightInput.DOWN
				elif dice < 0.66:
					held[k] = FightInput.UP | ahead
				if random.randf() < 0.45:
					held[k] |= [FightInput.PUNCH, FightInput.PUNCH, FightInput.KICK, FightInput.KICK, FightInput.GRAB, FightInput.SPECIAL][random.randi() % 6]
		sim.step(held[0], held[1])
		for k: int in 2:
			models[k].show_state(sim, k, tick * FRAME, FRAME)
		for k: int in 2:
			models[k].touch(sim, k, models[1 - k], FRAME)
		for k: int in 2:
			var m: FighterModel = models[k]
			var who: String = String(m.id)
			var now: Dictionary = {}
			for bone: StringName in JOINTS:
				now[bone] = m.skeleton.get_bone_global_pose(m.skeleton.find_bone(bone)).origin
			if m.clip.name != clips[k]:
				was[k] = clips[k]
			since[k] = 0 if m.clip.name != clips[k] else since[k] + 1
			clips[k] = m.clip.name
			var speed: Dictionary = {}
			if not before[k].is_empty():
				_starts(m, sim, k, before[k], now, was[k], tick)
				var moved: float = 0.0
				for bone: StringName in JOINTS:
					speed[bone] = (now[bone] - before[k][bone]) * 1000.0
					moved = maxf(moved, speed[bone].length())
					if speeds[k].has(bone):
						var jerk: float = (speed[bone] - speeds[k][bone]).length()
						if since[k] <= 1 and jerk > 150.0 and OS.has_environment("MORE"):
							print("  jerk %3.0f %s %s act %d tick %d @%d" % [jerk, m.clip.name, bone, sim.fighters[k].act, sim.fighters[k].tick, tick])
						if since[k] <= 1 and sim.fighters[k].act not in [FighterState.Act.HIT, FighterState.Act.BLOCK, FighterState.Act.FALL, FighterState.Act.HELD]:
							_worst(who + " jerk at a change of clip, mm", jerk, "%s, %s @%d" % [m.clip.name, bone, tick])
							_add(who + " jerks over 60 mm at a change", float(jerk > 60.0) / JOINTS.size())
				if moved < 0.05:
					_add(who + " still pictures" + (" in a hit stop" if sim.freeze > 0 else ""))
				_feet(m, sim.fighters[k], before[k], now, who, tick)
			else:
				_feet(m, sim.fighters[k], {}, now, who, tick)
			before[k] = now
			speeds[k] = speed
			if m.id == Fighters.GANDHI:
				_stick(m, models[1 - k], sim, k, now, before[k], tick)
	for m: FighterModel in models:
		m.free()
	print("--- %d ticks of random play" % TICKS)
	var names: Array = _sums.keys()
	names.sort()
	for name: String in names:
		print("%-52s %.0f" % [name, _sums[name]])
	names = _most.keys()
	names.sort()
	for name: String in names:
		print("%-52s %.1f  (%s)" % [name, _most[name][0], _most[name][1]])


## How far a hand goes in one of the first ticks of a move, before the blow itself.
func _starts(m: FighterModel, sim: FightSim, k: int, before: Dictionary, now: Dictionary, from: StringName, tick: int) -> void:
	var fighter: FighterState = sim.fighters[k]
	if fighter.act != FighterState.Act.MOVE or fighter.tick > maxi(1, sim.def_move(k).startup - 3) or sim.freeze > 0:
		return
	for bone: StringName in [&"LeftHand", &"RightHand"]:
		var way: float = (now[bone] - before[bone]).length() * 1000.0
		_worst("%s: hand at the start of a move, mm a tick" % m.id, way, "%s after %s, %s, tick %d @%d" % [m.clip.name, from, bone, fighter.tick, tick])
		_add("%s: hand over 250 mm a tick at the start" % m.id, float(way > 250.0))
		_add("%s: hand over 150 mm a tick at the start" % m.id, float(way > 150.0))
		if way > 200.0 and OS.has_environment("MORE"):
			print("  start %3.0f %s after %s %s tick %d of %d @%d" % [way, m.clip.name, from, bone, fighter.tick, sim.def_move(k).startup, tick])


## Floating, sinking and sliding, measured at the real soles.
func _feet(m: FighterModel, fighter: FighterState, before: Dictionary, now: Dictionary, who: String, tick: int) -> void:
	var stands: bool = fighter.act in [FighterState.Act.IDLE, FighterState.Act.WALK, FighterState.Act.CROUCH]
	var lowest: float = INF
	for side: StringName in FighterModel.SIDES:
		var points: Array = SOLES[who + side]
		for part: int in 3:
			var bone: int = m._leg[side][2 if part < 2 else 3]
			now[side + str(part)] = m.global_transform * m.skeleton.get_bone_global_pose(bone) * (points[part] as Vector3)
			lowest = minf(lowest, now[side + str(part)].y)
	if lowest < -0.015:
		_add(who + " feet under the floor, ticks")
		_worst(who + " foot under the floor, mm", -lowest * 1000.0, "%s @%d" % [m.clip.name, tick])
	if not stands:
		return
	_add(who + " standing ticks")
	_add(who + " height of the soles while standing, mm in all", lowest * 1000.0)
	for side: StringName in FighterModel.SIDES:
		if not before.has(side + "1"):
			continue
		var at: Vector3 = now[side + "1"]
		var old: Vector3 = before[side + "1"]
		if at.y - lowest < 0.012 and old.y - lowest < 0.012:
			_add(who + " slide of standing feet, mm in all", Vector2(at.x - old.x, at.z - old.z).length() * 1000.0)
			_add(who + " standing foot ticks")


func _stick(m: FighterModel, other: FighterModel, sim: FightSim, k: int, now: Dictionary, _before: Dictionary, tick: int) -> void:
	var fighter: FighterState = sim.fighters[k]
	if not m.props.stick.visible or fighter.act in [FighterState.Act.DOWN, FighterState.Act.OUT, FighterState.Act.GET_UP, FighterState.Act.FALL]:
		_last_way = Vector3.ZERO
		return
	var place: Transform3D = m.global_transform * m.props.stick.transform
	var low: Vector3 = place.origin
	var tip: Vector3 = place * Vector3(0, FighterProps.STICK, 0)
	var way: Vector3 = (tip - low).normalized()
	var name: StringName = m.clip.name
	_add("stick ticks")
	if _last_way != Vector3.ZERO:
		var turn: float = rad_to_deg(way.angle_to(_last_way))
		_add("stick turns, degrees in all", turn)
		_worst("stick fastest turn, degrees a tick", turn, "%s @%d" % [name, tick])
		if turn > 25.0 and OS.has_environment("MORE"):
			print("  turn %3.0f %s act %d tick %d @%d" % [turn, name, fighter.act, fighter.tick, tick])
		_add("stick ticks faster than 15 degrees", float(turn > 15.0))
	_last_way = way
	var head: Vector3 = m.global_transform * (m.skeleton.get_bone_global_pose(m._head) * Vector3(0, 0.08, 0.02))
	var near: Vector3 = Geometry3D.get_closest_point_to_segment(head, low, tip)
	_add("stick inside his own head, ticks", float(near.distance_to(head) < 0.09))
	var flat: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(head.x, head.y), Vector2(low.x, low.y), Vector2(tip.x, tip.y))
	_add("stick across his face as the camera sees it, ticks", float(flat.distance_to(Vector2(head.x, head.y)) < 0.08))
	var hips: Vector3 = other.global_transform * other.skeleton.get_bone_global_pose(other._hips).origin
	var chest: Vector3 = other.global_transform * other.skeleton.get_bone_global_pose(other._neck).origin
	var points: PackedVector3Array = Geometry3D.get_closest_points_between_segments(low, tip, hips, chest)
	var deep: bool = points[0].distance_to(points[1]) < other._girth * 0.5
	_add("stick deep in the other's trunk, ticks", float(deep))
	if deep and OS.has_environment("MORE"):
		_add("  deep: %s, act %d, other %d" % [name, fighter.act, sim.fighters[1 - k].act])
	var hand: Transform3D = m.global_transform * m.skeleton.get_bone_global_pose(m._arm[m.props.free_side() if m.props.has_method(&"free_side") else (&"Left" if fighter.face > 0 else &"Right")][2])
	_add("both hands on the stick, ticks", float(Geometry3D.get_closest_point_to_segment(hand.origin, low, tip).distance_to(hand.origin) < 0.16))


var _last_way: Vector3


## Where the furthest fist, foot or stick is at the first tick a blow can hit, against the box of the rules.
func _reach(id: StringName) -> void:
	print("--- %s: tick of the hit, box of the rules (mm), what is furthest in front and its height" % id)
	for move: Move.Id in Fighters.get_def(id).moves:
		var sim: FightSim = FightSim.new(id, Fighters.ALL[1 - Fighters.ALL.find(id)])
		sim.phase = FightSim.Phase.FIGHT
		sim.fighters[1].x = 4000
		var rules: Move = sim.defs[0].moves[move]
		if rules.shot != Move.Shot.NONE or rules.active == 0 or rules.landing:
			continue
		var model: FighterModel = FighterModel.new(id, false)
		root.add_child(model)
		var fighter: FighterState = sim.fighters[0]
		fighter.x = 0
		var air: bool = move in [Move.Id.AIR_PUNCH, Move.Id.AIR_KICK]
		for tick: int in range(-20, rules.startup + 2):
			fighter.act = FighterState.Act.MOVE if tick > 0 else (FighterState.Act.AIR if air else FighterState.Act.IDLE)
			fighter.move = move if tick > 0 else Move.Id.NONE
			fighter.tick = tick if tick > 0 else tick + 20
			fighter.y = 600 if air else 0
			model.show_state(sim, 0, tick * FRAME, FRAME)
		var best: Vector3 = Vector3(-9, 0, 0)
		var part: String = ""
		for side: StringName in FighterModel.SIDES:
			for limb: Dictionary[StringName, PackedInt32Array] in [model._arm, model._leg]:
				var at: Vector3 = model.global_transform * (model.skeleton.get_bone_global_pose(limb[side][2]) * Vector3(0, 0.09, 0))
				if at.x > best.x:
					best = at
					part = side + (" fist" if limb == model._arm else " foot")
		if model.props.stick != null and model.props.stick.visible:
			var tip: Vector3 = model.global_transform * (model.props.stick.transform * Vector3(0, FighterProps.STICK, 0))
			if tip.x > best.x:
				best = tip
				part = "stick"
		var height: float = best.y * 1000.0 - fighter.y
		print("%-16s tick %2d  reach %4d, high %d to %d   %-10s %4.0f at %4.0f %s" % [rules.title, rules.startup + 1, rules.reach, rules.low, rules.high, part,
				best.x * 1000.0, height, "" if height > rules.low - 60 and height < rules.high + 60 else "OUTSIDE"])
		model.free()


## Steady walking: how far a foot on the floor slips in one tick, while the fighter goes about 45 mm.
func _walks() -> void:
	for id: StringName in Fighters.ALL:
		for way: int in [1, -1]:
			var sim: FightSim = FightSim.new(id, Fighters.GANDHI, true)
			sim.fighters[0].x = -2000 * way
			sim.fighters[1].x = 4000
			var model: FighterModel = FighterModel.new(id, false)
			root.add_child(model)
			var before: Array[Vector3] = [Vector3.UP, Vector3.UP]
			var slips: PackedFloat32Array = []
			for tick: int in 70:
				sim.step(FightInput.RIGHT if way > 0 else FightInput.LEFT, 0)
				model.show_state(sim, 0, tick * FRAME, FRAME)
				var now: Array[Vector3] = []
				for side: StringName in FighterModel.SIDES:
					now.append(model.global_transform * model.skeleton.get_bone_global_pose(model._leg[side][2]) * (SOLES[String(id) + side][1] as Vector3))
				var foot: int = 0 if now[0].y < now[1].y else 1
				if tick > 20 and before[foot].y - before[1 - foot].y < 0.0:
					slips.append((now[foot] - before[foot]).length() * 1000.0)
				before = now
			slips.sort()
			print("--- %s walks %s: the standing foot slips %.1f mm a tick" % [id, "ahead" if way > 0 else "back", slips[slips.size() / 2]])
			model.free()


func _time() -> void:
	var sim: FightSim = FightSim.new(Fighters.MODI, Fighters.GANDHI, true)
	sim.fighters[0].x = -450
	sim.fighters[1].x = 450
	var models: Array[FighterModel] = []
	for k: int in 2:
		models.append(FighterModel.new(sim.defs[k].id, false))
		root.add_child(models[k])
	var best: float = INF
	for round_: int in 5:
		var start: int = Time.get_ticks_usec()
		for tick: int in 300:
			sim.step(FightInput.PUNCH if tick % 40 < 2 else 0, FightInput.KICK if tick % 50 < 2 else 0)
			for k: int in 2:
				models[k].show_state(sim, k, tick * FRAME, FRAME)
			for k: int in 2:
				models[k].touch(sim, k, models[1 - k], FRAME)
		best = minf(best, (Time.get_ticks_usec() - start) / 300000.0)
	print("--- both fighters: %.3f ms a tick" % best)
	for m: FighterModel in models:
		m.free()
