class_name Computer
extends RefCounted
## Computer opponent. Presses buttons like a player: no extra health, damage or speed, and
## it never reads the other player's buttons. It sees the other fighter `delay` ticks late.

enum Level { EASY, MEDIUM, HARD }

const NAMES: Array[String] = ["Easy", "Medium", "Hard"]
## Tune the difficulty here. Times in ticks (60 a second), the rest are chances from 0 to 1.
##   delay   reaction time          pause   longest rest between two decisions
##   block   defends when it sees an attack in time      height  blocks low and high correctly
##   chain   goes on with a combo   punish  hits back after a missed attack
##   escape  gets out of a grab     attack  attacks when close, instead of moving about
##   power   uses full bars well
const SKILLS: Dictionary[Level, Dictionary] = {
	Level.EASY: {delay = 24, pause = 33, block = 0.38, height = 0.62, chain = 0.38, punish = 0.22, escape = 0.14, attack = 0.5, power = 0.3},
	Level.MEDIUM: {delay = 19, pause = 29, block = 0.46, height = 0.7, chain = 0.48, punish = 0.33, escape = 0.22, attack = 0.54, power = 0.4},
	Level.HARD: {delay = 17, pause = 24, block = 0.55, height = 0.77, chain = 0.58, punish = 0.45, escape = 0.3, attack = 0.58, power = 0.52},
}
const MIDDLE: int = 2300
## No defence against attacks that cannot arrive.
const WORRY: int = 2300


## What could be seen of the other fighter in one tick.
class Sight:
	var x: int
	var y: int
	var act: int
	var tick: int
	var move_id: int
	var move: Move
	var shots: Array[Vector2i] = [] # x, speed
	var shot_low: bool = false


var skill: Dictionary
var me: int

var _dice: RandomNumberGenerator = RandomNumberGenerator.new()
var _sights: Array[Sight] = []
## The buttons and directions held now, and for how long.
var _bits: int = 0
var _hold: int = 0
var _rest: int = 0
## Decisions made once for each attack, not again every tick.
var _threat: int = 0
var _last_act: int = -1
var _last_tick: int = 0
var _guards: bool = false
var _guards_low: bool = false
var _shot_seen: bool = false
var _hops: bool = false
## Answers this attack with the counter move instead of blocking.
var _counters: bool = false
var _chained: int = Move.Id.NONE
var _held: bool = false
## Ticks until it presses Grab to get free; below 0 it will not.
var _escape_in: int = 0
var _wants_air_hit: bool = false
## Has jumped after an opponent it launched.
var _air_combo: bool = false
## Ticks of guessed blocking: quick punches come faster than anyone can see them.
var _careful: int = 0
## The way of a double tap that is half done.
var _tap_way: int = 0
## Style: a fighter with a counter move keeps the distance and waits, others walk in.
var _patient: bool = false
## His low special takes several hits and answers afterwards.
var _sturdy: bool = false
var _close: int = 1080


func _init(level: Level, player: int = 1, seed_: int = 0) -> void:
	skill = SKILLS[level]
	me = player
	if seed_ != 0:
		_dice.seed = seed_


func input(sim: FightSim) -> int:
	_look(sim)
	var own: FighterState = sim.fighters[me]
	_patient = sim.defs[me].moves[Move.Id.SPECIAL_DOWN].counter_to > 20
	_sturdy = sim.defs[me].moves[Move.Id.SPECIAL_DOWN].armor_hits > 1
	_close = sim.defs[me].moves[Move.Id.PUNCH].reach + 180
	if sim.phase == FightSim.Phase.FINISH:
		return _finish(sim, own)
	if sim.phase != FightSim.Phase.FIGHT:
		_let_go()
		return 0
	var seen: Sight = _sights[0]
	_notice(sim, seen)
	if own.is_stunned():
		return _suffer(sim, own)
	_held = false
	if own.act == FighterState.Act.MOVE:
		_go_on(sim, own)
		return _keep_holding(sim)
	_chained = Move.Id.NONE
	if own.is_free():
		_air_combo = false
	if own.act == FighterState.Act.DASH:
		return _from_dash(sim, own)
	if own.act == FighterState.Act.AIR:
		_strike_from_air(sim, own)
		return _keep_holding(sim)
	if _is_threatened(sim, own, seen):
		# A jump already chosen is carried out.
		if (_hops or not _guards) and _hold > 0:
			return _keep_holding(sim)
		if _counters and _comes_soon(sim, own, seen):
			_counters = false
			_press(FightInput.DOWN | FightInput.SPECIAL, 2)
			return _keep_holding(sim)
		_let_go()
		return _guard(sim, own)
	if _careful > 0:
		_careful -= 1
		if _gap(sim) < 1500 and not _can_punish(seen, _gap(sim)):
			return _away(sim) | (FightInput.DOWN if _guards_low else 0)
		_careful = 0
	if _hold <= 0 and _tap_way != 0:
		# Let go for a moment, then the same way again.
		if _bits != 0:
			_press(0, 3)
		else:
			_press(_tap_way, 3)
			_tap_way = 0
	if _hold <= 0 and own.is_free():
		_decide(sim, own, seen)
	return _keep_holding(sim)


