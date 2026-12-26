extends FightCase
## Two devices must always see the same fight; random button mashing must never break it.

const FIGHTS: int = 8
const LENGTH: int = 13000


func _mash(random: RandomNumberGenerator, last: int) -> int:
	if random.randf() < 0.75:
		return last & ~FightInput.BUTTONS
	return random.randi() & 511


func test_replay_save_and_limits() -> void:
	var worst: int = 0
	var longest: int = 0
	var ended: int = 0
	for fight: int in FIGHTS:
		var random: RandomNumberGenerator = RandomNumberGenerator.new()
		random.seed = fight
		var a: FightSim = FightSim.new(Fighters.ALL[fight % 2], Fighters.ALL[fight / 2 % 2])
		var b: FightSim = FightSim.new(Fighters.ALL[fight % 2], Fighters.ALL[fight / 2 % 2])
		var first: int = 0
		var second: int = 0
		for i: int in LENGTH:
			first = _mash(random, first)
			second = _mash(random, second)
			var saved: PackedInt64Array = a.save()
			if i % 97 == 0:
				# Play some wrong ticks, go back, and go on: this is what the network will do.
				a.step(second, first)
				a.step(511, 0)
				a.restore(saved)
			a.step(first, second)
			b.step(first, second)
			for fighter: FighterState in a.fighters:
				worst = maxi(worst, fighter.combo_damage)
				longest = maxi(longest, fighter.combo)
				if fighter.y < 0 or absi(fighter.x) > FightSim.STAGE_HALF or fighter.health < 0 \
						or [fighter.bar_0, fighter.bar_1, fighter.bar_2].any(func(bar: int) -> bool: return bar < 0 or bar > FightSim.BAR_FULL):
					failures.append("fight %d tick %d: impossible values" % [fight, i])
					return
			if i % 50 == 0 and a.save() != b.save():
				failures.append("fight %d differs at tick %d" % [fight, i])
				return
			if a.phase == FightSim.Phase.MATCH_END:
				ended += 1
				break
	check(ended > FIGHTS / 2, "only %d fights ended" % ended)
	print("     longest combo %d, most damage %d, %d fights ended" % [longest, worst, ended])
	check(worst < 700, "one combo did %d damage" % worst)
	check(longest <= 14, "one combo had %d hits" % longest)


func test_sides_are_equal() -> void:
	# The same fighter on both sides pressing the same buttons has to end in a mirror.
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7
	for id: StringName in Fighters.ALL:
		var fight: FightSim = FightSim.new(id, id)
		var input: int = 0
		for i: int in 3000:
			input = _mash(random, input)
			fight.step(input, _mirror(input))
			var a: FighterState = fight.fighters[0]
			var b: FighterState = fight.fighters[1]
			if a.health != b.health or a.x != -b.x or a.act != b.act:
				failures.append("%s tick %d: %s and %s" % [id, i, a.save(), b.save()])
				return


func _mirror(input: int) -> int:
	var sides: int = input & (FightInput.LEFT | FightInput.RIGHT)
	var rest: int = input & ~sides
	if sides == FightInput.LEFT:
		return rest | FightInput.RIGHT
	if sides == FightInput.RIGHT:
		return rest | FightInput.LEFT
	return input
