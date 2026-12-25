class_name FightSim
extends RefCounted
## The rules of a fight. The same inputs always give the same fight on every device,
## because it uses whole numbers only, no engine physics, no clock and no chance.
## It draws nothing: the view reads its state and the `events` of the last step.

enum Phase { INTRO, FIGHT, FINISH, FINISHER, ROUND_END, MATCH_END }
enum Event {
	ROUND, FIGHT, SWING, HIT, BLOCK, ARMOR, COUNTER, REFLECT, GRAB, THROW, ESCAPE, SHOT,
	SHOTS_MEET, SUPER, POWER, LAND, KNOCK_OUT, FINISH_HIM, FINISHER, ROUND_WON, TIME_UP, MATCH_WON,
}

const TICKS: int = 60
const STAGE_HALF: int = 5000
## The camera has to show both fighters.
const MAX_APART: int = 6000
const START_APART: int = 1500
const ROUND_TICKS: int = 60 * TICKS
const ROUNDS_TO_WIN: int = 2
const INTRO_TICKS: int = 100
const ROUND_END_TICKS: int = 170
const FINISH_TICKS: int = 330
const FINISHER_TICKS: int = 260

const GRAVITY: int = 9
const JUMP_SPEED: int = 180
const JUMP_DRIFT: int = 62
const JUMP_START_TICKS: int = 4
const STAND_HEIGHT: int = 1750
const CROUCH_HEIGHT: int = 1100
const FALL_HEIGHT: int = 800

const BUFFER_TICKS: int = 9
const HIT_STOP: int = 8
const BLOCK_STOP: int = 6
const SUPER_STOP: int = 45
## A touched move can be cancelled for this long after its hitting part.
const CANCEL_TICKS: int = 12
const POWER_PART: int = 100
const POWER_MAX: int = 300
## Holding Special until this tick of the move spends a part of the bar on it.
const POWER_TICK: int = 10
const HOLD_TICKS: int = 28
const ESCAPE_TICKS: int = 9
const DOWN_TICKS: int = 24
const GET_UP_TICKS: int = 14
const SAFE_TICKS: int = 8
const MAX_JUGGLE: int = 3
const LANDING_LOCK: int = 38
## Percent of the damage for each further hit of a combo.
const COMBO_SCALE: Array[int] = [100, 100, 90, 80, 70, 60, 50, 40, 30]

var defs: Array[FighterDef] = []
var fighters: Array[FighterState] = []
var shots: Array[ShotState] = []
var phase: int = Phase.INTRO
var phase_tick: int = 0
var time_left: int = ROUND_TICKS
var round_number: int = 1
## Ticks for which everything stands still after a hit.
var freeze: int = 0
var tick: int = 0
## Who won the match: 0 or 1, 2 for a draw, -1 while it is open.
var winner: int = -1
## Practice: no clock, no knock out.
var practice: bool = false
var endless_power: bool = false
## What happened in the last step: [Event, player, details...]
var events: Array[Array] = []


func _init(first: StringName, second: StringName, for_practice: bool = false) -> void:
	defs = [Fighters.get_def(first), Fighters.get_def(second)]
	fighters = [FighterState.new(), FighterState.new()]
	practice = for_practice
	_start_round()


func step(first_input: int, second_input: int) -> void:
	events.clear()
	tick += 1
	var inputs: Array[int] = _allowed_inputs(first_input, second_input)
	for i: int in 2:
		_read(fighters[i], inputs[i])
	if freeze > 0:
		freeze -= 1
		return
	_run_phase()
	if phase == Phase.FINISHER or phase == Phase.MATCH_END:
		return
	var before: Array[int] = [fighters[0].x, fighters[1].x]
	for i: int in 2:
		_control(i)
	for i: int in 2:
		_advance(i)
	_keep_apart(before)
	_move_shots()
	_resolve_hits()
	_resolve_shots()
	_check_knock_out()
	_check_time()


func def_move(i: int) -> Move:
	var fighter: FighterState = fighters[i]
	return defs[i].move(fighter.move, fighter.with_power == 1)


func shot_move(shot: ShotState) -> Move:
	return defs[shot.maker].move(shot.move, shot.with_power == 1)