# --- Seeing -----------------------------------------------------------------

func _look(sim: FightSim) -> void:
	var other: FighterState = sim.fighters[1 - me]
	var sight: Sight = Sight.new()
	sight.x = other.x
	sight.y = other.y
	sight.act = other.act
	sight.tick = other.tick
	sight.move_id = other.move
	if other.act == FighterState.Act.MOVE:
		sight.move = sim.def_move(1 - me)
	for shot: ShotState in sim.shots:
		if shot.owner != me:
			sight.shots.append(Vector2i(shot.x, shot.speed))
			sight.shot_low = sim.shot_move(shot).level == Move.Level.LOW
	_sights.append(sight)
	while _sights.size() > (skill["delay"] as int) + 1:
		_sights.pop_front()


## Rolls the dice once when an attack comes into sight.
func _notice(sim: FightSim, seen: Sight) -> void:
	var attacks: bool = seen.act == FighterState.Act.MOVE
	if attacks and (_last_act != seen.act or seen.tick < _last_tick):
		_threat = seen.move_id
		_guards = _roll("block")
		var low: bool = seen.move.level == Move.Level.LOW
		_guards_low = low if _roll("height") else not low
		_hops = _guards and seen.move.shot != Move.Shot.NONE and seen.move.rank < 5 and _dice.randf() < 0.3
		_counters = (_patient or _sturdy) and sim.is_ready(me, Move.Id.SPECIAL_DOWN) and _guards and not _hops and _dice.randf() < 0.45
	elif not attacks:
		_threat = Move.Id.NONE
	_last_act = seen.act
	_last_tick = seen.tick
	if seen.shots.is_empty():
		_shot_seen = false
		if not attacks:
			_hops = false
	elif not _shot_seen:
		_shot_seen = true
		# Usually decided already when the throw was seen.
		if not attacks or seen.move.shot == Move.Shot.NONE:
			_guards = _roll("block")
			_guards_low = seen.shot_low if _roll("height") else not seen.shot_low


# --- Defending --------------------------------------------------------------

func _is_threatened(sim: FightSim, own: FighterState, seen: Sight) -> bool:
	if not _guards or not own.is_free():
		return false
	for shot: Vector2i in _expected_shots(own, seen):
		var gap: int = (own.x - shot.x) * signi(shot.y)
		if gap > -900 and gap < 1500:
			if _hops and _hold <= 0:
				_press(FightInput.UP | _toward(sim), 3)
			return true
	if _threat == Move.Id.NONE or seen.move == null:
		return false
	if seen.move.shot != Move.Shot.NONE or seen.move.level == Move.Level.THROW:
		# Grabs cannot be blocked: get away from the running ones.
		if seen.move.rush > 0 and seen.tick < seen.move.startup and _gap(sim) < WORRY:
			_guards = false
			_press(FightInput.UP | _away(sim), 3)
			return true
		return false
	if seen.move.landing:
		return true
	return seen.tick <= seen.move.startup + seen.move.active and _gap(sim) < WORRY


## The counter move is open for half a second: started now, will it catch the attack?
func _comes_soon(sim: FightSim, own: FighterState, seen: Sight) -> bool:
	for shot: Vector2i in _expected_shots(own, seen):
		var ticks: int = ((own.x - shot.x) * signi(shot.y) - 500) / absi(shot.y)
		if ticks >= 4 and ticks <= 28:
			return true
	if seen.move == null or seen.move.shot != Move.Shot.NONE or seen.move.level == Move.Level.THROW:
		return false
	var left: int = seen.move.startup - seen.tick - (skill["delay"] as int)
	return left >= 4 and left <= 28 and _gap(sim) < WORRY


