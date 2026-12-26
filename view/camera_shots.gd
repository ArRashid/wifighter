class_name CameraShots
extends RefCounted
## Which shot belongs to a moment of the fight. Reads only the state, so a fight that jumps back
## in time gets the same picture again. While both can act, the view stays from the side and calm.

const HEIGHT: float = 1.35
## Room for a body in the air, in metres.
const FLYING_HIGH: float = 1.55
## Ticks of the way back from the close-up of a Super; then the fight goes on.
const SUPER_BACK: float = 13.0
const KNOCK_OUT_LONG: int = 58
const INTRO_EACH: int = 42

## Shots of each finisher: first tick, who is seen (0 the winner, 1 the loser, 2 both), then yaw towards
## his face, lift, distance, height of the aim measured from his eyes, and the drift of the distance
## in metres a second. The subtitle covers the lowest quarter, so faces are higher.
const FINISHERS: Dictionary[StringName, Array] = {
	Fighters.MODI: [[0, 2, 12, 2, 4.9, -0.25, -0.25], [58, 0, 34, -5, 2.1, -0.16, -0.12], [118, 1, 24, 5, 2.4, -0.85, -0.15], [178, 2, -10, -3, 4.8, -0.3, -0.35]],
	Fighters.GANDHI: [[0, 2, -12, 8, 5.2, -0.5, -0.3], [62, 0, 22, 2, 2.2, -0.95, -0.15], [124, 1, 26, 3, 2.5, -0.85, -0.15], [186, 2, 8, 12, 5.4, -0.6, 0.2]],
	Fighters.RAHUL: [[0, 2, 10, 0, 4.7, -0.3, -0.3], [44, 0, -20, -2, 1.7, -0.02, -0.2], [98, 0, 14, -4, 3.0, -0.25, 0.1], [140, 1, 20, -6, 3.9, -0.7, 0.0], [196, 2, 8, 2, 4.9, -0.4, -0.2]],
	Fighters.KEJRIWAL: [[0, 0, 26, 2, 3.0, -0.3, -0.3], [66, 2, -10, -2, 4.8, -0.3, -0.2], [164, 0, 30, 0, 1.9, -0.12, -0.1], [206, 1, 22, 4, 2.5, -0.85, -0.2]],
	Fighters.MAMATA: [[0, 0, 28, -6, 2.7, -0.22, -0.2], [60, 2, 10, 0, 4.8, -0.3, -0.2], [120, 0, 34, -3, 2.0, -0.14, -0.1], [168, 1, 18, -5, 3.9, -0.7, 0.0], [214, 2, -8, 3, 5.0, -0.4, -0.1]],
}


## `eyes`: height of the eyes of both fighters, in metres.
static func of(sim: FightSim, eyes: Array[float], calm: bool = false) -> CameraPose:
	var pose: CameraPose = _of(sim, eyes)
	if calm and pose.shot != &"fight":
		_calm(pose, fight(sim, true))
	elif calm:
		pose = fight(sim, true)
	return pose


static func _of(sim: FightSim, eyes: Array[float]) -> CameraPose:
	match sim.phase:
		FightSim.Phase.INTRO:
			return _intro(sim, eyes)
		FightSim.Phase.FINISHER:
			return _finisher(sim, eyes)
	if _is_knock_out(sim):
		return _knock_out(sim)
	if sim.phase == FightSim.Phase.ROUND_END or sim.phase == FightSim.Phase.MATCH_END:
		return _winner(sim, eyes)
	var star: int = star_of(sim)
	return _super(sim, star, eyes) if star >= 0 else fight(sim)


## Without shaking and leaning: a short way towards each shot, slowly and never a jump.
static func _calm(pose: CameraPose, plain: CameraPose) -> void:
	var goes: bool = pose.shot in [&"super", &"winner"] or pose.shot.begins_with("finisher")
	pose.toward(plain, 0.55 if goes else 1.0)
	pose.yaw = 0.0
	pose.roll = 0.0
	pose.lift = maxf(pose.lift, -2.0)
	pose.cut = false
	pose.exact = false
	pose.speed = 4.0


