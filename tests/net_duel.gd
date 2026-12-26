class_name NetDuel
extends RefCounted
## Plays one match on two pretended devices over a NetLine and compares everything
## with a plain fight that gets the same inputs.

var problems: PackedStringArray = []
var seconds: float = 0.0
var ticks: int = 0
var played_again: int = 0
var longest_again: int = 0
var waited: int = 0
var checks: int = 0
var farthest: int = 0
var small_events: int = 0
## Small events shown although they never happened, and never shown although they did.
var false_alarms: int = 0
var missing: int = 0
var ahead: float = 0.0

var _sides: Array[NetMatch] = []
var _news: Array[Array] = [[], []]
var _inputs: Array[Dictionary] = [{}, {}]
var _ids: Array[StringName]


## `computers` play on Hard; otherwise both mash buttons.
func play(ids: Array[StringName], line: Array[float], seed_: int, computers: bool, delay: int = 2,
		late_start: float = 0.0) -> void:
	_ids = ids
	var ways: Array[NetLine] = []
	var players: Array[Computer] = []
	for i: int in 2:
		_sides.append(NetMatch.new(ids[0], ids[1], i, 3, delay))
		ways.append(NetLine.new(line[0], line[1], line[2], seed_ * 2 + i))
		players.append(Computer.new(Computer.Level.HARD, i, seed_ * 7 + i + 1))
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = seed_
	var clocks: Array[float] = [0.0, late_start]
	# One device runs a little slower than the other, and both stumble sometimes.
	var frames: Array[float] = [1000.0 / 60.0, 1000.0 / 59.4]
	var bits: Array[int] = [0, 0]
	var spread: float = 0.0
	var samples: int = 0
	while not (_sides[0].over and _sides[1].over):
		var i: int = 0 if clocks[0] <= clocks[1] else 1
		var now: float = clocks[i]
		var side: NetMatch = _sides[i]
		clocks[i] += frames[i]
		if dice.randf() < 0.002:
			clocks[i] += dice.randf_range(30.0, 250.0)
		for data: PackedByteArray in ways[1 - i].arrived(now):
			side.take(data)
		if computers:
			bits[i] = players[i].input(side.sim)
		elif dice.randf() < 0.25:
			bits[i] = dice.randi() & FightInput.ALL
		else:
			bits[i] &= ~FightInput.BUTTONS
		var before: int = side.sim.tick
		_news[i].append_array(side.advance(bits[i]).map(func(e: Array) -> Array: return [side.sim.tick, e]))
		if side.sim.tick > before:
			_inputs[i][side.sim.tick + delay] = side.own_input(side.sim.tick + delay)
			farthest = maxi(farthest, side.sim.tick - side.friend_last)
		ways[i].send(now, side.packet())
		if side.broken:
			problems.append("sums differ near tick %d" % side.sim.tick)
			return
		if now > 5000.0 and not _sides[0].over and not _sides[1].over:
			spread += absf(_sides[0].sim.tick - _sides[1].sim.tick)
			samples += 1
		if now > 600000.0:
			problems.append("no end after ten minutes, ticks %d and %d" % [_sides[0].sim.tick, _sides[1].sim.tick])
			return
	seconds = maxf(clocks[0], clocks[1]) / 1000.0
	ahead = spread / maxi(1, samples)
	_compare()


func _compare() -> void:
	var truth: FightSim = FightSim.new(_ids[0], _ids[1])
	var big: Array[Array] = []
	var small: Array[Array] = []
	while truth.phase != FightSim.Phase.MATCH_END and truth.tick < 100000:
		var tick: int = truth.tick + 1
		truth.step(_inputs[0].get(tick, 0), _inputs[1].get(tick, 0))
		for event: Array in truth.events:
			(big if event[0] in NetMatch.BIG else small).append([tick, event.duplicate()])
	ticks = truth.tick
	small_events = small.size()
	for i: int in 2:
		var side: NetMatch = _sides[i]
		played_again += side.played_again
		longest_again = maxi(longest_again, side.longest_again)
		waited += side.waited
		checks += side.checked
		if side.sim.save() != truth.save():
			problems.append("device %d ends in another state" % i)
		var told_big: Array = _news[i].filter(func(n: Array) -> bool: return n[1][0] in NetMatch.BIG).map(func(n: Array) -> Array: return n[1])
		if told_big != big.map(func(n: Array) -> Array: return n[1]):
			problems.append("device %d: big events %s instead of %s" % [i, told_big, big])
		# A refused press is told only to the one who made it.
		var due: Array[Array] = small.filter(func(n: Array) -> bool: return n[1][0] != FightSim.Event.LOCKED or n[1][1] == i)
		check_locked(i)
		_match_small(due, _news[i].filter(func(n: Array) -> bool: return n[1][0] not in NetMatch.BIG))


func check_locked(i: int) -> void:
	if _news[i].any(func(n: Array) -> bool: return n[1][0] == FightSim.Event.LOCKED and n[1][1] != i):
		problems.append("device %d hears of a refused press of the friend" % i)


## Pairs every event that happened with one that was shown, by kind and fighter in order of time.
func _match_small(real: Array[Array], told: Array) -> void:
	var left: Array = told.duplicate()
	for item: Array in real:
		var at: int = -1
		for k: int in left.size():
			if left[k][1][0] == item[1][0] and left[k][1][1] == item[1][1] and absi(left[k][0] - item[0]) <= 24:
				at = k
				break
		if at < 0:
			missing += 1
		else:
			left.remove_at(at)
	false_alarms += left.size()
