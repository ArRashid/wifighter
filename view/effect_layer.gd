class_name FightEffects
extends Node3D
## Everything that flashes, flies and glows in a fight, except what belongs to a special move.
## All parts are made at the start and used again, so that no blow makes the phone wait.

const FLASHES: int = 4
const PUFFS: int = 4
const KICKS: Array[Move.Id] = LimbTrail.KICKS
## Light that a flying thing throws on the fighters: colour and energy.
const SHOT_LIGHTS: Dictionary[Move.Shot, Array] = {
	Move.Shot.WAVE: [Color(1.0, 0.75, 0.35), 1.4], Move.Shot.SALT: [Color(0.8, 0.9, 1.0), 0.6],
	Move.Shot.GOLD: [Color(1.0, 0.72, 0.2), 2.0], Move.Shot.COUGH: [Color(0.6, 1.0, 0.3), 1.1],
	Move.Shot.BOLT: [Color(0.4, 0.7, 1.0), 3.2], Move.Shot.MEDIA: [Color(0.9, 0.95, 1.0), 2.2],
	Move.Shot.BHAKT: [Color(1.0, 0.8, 0.5), 0.8],
}
## Shots without light of their own burn when they were made with power.
const POWER_LIGHT: Array = [Color(1.0, 0.6, 0.2), 1.8]
## Two landings of one fighter follow each other after this many seconds at the earliest.
const PAUSE: float = 0.2
## Pictures at the start in which everything is drawn once, too small or dark to be seen. The graphics
## card prepares it then, and not at the first blow.
const WARM: int = 3

var _flashes: Array[HitFlash] = []
var _puffs: Array[DustPuff] = []
var _trails: Array[LimbTrail] = [LimbTrail.new(), LimbTrail.new()]
var _veil: EffectVeil = EffectVeil.new()
## The first follows the newest flash, the second the newest shot.
var _lights: Array[OmniLight3D] = [OmniLight3D.new(), OmniLight3D.new()]
var _newest: HitFlash
var _cold: int = WARM
var _was_up: Array[bool] = [false, false]
var _quiet: Array[float] = [0.0, 0.0]


func _init() -> void:
	for k: int in FLASHES:
		_flashes.append(HitFlash.new())
		add_child(_flashes[k])
	for k: int in PUFFS:
		_puffs.append(DustPuff.new())
		add_child(_puffs[k])
	for trail: LimbTrail in _trails:
		add_child(trail)
	add_child(_veil)
	for light: OmniLight3D in _lights:
		light.omni_range = 2.2
		light.light_cull_mask = Studio.LAYER_FIGHT
		light.layers = Studio.LAYER_MAIN
		light.light_specular = 0.3
		light.hide()
		add_child(light)


## How a blow looks: by its kind and strength.
static func kind_of(move: Move, id: int, rank: int, surprised: bool) -> HitFlash.Kind:
	if surprised:
		return HitFlash.Kind.COUNTER
	if move != null and move.lift > 0 and rank < 4:
		return HitFlash.Kind.LAUNCH
	if rank >= 4 or (move != null and move.stop > 0):
		return HitFlash.Kind.HEAVY
	return HitFlash.Kind.KICK if id in KICKS else HitFlash.Kind.LIGHT


## Each event comes once, also in a friend battle.
func react(sim: FightSim, event: Array, view: Basis) -> void:
	match event[0]:
		FightSim.Event.HIT:
			var move: Move = _move_of(sim, event[1], event[6])
			_flash(_contact(sim, event[1], event[2], move), kind_of(move, event[6], event[4], event[5] == 1), _way(sim, event[1], event[2]), view,
					0.65 if move != null and move.shot_hits > 1 else 1.0)
		FightSim.Event.THROW:
			_flash(_contact(sim, event[1], 1 - event[1], null), HitFlash.Kind.HEAVY, _way(sim, event[1], 1 - event[1]), view)
		FightSim.Event.COUNTER, FightSim.Event.REFLECT:
			_flash(_contact(sim, 1 - event[1], event[1], null), HitFlash.Kind.COUNTER, _way(sim, event[1], 1 - event[1]), view)
		FightSim.Event.BLOCK:
			_flash(_contact(sim, event[1], event[2], null), HitFlash.Kind.BLOCK, _way(sim, event[1], event[2]), view)
		FightSim.Event.ARMOR:
			_flash(_contact(sim, 1 - event[1], event[1], null), HitFlash.Kind.BLOCK, _way(sim, 1 - event[1], event[1]), view)
		FightSim.Event.SHOTS_MEET:
			_flash(Vector3(event[2] / 1000.0, 0.9, 0.5), HitFlash.Kind.HEAVY, 1.0, view)
		FightSim.Event.DASH:
			var fighter: FighterState = sim.fighters[event[1]]
			var way: float = fighter.face * (1.0 if event[2] == 1 else -1.0)
			_puff(fighter.x / 1000.0 - way * 0.2, DustPuff.Kind.STEP, -way)
		FightSim.Event.JUMP_AFTER:
			_puff(sim.fighters[event[1]].x / 1000.0, DustPuff.Kind.LANDING, 0.0)
		FightSim.Event.LAND:
			_puff(sim.fighters[event[1]].x / 1000.0, DustPuff.Kind.FALL, 0.0)


