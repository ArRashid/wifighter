extends FightCase
## The picture of the fighters: every state shows a clip, blows land when the rules say so,
## and jumps in time do not matter.

const FRAME: float = 1.0 / 60.0
const NONE: Move.Id = Move.Id.NONE

var _made: Array[Node] = []


func after_each() -> void:
	for node: Node in _made:
		if is_instance_valid(node):
			node.free()
	_made.clear()
	FighterClips.reload()


func _model(id: StringName, second: bool = false) -> FighterModel:
	var model: FighterModel = FighterModel.new(id, second)
	tree.root.add_child(model)
	_made.append(model)
	return model


func _fight(id: StringName) -> void:
	sim = FightSim.new(id, Fighters.GANDHI if id != Fighters.GANDHI else Fighters.MODI)
	sim.phase = FightSim.Phase.FIGHT


func _put(act: FighterState.Act, tick: int, move: Move.Id = NONE, power: int = 0) -> void:
	var fighter: FighterState = sim.fighters[0]
	fighter.act = act
	fighter.tick = tick
	fighter.move = move
	fighter.with_power = power
	fighter.y = 400 if act in [FighterState.Act.AIR, FighterState.Act.FALL] or move in [Move.Id.AIR_PUNCH, Move.Id.AIR_KICK] else 0


func _lowest(model: FighterModel) -> float:
	return minf(model._lowest(&"Left"), model._lowest(&"Right"))


func test_every_act_and_move_has_a_clip() -> void:
	for id: StringName in Fighters.ALL:
		var model: FighterModel = _model(id)
		check(model.puppet == null and model.skeleton != null, "%s has a body" % id)
		if model.puppet != null:
			return
		_fight(id)
		for phase: FightSim.Phase in FightSim.Phase.values():
			sim.phase = phase
			for act: FighterState.Act in FighterState.Act.values():
				var moves: Array = sim.defs[0].moves.keys() if act == FighterState.Act.MOVE else [NONE]
				for move: Move.Id in moves:
					for face: int in [1, -1]:
						sim.fighters[0].face = face
						sim.fighters[0].stun = 24
						var name: String = "%s %s %s phase %d" % [id, FighterState.Act.keys()[act], Move.Id.keys()[move], phase]
						for tick: int in 30:
							_put(act, tick, move)
							model.show_state(sim, 0, tick * FRAME, FRAME)
							if model.clip == null or model.clip.animation == null or model.clip.length <= 0.0:
								failures.append(name + ": no clip")
								return
							for bone: int in model.skeleton.get_bone_count():
								if not model.skeleton.get_bone_pose(bone).is_finite():
									failures.append(name + ": broken pose")
									return
						if act == FighterState.Act.MOVE and phase == FightSim.Phase.FIGHT:
							check(not String(model.clip.name).begins_with("idle"), name + ": only stands")
						if model._want_floor == FighterModel.Floor.FEET:
							check(absf(_lowest(model)) < 0.015, "%s: feet at %.3f m" % [name, _lowest(model)])


func test_blows_land_on_the_tick_of_the_rules() -> void:
	for id: StringName in Fighters.ALL:
		var model: FighterModel = _model(id)
		_fight(id)
		for move_id: Move.Id in sim.defs[0].moves:
			for power: int in ([0, 1] if sim.defs[0].powered.has(move_id) else [0]):
				var move: Move = sim.defs[0].move(move_id, power == 1)
				var name: String = "%s %s%s" % [id, "power " if power else "", move.title]
				# A counter has no blow of its own.
				if move.counter_to > 0 and move.active == 0:
					continue
				# He hits before the power begins; then only the rest of the move is a powerful one.
				var early: bool = power == 1 and move.startup + 1 < FightSim.POWER_TICK
				var before: float = -1.0
				for tick: int in range(1, move.length() + 1):
					# Power begins while the move is running.
					_put(FighterState.Act.MOVE, tick, move_id, power if tick >= FightSim.POWER_TICK else 0)
					model.show_state(sim, 0, 0.0, FRAME)
					var clip: FighterClip = model.clip
					if move.landing and tick < FightSim.LANDING_LOCK:
						continue
					if tick == move.startup and not early:
						check(model.clip_time < clip.hit, name + ": full reach too early")
					if tick == move.startup + 1 and not early:
						check(absf(model.clip_time - clip.hit) < 0.0005, "%s: at %.3f s, hits at %.3f s" % [name, model.clip_time, clip.hit])
						check(model._fade >= 1.0, name + ": still fading when it hits")
					if tick == move.startup + move.active and move.active > 1:
						check(absf(model.clip_time - clip.hold) < 0.0005, name + ": does not hold")
					check(model.clip_time >= before - 0.0005, "%s: goes back at tick %d" % [name, tick])
					before = model.clip_time
				check(absf(model.clip_time - model.clip.length) < 0.0005, name + ": does not end")


const NEW_MOVES: Array[Move.Id] = [Move.Id.PUNCH_3, Move.Id.KICK_2, Move.Id.DASH_PUNCH, Move.Id.DASH_KICK]


func test_new_attacks_have_clips_of_their_own() -> void:
	for id: StringName in Fighters.ALL:
		var model: FighterModel = _model(id)
		_fight(id)
		for move_id: Move.Id in NEW_MOVES:
			var move: Move = sim.defs[0].moves[move_id]
			var name: String = "%s %s" % [id, move.title]
			for tick: int in range(1, move.startup + 2):
				_put(FighterState.Act.MOVE, tick, move_id)
				model.show_state(sim, 0, 0.0, FRAME)
			check(String(model.clip.name).begins_with(FighterModel.clip_of(id, move_id)), "%s borrows %s" % [name, model.clip.name])
			# Fist, foot or stick is where the rules hit: far enough out and at that height.
			var best: float = 0.0
			for limb: PackedInt32Array in model._arm.values() + model._leg.values():
				var end: Vector3 = model.skeleton.get_bone_global_pose(limb[2]).origin
				if end.y * 1000.0 >= move.low and end.y * 1000.0 <= move.high:
					best = maxf(best, end.z)
			var need: float = 0.36 if model.props.stick != null else 0.44 if move_id == Move.Id.PUNCH_3 else 0.62
			check(best >= need, "%s: only %.2f m out" % [name, best])


func test_dashes_go_their_way() -> void:
	for id: StringName in Fighters.ALL:
		for face: int in [1, -1]:
			for way: int in [1, -1]:
				var model: FighterModel = _model(id)
				_fight(id)
				var fighter: FighterState = sim.fighters[0]
				fighter.face = face
				fighter.act = FighterState.Act.DASH
				fighter.vx = way * face * (sim.defs[0].walk * 2 + 15 if way > 0 else sim.defs[0].walk_back * 2 + 8)
				var name: String = "%s dashes %s" % [id, "forward" if way > 0 else "back"]
				var before: float = -1.0
				for tick: int in FightSim.DASH_TICKS:
					fighter.tick = tick
					fighter.x += fighter.vx
					model.show_state(sim, 0, 0.0, FRAME)
					check(String(model.clip.name).begins_with("dash_forward" if way > 0 else "dash_back"), name + ": wrong clip")
					check(model.clip_time > before, name + ": stands still")
					before = model.clip_time
					check(_lowest(model) > -0.01, "%s: %.3f m in the floor" % [name, _lowest(model)])


