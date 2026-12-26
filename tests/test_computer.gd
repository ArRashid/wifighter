extends FightCase
## The computer opponent: levels differ, it obeys the rules and reacts no faster than allowed.


## Wins of the first level in `rounds` matches, half of them with each fighter.
func _wins(first: Computer.Level, second: Computer.Level, rounds: int) -> int:
	var wins: int = 0
	for k: int in rounds:
		var swap: bool = k % 2 == 1
		sim = FightSim.new(Fighters.ALL[int(swap)], Fighters.ALL[int(not swap)])
		var players: Array[Computer] = [Computer.new(first, 0, k * 2 + 1), Computer.new(second, 1, k * 2 + 2)]
		while sim.phase != FightSim.Phase.MATCH_END and sim.tick < 40000:
			sim.step(players[0].input(sim), players[1].input(sim))
		check(sim.phase == FightSim.Phase.MATCH_END, "match %d ends" % k)
		wins += int(sim.winner == 0)
	return wins


func test_medium_beats_easy() -> void:
	var wins: int = _wins(Computer.Level.MEDIUM, Computer.Level.EASY, 20)
	check(wins >= 13, "medium won %d of 20" % wins)


func test_hard_beats_medium() -> void:
	# About 8 of 10: tough, but a good player finds a way.
	var wins: int = _wins(Computer.Level.HARD, Computer.Level.MEDIUM, 40)
	check(wins >= 24 and wins <= 38, "hard won %d of 40" % wins)


func test_every_level_beats_who_does_nothing() -> void:
	for level: Computer.Level in Computer.SKILLS:
		for id: StringName in Fighters.ALL:
			sim = FightSim.new(Fighters.MODI, id)
			var computer: Computer = Computer.new(level, 1, 5)
			while sim.phase != FightSim.Phase.MATCH_END and sim.tick < 40000:
				sim.step(0, computer.input(sim))
			equal(sim.winner, 1, "%s %s wins" % [Computer.NAMES[level], id])


## Two fights that differ only in a kick must look alike to the computer until its delay is over.
func test_reacts_no_faster_than_its_delay() -> void:
	for level: Computer.Level in Computer.SKILLS:
		var delay: int = Computer.SKILLS[level].delay
		for seed_: int in range(1, 30):
			var answers: Array[PackedInt32Array] = []
			for kick: int in [0, FightInput.KICK]:
				start(Fighters.MODI, Fighters.GANDHI, 2600)
				var computer: Computer = Computer.new(level, 1, seed_)
				for i: int in 40:
					step(0, computer.input(sim))
				# Out of reach: being hit is felt at once, which is fair.
				place(-1500, 1500)
				sim.shots.clear()
				var made: PackedInt32Array = []
				for i: int in delay:
					made.append(computer.input(sim))
					# The own fighter stands still, so only the sight of the other one can differ.
					step(kick if i == 0 else 0, 0)
				answers.append(made)
			equal(answers[1], answers[0], "%s, seed %d" % [Computer.NAMES[level], seed_])


func test_blocks_more_on_higher_levels() -> void:
	var blocked: Array[int] = []
	for level: Computer.Level in Computer.SKILLS:
		var blocks: int = 0
		for seed_: int in range(1, 60):
			# Modi Ji has no counter move, so he can only block or jump.
			start(Fighters.MODI, Fighters.MODI, 2800)
			var computer: Computer = Computer.new(level, 1, seed_)
			for i: int in 30:
				computer.input(sim)
				step()
			# Mic Drop: slow enough to be seen by everyone.
			for i: int in 70:
				step(FightInput.SPECIAL if i == 0 else 0, computer.input(sim))
			blocks += int(count(FightSim.Event.BLOCK) > 0)
		blocked.append(blocks)
	check(blocked[0] < blocked[1] and blocked[1] < blocked[2], "blocks %s" % [blocked])


## Being thrown must not stop it from fighting (it once stood still for 16 seconds).
func test_goes_on_after_being_thrown() -> void:
	for seed_: int in range(1, 12):
		start(Fighters.MODI, Fighters.GANDHI, 700)
		var computer: Computer = Computer.new(Computer.Level.EASY, 1, seed_)
		sim.fighters[1].begin(FighterState.Act.HELD)
		sim.fighters[0].begin(FighterState.Act.HOLDING)
		sim.fighters[0].hold_move = Move.Id.GRAB
		var presses: int = 0
		for i: int in 480:
			var bits: int = computer.input(sim)
			presses += int(bits != 0)
			step(0, bits)
		check(presses > 20, "seed %d: only %d ticks of input in 8 seconds" % [seed_, presses])


## Equal levels: no fighter may be the better choice. Measured over 72 matches each pairing is
## between 40 and 60 %; the wide limits here only allow for the luck of fewer matches.
func test_all_fighters_win_about_equally() -> void:
	const MATCHES: int = 24
	for i: int in Fighters.ALL.size():
		for j: int in range(i + 1, Fighters.ALL.size()):
			var won: int = 0
			for k: int in MATCHES:
				var swap: bool = k % 2 == 1
				var level: Computer.Level = (k / 2 % 3) as Computer.Level
				sim = FightSim.new(Fighters.ALL[j if swap else i], Fighters.ALL[i if swap else j])
				var players: Array[Computer] = [Computer.new(level, 0, k * 2 + 501), Computer.new(level, 1, k * 2 + 502)]
				while sim.phase != FightSim.Phase.MATCH_END and sim.tick < 40000:
					sim.step(players[0].input(sim), players[1].input(sim))
				won += int(sim.winner == int(swap))
			var pair: String = "%s wins %d of %d against %s" % [Fighters.ALL[i], won, MATCHES, Fighters.ALL[j]]
			print("     " + pair)
			check(won >= 6 and won <= 18, pair)


## Unblockable and long: whoever watches must have the time to jump away or hit first.
func test_running_grab_can_be_seen_coming() -> void:
	var grab: Move = Fighters.get_def(Fighters.MODI).moves[Move.Id.SPECIAL_FORWARD]
	check(grab.startup >= 20, "startup %d" % grab.startup)


## Close to each other nobody acts first after a blocked attack, so attacks cannot go on forever.
func test_blocked_attacks_give_the_turn_away() -> void:
	for id: StringName in Fighters.ALL:
		for button: int in [FightInput.PUNCH, FightInput.KICK, FightInput.DOWN | FightInput.PUNCH, FightInput.DOWN | FightInput.KICK]:
			start(id, Fighters.GANDHI, 700)
			var back: int = FightInput.RIGHT | (button & FightInput.DOWN)
			tap(button, back)
			var free: Array[int] = [0, 0]
			for i: int in 80:
				step(0, back)
				for k: int in 2:
					if free[k] == 0 and count(FightSim.Event.BLOCK) > 0 and sim.fighters[k].is_free():
						free[k] = sim.tick
			equal(count(FightSim.Event.BLOCK), 1, "%s %d blocked" % [id, button])
			check(free[1] <= free[0], "%s %d: attacker first by %d" % [id, button, free[1] - free[0]])