## Where fighter i can be hit, in millimetres.
func body_box(i: int) -> Rect2i:
	var fighter: FighterState = fighters[i]
	var height: int = STAND_HEIGHT
	if fighter.act == FighterState.Act.FALL:
		height = FALL_HEIGHT
	elif is_low(i):
		height = CROUCH_HEIGHT
	return Rect2i(fighter.x - defs[i].half_width, fighter.y, defs[i].half_width * 2, height)


## Where the current move of fighter i hits; empty while it does not.
func attack_box(i: int) -> Rect2i:
	var fighter: FighterState = fighters[i]
	if fighter.act != FighterState.Act.MOVE:
		return Rect2i()
	var move: Move = def_move(i)
	if move.shot != Move.Shot.NONE or not move.is_hitting(fighter.tick):
		return Rect2i()
	if move.landing:
		return Rect2i(fighter.x - move.reach, move.low, move.reach * 2, move.high - move.low)
	var left: int = fighter.x if fighter.face == 1 else fighter.x - move.reach
	return Rect2i(left, fighter.y + move.low, move.reach, move.high - move.low)


func shot_box(shot: ShotState) -> Rect2i:
	var move: Move = shot_move(shot)
	return Rect2i(shot.x - move.shot_half, move.low, move.shot_half * 2, move.high - move.low)


func is_low(i: int) -> bool:
	var fighter: FighterState = fighters[i]
	match fighter.act:
		FighterState.Act.CROUCH:
			return true
		FighterState.Act.BLOCK:
			return fighter.input & FightInput.DOWN != 0
		FighterState.Act.MOVE:
			return fighter.move in [Move.Id.LOW_PUNCH, Move.Id.LOW_KICK]
	return false


## In the air on the way to the opponent: cannot be seen or hit.
func is_away(i: int) -> bool:
	var fighter: FighterState = fighters[i]
	if fighter.act != FighterState.Act.MOVE or not def_move(i).landing:
		return false
	return fighter.tick > 6 and fighter.tick <= def_move(i).startup


# --- Saving -----------------------------------------------------------------

func save() -> PackedInt64Array:
	var data: PackedInt64Array = [
		phase, phase_tick, time_left, round_number, freeze, tick, winner, shots.size(),
	]
	for fighter: FighterState in fighters:
		data.append_array(fighter.save())
	for shot: ShotState in shots:
		data.append_array(shot.save())
	return data


func restore(data: PackedInt64Array) -> void:
	phase = data[0]
	phase_tick = data[1]
	time_left = data[2]
	round_number = data[3]
	freeze = data[4]
	tick = data[5]
	winner = data[6]
	var at: int = 8
	for fighter: FighterState in fighters:
		fighter.restore(data.slice(at, at + FighterState.FIELDS.size()))
		at += FighterState.FIELDS.size()
	shots.clear()
	for i: int in data[7]:
		shots.append(ShotState.from(data.slice(at, at + ShotState.SIZE)))
		at += ShotState.SIZE


# --- Rounds -----------------------------------------------------------------

func _start_round() -> void:
	for i: int in 2:
		var fresh: FighterState = FighterState.new()
		fresh.wins = fighters[i].wins
		fresh.power = POWER_MAX if endless_power else fighters[i].power
		fresh.health = defs[i].health
		fresh.x = -START_APART / 2 if i == 0 else START_APART / 2
		fresh.face = 1 if i == 0 else -1
		fighters[i] = fresh
	shots.clear()
	time_left = ROUND_TICKS
	_enter(Phase.FIGHT if practice else Phase.INTRO)
	events.append([Event.ROUND, 0, round_number])


func _enter(new_phase: Phase) -> void:
	phase = new_phase
	phase_tick = 0


func _allowed_inputs(first: int, second: int) -> Array[int]:
	match phase:
		Phase.FIGHT:
			return [first, second]
		Phase.FINISH:
			return [first if fighters[0].health > 0 else 0, second if fighters[1].health > 0 else 0]
	return [0, 0]


func _run_phase() -> void:
	phase_tick += 1
	match phase:
		Phase.INTRO:
			if phase_tick >= INTRO_TICKS:
				_enter(Phase.FIGHT)
				events.append([Event.FIGHT, 0])
		Phase.FIGHT:
			if not practice:
				time_left -= 1
		Phase.FINISH:
			_run_finish()
		Phase.FINISHER:
			if phase_tick >= FINISHER_TICKS:
				_end_round(_standing())
		Phase.ROUND_END:
			if phase_tick >= ROUND_END_TICKS:
				_next_round()