func test_jumping_after_an_uppercut_flows() -> void:
	start(Fighters.MODI, Fighters.RAHUL, 900)
	var models: Array[FighterModel] = [_model(Fighters.MODI), _model(Fighters.RAHUL)]
	var lasts: Array = [[] as Array[Quaternion], [] as Array[Quaternion]]
	var seen: Dictionary[StringName, bool] = {}
	var worst: float = 0.0
	var where: String = ""
	for i: int in 150:
		var input: int = 0
		var one: FighterState = sim.fighters[0]
		if one.act == FighterState.Act.MOVE and one.move == Move.Id.PUNCH_3 and one.contact == 1:
			input = FightInput.UP
		elif i % 4 < 2 and one.act == FighterState.Act.MOVE and one.move == Move.Id.AIR_PUNCH:
			input = FightInput.KICK
		elif i % 4 < 2:
			input = FightInput.PUNCH
		step(input)
		for k: int in 2:
			models[k].show_state(sim, k, 0.0, FRAME)
			seen[models[k].clip.name] = true
			var turn: float = _turns(models[k], lasts[k]).max()
			if turn > worst:
				worst = turn
				where = "%s at %.2f s" % [models[k].clip.name, models[k].clip_time]
	print("     fastest limb on the way up: %.0f degrees in one tick, %s" % [worst, where])
	for wanted: StringName in [&"uppercut", &"chase_start", &"chase", &"air_punch", &"launch"]:
		check(seen.has(wanted), "never shows %s" % wanted)
	check(worst < 95.0, "a limb jumps %.0f degrees, %s" % [worst, where])


func test_a_knock_out_goes_on_while_the_world_stands_still() -> void:
	start(Fighters.MODI, Fighters.RAHUL, 1000)
	sim.fighters[1].health = 1
	var model: FighterModel = _model(Fighters.RAHUL)
	var times: Array[float] = []
	for i: int in 80:
		step(FightInput.KICK if i < 2 else 0)
		model.show_state(sim, 1, 0.0, FRAME)
		if sim.fighters[1].act == FighterState.Act.FALL:
			equal(model.clip.name, &"fall_out", "clip of a knock-out")
			check(times.is_empty() or model.clip_time >= times[-1] - 0.0001, "falls back in time at %d" % i)
			times.append(model.clip_time)
	check(times.size() > FightSim.KNOCK_OUT_STOP, "the fall is long: %d" % times.size())
	check(times[15] > times[4], "he moves on in the standstill")


func test_power_in_a_real_fight() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 3000)
	var model: FighterModel = _model(Fighters.MODI)
	sim.fill_bars(0)
	var shown: bool = false
	for i: int in 40:
		step(FightInput.SPECIAL)
		model.show_state(sim, 0, i * FRAME, FRAME)
		for event: Array in sim.events:
			if event[0] == FightSim.Event.SWING:
				shown = true
				equal(sim.fighters[0].with_power, 1, "power")
				check(absf(model.clip_time - model.clip.hit) < 0.0005, "throws when the wave starts")
	check(shown, "it was thrown")


func _pose(model: FighterModel) -> Array[Quaternion]:
	var pose: Array[Quaternion] = []
	for bone: int in model.skeleton.get_bone_count():
		pose.append(model.skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion())
	return pose


func test_a_jump_in_time_gives_the_same_pose() -> void:
	_jump_in_time(Fighters.MODI, Fighters.GANDHI)


func test_a_jump_in_time_gives_the_new_ones_the_same_pose() -> void:
	_jump_in_time(Fighters.RAHUL, Fighters.KEJRIWAL)


func _jump_in_time(one: StringName, two: StringName) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	start(one, two, 900)
	sim.endless_power = true
	var jumper: Array[FighterModel] = [_model(one), _model(two)]
	var acts: Dictionary[int, bool] = {}
	var first: int = 0
	var second: int = 0
	for jump: int in 60:
		for i: int in random.randi_range(5, 40):
			if random.randf() < 0.2:
				first = random.randi() & 511
				second = random.randi() & 511
			step(first, second)
			for k: int in 2:
				jumper[k].show_state(sim, k, 0.0, FRAME)
		var saved: PackedInt64Array = sim.save()
		# Wrong ticks, shown too; then back.
		for i: int in random.randi_range(1, 30):
			sim.step(second, 511 & ~first)
			for k: int in 2:
				jumper[k].show_state(sim, k, 0.0, FRAME)
		sim.restore(saved)
		for k: int in 2:
			acts[sim.fighters[k].act] = true
			var fresh: FighterModel = _model(sim.defs[k].id)
			# The dip after a jump waits while the world stands still, and here it stands for ever.
			jumper[k]._landed = 99.0
			for i: int in 60:
				jumper[k].show_state(sim, k, 0.0, FRAME)
				fresh.show_state(sim, k, 0.0, FRAME)
			equal(jumper[k].clip.name, fresh.clip.name, "clip after jump %d" % jump)
			var a: Array[Quaternion] = _pose(jumper[k])
			var b: Array[Quaternion] = _pose(fresh)
			for bone: int in a.size():
				if a[bone].angle_to(b[bone]) > 0.03:
					failures.append("jump %d, %s: %s is %.1f degrees off" % [jump, jumper[k].clip.name,
							fresh.skeleton.get_bone_name(bone), rad_to_deg(a[bone].angle_to(b[bone]))])
					break
			fresh.free()
	print("     jumped in %d different acts" % acts.size())
	check(acts.size() >= 6, "too few different acts")


func test_no_jerks() -> void:
	# From one picture to the next no upper leg may turn further than a fast blow does.
	for id: StringName in [Fighters.MODI, Fighters.RAHUL, Fighters.KEJRIWAL]:
		_jerks_of(id)


func _jerks_of(id: StringName) -> void:
	start(id, Fighters.GANDHI, 900)
	var model: FighterModel = _model(id)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 3
	var worst: float = 0.0
	var where: String = ""
	var last: Quaternion
	var input: int = 0
	for i: int in 1500:
		if i % 12 == 0:
			input = random.randi() & 511
		step(input, 0)
		model.show_state(sim, 0, i * FRAME, FRAME)
		var arm: Quaternion = model.skeleton.get_bone_pose_rotation(model.skeleton.find_bone("RightUpperLeg"))
		if i > 0 and arm.angle_to(last) > worst:
			worst = arm.angle_to(last)
			where = "%s at %.2f s" % [model.clip.name, model.clip_time]
		last = arm
	print("     fastest leg of %s: %.0f degrees in one tick, %s" % [id, rad_to_deg(worst), where])
	check(worst < 1.2, "leg of %s jumps %.0f degrees in %s" % [id, rad_to_deg(worst), where])