## Where the shots must be by now, judging by what was seen: [x, speed]. A throw seen in
## time is enough to know when its shot will come.
func _expected_shots(own: FighterState, seen: Sight) -> Array[Vector2i]:
	var delay: int = skill["delay"]
	var found: Array[Vector2i] = []
	for shot: Vector2i in seen.shots:
		found.append(Vector2i(shot.x + shot.y * delay, shot.y))
	if found.is_empty() and _threat != Move.Id.NONE and seen.move != null and seen.move.shot != Move.Shot.NONE:
		var flying: int = seen.tick + delay - seen.move.startup
		if flying >= 0:
			var way: int = 1 if own.x >= seen.x else -1
			var from: int = -1500 if seen.move.is_crowd() else 650
			found.append(Vector2i(seen.x + way * (from + seen.move.shot_speed * flying), way * seen.move.shot_speed))
	return found


func _guard(sim: FightSim, own: FighterState) -> int:
	if _hold > 0:
		return _keep_holding(sim)
	var back: int = _away(sim)
	for shot: ShotState in sim.shots:
		if shot.owner != me and (own.x - shot.x) * signi(shot.speed) > -900:
			back = FightInput.RIGHT if shot.speed > 0 else FightInput.LEFT
	return back | (FightInput.DOWN if _guards_low else 0)


## Hit, blocking, held or on the floor.
func _suffer(sim: FightSim, own: FighterState) -> int:
	if own.act == FighterState.Act.HELD:
		if not _held:
			_held = true
			_let_go()
			if _roll("escape"):
				_escape_in = _dice.randi_range(5, FightSim.ESCAPE_TICKS - 2)
			else:
				_escape_in = 0
		_escape_in -= 1
		return FightInput.GRAB if _escape_in == 0 else 0
	_held = false
	_let_go()
	if own.tick == 1 and _dice.randf() < (skill["block"] as float) * 0.75:
		_be_careful(sim)
	if own.act == FighterState.Act.BLOCK:
		# A second blow of the same combo is expected.
		return _away(sim) | (FightInput.DOWN if _guards_low else 0)
	return 0


func _be_careful(sim: FightSim) -> void:
	_careful = _dice.randi_range(8, 26)
	# Most blows are stopped by both ways to block; low is the better guess on the floor.
	_guards_low = _dice.randf() < 0.55 and _sights[0].act != FighterState.Act.AIR


# --- Attacking --------------------------------------------------------------

func _decide(sim: FightSim, own: FighterState, seen: Sight) -> void:
	var gap: int = _gap(sim)
	if _can_punish(seen, gap) and _roll("punish"):
		_punish(sim, own, gap)
		return
	if _rest > 0:
		_rest -= 1
		return
	_rest = _dice.randi_range(1, skill["pause"])
	if seen.act in [FighterState.Act.FALL, FighterState.Act.DOWN, FighterState.Act.GET_UP]:
		# Nothing can be hit now: come near.
		if gap > _close:
			_press(_toward(sim), 10)
		return
	if seen.act == FighterState.Act.AIR and gap < 1500:
		if _roll("block"):
			_answer_jump(sim)
		return
	if sim.super_ready(me) and gap < MIDDLE and _dice.randf() < 0.12 * (skill["power"] as float):
		_super(sim, 2)
	elif _dice.randf() < 0.45 * (skill["power"] as float) and _use_bar(sim, gap):
		return
	elif gap <= _close:
		_act_close(sim, own)
	elif gap <= MIDDLE:
		_act_middle(sim, own)
	else:
		_act_far(sim, own)


func _act_close(sim: FightSim, own: FighterState) -> void:
	# Grabs beat a guard, so nobody can hide behind the Block button for ever.
	if _sights[0].act == FighterState.Act.GUARD and _dice.randf() < 0.45:
		_press(FightInput.GRAB, 2)
		return
	if not _roll("attack"):
		if _roll("block"):
			_be_careful(sim)
		else:
			_press(_away(sim), _dice.randi_range(8, 20))
		return
	if _patient and _dice.randf() < 0.16:
		_special(sim, FightInput.DOWN)
		return
	var dice: float = _dice.randf()
	if dice < 0.38:
		_press(FightInput.PUNCH, 2)
	elif dice < 0.52:
		_press(FightInput.DOWN | FightInput.PUNCH, 2)
	elif dice < 0.68:
		_press(FightInput.DOWN | FightInput.KICK, 2)
	elif dice < 0.78:
		_press(FightInput.KICK, 2)
	elif dice < 0.92:
		_press(FightInput.GRAB, 2)
	else:
		_special(sim, FightInput.DOWN)