## The loser sways; the winner may play the finisher or simply hit once more.
func _run_finish() -> void:
	var best: int = _standing()
	var loser: FighterState = fighters[1 - best]
	if loser.act == FighterState.Act.DIZZY and fighters[best].buffer == FightInput.SUPER \
			and fighters[best].is_free():
		_enter(Phase.FINISHER)
		fighters[best].begin(FighterState.Act.WIN)
		events.append([Event.FINISHER, best])
	elif phase_tick >= FINISH_TICKS:
		_throw_down(loser, 0, 60)
		_end_round(best)


func _standing() -> int:
	return 0 if fighters[0].health > 0 else 1


func _end_round(best: int) -> void:
	_enter(Phase.ROUND_END)
	for i: int in 2:
		if best == i or best == 2:
			fighters[i].wins += 1
	events.append([Event.ROUND_WON, best])


func _next_round() -> void:
	var first: int = fighters[0].wins
	var second: int = fighters[1].wins
	if maxi(first, second) >= ROUNDS_TO_WIN:
		winner = 2 if first == second else (0 if first > second else 1)
		_enter(Phase.MATCH_END)
		events.append([Event.MATCH_WON, winner])
		return
	round_number += 1
	_start_round()


func _check_time() -> void:
	if phase != Phase.FIGHT or time_left > 0:
		return
	events.append([Event.TIME_UP, 0])
	var first: int = fighters[0].health
	var second: int = fighters[1].health
	_end_round(2 if first == second else (0 if first > second else 1))


# --- Input ------------------------------------------------------------------

func _read(fighter: FighterState, input: int) -> void:
	var fresh: int = input & ~fighter.input & FightInput.BUTTONS
	fighter.input = input
	# A press made while a hit freezes everything waits for the end of it.
	if freeze == 0:
		fighter.buffer_age += 1
	if fighter.buffer_age > BUFFER_TICKS:
		fighter.buffer = 0
	for button: int in FightInput.PRIORITY:
		if fresh & button:
			fighter.buffer = button
			fighter.buffer_age = 0
			break


func _control(i: int) -> void:
	var fighter: FighterState = fighters[i]
	if fighter.is_free():
		_look_at_other(i)
		if _start_from_buffer(i, 0):
			return
		var walk: int = _walk_direction(fighter)
		if phase == Phase.ROUND_END:
			_stand(fighter, FighterState.Act.IDLE)
		elif fighter.input & FightInput.UP:
			fighter.begin(FighterState.Act.JUMP_START)
			fighter.vx = walk * JUMP_DRIFT
		elif fighter.input & FightInput.DOWN:
			_stand(fighter, FighterState.Act.CROUCH)
		elif walk != 0:
			_stand(fighter, FighterState.Act.WALK)
			fighter.x += walk * (defs[i].walk if walk == fighter.face else defs[i].walk_back)
		else:
			_stand(fighter, FighterState.Act.IDLE)
	elif fighter.act == FighterState.Act.AIR and fighter.air_used == 0:
		if fighter.buffer == FightInput.PUNCH:
			_start_move(i, Move.Id.AIR_PUNCH)
		elif fighter.buffer == FightInput.KICK:
			_start_move(i, Move.Id.AIR_KICK)
	elif fighter.act == FighterState.Act.MOVE and fighter.contact != 0 and fighter.y == 0:
		var move: Move = def_move(i)
		if move.shot != Move.Shot.NONE or fighter.tick <= move.startup + move.active + CANCEL_TICKS:
			_start_from_buffer(i, move.rank)


func _stand(fighter: FighterState, act: FighterState.Act) -> void:
	if fighter.act != act:
		fighter.begin(act)


func _walk_direction(fighter: FighterState) -> int:
	return int(fighter.input & FightInput.RIGHT != 0) - int(fighter.input & FightInput.LEFT != 0)


func _look_at_other(i: int) -> void:
	var gap: int = fighters[1 - i].x - fighters[i].x
	if gap != 0:
		fighters[i].face = signi(gap)