const LIMBS: Array[StringName] = [&"LeftUpperLeg", &"RightUpperLeg", &"LeftLowerLeg", &"RightLowerLeg", &"LeftUpperArm",
	&"RightUpperArm", &"LeftLowerArm", &"RightLowerArm", &"Hips", &"Head"]


## Turns of the limbs in the room from one picture to the next, in degrees, biggest first.
func _turns(model: FighterModel, last: Array[Quaternion]) -> Array[float]:
	var turns: Array[float] = []
	for k: int in LIMBS.size():
		var now: Quaternion = model.skeleton.get_bone_global_pose(model.skeleton.find_bone(LIMBS[k])).basis.get_rotation_quaternion()
		if last.size() <= k:
			last.append(now)
		turns.append(rad_to_deg(now.angle_to(last[k])))
		last[k] = now
	return turns


func test_wrong_guesses_of_the_network_do_not_pop() -> void:
	_guess_wrong(Fighters.MODI, Fighters.GANDHI)


func test_wrong_guesses_do_not_pop_for_the_new_ones() -> void:
	_guess_wrong(Fighters.RAHUL, Fighters.KEJRIWAL)


func _guess_wrong(one: StringName, two: StringName) -> void:
	# The other's inputs arrive 6 ticks late: every picture shows a guess, corrected again and again.
	const LATE: int = 6
	start(one, two, 1300)
	sim.endless_power = true
	var guess: FightSim = FightSim.new(one, two, true)
	guess.endless_power = true
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 11
	var inputs: Array[Vector2i] = []
	var hold: Vector2i = Vector2i.ZERO
	for i: int in 1800:
		if i % 7 == 0:
			hold = Vector2i(random.randi() & 511 if random.randf() < 0.6 else 0, random.randi() & 511 if random.randf() < 0.6 else 0)
		inputs.append(hold)
	var clean: Array[FighterModel] = [_model(one), _model(two)]
	var late: Array[FighterModel] = [_model(one), _model(two)]
	var lasts: Array = [[[] as Array[Quaternion], [] as Array[Quaternion]], [[] as Array[Quaternion], [] as Array[Quaternion]]]
	var all: Array[Array] = [[] as Array[float], [] as Array[float]]
	var known: Array[PackedInt64Array] = []
	for i: int in inputs.size():
		known.append(sim.save())
		sim.step(inputs[i].x, inputs[i].y)
		var from: int = maxi(0, i - LATE)
		guess.restore(known[from])
		for tick: int in range(from, i + 1):
			guess.step(inputs[tick].x, inputs[from].y)
		for k: int in 2:
			clean[k].show_state(sim, k, 0.0, FRAME)
			late[k].show_state(guess, k, 0.0, FRAME)
			all[0].append_array(_turns(clean[k], lasts[0][k]))
			all[1].append_array(_turns(late[k], lasts[1][k]))
	for list: Array in all:
		list.sort()
	var share: Callable = func(list: Array, part: float) -> float: return list[int((list.size() - 1) * part)]
	print("     degrees a picture, right / guessed: most %.0f / %.0f, 1 of 1000 %.0f / %.0f" % [
			share.call(all[0], 1.0), share.call(all[1], 1.0), share.call(all[0], 0.999), share.call(all[1], 0.999)])
	check(share.call(all[1], 1.0) < maxf(95.0, share.call(all[0], 1.0) * 1.25), "a wrong guess makes a limb jump")
	check(share.call(all[1], 0.999) < share.call(all[0], 0.999) * 1.35, "wrong guesses make the picture restless")


func test_a_blow_is_told_by_its_stun() -> void:
	_fight(Fighters.MODI)
	var model: FighterModel = _model(Fighters.MODI)
	var other: Dictionary = sim.defs[1].moves
	for wanted: Array in [[Move.Id.PUNCH, &"hit_high"], [Move.Id.LOW_PUNCH, &"hit_body"], [Move.Id.LOW_KICK, &"hit_low"], [Move.Id.KICK, &"hit_heavy"]]:
		_put(FighterState.Act.HIT, 3)
		sim.fighters[0].stun = other[wanted[0]].hit_stun
		# He already begins something else.
		for next: Move.Id in [wanted[0], Move.Id.SUPER, NONE]:
			sim.fighters[1].move = next
			model.show_state(sim, 0, 0.0, FRAME)
			equal(model.clip.name, wanted[1], "%s, then %s" % [Move.Id.keys()[wanted[0]], Move.Id.keys()[next]])


func test_hands_hold_the_other() -> void:
	for id: StringName in Fighters.ALL:
		for hold: Move.Id in ([Move.Id.GRAB, Move.Id.SPECIAL_FORWARD] if id == Fighters.MODI else [Move.Id.GRAB]):
			for face: int in [1, -1]:
				_fight(id)
				var models: Array[FighterModel] = [_model(id), _model(sim.defs[1].id)]
				for k: int in 2:
					sim.fighters[k].x = (k * 620 - 310) * face
					sim.fighters[k].face = face if k == 0 else -face
					sim.fighters[k].act = FighterState.Act.HOLDING if k == 0 else FighterState.Act.HELD
				sim.fighters[0].hold_move = hold
				for tick: int in FightSim.HOLD_TICKS - 5:
					for k: int in 2:
						sim.fighters[k].tick = tick
						models[k].show_state(sim, k, 0.0, FRAME)
					for k: int in 2:
						models[k].touch(sim, k, models[1 - k], FRAME)
					if tick < 7:
						continue
					var name: String = "%s %s to %d, tick %d" % [id, Move.Id.keys()[hold], face, tick]
					var chest: Vector3 = models[1].to_global(models[1].skeleton.get_bone_global_pose(models[1]._chest).origin)
					for side: StringName in FighterModel.SIDES:
						var hand: Vector3 = models[0].to_global(models[0].skeleton.get_bone_global_pose(models[0]._arm[side][2]).origin)
						if hand.distance_to(chest) > 0.19 + models[1]._girth:
							failures.append("%s: %s hand is %.2f m from the chest" % [name, side, hand.distance_to(chest)])
							return
					var gap: float = absf(chest.x - models[0].to_global(models[0].skeleton.get_bone_global_pose(models[0]._chest).origin).x)
					if gap < 0.24 or gap > 0.70:
						failures.append("%s: the chests are %.2f m apart" % [name, gap])
						return


func test_nothing_is_left_over() -> void:
	start()
	var counts: Array[Array] = []
	for round_: int in 3:
		var world: FightWorld = FightWorld.new()
		tree.root.add_child(world)
		world.setup(sim)
		for i: int in 20:
			step(FightInput.PUNCH if i % 9 == 0 else 0, FightInput.SPECIAL if i == 3 else 0)
			world.show_state(sim, FRAME)
			await tree.process_frame
		world.free()
		for i: int in 3:
			await tree.process_frame
		counts.append([Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
				Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
				Performance.get_monitor(Performance.OBJECT_COUNT)])
	equal(counts[2], counts[1], "nodes, orphans and objects")
	equal(counts[2][1], 0.0, "orphans")


