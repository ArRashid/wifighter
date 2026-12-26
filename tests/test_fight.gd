extends FightCase
## The rules: hits, blocks, grabs, specials, power and rounds.

const BACK_2: int = FightInput.RIGHT


func test_punch_hits_and_hurts() -> void:
	start()
	tap(FightInput.PUNCH)
	step(0, 0, 20)
	equal(count(FightSim.Event.HIT, 0), 1, "hits")
	equal(sim.fighters[1].health, 966, "health")


func test_block_high_and_low() -> void:
	start()
	tap(FightInput.PUNCH, BACK_2)
	step(0, BACK_2, 20)
	equal(count(FightSim.Event.BLOCK), 1, "a standing block stops a punch")
	start()
	tap(FightInput.KICK | FightInput.DOWN, BACK_2)
	step(FightInput.DOWN, BACK_2, 20)
	equal(count(FightSim.Event.HIT), 1, "a standing block does not stop a low kick")
	start()
	tap(FightInput.KICK | FightInput.DOWN, BACK_2 | FightInput.DOWN)
	step(FightInput.DOWN, BACK_2 | FightInput.DOWN, 20)
	equal(count(FightSim.Event.BLOCK), 1, "a crouching block stops a low kick")


func test_jump_attack_beats_low_block() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 2400)
	step(FightInput.UP | FightInput.RIGHT, 0, 28)
	tap(FightInput.KICK, BACK_2 | FightInput.DOWN)
	step(0, BACK_2 | FightInput.DOWN, 25)
	equal(count(FightSim.Event.HIT, 0), 1, "hits")


func test_grab_beats_block_and_can_be_escaped() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 700)
	step(FightInput.GRAB, BACK_2, 60)
	equal(count(FightSim.Event.THROW, 0), 1, "throw")
	start(Fighters.MODI, Fighters.GANDHI, 700)
	step(FightInput.GRAB, 0, 8)
	tap(0, FightInput.GRAB)
	step(0, 0, 40)
	equal(count(FightSim.Event.ESCAPE), 1, "escape")
	equal(sim.fighters[1].health, 1000, "no damage after an escape")


func test_strike_beats_grab() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 700)
	step(FightInput.GRAB, FightInput.PUNCH, 12)
	equal(count(FightSim.Event.THROW), 0, "no throw")
	equal(count(FightSim.Event.HIT, 1), 1, "punch hits")


func _press_on_touch(buttons: Array[int]) -> void:
	for button: int in buttons:
		var before: int = sim.fighters[0].move
		tap(button)
		for i: int in 40:
			if sim.fighters[0].move != before and sim.fighters[0].contact != 0 and sim.fighters[0].act == FighterState.Act.MOVE:
				break
			step()


func test_full_combo_into_super() -> void:
	for id: StringName in Fighters.ALL:
		start(id, Fighters.GANDHI, 750)
		sim.fill_bars(0)
		_press_on_touch([FightInput.PUNCH, FightInput.PUNCH, FightInput.KICK, FightInput.SPECIAL])
		equal(sim.fighters[1].combo, 4, "%s: punch, punch, kick, special is one combo" % id)
		tap(FightInput.SUPER)
		var best: int = 0
		for i: int in 200:
			step()
			best = maxi(best, sim.fighters[1].combo)
		check(best >= 5, "%s: Super joins the combo, got %d hits" % [id, best])
		check(sim.fighters[1].health > 350, "%s: the best combo leaves %d health" % [id, sim.fighters[1].health])
		check(sim.fighters[1].health < 780, "%s: the best combo leaves %d health" % [id, sim.fighters[1].health])


func test_long_ground_combo() -> void:
	for id: StringName in Fighters.ALL:
		start(id, Fighters.GANDHI, 750)
		_press_on_touch([FightInput.PUNCH, FightInput.PUNCH, FightInput.KICK, FightInput.KICK])
		equal(sim.fighters[1].combo, 4, "%s: punch, punch, kick, kick" % id)
		equal(sim.fighters[0].move, Move.Id.KICK_2, "%s: spinning kick" % id)