## Starts the move of the last button. `above` is the rank it has to beat; 0 is free.
func _start_from_buffer(i: int, above: int) -> bool:
	var fighter: FighterState = fighters[i]
	var id: Move.Id = _wanted_move(fighter)
	if id == Move.Id.NONE:
		return false
	var rank: int = defs[i].moves[id].rank
	if above > 0 and (rank <= above or id == Move.Id.GRAB):
		return false
	if id == Move.Id.SUPER and (fighter.power < POWER_MAX or phase != Phase.FIGHT):
		return false
	if defs[i].moves[id].shot != Move.Shot.NONE and id != Move.Id.SUPER and _has_shot(i):
		return false
	_start_move(i, id)
	return true


func _wanted_move(fighter: FighterState) -> Move.Id:
	var down: bool = fighter.input & FightInput.DOWN != 0
	match fighter.buffer:
		FightInput.PUNCH:
			if fighter.act == FighterState.Act.MOVE and fighter.move in [Move.Id.PUNCH, Move.Id.LOW_PUNCH]:
				return Move.Id.PUNCH_2
			return Move.Id.LOW_PUNCH if down else Move.Id.PUNCH
		FightInput.KICK:
			return Move.Id.LOW_KICK if down else Move.Id.KICK
		FightInput.GRAB:
			return Move.Id.GRAB
		FightInput.SPECIAL:
			if down:
				return Move.Id.SPECIAL_DOWN
			return Move.Id.SPECIAL_FORWARD if _walk_direction(fighter) == fighter.face else Move.Id.SPECIAL
		FightInput.SUPER:
			return Move.Id.SUPER
	return Move.Id.NONE


func _start_move(i: int, id: Move.Id) -> void:
	var fighter: FighterState = fighters[i]
	if id == Move.Id.SUPER and fighter.act == FighterState.Act.MOVE and fighter.contact == 1:
		_shock(1 - i, defs[i].moves[id])
	if fighter.y == 0:
		_look_at_other(i)
		fighter.vx = 0
	else:
		fighter.air_used = 1
	fighter.begin(FighterState.Act.MOVE)
	fighter.move = id
	fighter.with_power = 0
	fighter.contact = 0
	fighter.armor_used = 0
	fighter.buffer = 0
	if id == Move.Id.SUPER:
		if not endless_power:
			fighter.power = 0
		freeze = SUPER_STOP
		events.append([Event.SUPER, i])


## A Super at the end of a combo starts slowly: the opponent stares at it until it hits.
func _shock(i: int, move: Move) -> void:
	var fighter: FighterState = fighters[i]
	if fighter.act not in [FighterState.Act.HIT, FighterState.Act.FALL]:
		return
	fighter.begin(FighterState.Act.HIT)
	fighter.stun = move.startup + 30
	fighter.y = 0
	fighter.vy = 0
	fighter.vx = 0


func _has_shot(i: int) -> bool:
	for shot: ShotState in shots:
		if shot.owner == i:
			return true
	return false


# --- Movement ---------------------------------------------------------------

func _advance(i: int) -> void:
	var fighter: FighterState = fighters[i]
	fighter.tick += 1
	fighter.safe = maxi(0, fighter.safe - 1)
	match fighter.act:
		FighterState.Act.JUMP_START:
			if fighter.tick > JUMP_START_TICKS:
				fighter.begin(FighterState.Act.AIR)
				fighter.vy = JUMP_SPEED
				fighter.y = 1
				fighter.air_used = 0
		FighterState.Act.AIR:
			_fly(fighter)
			if fighter.y == 0:
				_be_free(fighter)
		FighterState.Act.MOVE:
			_advance_move(i)
		FighterState.Act.HOLDING:
			_advance_hold(i)
		FighterState.Act.BLOCK, FighterState.Act.HIT:
			_slide(fighter)
			if fighter.tick >= fighter.stun:
				_recover(fighter)
		FighterState.Act.FALL:
			_fly(fighter)
			if fighter.y == 0:
				fighter.begin(FighterState.Act.OUT if _is_beaten(fighter) else FighterState.Act.DOWN)
				events.append([Event.LAND, i])
		FighterState.Act.DOWN:
			_slide(fighter)
			if fighter.tick >= DOWN_TICKS:
				fighter.begin(FighterState.Act.GET_UP)
		FighterState.Act.GET_UP:
			if fighter.tick >= GET_UP_TICKS:
				_recover(fighter)
	fighter.x = clampi(fighter.x, -STAGE_HALF, STAGE_HALF)