## Who begins a Super while the world stands still, or -1.
static func star_of(sim: FightSim) -> int:
	for i: int in 2:
		var fighter: FighterState = sim.fighters[i]
		if fighter.act == FighterState.Act.MOVE and Move.is_super(fighter.move) and sim.freeze > 0 and fighter.tick <= 1:
			return i
	return -1


## The blow that holds the world right now: its move, with the way it goes; null for none.
static func blow_of(sim: FightSim) -> Array:
	if sim.freeze <= 0:
		return []
	for shot: ShotState in sim.shots:
		if shot.wait == 9:
			return [sim.shot_move(shot), signi(shot.speed)]
	for i: int in 2:
		var fighter: FighterState = sim.fighters[i]
		if fighter.act == FighterState.Act.MOVE and fighter.contact == 1 and sim.defs[i].moves.has(fighter.move):
			return [sim.def_move(i), fighter.face]
	return []


static func is_heavy(move: Move) -> bool:
	return move.rank >= 4 or move.stop > 0 or move.lift > 0


# --- The fight itself -------------------------------------------------------

## From the side, both in the picture. Small gestures only: closer on a blow, along with a dash,
## from below when somebody flies.
static func fight(sim: FightSim, calm: bool = false) -> CameraPose:
	var pose: CameraPose = CameraPose.new()
	var a: FighterState = sim.fighters[0]
	var b: FighterState = sim.fighters[1]
	var apart: float = absf(a.x - b.x) / 1000.0
	var high: float = 0.0
	for i: int in 2:
		if not sim.is_away(i):
			high = maxf(high, _top_of_flight(sim.fighters[i]))
	# The floor may leave the picture while both are in the air.
	var low: float = minf(a.y, b.y) / 1000.0 * 0.7
	pose.aim = Vector3((a.x + b.x) / 2000.0, maxf(HEIGHT, (high + low + FLYING_HIGH) * 0.5), 0)
	pose.far = clampf(4.5 + apart * 0.95, 5.45, 10.0) + (high - low) * 0.35
	if calm:
		return pose
	if sim.phase == FightSim.Phase.FINISH:
		pose.far -= 0.45
		pose.lift = -3.0
	for i: int in 2:
		var fighter: FighterState = sim.fighters[i]
		if fighter.act == FighterState.Act.DASH:
			pose.aim.x += signf(fighter.vx) * 0.28
			pose.yaw -= signf(fighter.vx) * 2.5
			pose.speed = 9.0
		elif fighter.act == FighterState.Act.MOVE and fighter.move in [Move.Id.DASH_KICK, Move.Id.DASH_PUNCH] and fighter.contact == 0:
			pose.aim.x += fighter.face * 0.2
			pose.yaw -= fighter.face * 3.5
			pose.speed = 9.0
		if _is_launched(sim, i):
			# From below, so that the flight looks high.
			pose.lift = -6.5
			pose.yaw += sim.fighters[1 - i].face * 3.0
			pose.speed = 10.0
	var blow: Array = blow_of(sim)
	if not blow.is_empty():
		var hard: bool = is_heavy(blow[0])
		pose.far -= 0.75 if hard else 0.22
		pose.aim.y -= 0.12 if hard else 0.02
		pose.yaw += blow[1] * (4.0 if hard else 1.0)
		pose.roll = blow[1] * (2.4 if hard else 0.5)
		pose.lift -= 2.5 if hard else 0.0
		pose.speed = 17.0 if hard else 12.0
	return pose


## Metres above the floor he is going to reach, so that the camera is there in time.
static func _top_of_flight(fighter: FighterState) -> float:
	var more: float = fighter.vy * fighter.vy / (2.0 * FightSim.GRAVITY) if fighter.vy > 0 else 0.0
	return (fighter.y + more) / 1000.0