func test_uppercut_and_air_combo() -> void:
	for id: StringName in Fighters.ALL:
		start(id, Fighters.GANDHI, 750)
		_press_on_touch([FightInput.PUNCH, FightInput.PUNCH, FightInput.PUNCH])
		equal(sim.fighters[0].move, Move.Id.PUNCH_3, "%s: uppercut" % id)
		while sim.fighters[0].act != FighterState.Act.AIR and sim.tick < 400:
			step(FightInput.UP | FightInput.RIGHT)
		step(0, 0, 3)
		_press_on_touch([FightInput.PUNCH, FightInput.KICK])
		equal(sim.fighters[1].combo, 5, "%s: two more hits in the air" % id)


func test_dash_and_its_attacks() -> void:
	for button: int in [0, FightInput.PUNCH, FightInput.KICK]:
		start(Fighters.MODI, Fighters.GANDHI, 2000)
		tap(FightInput.RIGHT)
		step(0, 0, 3)
		step(FightInput.RIGHT, 0, 6)
		equal(count(FightSim.Event.DASH, 0), 1, "dash")
		tap(button)
		step(0, 0, 25)
		equal(count(FightSim.Event.HIT, 0), 1 if button else 0, "hits after button %d" % button)
	start(Fighters.MODI, Fighters.GANDHI, 2000)
	step(FightInput.RIGHT, 0, 30)
	equal(count(FightSim.Event.DASH), 0, "walking is no dash")
	var before: int = sim.fighters[0].x
	tap(FightInput.LEFT)
	step(0, 0, 3)
	step(FightInput.LEFT, 0, 14)
	check(sim.fighters[0].x < before - 700, "dash back")


func test_raised_hand_stops_a_blow_and_pushes() -> void:
	start(Fighters.MODI, Fighters.MAMATA, 750)
	tap(0, FightInput.SPECIAL | FightInput.DOWN)
	step(0, 0, 2)
	tap(FightInput.PUNCH)
	step(0, 0, 20)
	equal(count(FightSim.Event.COUNTER, 1), 1, "caught")
	start(Fighters.MODI, Fighters.MAMATA, 750)
	tap(0, FightInput.SPECIAL | FightInput.DOWN)
	step(0, 0, 30)
	equal(count(FightSim.Event.HIT, 1), 1, "pushes")


func test_second_powers_of_modi() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 1800)
	sim.fighters[0].set_bar(2, 0)
	tap(FightInput.SPECIAL | FightInput.LEFT)
	equal(sim.fighters[0].move, Move.Id.SPECIAL_BACK, "Godi Media")
	step(0, 0, 90)
	equal(count(FightSim.Event.HIT, 0), 3, "three hits")
	start(Fighters.MODI, Fighters.GANDHI, 1800)
	tap(FightInput.SPECIAL | FightInput.LEFT)
	equal(sim.fighters[0].move, Move.Id.SPECIAL_CROWD, "Andhbhakt")
	step(0, 0, 150)
	equal(count(FightSim.Event.HIT, 0), 3, "hits of the crowd")


func test_missed_move_cannot_be_cancelled() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 3000)
	tap(FightInput.PUNCH)
	step(0, 0, 4)
	tap(FightInput.KICK)
	equal(sim.fighters[0].move, Move.Id.PUNCH, "still punching")


func test_jump_over_wave() -> void:
	for jump: bool in [false, true]:
		start(Fighters.MODI, Fighters.GANDHI, 2600)
		tap(FightInput.SPECIAL)
		step(0, 0, 3)
		step(0, FightInput.UP if jump else 0, 6)
		step(0, 0, 60)
		equal(count(FightSim.Event.HIT, 0), 0 if jump else 2, "hits, jump %s" % jump)