## Beaten for good, so it stays on the floor. During FINISH the loser gets up once more.
func _is_beaten(fighter: FighterState) -> bool:
	return fighter.health <= 0 and phase != Phase.FINISH


func _recover(fighter: FighterState) -> void:
	if fighter.health <= 0:
		fighter.begin(FighterState.Act.DIZZY if phase == Phase.FINISH else FighterState.Act.OUT)
	else:
		_be_free(fighter)


func _be_free(fighter: FighterState) -> void:
	if fighter.is_stunned():
		fighter.safe = SAFE_TICKS
	fighter.begin(FighterState.Act.IDLE)
	fighter.move = Move.Id.NONE
	fighter.with_power = 0
	fighter.vx = 0
	fighter.vy = 0
	fighter.combo = 0
	fighter.combo_damage = 0
	fighter.juggle = 0
	if practice:
		fighter.health = 1000


func _fly(fighter: FighterState) -> void:
	fighter.x += fighter.vx
	fighter.y += fighter.vy
	fighter.vy -= GRAVITY
	if fighter.y <= 0:
		fighter.y = 0
		fighter.vy = 0


func _slide(fighter: FighterState) -> void:
	fighter.x += fighter.vx
	fighter.vx = fighter.vx * 85 / 100


func _advance_move(i: int) -> void:
	var fighter: FighterState = fighters[i]
	var move: Move = def_move(i)
	if fighter.tick == POWER_TICK and defs[i].powered.has(fighter.move) \
			and fighter.input & FightInput.SPECIAL and fighter.power >= POWER_PART:
		fighter.with_power = 1
		if not endless_power:
			fighter.power -= POWER_PART
		move = def_move(i)
		events.append([Event.POWER, i])
	if fighter.tick == move.startup + 1:
		events.append([Event.SWING, i, fighter.move])
		if move.shot != Move.Shot.NONE:
			_send_shot(i, move)
	if move.landing:
		_advance_landing(i, move)
	elif fighter.y > 0:
		_fly(fighter)
		if fighter.y == 0:
			_be_free(fighter)
		return
	elif fighter.tick <= move.startup + move.active and fighter.contact == 0:
		fighter.x += fighter.face * move.rush
	if fighter.tick > move.length():
		_be_free(fighter)


func _advance_landing(i: int, move: Move) -> void:
	var fighter: FighterState = fighters[i]
	if fighter.tick == LANDING_LOCK:
		fighter.target_x = fighters[1 - i].x
	if fighter.tick > move.startup:
		fighter.y = 0
	elif fighter.tick > LANDING_LOCK:
		fighter.x = fighter.target_x
		fighter.y = (move.startup - fighter.tick) * 260
	elif fighter.tick > 6:
		fighter.y = (fighter.tick - 6) * 190


func _advance_hold(i: int) -> void:
	var fighter: FighterState = fighters[i]
	var other: FighterState = fighters[1 - i]
	if fighter.hold_move == Move.Id.GRAB and fighter.tick <= ESCAPE_TICKS \
			and other.buffer == FightInput.GRAB:
		_escape(i)
		return
	other.x = clampi(fighter.x + fighter.face * 620, -STAGE_HALF, STAGE_HALF)
	fighter.x = other.x - fighter.face * 620
	if fighter.tick < HOLD_TICKS:
		return
	var move: Move = defs[i].move(fighter.hold_move, fighter.with_power == 1)
	other.combo += 1
	_hurt(1 - i, i, move.damage, fighter.with_power == 0)
	events.append([Event.THROW, i, fighter.hold_move, move.damage])
	_throw_down(other, fighter.face * 95, 75)
	_be_free(fighter)


func _escape(i: int) -> void:
	for k: int in 2:
		var fighter: FighterState = fighters[k]
		fighter.begin(FighterState.Act.BLOCK)
		fighter.stun = 18
		fighter.buffer = 0
		fighter.vx = -fighter.face * 90
	events.append([Event.ESCAPE, 1 - i])


