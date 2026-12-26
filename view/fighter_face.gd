class_name FighterFace
extends RefCounted
## The face of a fighter: blend shapes that follow the state of the fight. Models without them are left alone.

const SHAPES: Array[StringName] = [&"blink", &"mouth_open", &"smile", &"angry", &"pain", &"wink"]
## A model may have a shape for one eye. Without it a wink closes both.
const WINKS: Array[StringName] = [&"wink", &"wink_l", &"wink_r", &"blink_l", &"blink_r", &"blink_left", &"blink_right"]
## How fast a face changes, in full changes a second. Pain comes at once and goes slowly.
const QUICK: float = 14.0
const SLOW: float = 5.0

var _places: Array[Array] = []
var _can_wink: bool = false
var _now: Dictionary[StringName, float] = {}
var _want: Dictionary[StringName, float] = {}
## Seconds of the words being spoken now, and how long they last.
var _spoken: float = 0.0
var _speech: float = 0.0


func _init(skeleton: Skeleton3D) -> void:
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for shape: StringName in SHAPES:
			for name: StringName in (WINKS if shape == &"wink" else [shape] as Array[StringName]):
				var at: int = mesh.find_blend_shape_by_name(name)
				if at >= 0:
					_places.append([mesh, at, shape])
					_can_wink = _can_wink or shape == &"wink"
					break
	for shape: StringName in SHAPES:
		_now[shape] = 0.0


func has_face() -> bool:
	return not _places.is_empty()


## What is shown now; read by tests.
func value(shape: StringName) -> float:
	return _now[shape]


## The mouth moves with a voice clip of this length.
func talk(seconds: float) -> void:
	_spoken = 0.0
	_speech = seconds


func show_state(sim: FightSim, i: int, clip: StringName, time: float, delta: float) -> void:
	if _places.is_empty():
		return
	_want = wanted(sim, i, clip, time)
	if not _can_wink and _want.has(&"wink"):
		_want[&"blink"] = maxf(_want.get(&"blink", 0.0), _want[&"wink"])
	if _spoken < _speech:
		_spoken += delta
		_want[&"mouth_open"] = maxf(0.5 * _want.get(&"mouth_open", 0.0), _syllables(_spoken))
	for shape: StringName in SHAPES:
		var aim: float = clampf(_want.get(shape, 0.0), 0.0, 1.0)
		var speed: float = QUICK if aim > _now[shape] or shape in [&"blink", &"mouth_open"] else SLOW
		_now[shape] = move_toward(_now[shape], aim, speed * delta)
	for place: Array in _places:
		(place[0] as MeshInstance3D).set_blend_shape_value(place[1], _now[place[2]])


## Everything here comes from the state of the fight.
static func wanted(sim: FightSim, i: int, clip: StringName, time: float) -> Dictionary[StringName, float]:
	var fighter: FighterState = sim.fighters[i]
	var face: Dictionary[StringName, float] = {}
	match fighter.act:
		FighterState.Act.MOVE:
			face = _attack(sim, i)
		FighterState.Act.HOLDING:
			face[&"smile" if fighter.hold_move == Move.Id.SPECIAL_FORWARD else &"angry"] = 1.0
		FighterState.Act.HELD:
			face = {&"pain": 0.85, &"mouth_open": 0.3 + 0.15 * sin(fighter.tick * 0.8)}
		FighterState.Act.BLOCK, FighterState.Act.GUARD:
			face = {&"angry": 0.6, &"pain": 0.25}
		FighterState.Act.HIT:
			face = {&"pain": 1.0, &"mouth_open": 0.45 * (1.0 - smoothstep(4.0, 14.0, float(fighter.tick)))}
		FighterState.Act.FALL:
			face = {&"pain": 1.0, &"mouth_open": 0.55}
		FighterState.Act.DOWN:
			face = {&"pain": 0.8, &"blink": 0.5}
		FighterState.Act.OUT:
			face = {&"pain": 0.45, &"blink": 1.0}
		FighterState.Act.GET_UP:
			face = {&"pain": 0.45, &"angry": 0.4}
		FighterState.Act.DIZZY:
			face = {&"pain": 0.55, &"blink": 0.35 + 0.25 * sin(time * 5.0), &"mouth_open": 0.25}
		FighterState.Act.CROUCH, FighterState.Act.AIR, FighterState.Act.WALK, FighterState.Act.JUMP_START:
			face = {&"angry": 0.3}
		_:
			face = {&"angry": 0.15}
			if sim.phase == FightSim.Phase.INTRO:
				face = {&"smile": 0.75}
	match clip:
		&"talk", &"mic_drop":
			if clip == &"talk" or fighter.tick > 4:
				face[&"mouth_open"] = _syllables(time)
			face[&"angry"] = 0.35
			face.erase(&"smile")
		&"fall", &"land", &"lie":
			if fighter.act == FighterState.Act.DIZZY:
				face = {&"pain": 0.5, &"blink": 1.0, &"mouth_open": 0.3 if clip == &"fall" else 0.1}
	if FighterLooks.FACES.has(clip):
		var told: Dictionary[StringName, float] = {}
		var frame: float = time * FighterClips.RATE
		for part: Array in FighterLooks.FACES[clip]:
			if frame >= part[0] and frame <= part[1] and not told.has(part[2]):
				told[part[2]] = part[3]
		if not told.is_empty():
			face = told
	if not face.has(&"blink"):
		face[&"blink"] = _blink(sim.tick + i * 71) * (1.0 - 0.7 * face.get(&"pain", 0.0))
	return face


## Speech: syllables of different lengths.
static func _syllables(time: float) -> float:
	return 0.85 * absf(sin(time * 10.0)) * (0.45 + 0.55 * absf(sin(time * 3.3)))


static func _attack(sim: FightSim, i: int) -> Dictionary[StringName, float]:
	var fighter: FighterState = sim.fighters[i]
	var move: Move = sim.def_move(i)
	var near: float = 1.0 - smoothstep(2.0, 12.0, absf(fighter.tick - move.startup - 1.0))
	if Move.is_super(fighter.move):
		return {&"angry": 0.8, &"mouth_open": 0.9 if sim.freeze > 0 or near > 0.0 else 0.3}
	if FighterLooks.of(sim.defs[i].id)["smiles"].has(fighter.move):
		return {&"smile": 1.0, &"mouth_open": 0.3}
	return {&"angry": 1.0, &"mouth_open": 0.4 * near}


## Both eyes close for some ticks, sometimes twice in a row.
static func _blink(tick: int) -> float:
	var at: int = tick % 211
	var close: float = 0.0
	for start: int in [20, 132, 143]:
		close = maxf(close, 1.0 - absf(at - start - 4) / 4.0)
	return clampf(close * 1.4, 0.0, 1.0)
