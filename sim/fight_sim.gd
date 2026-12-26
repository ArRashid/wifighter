class_name FightSim
extends RefCounted
## The rules of a fight. The same inputs always give the same fight on every device,
## because it uses whole numbers only, no engine physics, no clock and no chance.
## It draws nothing: the view reads its state and the `events` of the last step.

enum Phase { INTRO, FIGHT, FINISH, FINISHER, ROUND_END, MATCH_END }
enum Event {
	ROUND, FIGHT, SWING, HIT, BLOCK, ARMOR, COUNTER, REFLECT, GRAB, THROW, ESCAPE, SHOT,
	SHOTS_MEET, SUPER, POWER, LAND, KNOCK_OUT, FINISH_HIM, FINISHER, ROUND_WON, TIME_UP, MATCH_WON,
	DASH, JUMP_AFTER, LOCKED,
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

## Two presses of a direction within this time are a dash; the wish lasts for some ticks.
const TAP_TICKS: int = 13
const WISH_TICKS: int = 6
const DASH_TICKS: int = 13
## From this tick on a dash forward can become an attack or a jump.
const DASH_FREE: int = 4
const DASH_JUMP_DRIFT: int = 88

const BUFFER_TICKS: int = 9
## A direction this shortly after Special still changes which special it is.
const LATE_WAY_TICKS: int = 3
const HIT_STOP: int = 8
const BLOCK_STOP: int = 6
## The blow that ends a round is held longer.
const KNOCK_OUT_STOP: int = 26
const SUPER_STOP: int = 45
## A touched move can be cancelled for this long after its hitting part.
const CANCEL_TICKS: int = 12
## Each of the three bars is full here.
const BAR_FULL: int = 100
## So full are the bars when a match begins: every power has to be earned.
const BAR_START: int = 0
## A blow this soon after the last one keeps up the pressure; a hit this soon after a block is an answer.
const PRESSURE_TICKS: int = 100
const PUNISH_TICKS: int = 60
## The bar is spent at this tick of the move, when the direction can no longer change.
const SPEND_TICK: int = LATE_WAY_TICKS + 1
## A strong move speeds up in the picture from here on.
const POWER_TICK: int = 10
const HOLD_TICKS: int = 28
const ESCAPE_TICKS: int = 14
## Block pressed this shortly before the blow is a perfect block; after letting go it needs a rest,
## so that hammering the button does not help.
const PERFECT_TICKS: int = 8
const PERFECT_REST: int = 22
const PERFECT_STUN: int = 4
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
	for fighter: FighterState in fighters:
		for k: int in 3:
			fighter.set_bar(k, BAR_START)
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
	_run_bars()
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


## A move by its id. A shot that was sent back belongs to one fighter but is a move of the other.
func known_move(i: int, id: int) -> Move:
	return defs[i].moves[id] if defs[i].moves.has(id) else defs[1 - i].moves[id]


enum Danger { NONE, BLOCK, GRAB, RUN_GRAB, HELD }

## A blow this quick cannot be answered by anyone who waits for a warning.
const WARN_FROM: int = 9
const WARN_SHOT_TICKS: int = 45


## What fighter i should defend against now. The screen shows it; the computer does not use it.
func danger_for(i: int) -> Danger:
	var fighter: FighterState = fighters[i]
	var other: FighterState = fighters[1 - i]
	if fighter.act == FighterState.Act.HELD:
		return Danger.HELD if other.hold_move == Move.Id.GRAB and other.tick <= ESCAPE_TICKS else Danger.NONE
	if phase != Phase.FIGHT or fighter.y > 0 or not (fighter.is_free() or fighter.act == FighterState.Act.BLOCK):
		return Danger.NONE
	for shot: ShotState in shots:
		var way: int = (fighter.x - shot.x) * signi(shot.speed)
		if shot.owner != i and shot.hits > 0 and way > -900 and way < absi(shot.speed) * WARN_SHOT_TICKS:
			return Danger.BLOCK
	if other.act != FighterState.Act.MOVE or other.contact != 0:
		return Danger.NONE
	var move: Move = def_move(1 - i)
	if move.shot != Move.Shot.NONE or other.tick > move.startup + move.active:
		return Danger.NONE
	if move.landing:
		return Danger.BLOCK
	var far: int = move.reach + move.rush * (move.startup + move.active - other.tick) + defs[i].half_width + 150
	if absi(other.x - fighter.x) > far:
		return Danger.NONE
	if move.level == Move.Level.THROW:
		return Danger.RUN_GRAB if move.rush > 0 else Danger.GRAB
	return Danger.BLOCK if move.startup >= WARN_FROM else Danger.NONE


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
		for k: int in 3:
			fresh.set_bar(k, fighters[i].bar(k))
			fresh.set_used(k, fighters[i].is_used(k))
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
	var before: int = fighter.input
	var fresh: int = input & ~before & FightInput.BUTTONS
	fighter.input = input
	# A press made while a hit freezes everything waits for the end of it.
	if freeze == 0:
		fighter.buffer_age += 1
	if fighter.buffer_age > BUFFER_TICKS:
		fighter.buffer = 0
	_read_taps(fighter, input & ~before)
	_read_guard(fighter, input)
	for button: int in FightInput.PRIORITY:
		if fresh & button:
			fighter.buffer = button
			fighter.buffer_way = input & FightInput.WAYS & ~FightInput.UP
			fighter.buffer_age = 0
			break


func _read_guard(fighter: FighterState, input: int) -> void:
	if input & FightInput.BLOCK == 0:
		if fighter.guard_age > 0:
			fighter.guard_age = -PERFECT_REST
		elif freeze == 0:
			fighter.guard_age = mini(fighter.guard_age + 1, 0)
	elif fighter.guard_age < 0:
		fighter.guard_age = 99
	elif freeze == 0 or fighter.guard_age == 0:
		fighter.guard_age = mini(fighter.guard_age + 1, 99)


func _read_taps(fighter: FighterState, pressed: int) -> void:
	if freeze == 0:
		fighter.tap_age = mini(fighter.tap_age + 1, 99)
	if fighter.tap_age > WISH_TICKS:
		fighter.dash = 0
	var way: int = int(pressed & FightInput.RIGHT != 0) - int(pressed & FightInput.LEFT != 0)
	if pressed & FightInput.DASH:
		fighter.dash = _walk_direction(fighter) if _walk_direction(fighter) != 0 else fighter.face
		fighter.tap = 0
		fighter.tap_age = 0
		return
	if way == 0:
		return
	if fighter.tap == way and fighter.tap_age <= TAP_TICKS:
		fighter.dash = way
		fighter.tap = 0
	else:
		fighter.tap = way
	fighter.tap_age = 0


func _control(i: int) -> void:
	var fighter: FighterState = fighters[i]
	if fighter.is_free():
		_look_at_other(i)
		if _start_from_buffer(i, 0):
			return
		if fighter.dash != 0 and phase != Phase.ROUND_END and fighter.input & (FightInput.UP | FightInput.DOWN) == 0:
			_start_dash(i)
			return
		var walk: int = _walk_direction(fighter)
		if phase == Phase.ROUND_END:
			_stand(fighter, FighterState.Act.IDLE)
		elif fighter.input & FightInput.BLOCK:
			_stand(fighter, FighterState.Act.GUARD)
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
	elif fighter.act == FighterState.Act.DASH:
		if fighter.tick < DASH_FREE or not _dashes_forward(fighter) or _start_from_buffer(i, 0):
			return
		if fighter.input & FightInput.UP:
			fighter.begin(FighterState.Act.JUMP_START)
			fighter.vx = fighter.face * DASH_JUMP_DRIFT
	elif fighter.act == FighterState.Act.AIR and fighter.air_used == 0:
		if fighter.buffer == FightInput.PUNCH:
			_start_move(i, Move.Id.AIR_PUNCH)
		elif fighter.buffer == FightInput.KICK:
			_start_move(i, Move.Id.AIR_KICK)
	elif fighter.act == FighterState.Act.MOVE and fighter.move == Move.Id.AIR_PUNCH and fighter.contact == 1:
		if fighter.buffer == FightInput.KICK:
			_start_move(i, Move.Id.AIR_KICK)
	elif fighter.act == FighterState.Act.MOVE and fighter.move == Move.Id.SPECIAL and fighter.tick <= LATE_WAY_TICKS:
		_correct_special(i)
	elif fighter.act == FighterState.Act.MOVE and fighter.contact != 0 and fighter.y == 0:
		var move: Move = def_move(i)
		if move.shot != Move.Shot.NONE or fighter.tick <= move.startup + move.active + CANCEL_TICKS:
			if not _start_from_buffer(i, move.rank) and move.jump_after and fighter.contact == 1 \
					and fighter.input & FightInput.UP:
				fighter.begin(FighterState.Act.JUMP_START)
				fighter.vx = fighter.face * JUMP_DRIFT
				events.append([Event.JUMP_AFTER, i])


## Thumbs are not exact: the direction may arrive just after the button.
func _correct_special(i: int) -> void:
	var fighter: FighterState = fighters[i]
	if fighter.input & FightInput.WAYS == 0 or fighter.input & FightInput.SPECIAL == 0:
		return
	fighter.buffer = FightInput.SPECIAL
	fighter.buffer_way = fighter.input & FightInput.WAYS
	var id: Move.Id = _wanted_move(i)
	fighter.buffer = 0
	if id == Move.Id.SPECIAL or not is_ready(i, id) or (defs[i].moves[id].shot != Move.Shot.NONE and _has_shot(i)):
		return
	_start_move(i, id)


func _start_dash(i: int) -> void:
	var fighter: FighterState = fighters[i]
	var way: int = fighter.dash
	fighter.dash = 0
	fighter.begin(FighterState.Act.DASH)
	fighter.vx = way * (defs[i].walk * 2 + 15 if way == fighter.face else defs[i].walk_back * 2 + 8)
	if way == fighter.face:
		_fill(i, PowerBar.Source.RUN, 28)
		_fill(i, PowerBar.Source.CHARGE, 14)
	events.append([Event.DASH, i, int(way == fighter.face)])


func _dashes_forward(fighter: FighterState) -> bool:
	return signi(fighter.vx) == fighter.face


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
	var id: Move.Id = _wanted_move(i)
	if id == Move.Id.NONE:
		return false
	var rank: int = defs[i].moves[id].rank
	var follows: bool = id == Move.Id.KICK_2
	if above > 0 and ((rank <= above and not follows) or id == Move.Id.GRAB):
		return false
	if Move.is_super(id) and (not super_ready(i) or phase != Phase.FIGHT):
		return false
	if not is_ready(i, id):
		_wait_for_bar(i, id)
		return false
	if defs[i].moves[id].shot != Move.Shot.NONE and not Move.is_super(id) and _has_shot(i):
		return false
	_start_move(i, id)
	return true


## The buttons as a move. Powers that only some fighters have fall back to the usual one.
func _wanted_move(i: int) -> Move.Id:
	var fighter: FighterState = fighters[i]
	# What was held at the press counts, even if a hit froze everything since.
	var held: int = fighter.buffer_way if fighter.buffer_way != 0 else fighter.input
	var down: bool = held & FightInput.DOWN != 0
	match fighter.buffer:
		FightInput.PUNCH:
			if fighter.act == FighterState.Act.MOVE and fighter.move in [Move.Id.PUNCH, Move.Id.LOW_PUNCH]:
				return Move.Id.PUNCH_2
			if fighter.act == FighterState.Act.MOVE and fighter.move in [Move.Id.PUNCH_2, Move.Id.DASH_PUNCH]:
				return Move.Id.PUNCH_3
			if fighter.act == FighterState.Act.DASH and not down:
				return Move.Id.DASH_PUNCH
			return Move.Id.LOW_PUNCH if down else Move.Id.PUNCH
		FightInput.KICK:
			if fighter.act == FighterState.Act.MOVE and fighter.move == Move.Id.KICK:
				return Move.Id.KICK_2
			if fighter.act == FighterState.Act.DASH and not down:
				return Move.Id.DASH_KICK
			return Move.Id.LOW_KICK if down else Move.Id.KICK
		FightInput.GRAB:
			return Move.Id.GRAB
		FightInput.SPECIAL:
			return special_of(i, held)
		FightInput.SUPER:
			return Move.Id.SUPER
	return Move.Id.NONE


## Which special fighter i does with these directions held; the touch buttons show its name.
func special_of(i: int, held: int) -> Move.Id:
	var ahead: int = (int(held & FightInput.RIGHT != 0) - int(held & FightInput.LEFT != 0)) * fighters[i].face
	if held & FightInput.DOWN:
		return Move.Id.SPECIAL_DOWN
	if ahead < 0 and defs[i].moves.has(Move.Id.SPECIAL_CROWD) and is_ready(i, Move.Id.SPECIAL_CROWD):
		return Move.Id.SPECIAL_CROWD
	if ahead < 0 and defs[i].moves.has(Move.Id.SPECIAL_BACK):
		return Move.Id.SPECIAL_BACK
	return Move.Id.SPECIAL_FORWARD if ahead > 0 else Move.Id.SPECIAL


## A move with a bar works only while that bar is full.
func is_ready(i: int, id: int) -> bool:
	var bar: int = defs[i].bar_of(id)
	return bar < 0 or fighters[i].bar(bar) >= BAR_FULL


## Every bar is full, or was used since the last Super.
func super_ready(i: int) -> bool:
	for k: int in 3:
		if not fighters[i].is_used(k) and fighters[i].bar(k) < BAR_FULL:
			return false
	return true


## The direction may still arrive and change the move; then the press is lost.
func _wait_for_bar(i: int, id: int) -> void:
	var fighter: FighterState = fighters[i]
	if fighter.buffer_age < LATE_WAY_TICKS:
		if fighter.input & FightInput.SPECIAL and fighter.input & FightInput.WAYS & ~FightInput.UP:
			fighter.buffer_way = fighter.input & FightInput.WAYS & ~FightInput.UP
		return
	fighter.buffer = 0
	events.append([Event.LOCKED, i, defs[i].bar_of(id)])


func _start_move(i: int, id: Move.Id) -> void:
	var fighter: FighterState = fighters[i]
	if Move.is_super(id) and fighter.act == FighterState.Act.MOVE and fighter.contact == 1:
		_shock(1 - i, defs[i].moves[id])
	if fighter.y == 0:
		_look_at_other(i)
		fighter.vx = 0
	else:
		fighter.air_used = 1
	fighter.begin(FighterState.Act.MOVE)
	fighter.move = id
	fighter.with_power = int(defs[i].bar_of(id) >= 0)
	fighter.contact = 0
	fighter.armor_used = 0
	fighter.buffer = 0
	if Move.is_super(id):
		if not endless_power:
			for k: int in 3:
				fighter.set_bar(k, 0)
				fighter.set_used(k, false)
		freeze = SUPER_STOP
		events.append([Event.SUPER, i, id])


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
		FighterState.Act.DASH:
			fighter.x += fighter.vx
			if fighter.tick >= DASH_TICKS:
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
	if fighter.tick == SPEND_TICK and fighter.with_power == 1:
		var bar: int = defs[i].bar_of(fighter.move)
		fighter.set_bar(bar, BAR_FULL if endless_power else 0)
		fighter.set_used(bar, true)
		events.append([Event.POWER, i, fighter.move])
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
	_hurt(1 - i, move.damage)
	_learn(i, 1 - i, fighter.hold_move, move.damage)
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
		var steady: bool = other.is_free() or other.act in [FighterState.Act.MOVE, FighterState.Act.DASH]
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
	_hurt(to, damage)
	if _earns(from, shot):
		_learn(from, to, fighter.move if shot == null else shot.move, damage)
	freeze = HIT_STOP + (4 if move.rank >= 4 else 0) + move.stop
	events.append([Event.HIT, from, to, damage, move.rank, int(surprised), fighter.move if shot == null else shot.move])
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


## Strong moves and Supers do not fill the bars again by themselves.
func _earns(from: int, shot: ShotState) -> bool:
	if shot != null:
		return shot.with_power == 0 and not Move.is_super(shot.move)
	return fighters[from].with_power == 0 and not Move.is_super(fighters[from].move)


func _blocks(i: int, move: Move, away: int) -> bool:
	var fighter: FighterState = fighters[i]
	if fighter.y > 0 or not (fighter.is_free() or fighter.act == FighterState.Act.BLOCK):
		return false
	if fighter.input & FightInput.BLOCK:
		return move.level != Move.Level.THROW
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
	if other.input & FightInput.BLOCK:
		if other.guard_age > 0 and other.guard_age <= PERFECT_TICKS:
			_block_perfectly(from, to, move)
			return
		_fill(to, PowerBar.Source.BLOCK, 54)
	else:
		# Reading high and low with the stick is worth more than holding a button.
		_fill(to, PowerBar.Source.BLOCK, 60)
	_fill(to, PowerBar.Source.HURT, 5)
	other.guard_end = 0
	# Blocked specials still hurt a little, but never beat anyone.
	if move.rank >= 4:
		other.health = maxi(1, other.health - move.damage / 10)
	if _earns(from, shot):
		_press_on(from, 24)
	freeze = BLOCK_STOP
	_push(from, to, away * (move.push + 15), shot)
	events.append([Event.BLOCK, from, to, move.rank, 0])


## No harm, no push, and ready to strike back at once.
func _block_perfectly(from: int, to: int, move: Move) -> void:
	fighters[to].stun = PERFECT_STUN
	fighters[to].vx = 0
	_fill(to, PowerBar.Source.BLOCK, 67)
	_fill(to, PowerBar.Source.PUNISH, 25)
	fighters[to].guard_end = 0
	freeze = BLOCK_STOP + 4
	events.append([Event.BLOCK, from, to, move.rank, 1])


func _absorb(from: int, to: int, move: Move, shot: ShotState) -> void:
	var other: FighterState = fighters[to]
	other.armor_used += 1
	if shot == null:
		fighters[from].contact = 2
	_hurt(to, mini(move.damage / 2, other.health - 1))
	other.combo_damage = 0
	freeze = HIT_STOP
	events.append([Event.ARMOR, to])


## The Charkha: whoever hits it is wrapped in thread.
func _catch(from: int, to: int, answer: Move) -> void:
	var fighter: FighterState = fighters[from]
	fighter.combo += 1
	_hurt(from, answer.damage)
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


# --- The three small bars ----------------------------------------------------

## Everything ready; for practice, the lesson and tests.
func fill_bars(i: int) -> void:
	for k: int in 3:
		fighters[i].set_bar(k, BAR_FULL)


func _run_bars() -> void:
	if phase != Phase.FIGHT:
		return
	for i: int in 2:
		var fighter: FighterState = fighters[i]
		fighter.attack_age = mini(999, fighter.attack_age + 1)
		fighter.guard_end = mini(999, fighter.guard_end + 1)
		if tick % 7 == 0:
			_fill(i, PowerBar.Source.TIME, 1)
			if fighter.act == FighterState.Act.GUARD:
				_fill(i, PowerBar.Source.BLOCK, 1)
			if fighter.act == FighterState.Act.WALK and _walk_direction(fighter) == fighter.face:
				_fill(i, PowerBar.Source.RUN, 5)
		if endless_power:
			fill_bars(i)


## Fills those bars of fighter i that live from this.
func _fill(i: int, source: PowerBar.Source, points: int) -> void:
	for k: int in 3:
		if defs[i].bars[k].source == source:
			fighters[i].set_bar(k, mini(BAR_FULL, fighters[i].bar(k) + maxi(1, points * defs[i].bars[k].rate / 100)))


## Every nature sees a landed blow in its own way.
func _learn(from: int, to: int, id: int, damage: int) -> void:
	_fill(from, PowerBar.Source.HIT, damage / 4 + 14)
	_press_on(from, 34)
	_fill(from, PowerBar.Source.COMBO, 12 + 10 * mini(fighters[to].combo, 5))
	_fill(from, PowerBar.Source.PUNISH, 75 if fighters[from].guard_end <= PUNISH_TICKS else 16)
	if id in [Move.Id.KICK, Move.Id.KICK_2, Move.Id.LOW_KICK, Move.Id.AIR_KICK, Move.Id.DASH_KICK]:
		_fill(from, PowerBar.Source.KICK, 55)
		_fill(from, PowerBar.Source.LOW, 55)
	elif id == Move.Id.LOW_PUNCH:
		_fill(from, PowerBar.Source.LOW, 45)
	_fill(from, PowerBar.Source.CHARGE, 50 if id in [Move.Id.DASH_KICK, Move.Id.DASH_PUNCH] else 12)


## A blow that touched, blocked or not.
func _press_on(i: int, points: int) -> void:
	_fill(i, PowerBar.Source.PRESSURE, points if fighters[i].attack_age <= PRESSURE_TICKS else points / 3)
	fighters[i].attack_age = 0


func _hurt(to: int, damage: int) -> void:
	var other: FighterState = fighters[to]
	# Again and again: every further blow in a row makes it grow faster.
	_fill(to, PowerBar.Source.HURT, damage / 6 + 4 + 3 * mini(other.combo, 4))
	other.combo_damage += damage
	if phase == Phase.FINISH:
		_throw_down(other, fighters[1 - to].face * 80, 110)
		_end_round(1 - to)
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
	freeze = maxi(freeze, KNOCK_OUT_STOP)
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
	shot.x = fighter.x + fighter.face * (-1500 if move.is_crowd() else 650)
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