func test_the_crowd_is_small_and_follows_the_shot() -> void:
	var triangles: int = 0
	for k: int in CrowdView.MESH.get_surface_count():
		triangles += CrowdView.MESH.surface_get_array_index_len(k) / 3
	print("     crowd: %d triangles in %d surface" % [triangles, CrowdView.MESH.get_surface_count()])
	if triangles > 25000 or CrowdView.MESH.get_surface_count() != 1:
		failures.append("the crowd is too big: %d triangles" % triangles)
	_fight(Fighters.GANDHI)
	var world: FightWorld = FightWorld.new()
	tree.root.add_child(world)
	world.setup(sim)
	sim.fill_bars(0)
	var before: float = 0.0
	var most: float = 0.0
	var ticks: int = 0
	var saved: PackedInt64Array = []
	for tick: int in 300:
		step(FightInput.SUPER if tick < 2 else 0)
		world.show_state(sim, FRAME)
		if sim.shots.is_empty():
			continue
		ticks += 1
		var crowd: CrowdView = world._shots.values()[0]._crowd
		if ticks > 1:
			most = maxf(most, crowd._cycle - before)
			if crowd._cycle < before - 0.12:
				failures.append("tick %d: they step back from %.2f to %.2f" % [tick, before, crowd._cycle])
				break
		before = crowd._cycle
		if ticks == 30:
			saved = sim.save()
			# Another picture of the same moment, as after a jump in time.
			var again: CrowdView = CrowdView.new()
			tree.root.add_child(again)
			again.show_state(sim.shots[0], sim.shot_move(sim.shots[0]).shot_hits, FRAME)
			if not is_equal_approx(again._cycle, crowd._cycle) or not is_equal_approx(again.seen(4), crowd.seen(4)):
				failures.append("the crowd looks different after a jump in time")
			again.free()
	if ticks < 30 or most > 0.12:
		failures.append("%d ticks of crowd, fastest step %.2f of a cycle" % [ticks, most])
	for tick: int in 40:
		world.show_state(sim, FRAME)
	if not world._shots.is_empty():
		failures.append("the crowd does not leave")
	# The fight jumps back to a moment with a crowd.
	sim.restore(saved)
	world.show_state(sim, FRAME)
	if world._shots.size() != 1:
		failures.append("no crowd after going back in time")
	world.free()


func test_faces_follow_the_fight() -> void:
	_fight(Fighters.MODI)
	for id: StringName in Fighters.ALL:
		if not ResourceLoader.exists(FighterModel.FOLDER % id):
			continue
		var model: FighterModel = _model(id)
		if not model._face.has_face():
			failures.append("%s has no face shapes" % id)
			continue
		for want: Array in [[FighterState.Act.HIT, &"pain"], [FighterState.Act.OUT, &"blink"], [FighterState.Act.MOVE, &"angry"]]:
			_put(want[0], 1, Move.Id.PUNCH)
			sim.fighters[0].stun = 20
			for k: int in 30:
				model.show_state(sim, 0, 0.0, FRAME)
			if model._face.value(want[1]) < 0.8:
				failures.append("%s: %s is %.2f" % [id, want[1], model._face.value(want[1])])


func test_the_mouth_moves_with_the_voice() -> void:
	_fight(Fighters.MODI)
	for id: StringName in Fighters.ALL:
		var model: FighterModel = _model(id)
		_put(FighterState.Act.OUT, 1)
		var open: Array[float] = [0.0, 0.0]
		model.talk(0.8)
		for k: int in 120:
			model.show_state(sim, 0, k * FRAME, FRAME)
			var part: int = 0 if k < 48 else 1
			if k < 48 or k > 60:
				open[part] = maxf(open[part], model._face.value(&"mouth_open"))
		check(open[0] > 0.4 and open[1] < 0.05, "%s: mouth %.2f while speaking, %.2f after it" % [id, open[0], open[1]])


## Soles of the finished meshes, not only bones: the fighters once stood 7 cm above the floor.
func test_soles_stand_on_the_floor() -> void:
	for id: StringName in Fighters.ALL:
		var model: FighterModel = _model(id)
		_fight(id)
		sim.fighters[1].x = 3000
		for act: FighterState.Act in [FighterState.Act.IDLE, FighterState.Act.CROUCH]:
			_put(act, 0)
			for k: int in 40:
				sim.fighters[0].tick = k
				model.show_state(sim, 0, k * FRAME, FRAME)
			var points: Dictionary[int, PackedVector3Array] = {}
			var feet: PackedInt32Array = []
			for side: StringName in FighterModel.SIDES:
				for k: int in [2, 3]:
					feet.append(model._leg[side][k])
					points[model._leg[side][k]] = PackedVector3Array()
			for mesh: MeshInstance3D in model.skeleton.find_children("*", "MeshInstance3D", true, false):
				model._shape._collect(mesh, model.skeleton, feet, points)
			var low: float = INF
			for foot: int in feet:
				for point: Vector3 in points[foot]:
					low = minf(low, (model.skeleton.get_bone_global_pose(foot) * point).y)
			check(absf(low) < 0.012, "%s, act %d: soles are %.0f mm above the floor" % [id, act, low * 1000.0])


func test_feet_do_not_slide_in_a_walk() -> void:
	for id: StringName in Fighters.ALL:
		for way: int in [1, -1]:
			var model: FighterModel = _model(id)
			_fight(id)
			sim.fighters[0].x = -2000 * way
			sim.fighters[1].x = 4000
			var before: Array[Vector3] = [Vector3.UP, Vector3.UP]
			var slips: PackedFloat32Array = []
			for tick: int in 70:
				sim.step(FightInput.RIGHT if way > 0 else FightInput.LEFT, 0)
				model.show_state(sim, 0, tick * FRAME, FRAME)
				var now: Array[Vector3] = []
				for side: StringName in FighterModel.SIDES:
					now.append(model.global_transform * model.skeleton.get_bone_global_pose(model._leg[side][2]) * model._soles[side][1])
				var foot: int = 0 if now[0].y < now[1].y else 1
				if tick > 20 and before[foot].y < before[1 - foot].y:
					slips.append((now[foot] - before[foot]).length() * 1000.0)
				before = now
			slips.sort()
			check(slips[slips.size() / 2] < 8.0, "%s slides %.1f mm a tick, way %d" % [id, slips[slips.size() / 2], way])


