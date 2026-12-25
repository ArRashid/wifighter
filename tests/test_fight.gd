extends FightCase
## The rules: hits, blocks, grabs, specials, power and rounds.

const BACK_2: int = FightInput.RIGHT


func test_punch_hits_and_hurts() -> void:
	start()
	tap(FightInput.PUNCH)
	step(0, 0, 20)
	equal(count(FightSim.Event.HIT, 0), 1, "hits")
	equal(sim.fighters[1].health, 965, "health")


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
		sim.fighters[0].power = 300
		_press_on_touch([FightInput.PUNCH, FightInput.PUNCH, FightInput.KICK, FightInput.SPECIAL])
		equal(sim.fighters[1].combo, 4, "%s: punch, punch, kick, special is one combo" % id)
		tap(FightInput.SUPER)
		var best: int = 0
		for i: int in 200:
			step()
			best = maxi(best, sim.fighters[1].combo)
		check(best >= 5, "%s: Super joins the combo, got %d hits" % [id, best])
		check(sim.fighters[1].health > 350, "%s: the best combo leaves %d health" % [id, sim.fighters[1].health])
		check(sim.fighters[1].health < 700, "%s: the best combo leaves %d health" % [id, sim.fighters[1].health])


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
		step(0, 0, 14)
		step(0, FightInput.UP if jump else 0, 6)
		step(0, 0, 60)
		equal(count(FightSim.Event.HIT, 0), 0 if jump else 1, "hits, jump %s" % jump)


func test_charkha_returns_shots_and_catches_blows() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 1600)
	tap(FightInput.SPECIAL)
	step(0, 0, 8)
	tap(0, FightInput.SPECIAL | FightInput.DOWN)
	step(0, FightInput.DOWN, 60)
	equal(count(FightSim.Event.REFLECT, 1), 1, "sent back")
	equal(count(FightSim.Event.HIT, 1), 1, "hits the one who threw it")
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


func test_held_special_spends_power() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 2500)
	sim.fighters[0].power = 100
	step(FightInput.SPECIAL, 0, 12)
	equal(sim.fighters[0].power, 0, "power")
	equal(sim.fighters[0].with_power, 1, "powered")
	start(Fighters.MODI, Fighters.GANDHI, 2500)
	sim.fighters[0].power = 99
	step(FightInput.SPECIAL, 0, 12)
	equal(sim.fighters[0].with_power, 0, "not enough power")


func test_super_needs_full_bar_and_can_be_blocked() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 2500)
	sim.fighters[0].power = 299
	tap(FightInput.SUPER)
	equal(count(FightSim.Event.SUPER), 0, "not yet")
	for id: StringName in Fighters.ALL:
		start(id, Fighters.GANDHI, 1500)
		sim.fighters[0].power = 300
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