func test_charkha_returns_shots_and_catches_blows() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 1600)
	tap(FightInput.SPECIAL)
	step(0, 0, 8)
	tap(0, FightInput.SPECIAL | FightInput.DOWN)
	step(0, FightInput.DOWN, 60)
	equal(count(FightSim.Event.REFLECT, 1), 1, "sent back")
	equal(count(FightSim.Event.HIT, 1), 2, "hits the one who threw it")
	start()
	tap(0, FightInput.SPECIAL | FightInput.DOWN)
	step(0, 0, 5)
	tap(FightInput.KICK)
	step(0, 0, 20)
	equal(count(FightSim.Event.COUNTER, 1), 1, "caught")
	equal(sim.fighters[1].health, 1000, "Gandhi Ji is not hurt")
	start(Fighters.MODI, Fighters.GANDHI, 700)
	tap(0, FightInput.SPECIAL | FightInput.DOWN)
	step(0, 0, 5)
	tap(FightInput.GRAB)
	step(0, 0, 50)
	equal(count(FightSim.Event.THROW, 0), 1, "a grab beats the Charkha")


func test_chest_takes_one_blow() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 700)
	tap(FightInput.SPECIAL | FightInput.DOWN)
	tap(0, FightInput.PUNCH)
	step(0, 0, 30)
	equal(count(FightSim.Event.ARMOR, 0), 1, "armor")
	equal(count(FightSim.Event.HIT, 0), 1, "chest still hits")


## [fighter, buttons, bar] of the first, second and third bar.
const BARRED: Array[Array] = [
	[Fighters.MODI, FightInput.SPECIAL, 0], [Fighters.MODI, FightInput.SPECIAL | FightInput.DOWN, 1], [Fighters.MODI, FightInput.SPECIAL | FightInput.LEFT, 2],
	[Fighters.GANDHI, FightInput.SPECIAL | FightInput.DOWN, 0], [Fighters.GANDHI, FightInput.SPECIAL | FightInput.RIGHT, 1], [Fighters.GANDHI, FightInput.SPECIAL, 2],
	[Fighters.RAHUL, FightInput.SPECIAL | FightInput.RIGHT, 0], [Fighters.RAHUL, FightInput.SPECIAL, 1], [Fighters.RAHUL, FightInput.SPECIAL | FightInput.DOWN, 2],
	[Fighters.KEJRIWAL, FightInput.SPECIAL | FightInput.DOWN, 0], [Fighters.KEJRIWAL, FightInput.SPECIAL, 1], [Fighters.KEJRIWAL, FightInput.SPECIAL | FightInput.RIGHT, 2],
	[Fighters.MAMATA, FightInput.SPECIAL | FightInput.DOWN, 0], [Fighters.MAMATA, FightInput.SPECIAL, 1], [Fighters.MAMATA, FightInput.SPECIAL | FightInput.RIGHT, 2],
]


func _bars(values: Array[int], used: Array[bool] = [false, false, false]) -> void:
	for k: int in 3:
		sim.fighters[0].set_bar(k, values[k])
		sim.fighters[0].set_used(k, used[k])


func test_a_full_bar_opens_its_move_once() -> void:
	for row: Array in BARRED:
		start(row[0], Fighters.GANDHI, 3000)
		var bar: int = row[2]
		var opens: Move.Id = sim.defs[0].bars[bar].opens
		var values: Array[int] = [0, 0, 0]
		_bars(values)
		sim.fighters[0].set_bar(bar, FightSim.BAR_FULL - 30)
		tap(row[1])
		step(row[1], 0, 6)
		check(sim.fighters[0].move != opens, "%s: %s is locked" % [row[0], Move.Id.find_key(opens)])
		start(row[0], Fighters.GANDHI, 3000)
		_bars(values)
		sim.fighters[0].set_bar(bar, FightSim.BAR_FULL)
		tap(row[1])
		equal(sim.fighters[0].move, opens, "%s: opens" % row[0])
		equal(sim.fighters[0].with_power, 1, "strong without holding")
		step(0, 0, FightSim.SPEND_TICK)
		check(sim.fighters[0].bar(bar) < 5, "%s: spent" % row[0])
		check(sim.fighters[0].is_used(bar), "%s: grey" % row[0])
		equal(count(FightSim.Event.POWER, 0), 1, "told once")


func test_a_locked_press_is_told_and_forgotten() -> void:
	start(Fighters.GANDHI, Fighters.MODI, 3000)
	_bars([0, 0, 0])
	tap(FightInput.SPECIAL)
	step(0, 0, 10)
	equal(count(FightSim.Event.LOCKED, 0), 1, "told once")
	equal(sim.fighters[0].act, FighterState.Act.IDLE, "stands")