func test_gandhi_keeps_the_stick_in_both_hands() -> void:
	for name: StringName in [&"idle", &"walk_forward", &"walk_back", &"crouch", &"block", &"block_low", &"dizzy"]:
		var own: StringName = StringName(name + "_gandhi")
		check(FighterClips.has(own) and FighterClips.find(own).loop, "%s is missing or does not repeat" % own)
	_fight(Fighters.GANDHI)
	sim.fighters[1].x = 3000
	for face: int in [1, -1]:
		var model: FighterModel = _model(Fighters.GANDHI)
		sim.fighters[0].face = face
		sim.fighters[1].x = 3000 * face
		for what: Array in [[FighterState.Act.IDLE, NONE], [FighterState.Act.MOVE, Move.Id.PUNCH], [FighterState.Act.MOVE, Move.Id.PUNCH_2], [FighterState.Act.MOVE, Move.Id.LOW_PUNCH]]:
			var rules: Move = sim.defs[0].moves.get(what[1])
			var last: Vector3 = Vector3.ZERO
			var fastest: float = 0.0
			# Some ticks to forget the pose before.
			for k: int in range(-15, 40):
				_put(FighterState.Act.IDLE if k < 0 else what[0], k + 15 if k < 0 else k, NONE if k < 0 else what[1])
				if k >= 0 and rules != null and k >= rules.length():
					break
				model.show_state(sim, 0, k * FRAME, FRAME)
				var way: Vector3 = model.props.stick.transform.basis.y.normalized()
				if k >= 0:
					fastest = maxf(fastest, rad_to_deg(way.angle_to(last)))
				last = way
				if k < 0 or (what[0] == FighterState.Act.MOVE and k != rules.startup + 1):
					continue
				var fist: Vector3 = (model.skeleton.get_bone_global_pose(model._arm[model.props.free_side()][2]) * model.props.grip_of(model.props.free_side())).origin
				var gap: float = fist.distance_to(model.props.near(fist))
				check(gap < 0.03, "%s: second fist is %.0f mm beside the stick" % [model.clip.name, gap * 1000.0])
				if rules != null:
					var tip: Vector3 = model.props.stick.transform * Vector3(0, FighterProps.STICK, 0)
					check(tip.y * 1000.0 > rules.low and tip.y * 1000.0 < rules.high, "%s hits at height %.0f mm" % [model.clip.name, tip.y * 1000.0])
			check(fastest < 75.0, "the stick turns %.0f degrees in one tick of %s" % [fastest, model.clip.name])


func test_a_beaten_fighter_falls_loosely() -> void:
	for id: StringName in Fighters.ALL:
		for name: StringName in [&"fall", &"land", &"lie", &"get_up"]:
			check(FighterClips.has(StringName(name + "_gandhi") if id == Fighters.GANDHI else name), "%s of %s is missing" % [name, id])
		_fight(id)
		sim.fighters[1].x = 3000
		var model: FighterModel = _model(id)
		for k: int in 20:
			_put(FighterState.Act.FALL, k)
			sim.fighters[0].vy = -20
			model.show_state(sim, 0, k * FRAME, FRAME)
		var hip: Vector3 = model.skeleton.get_bone_global_pose(model._leg[&"Left"][0]).origin
		var knee: Vector3 = model.skeleton.get_bone_global_pose(model._leg[&"Left"][1]).origin
		var neck: Vector3 = model.skeleton.get_bone_global_pose(model._neck).origin
		var bend: float = rad_to_deg((neck - hip).angle_to(knee - hip))
		check(bend < 150.0, "%s falls like a plank: %.0f degrees at the hips" % [id, bend])
		_put(FighterState.Act.DOWN, 0)
		model.show_state(sim, 0, 0.0, FRAME)
		check(String(model.clip.name).begins_with("land"), "%s does not land but plays %s" % [id, model.clip.name])


func test_hands_do_not_jump_at_the_start_of_a_move() -> void:
	const MOST: float = 250.0
	for id: StringName in Fighters.ALL:
		_fight(id)
		sim.fighters[1].x = 3000
		var model: FighterModel = _model(id)
		var worst: float = 0.0
		var where: String = ""
		for move: Move.Id in [Move.Id.PUNCH, Move.Id.PUNCH_2, Move.Id.KICK, Move.Id.GRAB, Move.Id.SPECIAL]:
			var last: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
			for k: int in range(-20, 4):
				_put(FighterState.Act.IDLE if k < 1 else FighterState.Act.MOVE, k + 20 if k < 1 else k, NONE if k < 1 else move)
				model.show_state(sim, 0, k * FRAME, FRAME)
				for n: int in 2:
					var hand: Vector3 = model.skeleton.get_bone_global_pose(model._arm[FighterModel.SIDES[n]][2]).origin
					if k > 0 and hand.distance_to(last[n]) * 1000.0 > worst:
						worst = hand.distance_to(last[n]) * 1000.0
						where = "%s, tick %d" % [model.clip.name, k]
					last[n] = hand
		print("     fastest hand of %s at a start: %.0f mm a tick, %s" % [id, worst, where])
		check(worst < MOST, "a hand of %s jumps %.0f mm: %s" % [id, worst, where])


func test_the_stick_stays_out_of_an_opponent_breast_to_breast() -> void:
	_fight(Fighters.GANDHI)
	sim.fighters[0].x = 0
	sim.fighters[1].x = 560
	var pair: Array[FighterModel] = [_model(Fighters.GANDHI), _model(Fighters.MODI)]
	for k: int in 30:
		_put(FighterState.Act.IDLE, k)
		for i: int in 2:
			pair[i].show_state(sim, i, k * FRAME, FRAME)
		for i: int in 2:
			pair[i].touch(sim, i, pair[1 - i], FRAME)
	var place: Transform3D = pair[0].global_transform * pair[0].props.stick.transform
	var hips: Vector3 = pair[1].global_transform * pair[1].skeleton.get_bone_global_pose(pair[1]._hips).origin
	var neck: Vector3 = pair[1].global_transform * pair[1].skeleton.get_bone_global_pose(pair[1]._neck).origin
	var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(place.origin, place * Vector3(0, FighterProps.STICK, 0), hips, neck)
	var gap: float = near[0].distance_to(near[1])
	check(gap > pair[1]._girth * 0.5, "the stick is only %.0f mm from the middle of the other" % (gap * 1000.0))