## Thrown up by a blow, or just being hit by an uppercut.
static func _is_launched(sim: FightSim, i: int) -> bool:
	var fighter: FighterState = sim.fighters[i]
	if sim.phase != FightSim.Phase.FIGHT or fighter.act != FighterState.Act.FALL or fighter.juggle == 0:
		return false
	return fighter.y > 250 and _top_of_flight(fighter) > 0.9


# --- Shots while nobody can act ---------------------------------------------

## Half around him from the front, closer and closer, then back to the side before the fight goes on.
static func _super(sim: FightSim, i: int, eyes: Array[float]) -> CameraPose:
	var time: float = FightSim.SUPER_STOP - sim.freeze
	var star: FighterState = sim.fighters[i]
	var pose: CameraPose = CameraPose.new()
	pose.shot = &"super"
	pose.cut = true
	pose.exact = true
	pose.aim = Vector3(star.x / 1000.0 + star.face * 0.12, eyes[i] - 0.06, 0.0)
	var way: float = time / (FightSim.SUPER_STOP - SUPER_BACK)
	pose.yaw = star.face * lerpf(10.0, 36.0, ease(minf(way, 1.0), 0.55))
	pose.lift = lerpf(-13.0, -7.0, minf(way, 1.0))
	pose.far = lerpf(3.3, 2.35, ease(minf(way, 1.0), 0.4))
	pose.roll = star.face * lerpf(5.0, 2.0, minf(way, 1.0))
	pose.fov = 36.0
	var back: float = smoothstep(0.0, 1.0, (time - (FightSim.SUPER_STOP - SUPER_BACK)) / SUPER_BACK)
	return pose.toward(fight(sim), back)


## The moment after somebody was beaten.
static func _is_knock_out(sim: FightSim) -> bool:
	if sim.fighters[0].health > 0 and sim.fighters[1].health > 0:
		return false
	if sim.phase == FightSim.Phase.FINISH:
		return sim.phase_tick < 1 and sim.freeze > 0 # The winner may act right after it.
	if sim.phase != FightSim.Phase.ROUND_END or sim.phase_tick >= KNOCK_OUT_LONG:
		return false
	# After a finisher he kneels or lies already.
	return sim.fighters.any(func(f: FighterState) -> bool: return f.act == FighterState.Act.FALL or (f.act == FighterState.Act.OUT and f.tick < KNOCK_OUT_LONG))


## Close to the floor beside them; the beaten one flies through the picture.
static func _knock_out(sim: FightSim) -> CameraPose:
	var a: FighterState = sim.fighters[0]
	var b: FighterState = sim.fighters[1]
	var loser: FighterState = a if a.health <= 0 else b
	var best: FighterState = b if loser == a else a
	var way: float = 1.0 if loser.x >= best.x else -1.0
	var apart: float = absf(a.x - b.x) / 1000.0
	var held: float = clampf(1.0 - sim.freeze / float(FightSim.KNOCK_OUT_STOP), 0.0, 1.0) if sim.phase_tick < 1 else 1.0
	var pose: CameraPose = CameraPose.new()
	pose.shot = &"knock_out"
	pose.cut = true
	pose.exact = sim.phase_tick < 1
	pose.speed = 6.0
	pose.aim = Vector3(lerpf(best.x, loser.x, 0.6) / 1000.0, 1.5 + _top_of_flight(loser) * 0.12, 0.0)
	pose.yaw = -way * lerpf(30.0, 22.0, held)
	pose.lift = -14.0
	pose.far = clampf(3.2 + apart * 0.95, 3.9, 7.0) - held * 0.45
	pose.roll = way * lerpf(7.0, 4.5, held)
	pose.fov = 42.0
	if sim.phase_tick >= 1:
		pose.roll = way * 2.0
		pose.far += 0.7
		pose.aim.y -= 0.2
	return pose