func test_a_grey_bar_fills_again() -> void:
	start(Fighters.KEJRIWAL, Fighters.GANDHI, 3000)
	_bars([0, 90, 0], [false, true, false])
	step(0, 0, 100)
	equal(sim.fighters[0].bar(1), FightSim.BAR_FULL, "his cough comes with time")
	check(sim.fighters[0].is_used(1), "still counts for the Super")
	tap(FightInput.SPECIAL)
	equal(sim.fighters[0].move, Move.Id.SPECIAL, "ready again")


func test_a_changed_direction_costs_only_one_bar() -> void:
	start(Fighters.GANDHI, Fighters.MODI, 3000)
	step(FightInput.SPECIAL)
	step(FightInput.SPECIAL | FightInput.DOWN, 0, 10)
	equal(sim.fighters[0].move, Move.Id.SPECIAL_DOWN, "the late direction counts")
	equal([sim.fighters[0].is_used(0), sim.fighters[0].is_used(2)], [true, false], "one bar")


func test_back_is_the_reporters_until_hate_is_full() -> void:
	for hate: int in [99, 100]:
		start(Fighters.MODI, Fighters.GANDHI, 3000)
		_bars([0, 0, hate])
		tap(FightInput.SPECIAL | FightInput.LEFT)
		equal(sim.fighters[0].move, Move.Id.SPECIAL_CROWD if hate == 100 else Move.Id.SPECIAL_BACK, "hate %d" % hate)
	start(Fighters.MODI, Fighters.GANDHI, 700)
	_bars([0, 0, 0])
	tap(FightInput.SPECIAL | FightInput.RIGHT)
	equal(sim.fighters[0].move, Move.Id.SPECIAL_FORWARD, "a hug is always free")


func test_super_opens_with_full_or_grey_bars_and_clears_them() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 2500)
	_bars([100, 10, 99], [false, true, false])
	check(not sim.super_ready(0), "one is missing")
	_bars([100, 10, 100], [false, true, false])
	check(sim.super_ready(0), "full and grey count")
	tap(FightInput.SUPER)
	equal(sim.fighters[0].move, Move.Id.SUPER, "Super")
	for k: int in 3:
		equal([sim.fighters[0].bar(k), sim.fighters[0].is_used(k)], [0, false], "bar %d" % k)


func test_bars_begin_half_full_and_stay_for_the_next_round() -> void:
	sim = FightSim.new(Fighters.MODI, Fighters.GANDHI)
	for k: int in 3:
		equal(sim.fighters[1].bar(k), FightSim.BAR_START, "half")
	sim.phase = FightSim.Phase.FIGHT
	_bars([30, 60, 100], [true, false, false])
	sim._start_round()
	equal([sim.fighters[0].bar(0), sim.fighters[0].bar(1), sim.fighters[0].bar(2)], [30, 60, 100], "values")
	equal([sim.fighters[0].is_used(0), sim.fighters[0].is_used(1)], [true, false], "grey")


## What fills the bar of whoever has it as his k-th: [fighter, k, own buttons, buttons of the other]
func test_every_nature_fills_its_bar() -> void:
	var F: GDScript = FightInput
	for row: Array in [[Fighters.MODI, 0, F.PUNCH, 0], [Fighters.MODI, 1, 0, F.PUNCH], [Fighters.MODI, 2, F.KICK, F.BLOCK],
			[Fighters.GANDHI, 0, F.BLOCK, F.KICK], [Fighters.GANDHI, 1, F.PUNCH, 0], [Fighters.GANDHI, 2, F.PUNCH, 0],
			[Fighters.RAHUL, 0, F.DASH, 0], [Fighters.RAHUL, 1, F.PUNCH, 0], [Fighters.RAHUL, 2, 0, F.PUNCH],
			[Fighters.KEJRIWAL, 0, 0, F.PUNCH], [Fighters.KEJRIWAL, 1, 0, 0], [Fighters.KEJRIWAL, 2, F.KICK, 0],
			[Fighters.MAMATA, 0, 0, F.PUNCH], [Fighters.MAMATA, 1, F.KICK, 0], [Fighters.MAMATA, 2, F.DASH, 0]]:
		start(row[0], Fighters.MODI, 700)
		_bars([0, 0, 0])
		step(row[2], row[3], 4)
		step(row[2] & FightInput.BLOCK, row[3] & FightInput.BLOCK, 24)
		check(sim.fighters[0].bar(row[1]) > 0, "%s: %s" % [row[0], sim.defs[0].bars[row[1]].title])