## Fighters do not stand inside each other, and both stay in the picture.
func _keep_apart(before: Array[int]) -> void:
	var a: FighterState = fighters[0]
	var b: FighterState = fighters[1]
	if not is_away(0) and not is_away(1) and absi(a.y - b.y) < 1300 \
			and a.act != FighterState.Act.HOLDING and b.act != FighterState.Act.HOLDING:
		var side: int = signi(b.x - a.x)
		if side == 0:
			side = a.face
		var overlap: int = defs[0].half_width + defs[1].half_width - absi(b.x - a.x)
		if overlap > 0:
			a.x -= side * ((overlap + 1) / 2)
			b.x += side * ((overlap + 1) / 2)
			# At a wall only one of them can give way.
			var a_out: int = a.x - clampi(a.x, -STAGE_HALF, STAGE_HALF)
			var b_out: int = b.x - clampi(b.x, -STAGE_HALF, STAGE_HALF)
			a.x -= a_out + b_out
			b.x -= a_out + b_out
	var excess: int = absi(a.x - b.x) - MAX_APART
	if excess <= 0:
		return
	# Only who moved away is held back, both alike if both did.
	var outward: int = signi(a.x - b.x)
	var a_walked: int = maxi(0, (a.x - before[0]) * outward)
	var b_walked: int = maxi(0, (before[1] - b.x) * outward)
	if a_walked + b_walked > 0:
		excess = mini(excess, a_walked + b_walked)
		a.x -= outward * (excess * a_walked / (a_walked + b_walked))
		b.x += outward * (excess * b_walked / (a_walked + b_walked))


# --- Hits -------------------------------------------------------------------

func _resolve_hits() -> void:
	# Find both hits before applying one, so neither player has an advantage.
	var touches: Array[bool] = [_touches(0), _touches(1)]
	var throws: Array[bool] = [
		touches[0] and def_move(0).level == Move.Level.THROW,
		touches[1] and def_move(1).level == Move.Level.THROW,
	]
	if throws[0] and throws[1]:
		_escape(0)
		return
	for i: int in 2:
		# A strike beats a grab in the same tick.
		if touches[i] and not (throws[i] and touches[1 - i]):
			if throws[i]:
				_grab(i)
			else:
				_strike(i, 1 - i, def_move(i), null)


func _touches(i: int) -> bool:
	var fighter: FighterState = fighters[i]
	var other: FighterState = fighters[1 - i]
	var box: Rect2i = attack_box(i)
	if fighter.contact != 0 or not box.has_area() or not _can_be_hit(1 - i):
		return false
	if def_move(i).level == Move.Level.THROW:
		var steady: bool = other.is_free() or other.act == FighterState.Act.MOVE
		if other.y > 0 or other.safe > 0 or not steady:
			return false
	return box.intersects(body_box(1 - i))


func _can_be_hit(i: int) -> bool:
	var fighter: FighterState = fighters[i]
	if phase == Phase.FINISH:
		return fighter.act == FighterState.Act.DIZZY
	if phase != Phase.FIGHT or is_away(i):
		return false
	if fighter.act == FighterState.Act.FALL:
		return fighter.juggle < MAX_JUGGLE
	return fighter.act not in [
		FighterState.Act.DOWN, FighterState.Act.GET_UP, FighterState.Act.HELD,
		FighterState.Act.HOLDING, FighterState.Act.OUT, FighterState.Act.WIN,
	]


func _grab(i: int) -> void:
	var fighter: FighterState = fighters[i]
	if fighters[1 - i].act == FighterState.Act.DIZZY:
		_strike(i, 1 - i, def_move(i), null)
		return
	fighter.hold_move = fighter.move
	fighter.contact = 1
	fighter.begin(FighterState.Act.HOLDING)
	fighters[1 - i].begin(FighterState.Act.HELD)
	fighters[1 - i].face = -fighter.face
	events.append([Event.GRAB, i, fighter.hold_move])