func show_state(sim: FightSim, fighters: Array[FighterModel], camera: Camera3D, delta: float) -> void:
	for i: int in 2:
		var fighter: FighterState = sim.fighters[i]
		_trails[i].show_state(fighter, sim.def_move(i) if fighter.act == FighterState.Act.MOVE else null, fighters[i].skeleton, sim.freeze > 0)
		_watch_landing(sim, i, delta)
	_veil.show_state(sim, camera)
	_light_up(sim)
	if _cold > 0:
		_cold -= 1
		_warm_up(camera)


func _warm_up(camera: Camera3D) -> void:
	var at: Vector3 = camera.position - camera.basis.z * 3.0
	if _cold == WARM - 1:
		for kind: int in HitFlash.Kind.size():
			_flash(at, kind as HitFlash.Kind, 1.0, camera.basis, 0.002)
		_puffs[0].puff(at.x, DustPuff.Kind.STEP, 1.0)
	_veil.warm_up()
	_trails[0].warm_up(at)
	for light: OmniLight3D in _lights:
		light.position = Vector3(0, 1, 0.5)
		light.light_energy = 0.002
		light.show()


## The rules send no event when somebody comes down on his feet.
func _watch_landing(sim: FightSim, i: int, delta: float) -> void:
	var fighter: FighterState = sim.fighters[i]
	var up: bool = fighter.y > 0
	_quiet[i] -= delta
	if _was_up[i] and not up and _quiet[i] <= 0.0 and fighter.act not in [FighterState.Act.DOWN, FighterState.Act.OUT]:
		_quiet[i] = PAUSE
		var heavy: bool = fighter.act == FighterState.Act.MOVE and Move.is_super(fighter.move)
		_puff(fighter.x / 1000.0, DustPuff.Kind.FALL if heavy else DustPuff.Kind.LANDING, 0.0)
	_was_up[i] = up


func _light_up(sim: FightSim) -> void:
	var flash: float = _newest.strength() if _newest != null else 0.0
	_lights[0].visible = flash > 0.0
	if flash > 0.0:
		_lights[0].position = _newest.position + Vector3(0, 0, 0.5)
		_lights[0].light_color = _newest.color().lerp(Color.WHITE, 0.45)
		_lights[0].light_energy = 0.75 * flash * flash * _newest.size * (HitFlash.LOOKS[_newest.kind][0] as float)
	_lights[1].visible = false
	for shot: ShotState in sim.shots:
		var look: Array = SHOT_LIGHTS.get(sim.shot_move(shot).shot, POWER_LIGHT if shot.with_power == 1 else [])
		if look.is_empty():
			continue
		_lights[1].visible = true
		_lights[1].position = Vector3(shot.x / 1000.0, 1.0, 0.7)
		_lights[1].light_color = look[0]
		# Flickers with the age of the shot.
		_lights[1].light_energy = look[1] * (1.0 + 0.3 * sin(shot.age * 1.9)) * (1.4 if shot.wait > 0 else 1.0)


func _flash(at: Vector3, kind: HitFlash.Kind, way: float, view: Basis, size: float = 1.0) -> void:
	_newest = _flashes.pop_front()
	_flashes.append(_newest)
	_newest.burst(at, kind, way, view, size)


func _puff(x: float, kind: DustPuff.Kind, way: float) -> void:
	var puff: DustPuff = _puffs.pop_front()
	_puffs.append(puff)
	puff.puff(x, kind, way)


func _way(sim: FightSim, from: int, to: int) -> float:
	return 1.0 if sim.fighters[to].x >= sim.fighters[from].x else -1.0


## A shot that was sent back belongs to the other one.
func _move_of(sim: FightSim, from: int, id: int) -> Move:
	for i: int in [from, 1 - from]:
		if sim.defs[i].moves.has(id):
			return sim.defs[i].moves[id]
	return null


## Between them, at the height of the blow.
func _contact(sim: FightSim, from: int, to: int, move: Move) -> Vector3:
	var attacker: FighterState = sim.fighters[from]
	var target: FighterState = sim.fighters[to]
	if move == null and attacker.act == FighterState.Act.MOVE:
		move = _move_of(sim, from, attacker.move)
	var high: float = clampf(move.high / 1000.0, 0.3, 1.4) if move != null else 1.2
	if target.act == FighterState.Act.FALL and target.y > 0 and attacker.y > 0:
		high = 0.9
	return Vector3(target.x / 1000.0 - _way(sim, from, to) * 0.2, target.y / 1000.0 + high, 0.4)