func test_an_answer_after_a_block_is_worth_more() -> void:
	start(Fighters.GANDHI, Fighters.MODI, 700)
	_bars([0, 0, 0])
	sim.fighters[0].guard_end = 10
	tap(FightInput.PUNCH)
	step(0, 0, 20)
	check(sim.fighters[0].bar(1) >= 40, "Satya: %d" % sim.fighters[0].bar(1))


func test_the_first_bar_is_the_fastest() -> void:
	for id: StringName in Fighters.ALL:
		var bars: Array[PowerBar] = Fighters.get_def(id).bars
		equal(bars.size(), 3, id)
		check(bars[0].rate > bars[1].rate and bars[0].rate > bars[2].rate, id)
		for bar: PowerBar in bars:
			check(Fighters.get_def(id).moves.has(bar.opens), "%s: %s" % [id, bar.title])


func test_super_needs_full_bar_and_can_be_blocked() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 2500)
	_bars([100, 100, 98])
	tap(FightInput.SUPER)
	equal(count(FightSim.Event.SUPER), 0, "not yet")
	for id: StringName in Fighters.ALL:
		start(id, Fighters.GANDHI, 1500)
		sim.fill_bars(0)
		tap(FightInput.SUPER)
		# Which side it lands on is open, so hold away from the attacker at each moment.
		for i: int in 200:
			step(0, FightInput.RIGHT if sim.fighters[1].x >= sim.fighters[0].x else FightInput.LEFT)
		check(count(FightSim.Event.BLOCK, 0) >= 1, "%s: blocked" % id)
		equal(count(FightSim.Event.HIT, 0), 0, "%s: no hit" % id)


func test_both_beaten_at_once_is_a_draw() -> void:
	start(Fighters.MODI, Fighters.MODI, 750)
	for fighter: FighterState in sim.fighters:
		fighter.health = 5
	step(FightInput.PUNCH, FightInput.PUNCH, 12)
	equal([sim.fighters[0].wins, sim.fighters[1].wins], [1, 1], "wins")


func test_match_ends_with_finisher() -> void:
	start()
	sim.fighters[1].health = 10
	tap(FightInput.PUNCH)
	until_event(FightSim.Event.ROUND)
	equal(sim.round_number, 2, "round")
	until_event(FightSim.Event.FIGHT)
	place(-400, 400)
	sim.fighters[1].health = 10
	tap(FightInput.PUNCH)
	until_event(FightSim.Event.FINISH_HIM, 0, 0, 20)
	step(0, 0, 90)
	equal(sim.fighters[1].act, FighterState.Act.DIZZY, "sways")
	tap(FightInput.SUPER)
	equal(count(FightSim.Event.FINISHER, 0), 1, "finisher")
	until_event(FightSim.Event.MATCH_WON, 0, 0, 600)
	equal(sim.winner, 0, "winner")


func test_finish_with_plain_hit() -> void:
	start()
	sim.fighters[0].wins = 1
	sim.fighters[1].health = 10
	tap(FightInput.PUNCH)
	step(0, 0, 90)
	place(-400, 400)
	tap(FightInput.KICK)
	until_event(FightSim.Event.MATCH_WON)
	equal(sim.winner, 0, "winner")


func test_time_up() -> void:
	start()
	sim.fighters[0].health = 900
	sim.time_left = 2
	step(0, 0, 3)
	equal(sim.fighters[1].wins, 1, "more health wins")


func test_practice_never_ends() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 750, true)
	for i: int in 3000:
		step(FightInput.PUNCH if i % 20 == 0 else FightInput.RIGHT)
	equal(sim.phase, FightSim.Phase.FIGHT, "phase")
	check(sim.fighters[1].health > 0, "alive")