## `shot` is null for a blow with the body.
func _strike(from: int, to: int, move: Move, shot: ShotState) -> void:
	var fighter: FighterState = fighters[from]
	var other: FighterState = fighters[to]
	var away: int = fighter.face if shot == null else signi(shot.speed)
	if shot == null and move.landing:
		away = signi(other.x - fighter.x) if other.x != fighter.x else fighter.face
	if other.act == FighterState.Act.MOVE:
		var answer: Move = def_move(to)
		if shot == null and other.tick >= answer.counter_from and other.tick <= answer.counter_to:
			_catch(from, to, answer)
			return
		if other.tick >= answer.armor_from and other.tick <= answer.armor_to \
				and other.armor_used < answer.armor_hits and move.rank < 5:
			_absorb(from, to, move, shot)
			return
	if _blocks(to, move, away):
		_block(from, to, move, shot, away)
		return
	if shot == null or _is_throwing(from, shot):
		fighter.contact = 1
	var surprised: bool = other.act == FighterState.Act.MOVE and other.y == 0 \
			and other.tick <= answer_end(to)
	var damage: int = move.damage * COMBO_SCALE[mini(other.combo, COMBO_SCALE.size() - 1)] / 100
	if surprised:
		damage = damage * 120 / 100
	other.combo += 1
	_hurt(to, from, damage, _earns_power(from, shot))
	freeze = HIT_STOP + (4 if move.rank >= 4 else 0)
	events.append([Event.HIT, from, to, damage, move.rank, int(surprised)])
	if other.health <= 0:
		_throw_down(other, away * 80, 110)
		return
	var last: bool = shot == null or shot.hits <= 1
	if other.y > 0 or (move.knocks_down and last):
		other.juggle += 1
		_throw_down(other, away * (move.push / 2 + 25), 95 + move.lift)
	else:
		other.begin(FighterState.Act.HIT)
		other.stun = move.hit_stun + (5 if surprised else 0)
		_push(from, to, away * (move.push + other.combo * 6), shot)


## Last tick in which hitting this fighter's move counts as catching it off guard.
func answer_end(i: int) -> int:
	var move: Move = def_move(i)
	return move.startup + move.active


## Still in the move that made this shot, so it may be cancelled into the Super.
func _is_throwing(i: int, shot: ShotState) -> bool:
	return fighters[i].act == FighterState.Act.MOVE and fighters[i].move == shot.move and shot.maker == i


func _earns_power(from: int, shot: ShotState) -> bool:
	if shot != null:
		return shot.with_power == 0 and shot.move != Move.Id.SUPER
	return fighters[from].with_power == 0 and fighters[from].move != Move.Id.SUPER


func _blocks(i: int, move: Move, away: int) -> bool:
	var fighter: FighterState = fighters[i]
	if fighter.y > 0 or not (fighter.is_free() or fighter.act == FighterState.Act.BLOCK):
		return false
	if _walk_direction(fighter) != away:
		return false
	var down: bool = fighter.input & FightInput.DOWN != 0
	match move.level:
		Move.Level.LOW:
			return down
		Move.Level.HIGH:
			return not down
		Move.Level.THROW:
			return false
	return true


func _block(from: int, to: int, move: Move, shot: ShotState, away: int) -> void:
	var other: FighterState = fighters[to]
	if shot == null:
		fighters[from].contact = 2
	other.begin(FighterState.Act.BLOCK)
	other.stun = move.block_stun
	# Blocked specials still hurt a little, but never beat anyone.
	if move.rank >= 4:
		other.health = maxi(1, other.health - move.damage / 10)
	if _earns_power(from, shot):
		_gain(from, 4)
	_gain(to, 6)
	freeze = BLOCK_STOP
	_push(from, to, away * (move.push + 15), shot)
	events.append([Event.BLOCK, from, to])


func _absorb(from: int, to: int, move: Move, shot: ShotState) -> void:
	var other: FighterState = fighters[to]
	other.armor_used += 1
	if shot == null:
		fighters[from].contact = 2
	_hurt(to, from, mini(move.damage / 2, other.health - 1), false)
	other.combo_damage = 0
	freeze = HIT_STOP
	events.append([Event.ARMOR, to])


## The Charkha: whoever hits it is wrapped in thread.
func _catch(from: int, to: int, answer: Move) -> void:
	var fighter: FighterState = fighters[from]
	fighter.combo += 1
	_hurt(from, to, answer.damage, fighters[to].with_power == 0)
	events.append([Event.COUNTER, to, from, answer.damage])
	freeze = HIT_STOP + 6
	if fighter.y > 0:
		_throw_down(fighter, -fighter.face * 40, 80)
	else:
		fighter.begin(FighterState.Act.HIT)
		fighter.stun = 46
		fighter.vx = 0
	# The catcher is ready again well before the thread comes off.
	fighters[to].tick = answer.length() - 6