## The special moves, the Super and the finisher of the two who came later: which things are seen in which move.
func test_things_come_and_go() -> void:
	const SHOWN: Array[Array] = [
		[Fighters.RAHUL, Move.Id.SPECIAL, "potato"], [Fighters.RAHUL, Move.Id.SPECIAL_DOWN, "flames"], [Fighters.RAHUL, Move.Id.SUPER, "machine"],
		[Fighters.KEJRIWAL, Move.Id.SPECIAL, "breath"], [Fighters.KEJRIWAL, Move.Id.SPECIAL_FORWARD, "stick"],
		[Fighters.KEJRIWAL, Move.Id.SPECIAL_DOWN, "stick"], [Fighters.KEJRIWAL, Move.Id.SUPER, "power_switch"],
		[Fighters.MODI, Move.Id.SPECIAL_BACK, "snap"], [Fighters.MODI, Move.Id.SPECIAL_CROWD, "aura"],
		[Fighters.MODI, Move.Id.SPECIAL_FORWARD, "hug"], [Fighters.GANDHI, Move.Id.SPECIAL_FORWARD, "sweep"],
		[Fighters.MAMATA, Move.Id.SPECIAL, "ball"], [Fighters.MAMATA, Move.Id.SPECIAL_FORWARD, "scooty"],
		[Fighters.MAMATA, Move.Id.SPECIAL_DOWN, "air"], [Fighters.MAMATA, Move.Id.SUPER, "ball"]]
	for want: Array in SHOWN:
		for face: int in [1, -1]:
			_fight(want[0])
			sim.fighters[0].face = face
			var model: FighterModel = _model(want[0])
			var thing: Node3D = model.props.get(want[2])
			var seen: int = 0
			for tick: int in range(1, sim.defs[0].move(want[1], false).length() + 1):
				_put(FighterState.Act.MOVE, tick, want[1])
				model.show_state(sim, 0, tick * FRAME, FRAME)
				if thing.visible or (want[2] == "stick" and model.props.stick.visible):
					seen += 1
			check(seen > 6, "%s of %s is seen for %d ticks" % [want[2], want[0], seen])
			for tick: int in 40:
				_put(FighterState.Act.IDLE, tick)
				model.show_state(sim, 0, tick * FRAME, FRAME)
			for part: String in ["potato", "flames", "machine", "breath", "stick", "power_switch", "glint", "snap", "aura", "ball", "scooty", "air", "whistle", "hug", "trail", "sweep"]:
				var left: Node3D = model.props.get(part)
				check(left == null or not left.visible or (part == "stick" and want[0] == Fighters.GANDHI), "%s of %s stays after the move" % [part, want[0]])


func test_nobody_borrows_the_stick_or_the_wheel() -> void:
	for id: StringName in [Fighters.MODI, Fighters.RAHUL, Fighters.KEJRIWAL]:
		var model: FighterModel = _model(id)
		check(model.props.wheel == null, "%s has a Charkha" % id)
		_fight(id)
		for act: FighterState.Act in [FighterState.Act.IDLE, FighterState.Act.WALK, FighterState.Act.CROUCH, FighterState.Act.BLOCK, FighterState.Act.HIT, FighterState.Act.GET_UP]:
			_put(act, 3)
			sim.fighters[0].stun = 20
			model.show_state(sim, 0, 0.0, FRAME)
			check(not String(model.clip.name).ends_with("_gandhi"), "%s plays %s" % [id, model.clip.name])
			check(model.props.stick == null or not model.props.stick.visible, "%s has a stick in %s" % [id, model.clip.name])


## Potatoes, cough and lightning come, are the same after a jump in time, and leave.
func test_new_shots_come_and_leave() -> void:
	for want: Array in [[Fighters.RAHUL, FightInput.SPECIAL, 0, Move.Shot.POTATO], [Fighters.RAHUL, FightInput.SUPER, 300, Move.Shot.GOLD],
			[Fighters.KEJRIWAL, FightInput.SPECIAL, 0, Move.Shot.COUGH], [Fighters.KEJRIWAL, FightInput.SUPER, 300, Move.Shot.BOLT],
			[Fighters.MODI, FightInput.SPECIAL | FightInput.LEFT, 0, Move.Shot.MEDIA], [Fighters.MODI, FightInput.SPECIAL | FightInput.LEFT, 0, Move.Shot.BHAKT],
			[Fighters.MAMATA, FightInput.SPECIAL, 0, Move.Shot.BALL], [Fighters.MAMATA, FightInput.SUPER, 300, Move.Shot.BIG_BALL],
			[Fighters.MODI, FightInput.SPECIAL, 0, Move.Shot.WAVE], [Fighters.GANDHI, FightInput.SPECIAL, 0, Move.Shot.SALT]]:
		start(want[0], Fighters.MODI if want[0] != Fighters.MODI else Fighters.RAHUL, 2200)
		sim.fill_bars(0)
		if want[3] == Move.Shot.MEDIA:
			sim.fighters[0].set_bar(2, 0)
		var world: FightWorld = FightWorld.new()
		tree.root.add_child(world)
		_made.append(world)
		world.setup(sim)
		var name: String = Move.Shot.keys()[want[3]]
		var saved: PackedInt64Array = []
		var most: int = 0
		var flown: int = 0
		for tick: int in 260:
			step(want[1] if tick < 2 else 0)
			world.show_state(sim, FRAME)
			most = maxi(most, world._shots.size())
			if not sim.shots.is_empty():
				flown += 1
				check(world._shots.values()[0].kind == want[3], "%s looks like something else" % name)
				check(absf(world._shots.values()[0].position.x - sim.shots[0].x / 1000.0) < 0.001, "%s is not where the rules have it" % name)
				if flown == 8:
					saved = sim.save()
		check(flown > 8 and most == 1, "%s: seen for %d ticks, %d at once" % [name, flown, most])
		for k: int in 90:
			world.show_state(sim, FRAME)
		check(world._shots.is_empty(), "%s does not leave" % name)
		if saved.is_empty():
			continue
		sim.restore(saved)
		for k: int in 3:
			world.show_state(sim, FRAME)
		check(world._shots.size() == 1, "no %s after going back in time" % name)


func test_every_finisher_has_a_loser() -> void:
	for id: StringName in Fighters.ALL:
		_fight(id)
		var pair: Array[FighterModel] = [_model(id), _model(sim.defs[1].id)]
		sim.phase = FightSim.Phase.FINISHER
		sim.fighters[0].act = FighterState.Act.WIN
		sim.fighters[1].act = FighterState.Act.DIZZY
		sim.fighters[1].face = -1
		var clips: Array[Dictionary] = [{}, {}]
		for tick: int in FightSim.FINISHER_TICKS:
			sim.phase_tick = tick
			for k: int in 2:
				sim.fighters[k].tick = tick
				pair[k].show_state(sim, k, tick * FRAME, FRAME)
				clips[k][pair[k].clip.name] = true
		equal(clips[0].keys(), [FighterLooks.of(id)["finisher"]], "finisher of %s" % id)
		check(clips[1].size() >= 2, "the loser only shows %s when %s wins" % [clips[1].keys(), id])
		var head: float = pair[1].skeleton.get_bone_global_pose(pair[1].skeleton.find_bone("Head")).origin.y
		check(head < 1.25, "the loser still stands after the finisher of %s: head at %.2f m" % [id, head])


## The fans, the reporters and the scooter stay cheap, and whoever is not there is not seen.
func test_new_crowds_and_things_are_small() -> void:
	for kind: Move.Shot in [Move.Shot.MEDIA, Move.Shot.BHAKT]:
		var mesh: ArrayMesh = CrowdView.files_of(kind)[0]
		var triangles: int = 0
		for k: int in mesh.get_surface_count():
			triangles += mesh.surface_get_array_index_len(k) / 3
		print("     %s: %d triangles in %d surface" % [Move.Shot.keys()[kind], triangles, mesh.get_surface_count()])
		check(triangles < 25000 and mesh.get_surface_count() == 1, "%s is too big: %d triangles" % [Move.Shot.keys()[kind], triangles])
	var press: CrowdView = CrowdView.new(Move.Shot.MEDIA)
	press._age = 60.0
	check(press.seen(0) == 1.0 and press.seen(6) == 1.0 and press.seen(7) == 0.0, "the reporters are not seven with the dog")
	press.free()