func _act_middle(sim: FightSim, own: FighterState) -> void:
	var dice: float = _dice.randf()
	var sweep: Move = sim.defs[me].moves[Move.Id.SPECIAL_FORWARD]
	# A good opponent blocks a sweep it has seen before, so the long kick has to help.
	if _patient and _gap(sim) < sweep.reach + 150 and dice < 0.36 - 0.3 * (skill["chain"] as float):
		_special(sim, _toward(sim))
	elif _patient and _gap(sim) < 1550 and dice < 0.3:
		_press(FightInput.KICK, 2)
	elif dice < 0.12:
		_dash(_toward(sim))
	elif dice < 0.42:
		_press(_toward(sim), _dice.randi_range(8, 18))
	elif dice < 0.54:
		_wants_air_hit = true
		_press(FightInput.UP | _toward(sim), 3)
	elif dice < 0.68:
		_press(FightInput.KICK if _gap(sim) < _close + 280 else _toward(sim), 6)
	elif dice < 0.78:
		_special(sim, _toward(sim))
	elif dice < 0.86:
		_shoot(sim, own)
	elif dice < 0.9:
		_dash(_away(sim))
	elif dice < 0.95:
		_press(_away(sim), _dice.randi_range(6, 16))


func _act_far(sim: FightSim, own: FighterState) -> void:
	var dice: float = _dice.randf()
	if dice < 0.28:
		_dash(_toward(sim))
	elif dice < 0.62:
		_press(_toward(sim), _dice.randi_range(14, 30))
	elif dice < 0.86:
		_shoot(sim, own)
	elif dice < 0.93:
		_press(FightInput.UP | _toward(sim), 3)


## The other one missed and cannot defend for a moment.
func _can_punish(seen: Sight, gap: int) -> bool:
	if seen.act != FighterState.Act.MOVE or seen.move == null or seen.y > 0 or gap > 1900:
		return false
	var now: int = seen.tick + (skill["delay"] as int)
	return seen.tick > seen.move.startup and now + 8 < seen.move.length()


func _punish(sim: FightSim, own: FighterState, gap: int) -> void:
	if sim.super_ready(me) and _patient and _roll("power"):
		_super(sim, 2)
	elif gap < _close:
		_press(FightInput.PUNCH, 2)
	elif gap < _close + 280:
		_press(FightInput.KICK, 2)
	elif sim.defs[me].moves[Move.Id.SPECIAL_FORWARD].reach > gap:
		_special(sim, _toward(sim))
	else:
		_press(_toward(sim), 3)


func _answer_jump(sim: FightSim) -> void:
	if _threat != Move.Id.NONE or _dice.randf() < 0.4:
		_guards = true
		_guards_low = false
		_press(_away(sim), 16)
	elif sim.is_ready(me, Move.Id.SPECIAL_DOWN) and (_patient or _dice.randf() < 0.5):
		_press(FightInput.DOWN | FightInput.SPECIAL, 2)
	else:
		_press(FightInput.KICK, 2)


func _strike_from_air(sim: FightSim, own: FighterState) -> void:
	if _air_combo:
		if own.air_used == 0 and own.tick >= 3:
			_let_go()
			_press(FightInput.PUNCH, 2)
		return
	if own.air_used == 0 and own.vy < -40 and _wants_air_hit and _gap(sim) < 1250:
		_wants_air_hit = false
		_let_go()
		_press(FightInput.KICK if _dice.randf() < 0.7 else FightInput.PUNCH, 2)


## Runs in with a blow, or simply arrives.
func _from_dash(sim: FightSim, own: FighterState) -> int:
	if own.tick == FightSim.DASH_FREE and _gap(sim) < 1700:
		_let_go()
		var dice: float = _dice.randf()
		if dice < 0.45:
			_press(FightInput.PUNCH, 2)
		elif dice < 0.75:
			_press(FightInput.KICK, 2)
		elif dice < 0.85:
			_press(FightInput.GRAB, 2)
	return _keep_holding(sim)


## Two quick taps, as a player does it.
func _dash(way: int) -> void:
	_press(way, 2)
	_tap_way = way


