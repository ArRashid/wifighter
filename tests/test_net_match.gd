extends TestCase
## Two devices over a bad line must play the same fight and show every event once.
## More fights: set the environment variable NET_FIGHTS, for example to 60.

const LINES: Array[Array] = [
	# delay ms, jitter ms, loss
	[2.0, 3.0, 0.0], [20.0, 15.0, 0.05], [50.0, 40.0, 0.1], [90.0, 60.0, 0.2], [150.0, 50.0, 0.2],
]


func _ids(fight: int) -> Array[StringName]:
	return [Fighters.ALL[fight % 2], Fighters.ALL[fight / 2 % 2]]


func _play(fight: int, computers: bool) -> void:
	var line: Array[float] = []
	line.assign(LINES[fight % LINES.size()])
	var duel: NetDuel = NetDuel.new()
	duel.play(_ids(fight), line, fight + 1, computers, 2 + fight % 2, 700.0 if fight % 3 == 0 else 0.0)
	print("     %s line %s: %d ticks in %.0f s, again %.2f per tick (most %d), waited %d, apart %.1f, %d sums, events %d, false %d, missing %d" % [
			"computer" if computers else "random  ", line, duel.ticks, duel.seconds,
			float(duel.played_again) / maxi(1, duel.ticks * 2), duel.longest_again, duel.waited, duel.ahead,
			duel.checks, duel.small_events, duel.false_alarms, duel.missing])
	for problem: String in duel.problems:
		failures.append("fight %d: %s" % [fight, problem])
	check(duel.longest_again <= NetMatch.MAX_AHEAD, "went back %d ticks" % duel.longest_again)
	check(duel.farthest <= NetMatch.MAX_AHEAD, "guessed %d ticks" % duel.farthest)
	check(duel.checks > duel.ticks / NetMatch.CHECK_EVERY, "only %d sums compared" % duel.checks)
	if fight % LINES.size() == 0:
		# Only a device that stumbles for a moment can guess wrongly here.
		check(duel.false_alarms + duel.missing <= 3 + duel.small_events / 40, "on a good line small events are right")
	check(duel.false_alarms + duel.missing <= maxi(3, duel.small_events / 5), "too many wrong events")


func test_random_fights() -> void:
	for fight: int in maxi(5, int(OS.get_environment("NET_FIGHTS"))):
		_play(fight, false)
		await tree.process_frame


func test_computer_fights() -> void:
	for fight: int in maxi(5, int(OS.get_environment("NET_FIGHTS"))):
		_play(fight, true)
		await tree.process_frame


func test_a_different_fight_is_noticed() -> void:
	var a: NetMatch = NetMatch.new(Fighters.MODI, Fighters.GANDHI, 0)
	var b: NetMatch = NetMatch.new(Fighters.MODI, Fighters.GANDHI, 1)
	for i: int in 400:
		a.take(b.packet())
		b.take(a.packet())
		a.advance(0)
		b.advance(0)
		if i == 200:
			check(not a.broken and not b.broken and a.checked > 3, "equal at first")
			b.sim.fighters[0].health -= 1
			b._saves[b.sim.tick % NetMatch.SAVES] = b.sim.save()
	check(a.broken and b.broken, "both notice it")


func test_waits_without_the_friend_and_keeps_short_presses() -> void:
	var a: NetMatch = NetMatch.new(Fighters.MODI, Fighters.GANDHI, 0)
	var b: NetMatch = NetMatch.new(Fighters.MODI, Fighters.GANDHI, 1)
	a.advance(0)
	equal(a.sim.tick, 0, "does not begin alone")
	a.take(b.packet())
	for i: int in 50:
		a.advance(0)
	equal(a.sim.tick, a.delay + NetMatch.MAX_AHEAD, "stops after eight guesses")
	check(a.waiting > 30, "says that it waits")
	a.advance(FightInput.PUNCH)
	a.advance(0)
	for i: int in 3:
		b.take(a.packet())
		b.advance(0)
	a.take(b.packet())
	var before: int = a.sim.tick
	for i: int in 3:
		a.advance(0) # The first may be left out, because this side is ahead.
	equal(a.own_input(before + 1 + a.delay), FightInput.PUNCH, "the press is still there")
	equal(a.waiting, 0, "goes on")


func test_refuses_rubbish() -> void:
	var a: NetMatch = NetMatch.new(Fighters.MODI, Fighters.GANDHI, 0, 5)
	var other: NetMatch = NetMatch.new(Fighters.MODI, Fighters.GANDHI, 1, 4)
	check(not a.take(other.packet()), "packet of the last match")
	var good: PackedByteArray = NetMatch.new(Fighters.MODI, Fighters.GANDHI, 1, 5).packet()
	check(not a.take(good.slice(0, 20)), "cut off")
	check(not a.take(good + PackedByteArray([1])), "too long")
	check(not a.take(PackedByteArray()), "empty")
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = 3
	for i: int in 3000:
		var noise: PackedByteArray = good.duplicate()
		noise.resize(NetMatch.HEAD + (dice.randi() % 10) * 2)
		for k: int in 8:
			noise[dice.randi_range(3, noise.size() - 1)] = dice.randi() & 255
		a.take(noise)
		a.advance(0)
	check(true, "still alive")


func test_save_and_restore_every_tick() -> void:
	for fight: int in 4:
		var ids: Array[StringName] = _ids(fight)
		var plain: FightSim = FightSim.new(ids[0], ids[1])
		var copied: FightSim = FightSim.new(ids[0], ids[1])
		var players: Array[Computer] = [Computer.new(Computer.Level.HARD, 0, fight + 1), Computer.new(Computer.Level.HARD, 1, fight + 9)]
		while plain.phase != FightSim.Phase.MATCH_END and plain.tick < 20000:
			var first: int = players[0].input(plain)
			var second: int = players[1].input(plain)
			# A brand-new fight gets the saved state, so nothing forgotten can survive.
			var fresh: FightSim = FightSim.new(ids[0], ids[1])
			fresh.restore(copied.save())
			plain.step(first, second)
			fresh.step(first, second)
			copied = fresh
			if plain.save() != copied.save() or plain.events != copied.events:
				failures.append("fight %d differs at tick %d" % [fight, plain.tick])
				return


func test_time_of_going_back() -> void:
	var sim: FightSim = FightSim.new(Fighters.MODI, Fighters.GANDHI)
	var players: Array[Computer] = [Computer.new(Computer.Level.HARD, 0, 1), Computer.new(Computer.Level.HARD, 1, 2)]
	var worst: int = 0
	var total: int = 0
	var rounds: int = 0
	while sim.phase != FightSim.Phase.MATCH_END and rounds < 1500:
		var bits: Array[int] = [players[0].input(sim), players[1].input(sim)]
		var saved: PackedInt64Array = sim.save()
		var from: int = Time.get_ticks_usec()
		sim.restore(saved)
		for i: int in 8:
			sim.step(bits[0], bits[1])
			saved = sim.save() if i == 0 else saved
			if i > 0:
				sim.save()
		var spent: int = Time.get_ticks_usec() - from
		worst = maxi(worst, spent)
		total += spent
		rounds += 1
		sim.restore(saved)
	print("     8 ticks again: %.2f ms on average, %.2f ms at worst" % [total / 1000.0 / rounds, worst / 1000.0])
	check(total / rounds < 4000, "going back takes too long")