## Who hits her while she says "Cholbe na" sees the blow of her palm, and it is shown while the world stands still.
func test_a_caught_blow_is_answered() -> void:
	for guard: int in [0, FightInput.PUNCH]:
		start(Fighters.MAMATA, Fighters.RAHUL, 900)
		var model: FighterModel = _model(Fighters.MAMATA)
		var caught: bool = false
		var arm: float = 0.0
		for tick: int in 60:
			step(FightInput.SPECIAL | FightInput.DOWN if tick in [3, 4] else 0, guard if tick in [4, 5] else 0)
			model.show_state(sim, 0, tick * FRAME, FRAME)
			if model._has_caught(sim, 0) and sim.fighters[0].move == Move.Id.SPECIAL_DOWN and sim.fighters[0].tick > sim.def_move(0).length() - 8:
				caught = true
				equal(model.clip.name, &"cholbe_na", "clip after a catch")
				arm = maxf(arm, model.skeleton.get_bone_global_pose(model._arm[&"Right"][2]).origin.z)
		check(caught == (guard != 0), "caught: %s with input %d" % [caught, guard])
		check(not caught or arm > 0.3, "her palm only reaches %.2f m" % arm)


## The scooter brakes at the other, and is never gone for a moment while she sits on it.
func test_the_scooter_stops_at_the_other() -> void:
	start(Fighters.MAMATA, Fighters.MODI, 2300)
	var model: FighterModel = _model(Fighters.MAMATA)
	var clips: Dictionary[StringName, bool] = {}
	for tick: int in 70:
		step(FightInput.SPECIAL | FightInput.RIGHT if tick < 2 else 0)
		model.show_state(sim, 0, tick * FRAME, FRAME)
		clips[model.clip.name] = true
		if model.clip.name == &"scooty_hit" and sim.fighters[0].tick < sim.def_move(0).startup + 10:
			check(model.props.scooty.visible and model.props.scooty._body.visible, "no scooter under her in tick %d" % tick)
	check(clips.has(&"scooty") and clips.has(&"scooty_hit"), "she only plays %s" % [clips.keys()])


## A dash that meets somebody stops with the shoulder, and does not run on through him.
func test_the_dash_stops_at_the_other() -> void:
	start(Fighters.RAHUL, Fighters.MODI, 1500)
	var model: FighterModel = _model(Fighters.RAHUL)
	var clips: Dictionary[StringName, bool] = {}
	for tick: int in 50:
		step(FightInput.SPECIAL | FightInput.RIGHT if tick < 2 else 0)
		model.show_state(sim, 0, tick * FRAME, FRAME)
		clips[model.clip.name] = true
	check(clips.has(&"dash") and clips.has(&"dash_hit"), "played %s" % [clips.keys()])


func test_missing_files_fall_back() -> void:
	_fight(Fighters.MODI)
	var stranger: FighterModel = _model(&"nobody")
	stranger.show_state(sim, 0, 0.0, FRAME)
	check(stranger.puppet == null and stranger.clip != null, "stand-in for an unknown fighter")
	equal(FighterClips.find(&"no_such_clip").name, &"idle", "unknown clip")
	FighterClips.find(&"idle")
	FighterClips._clips.clear()
	var old: FighterModel = _model(Fighters.MODI)
	check(old.puppet != null, "puppet without clips")
	old.show_state(sim, 0, 0.0, FRAME)
	check(old.puppet.position.x < 0.0, "puppet is shown")
	for id: StringName in Fighters.ALL:
		_fight(id)
		var puppet: FighterModel = _model(id)
		for move: Move.Id in sim.defs[0].moves:
			_put(FighterState.Act.MOVE, 3, move)
			puppet.show_state(sim, 0, 0.0, FRAME)


func test_bone_names_are_found() -> void:
	var unreal: PackedStringArray = ["root", "pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head"]
	var mixamo: PackedStringArray = ["mixamorig:Hips", "mixamorig:Spine", "mixamorig:Spine1", "mixamorig:Spine2", "mixamorig:Neck", "mixamorig:Head", "mixamorig:HeadTop_End"]
	var rigify: PackedStringArray = ["DEF-hips", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-neck", "DEF-head"]
	var other: PackedStringArray = ["Hip", "Spine", "Chest", "Neck", "Head", "my cloth 1"]
	for side: Array in [["l", "Left", "L"], ["r", "Right", "R"]]:
		for bone: String in ["clavicle", "upperarm", "lowerarm", "hand", "thigh", "calf", "foot", "ball", "index_01", "thumb_01", "upperarm_twist_01"]:
			unreal.append("%s_%s" % [bone, side[0]])
		for bone: String in ["Shoulder", "Arm", "ForeArm", "Hand", "UpLeg", "Leg", "Foot", "ToeBase", "HandIndex1", "HandThumb1", "HandIndex4"]:
			mixamo.append("mixamorig:%s%s" % [side[1], bone])
		for bone: String in ["shoulder", "upper_arm", "forearm", "hand", "thigh", "shin", "foot", "toe", "f_index.01", "thumb.01"]:
			rigify.append("DEF-%s.%s" % [bone, side[2]])
		for bone: String in ["Collar", "Upper Arm", "Lower Arm", "Wrist", "Upper Leg", "Lower Leg", "Ankle", "Toes", "Index1", "Thumb1"]:
			other.append("%s %s" % [side[1], bone])
	for names: PackedStringArray in [unreal, mixamo, rigify, other]:
		var found: Dictionary[StringName, StringName] = FighterImport.guess(names)
		for bone: StringName in FighterImport.NEEDED + ([&"Chest", &"LeftToes", &"RightShoulder", &"LeftIndexProximal", &"RightThumbMetacarpal"] as Array[StringName]):
			check(found.has(bone), "%s not found in %s..." % [bone, names[1]])
	equal(FighterImport.guess(mixamo)[&"LeftLowerLeg"], &"mixamorig:LeftLeg", "Mixamo's leg is the lower one")
	equal(FighterImport.guess(unreal)[&"RightUpperArm"], &"upperarm_r", "not the twist bone")
	equal(FighterImport.guess(["blob"], {"Hips": "blob"})[&"Hips"], &"blob", "own table")


func test_cloth_swings_and_stays_calm() -> void:
	_fight(Fighters.GANDHI)
	var model: FighterModel = _model(Fighters.GANDHI)
	var skeleton: Skeleton3D = model.skeleton
	var above: int = skeleton.find_bone("Hips")
	for k: int in 4:
		var bone: int = skeleton.add_bone("cloth_back_%d" % k)
		skeleton.set_bone_parent(bone, above)
		skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, Vector3(0, -0.12, -0.16 if k == 0 else 0.0)))
		skeleton.reset_bone_pose(bone)
		above = bone
	model._add_springs()
	check(model._springs != null, "springs were made")
	# What is seen exists only inside the update of the skeleton, therefore a bone attachment.
	var tip: BoneAttachment3D = BoneAttachment3D.new()
	skeleton.add_child(tip)
	tip.bone_name = "cloth_back_3"
	var moved: float = 0.0
	var last: Vector3
	var calm: float = 0.0
	for i: int in 240:
		var fighter: FighterState = sim.fighters[0]
		if i < 90:
			fighter.x = int(900 * sin(i * 0.2))
			fighter.face = 1 if i % 40 < 20 else -1
		model.show_state(sim, 0, 0.0, FRAME)
		await tree.process_frame
		var hips: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin)
		var at: Vector3 = tip.global_position
		check(at.is_finite() and at.distance_to(hips) < 0.7, "cloth flies away: %s" % at)
		if not failures.is_empty():
			return
		if i > 0 and i < 90:
			moved = maxf(moved, model.to_local(at).distance_to(last))
		if i > 200:
			calm = maxf(calm, model.to_local(at).distance_to(last))
		last = model.to_local(at)
	print("     cloth moved %.1f mm a frame, at rest %.2f mm" % [moved * 1000.0, calm * 1000.0])
	check(moved > 0.001, "cloth does not move")
	check(calm < 0.001, "cloth trembles")