static func _winner(sim: FightSim, eyes: Array[float]) -> CameraPose:
	var pose: CameraPose = CameraPose.new()
	pose.shot = &"winner"
	pose.speed = 3.2
	var best: int = _best(sim)
	if best < 0:
		pose = fight(sim)
		pose.shot = &"winner"
		pose.speed = 3.0
		return pose
	var time: float = sim.phase_tick + (FightSim.ROUND_END_TICKS if sim.phase == FightSim.Phase.MATCH_END else 0)
	var fighter: FighterState = sim.fighters[best]
	pose.aim = Vector3(fighter.x / 1000.0 + fighter.face * 0.25, eyes[best] - 0.42, 0)
	pose.yaw = fighter.face * minf(16.0 + time * 0.09, 40.0)
	pose.lift = -7.0
	pose.far = 3.7 - minf(time * 0.003, 0.6)
	return pose


static func _best(sim: FightSim) -> int:
	if sim.phase == FightSim.Phase.MATCH_END:
		return sim.winner if sim.winner < 2 else -1
	var first: int = sim.fighters[0].health
	var second: int = sim.fighters[1].health
	return -1 if first == second else (0 if first > second else 1)


## First round: one after the other, then both. Later rounds: down from above.
static func _intro(sim: FightSim, eyes: Array[float]) -> CameraPose:
	var time: int = sim.phase_tick
	var last: CameraPose = fight(sim)
	if sim.round_number > 1:
		var pose: CameraPose = CameraPose.new().toward(last, 1.0)
		var left: float = 1.0 - smoothstep(0.0, 75.0, time)
		pose.shot = &"intro_later"
		pose.cut = true
		pose.exact = true
		pose.far += 3.0 * left
		pose.lift = 16.0 * left
		pose.yaw = (-16.0 if sim.round_number % 2 == 0 else 16.0) * left
		return pose
	var i: int = 0 if time < INTRO_EACH else 1
	var part: float = clampf((time - i * INTRO_EACH) / float(INTRO_EACH), 0.0, 1.0)
	var fighter: FighterState = sim.fighters[i]
	var pose: CameraPose = CameraPose.new()
	pose.shot = &"intro_first" if i == 0 else &"intro_second"
	pose.cut = true
	pose.exact = true
	# Up from the feet to the face, while the camera goes along.
	pose.aim = Vector3(fighter.x / 1000.0 + fighter.face * lerpf(0.12, -0.3, part), eyes[i] - lerpf(0.55, -0.04, ease(part, 0.4)), 0)
	pose.yaw = fighter.face * lerpf(30.0, 19.0, part)
	pose.lift = lerpf(-11.0, -5.0, part)
	pose.far = lerpf(3.0, 2.45, ease(part, 0.6))
	return pose.toward(last, smoothstep(0.0, 1.0, (time - INTRO_EACH * 2.0 + 6.0) / 20.0) if i == 1 else 0.0)


static func _finisher(sim: FightSim, eyes: Array[float]) -> CameraPose:
	var best: int = 0 if sim.fighters[0].act == FighterState.Act.WIN else 1
	var rows: Array = FINISHERS.get(sim.defs[best].id, FINISHERS[Fighters.MODI])
	var row: Array = rows[0]
	for next: Array in rows:
		if sim.phase_tick >= next[0]:
			row = next
	var pose: CameraPose = CameraPose.new()
	pose.shot = StringName("finisher_%d" % row[0])
	pose.cut = row[0] > 0
	pose.speed = 5.0
	var a: FighterState = sim.fighters[best]
	var b: FighterState = sim.fighters[1 - best]
	var both: bool = row[1] == 2
	var who: FighterState = b if row[1] == 1 else a
	var x: float = (a.x + b.x) / 2.0 if both else who.x + who.face * 180.0
	pose.aim = Vector3(x / 1000.0, eyes[1 - best if row[1] == 1 else best] + row[5], 0)
	pose.yaw = who.face * row[2]
	pose.lift = row[3]
	pose.far = row[4] + row[6] * (sim.phase_tick - row[0]) / 60.0
	if both:
		pose.far += maxf(0.0, absf(a.x - b.x) / 1000.0 - 1.2) * 0.9
	return pose