func _push(from: int, to: int, speed: int, shot: ShotState) -> void:
	var other: FighterState = fighters[to]
	other.vx = speed
	# Against the wall the attacker slides back instead.
	if shot == null and absi(other.x) >= STAGE_HALF - 60 and signi(speed) == signi(other.x) \
			and fighters[from].y == 0:
		fighters[from].x -= speed * 4


func _throw_down(fighter: FighterState, speed: int, lift: int) -> void:
	fighter.begin(FighterState.Act.FALL)
	fighter.vx = speed
	fighter.vy = lift
	fighter.y = maxi(fighter.y, 1)


func _gain(i: int, amount: int) -> void:
	fighters[i].power = POWER_MAX if endless_power else mini(POWER_MAX, fighters[i].power + amount)


func _hurt(to: int, from: int, damage: int, earns: bool) -> void:
	var other: FighterState = fighters[to]
	if earns:
		_gain(from, damage / 7 + 3)
	_gain(to, damage / 9)
	other.combo_damage += damage
	if phase == Phase.FINISH:
		_throw_down(other, fighters[from].face * 80, 110)
		_end_round(from)
		events.append([Event.KNOCK_OUT, to])
		return
	other.health = maxi(1 if practice else 0, other.health - damage)


## Looked at once a step, so that two fighters can beat each other in the same moment.
func _check_knock_out() -> void:
	if phase != Phase.FIGHT or (fighters[0].health > 0 and fighters[1].health > 0):
		return
	if fighters[0].health <= 0 and fighters[1].health <= 0:
		events.append([Event.KNOCK_OUT, 0])
		_end_round(2)
		return
	var best: int = _standing()
	if fighters[best].wins == ROUNDS_TO_WIN - 1:
		shots.clear()
		_enter(Phase.FINISH)
		events.append([Event.FINISH_HIM, best])
		return
	events.append([Event.KNOCK_OUT, 1 - best])
	_end_round(best)


# --- Shots ------------------------------------------------------------------

func _send_shot(i: int, move: Move) -> void:
	var fighter: FighterState = fighters[i]
	var shot: ShotState = ShotState.new()
	shot.owner = i
	shot.maker = i
	shot.move = fighter.move
	shot.with_power = fighter.with_power
	shot.speed = fighter.face * move.shot_speed
	shot.hits = move.shot_hits
	# The crowd comes running from behind its leader.
	shot.x = fighter.x + fighter.face * (-1500 if move.shot == Move.Shot.CROWD else 650)
	shots.append(shot)
	events.append([Event.SHOT, i, move.shot])


func _move_shots() -> void:
	for shot: ShotState in shots:
		shot.age += 1
		# Slower while it is hitting, so that all its hits arrive.
		shot.x += shot.speed / 4 if shot.wait > 0 else shot.speed
		shot.wait = maxi(0, shot.wait - 1)
	if shots.size() == 2 and shots[0].owner != shots[1].owner \
			and shot_box(shots[0]).intersects(shot_box(shots[1])) \
			and shots[0].wait == 0 and shots[1].wait == 0:
		for shot: ShotState in shots:
			shot.hits -= 1
			shot.wait = 6
		events.append([Event.SHOTS_MEET, 0, (shots[0].x + shots[1].x) / 2])
	_drop_used_shots()


func _resolve_shots() -> void:
	for shot: ShotState in shots:
		var to: int = 1 - shot.owner
		if shot.wait > 0 or shot.hits <= 0 or phase not in [Phase.FIGHT, Phase.FINISH] or not _can_be_hit(to):
			continue
		if not shot_box(shot).intersects(body_box(to)):
			continue
		var other: FighterState = fighters[to]
		if other.act == FighterState.Act.MOVE and other.tick >= def_move(to).counter_from \
				and other.tick <= def_move(to).counter_to:
			shot.owner = to
			shot.speed = -shot.speed * 5 / 4
			events.append([Event.REFLECT, to])
			continue
		_strike(shot.owner, to, shot_move(shot), shot)
		shot.hits -= 1
		shot.wait = 9
	_drop_used_shots()


func _drop_used_shots() -> void:
	for k: int in range(shots.size() - 1, -1, -1):
		if shots[k].hits <= 0 or absi(shots[k].x) > STAGE_HALF + 2500:
			shots.remove_at(k)