## The lowest points of the skirt of a kurta, each with its bones: [[place, bone, weight, place, ...], ...].
func _hem_of(skeleton: Skeleton3D) -> Array[Array]:
	var found: Array[Array] = []
	var lowest: float = INF
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null or not mesh.mesh is ArrayMesh:
			continue
		for surface: int in mesh.mesh.get_surface_count():
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			if arrays[Mesh.ARRAY_BONES] == null:
				continue
			var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var each: int = arrays[Mesh.ARRAY_BONES].size() / places.size()
			for v: int in places.size():
				var point: Array = []
				var cloth: float = 0.0
				var at: Vector3 = Vector3.ZERO
				for k: int in range(v * each, (v + 1) * each):
					var weight: float = arrays[Mesh.ARRAY_WEIGHTS][k]
					if weight <= 0.0:
						continue
					var bind: int = arrays[Mesh.ARRAY_BONES][k]
					var name: StringName = mesh.skin.get_bind_name(bind)
					var bone: int = skeleton.find_bone(name) if not name.is_empty() else mesh.skin.get_bind_bone(bind)
					var local: Vector3 = mesh.skin.get_bind_pose(bind) * places[v]
					point.append_array([local, bone, weight])
					at += skeleton.get_bone_global_rest(bone) * local * weight
					if skeleton.get_bone_name(bone).contains("cloth"):
						cloth += weight
				# The legs carry most of it, the hanging bones the rest.
				if cloth > 0.1:
					found.append([at.y, point])
					lowest = minf(lowest, at.y)
	var hem: Array[Array] = []
	for point: Array in found:
		if point[0] < lowest + 0.04:
			hem.append(point[1])
	return hem


## Width and depth of the hem as drawn, seen from the hips, as parts of the hips' own width and depth.
func _hem_size(model: FighterModel, hem: Array[Array]) -> Vector2:
	var hips: FighterShape.Part = model._shape.trunk[0]
	var pose: Transform3D = model.skeleton.get_bone_global_pose(hips.bone)
	var into: Basis = (pose.basis.orthonormalized() * hips.rest.inverse()).inverse()
	var box: AABB
	for k: int in hem.size():
		var at: Vector3 = Vector3.ZERO
		for part: int in range(0, hem[k].size(), 3):
			at += model.skeleton.get_bone_global_pose(hem[k][part + 1]) * (hem[k][part] as Vector3) * (hem[k][part + 2] as float)
		at = into * (at - pose.origin)
		box = AABB(at, Vector3.ZERO) if k == 0 else box.expand(at)
	return Vector2(box.size.x / (2.0 * hips.wide), box.size.z / (hips.front + hips.back))


func test_the_kurta_hangs_down() -> void:
	# The legs of the fighting stance are apart and the hem goes with them: measured 2.05 x 1.25 with the kurta
	# of today. Cloth that hangs on its own bones by more than half stays at 1.7, but lets the legs through.
	const WIDEST: Vector2 = Vector2(2.2, 1.35)
	_fight(Fighters.MODI)
	var model: FighterModel = _model(Fighters.MODI)
	var hem: Array[Array] = _hem_of(model.skeleton)
	check(not hem.is_empty(), "the kurta of the model was not found")
	if hem.is_empty():
		return
	# The swing exists only inside the update of the skeleton; driven by hand it does not depend on the clock.
	model.skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var size: Array[Vector2] = [Vector2.ZERO]
	model.skeleton.skeleton_updated.connect(func() -> void: size[0] = _hem_size(model, hem))
	# Upright, legs together: straight down from the hips.
	model.skeleton.reset_bone_poses()
	for i: int in 60:
		model.skeleton.advance(FRAME)
		await tree.process_frame
	print("     upright: %.2f x %.2f of the hips" % [size[0].x, size[0].y])
	check(size[0].x > 0.5, "the hem was not measured")
	check(size[0].x < 1.25 and size[0].y < 1.25, "the kurta stands out on an upright body: %s" % size[0])
	for what: String in ["standing", "kick", "dash", "crouch"]:
		var wide: Vector2 = Vector2.ZERO
		# Half a second after a move it is calm again; the second of standing is given in full.
		for i: int in 60 if what == "standing" else 75:
			if what == "kick" and i == 0:
				_put(FighterState.Act.MOVE, 0, Move.Id.KICK)
			elif what == "crouch" and i == 0:
				_put(FighterState.Act.CROUCH, 0)
			elif what == "dash" and i == 0:
				_put(FighterState.Act.WALK, 0)
			elif what == "standing" and i == 0:
				_put(FighterState.Act.IDLE, 0)
			elif i == 25 and what == "kick" or i == 18 and what == "dash" or i == 45 and what == "crouch":
				_put(FighterState.Act.IDLE, 0)
			if what == "dash" and i < 18:
				sim.fighters[0].x += 90
			sim.fighters[0].tick += 1
			sim.tick += 1
			model.show_state(sim, 0, i * FRAME, FRAME)
			model.skeleton.advance(FRAME)
			await tree.process_frame
			wide = wide.max(size[0])
		print("     %s: widest %.2f x %.2f of the hips, at the end %.2f x %.2f" % [what, wide.x, wide.y, size[0].x, size[0].y])
		check(size[0].x < WIDEST.x and size[0].y < WIDEST.y, "the kurta stands out after %s: %s" % [what, size[0]])