## Combos: after a touch the next stronger move, decided once for each move.
func _go_on(sim: FightSim, own: FighterState) -> void:
	# Its own counter move has caught something: the other one stands still for a moment.
	if own.move == Move.Id.SPECIAL_DOWN and _patient and sim.freeze > 0 and _chained != own.move:
		_chained = own.move
		_let_go()
		if sim.super_ready(me) and _roll("power"):
			_super(sim, 3)
		elif _roll("chain"):
			_special(sim, _toward(sim))
		return
	if _air_combo and own.y > 0 and own.move == Move.Id.AIR_PUNCH and own.contact == 1 and _chained != own.move:
		_chained = own.move
		_let_go()
		_press(FightInput.KICK, 3)
	if own.contact == 0 or own.y > 0 or _chained == own.move:
		return
	_chained = own.move
	var hit: bool = own.contact == 1
	if hit and sim.super_ready(me) and own.move in [Move.Id.KICK, Move.Id.KICK_2, Move.Id.SPECIAL_DOWN, Move.Id.PUNCH_2] and _roll("power"):
		_let_go()
		_super(sim, 3)
		return
	if not _roll("chain") or (not hit and _dice.randf() < 0.45):
		return
	_let_go()
	match own.move:
		Move.Id.PUNCH, Move.Id.LOW_PUNCH:
			_press(FightInput.PUNCH, 3)
		Move.Id.DASH_PUNCH:
			_press(FightInput.PUNCH, 3)
		Move.Id.PUNCH_3:
			if hit:
				_air_combo = true
				_press(FightInput.UP | _toward(sim), 3)
		Move.Id.PUNCH_2 when _dice.randf() < 0.4:
			_press(FightInput.PUNCH, 3)
		Move.Id.PUNCH_2:
			_press((FightInput.DOWN if _dice.randf() < 0.35 else 0) | FightInput.KICK, 3)
		Move.Id.KICK when hit and _dice.randf() < 0.5:
			_press(FightInput.KICK, 3)
		Move.Id.KICK, Move.Id.LOW_KICK, Move.Id.KICK_2:
			# Slow and open to a counter-attack when blocked.
			if hit:
				_special(sim, _toward(sim) if _patient else FightInput.DOWN)


## Something that flies; some fighters have two of them.
func _shoot(sim: FightSim, own: FighterState) -> void:
	var other: bool = sim.defs[me].moves.has(Move.Id.SPECIAL_BACK) and _dice.randf() < 0.4
	_special(sim, _away(sim) if other else 0)


func _super(_sim: FightSim, ticks: int) -> void:
	_press(FightInput.SUPER, ticks)


## A move whose bar is not full is locked: then a plain blow, or a step nearer.
func _special(sim: FightSim, way: int) -> void:
	if sim.is_ready(me, sim.special_of(me, way)):
		_press(way | FightInput.SPECIAL, 3)
	elif _gap(sim) < _close + 280:
		_press(FightInput.KICK, 2)
	else:
		_press(_toward(sim), 6)


## Takes a full bar that fits the distance. True if there was one.
func _use_bar(sim: FightSim, gap: int) -> bool:
	var ways: Array[int] = []
	if gap > 900:
		ways.append_array([0, _away(sim)])
	if gap < sim.defs[me].moves[Move.Id.SPECIAL_FORWARD].reach + 900:
		ways.append(_toward(sim))
	if gap < _close:
		ways.append(FightInput.DOWN)
	ways = ways.filter(func(way: int) -> bool:
		var id: Move.Id = sim.special_of(me, way)
		return sim.defs[me].bar_of(id) >= 0 and sim.is_ready(me, id))
	if ways.is_empty():
		return false
	_special(sim, ways[_dice.randi() % ways.size()])
	return true


func _finish(sim: FightSim, own: FighterState) -> int:
	_let_go()
	if own.health <= 0 or sim.fighters[1 - me].act != FighterState.Act.DIZZY or not own.is_free():
		return 0
	return FightInput.SUPER if sim.phase_tick % 40 == 39 else 0


# --- Hands ------------------------------------------------------------------

func _press(bits: int, ticks: int) -> void:
	_bits = bits
	_hold = ticks


func _let_go() -> void:
	_bits = 0
	_hold = 0
	_tap_way = 0


## While a hit freezes the picture nothing is read for good, so the time does not count.
func _keep_holding(sim: FightSim) -> int:
	if _hold <= 0:
		return 0
	if sim.freeze == 0:
		_hold -= 1
	return _bits


func _roll(name: String) -> bool:
	return _dice.randf() < (skill[name] as float)


func _gap(sim: FightSim) -> int:
	return absi(sim.fighters[me].x - _sights[0].x)


func _toward(sim: FightSim) -> int:
	return FightInput.RIGHT if _sights[0].x >= sim.fighters[me].x else FightInput.LEFT


func _away(sim: FightSim) -> int:
	return FightInput.LEFT if _toward(sim) == FightInput.RIGHT else FightInput.RIGHT
