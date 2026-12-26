extends FightCase
## The Block button, the perfect block, and what the warnings say.


func test_block_button_stops_high_and_low() -> void:
	for attack: int in [F.PUNCH, F.KICK, F.DOWN | F.KICK, F.SPECIAL]:
		start(Fighters.MODI, Fighters.GANDHI, 640)
		step(0, F.BLOCK, 20)
		tap(attack, F.BLOCK)
		step(0, F.BLOCK, 60)
		equal(count(FightSim.Event.HIT, 0), 0, "nothing hits with input %d" % attack)
		check(count(FightSim.Event.BLOCK, 0) > 0, "blocked with input %d" % attack)


func test_grab_beats_block() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 560)
	step(0, F.BLOCK, 20)
	tap(F.GRAB, F.BLOCK)
	step(0, F.BLOCK, 80)
	equal(count(FightSim.Event.THROW, 0), 1, "thrown")


func test_block_in_the_last_moment_is_perfect() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 560)
	tap(F.KICK)
	while sim.danger_for(1) == FightSim.Danger.NONE and sim.tick < 400:
		step()
	step(0, F.BLOCK, 20)
	var perfect: Array = log.filter(func(e: Array) -> bool: return e[0] == FightSim.Event.BLOCK and e[4] == 1)
	equal(perfect.size(), 1, "perfect block")
	equal(sim.fighters[1].health, sim.defs[1].health, "no damage")


func test_hammering_block_is_not_perfect() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 560)
	for i: int in 10:
		step(0, F.BLOCK, 2)
		step(0, 0, 2)
	step(F.PUNCH, F.BLOCK)
	step(0, F.BLOCK, 30)
	equal(log.filter(func(e: Array) -> bool: return e[0] == FightSim.Event.BLOCK and e[4] == 1).size(), 0, "no perfect block")


func test_warnings_name_the_right_answer() -> void:
	for pair: Array in [[F.KICK, FightSim.Danger.BLOCK], [F.GRAB, FightSim.Danger.GRAB]]:
		start(Fighters.MODI, Fighters.GANDHI, 560)
		equal(sim.danger_for(1), FightSim.Danger.NONE, "calm")
		tap(pair[0])
		var seen: Array[FightSim.Danger] = []
		for i: int in 20:
			step()
			if sim.danger_for(1) != FightSim.Danger.NONE and sim.danger_for(1) not in seen:
				seen.append(sim.danger_for(1))
		check(not seen.is_empty() and seen[0] == pair[1], "input %d warns %s" % [pair[0], seen])


## Whoever does what the lesson asks gets through it.
func test_lesson_can_be_finished() -> void:
	PlaySettings.remember = false
	start(Fighters.MODI, Fighters.GANDHI, 1200, true)
	var lesson: Lesson = Lesson.new()
	var ended: Array[bool] = [false]
	lesson.sim = sim
	lesson.dummy = Dummy.new()
	lesson.done.connect(func() -> void: ended[0] = true)
	tree.root.add_child(lesson)
	var steps: Array[int] = []
	for t: int in 6000:
		if ended[0]:
			break
		if lesson._at not in steps:
			steps.append(lesson._at)
		var input: int = _pupil(lesson, t)
		step(input, lesson.dummy.input(sim))
		lesson.watch(input)
		lesson._process(1.0 / 60.0)
	check(ended[0], "stuck at step %d with %d" % [lesson._at, lesson._count])
	equal(steps.size(), Lesson.STEPS.size(), "every step was seen")
	lesson.free()


func _pupil(lesson: Lesson, t: int) -> int:
	var near: bool = absi(sim.fighters[0].x - sim.fighters[1].x) < 620
	var on: int = F.RIGHT if sim.fighters[1].x > sim.fighters[0].x else F.LEFT
	match lesson._at:
		0:
			return F.LEFT if t % 40 < 20 else F.RIGHT
		2:
			return F.BLOCK
		4:
			return F.GRAB if sim.fighters[0].act == FighterState.Act.HELD and t % 4 < 2 else 0
		5:
			return F.SPECIAL if t % 90 < 2 else 0
		6:
			return F.DOWN | F.SPECIAL if t % 90 < 2 else 0
		7:
			return F.SUPER if t % 60 < 2 else 0
	if not near:
		return on
	return (F.GRAB if lesson._at == 3 else F.PUNCH) if t % 20 < 2 else 0
