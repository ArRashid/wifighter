class_name FighterModel
extends Node3D
## Picture of one fighter: a skinned body moved by the clips of FighterClips. Reads the fight,
## never changes it. Clip and place in it follow from the state alone. What is left of the pose
## before a change fades as an offset (see _follow), so a fight that jumps back in time neither
## pops nor stops, and is right again after a few ticks.
##
## A new fighter needs assets/characters/<id>.glb, prepared as view/fighter_import.gd tells.
## Without it the stand-in is shown, and without that the old Puppet.

const LUNGES: Array[Move.Id] = [Move.Id.PUNCH, Move.Id.PUNCH_2, Move.Id.KICK, Move.Id.LOW_PUNCH, Move.Id.LOW_KICK, Move.Id.AIR_PUNCH, Move.Id.AIR_KICK,
	Move.Id.PUNCH_3, Move.Id.KICK_2, Move.Id.DASH_PUNCH, Move.Id.DASH_KICK]
const FOLDER: String = "res://assets/characters/%s.glb"
## Turned a little to the camera, so that the face can be seen; blows go straight ahead.
const YAW: float = 74.0
const YAW_MOVE: float = 86.0
## Two who hold each other face each other exactly.
const YAW_HOLD: float = 90.0
## Upward speed of somebody who was launched, not only knocked down; speed along the floor after a spinning kick
## and after a flying one.
const LAUNCHED: int = 140
const WHIRLED: int = 82
const SHOT_AWAY: int = 88
## Frame of `fall_out` that is reached when the world moves on after a knock-out; see tools/blender/moves/running.py.
const STRUCK: float = 12.0
## Common clips that leave the floor: first and last frame. Those of single fighters are in FighterLooks.FLOORS.
const LEAPS: Dictionary[StringName, Vector2] = {&"flying_kick": Vector2(4, 23), &"flying_kick_gandhi": Vector2(4, 23)}
## Bones with these words in their names swing by themselves.
const SWINGING: Array[String] = ["cloth", "hair", "beard", "kurta", "skirt", "shawl", "scarf", "dhoti", "tail", "swing"]
## These follow the hips a little later when one move turns into another.
const LATE: Dictionary[StringName, float] = {
	&"Spine": 1.0, &"Chest": 1.5, &"UpperChest": 2.0, &"Neck": 3.0, &"Head": 3.5, &"LeftShoulder": 2.0, &"RightShoulder": 2.0,
	&"LeftUpperArm": 2.0, &"RightUpperArm": 2.0, &"LeftLowerArm": 3.0, &"RightLowerArm": 3.0, &"LeftHand": 4.0, &"RightHand": 4.0,
}
## Ticks in which a jumper sinks into his knees and comes up again, and the deepest moment of `jump_land`.
const LANDING_TICKS: float = 15.0
const LANDING_DEEP: float = 5.0 / 60.0
## Half the depth of a stand-in's trunk in metres, for hands and feet that meet it. Real bodies are measured.
const SLIM: float = 0.12
## AIR: as high as the clip says. FEET: the lower sole stands. HANG: only never below the floor.
## BODY: the same for back, head and hands. SEAT: sits on it.
enum Floor { AIR, FEET, HANG, BODY, SEAT }
const SEAT: float = 0.1

const SIDES: Array[StringName] = [&"Left", &"Right"]
## If a body lacks the first bone, the second one turns for both.
const FOLDS: Array[Array] = [[&"UpperChest", &"Chest"], [&"Chest", &"Spine"], [&"Neck", &"Head"]]
const FINGERS: Array[StringName] = [&"Index", &"Middle", &"Ring", &"Little"]

## Room between cloth and the shapes that hold it off the body, in metres.
const CLOTH_THICK: float = 0.02

var id: StringName
## The clip shown now and the time in it, in seconds; read by tests.
var clip: FighterClip
var clip_time: float = 0.0
var skeleton: Skeleton3D
## Shown when there is no usable model.
var puppet: Puppet
var props: FighterProps

var _bones: Array[StringName] = FighterClips.bones()
var _ids: PackedInt32Array = []
var _twins: PackedInt32Array = []
var _now: Array[Quaternion] = []
var _swap: Array[Quaternion] = []
var _shown: Array[Quaternion] = []
var _before: Array[Quaternion] = []
## What the bones get in the end: _shown and the landing.
var _pose: Array[Quaternion] = []
## What is left of the pose before the last change, for each bone: axis, angle, its speed and the ticks it lasts.
var _axes: PackedVector3Array = []
var _angles: PackedFloat32Array = []
var _speeds: PackedFloat32Array = []
var _lasts: PackedFloat32Array = []
var _late: PackedFloat32Array = []
var _hips_now: Vector3
var _hips_from: Vector3
var _hips_speed: Vector3
var _hips_shown: Vector3
var _hips_before: Vector3
var _hips_pose: Vector3
var _hips_rest: Vector3
## Progress of the fade, 1 when done, its length in ticks for the hips and how long it runs.
var _fade: float = 1.0
var _fade_ticks: float = 6.0
var _fade_time: float = 99.0
var _started: bool = false
var _mirrored: bool = false
## Ticks since the feet touched the ground after a jump.
var _landed: float = 99.0
var _height: float = 0.0
var _yaw: float = 0.0
var _look: float = 0.0
var _ground: float = 1.0
var _girth: float = SLIM

# What _choose wants to show.
var _want: FighterClip
var _want_time: float = 0.0
var _want_fade: float = 6.0
var _want_floor: Floor = Floor.FEET
var _want_look: float = 1.0
var _want_yaw: float = YAW
## Share of the clip against the plain stance: weak blows bend a body less.
var _want_part: float = 1.0
## 0 to 1 while a stand-in without a kick has to lift a leg.
var _want_kick: float = 0.0
## His own version of a common clip, or the common one.
var _own: Dictionary[StringName, FighterClip] = {}

var _leg: Dictionary[StringName, PackedInt32Array] = {}
var _arm: Dictionary[StringName, PackedInt32Array] = {}
## Points of the soles, seen from the foot and from the toes.
var _soles: Dictionary[StringName, PackedVector3Array] = {}
## Turns the foot, and the toes back again, for the shoes of this body; see FighterShape.toes_up.
var _tilts: Dictionary[StringName, Quaternion] = {}
## Bones that turn for a missing neighbour too, see FOLDS.
var _folded: PackedInt32Array = []
var _hips: int = -1
var _head: int = -1
var _neck: int = -1
var _chest: int = -1
var _curls: Dictionary[StringName, Array] = {}
var _meshes: Array[MeshInstance3D] = []
var _springs: SpringBoneSimulator3D
var _carpet: SpringBoneCollisionPlane3D
var _face: FighterFace
var _wind: Vector3
var _place_before: Vector3
## How far the elbows are swung out for a stout body.
var _swung: Dictionary[StringName, float] = {}
var _shape: FighterShape


func _init(fighter: StringName, second_color: bool) -> void:
	id = fighter
	var own: bool = _open(FOLDER % fighter)
	if FighterClips.find(&"idle") == null or not (own or _open(FighterClips.STANDIN_2) or _open(FighterClips.STANDIN_1)):
		for child: Node in get_children():
			child.free()
		skeleton = null
		puppet = Puppet.new(fighter, second_color)
		add_child(puppet)
		return
	_measure()
	_meshes = FighterPaint.dress(skeleton, fighter, second_color, not own)
	_face = FighterFace.new(skeleton)
	_shape = FighterShape.of(FOLDER % fighter if own else "", skeleton)
	for side: StringName in _shape.soles:
		_soles[side] = _shape.soles[side]
		var sideways: Vector3 = skeleton.get_bone_global_rest(_leg[side][2]).basis.orthonormalized().inverse() * Vector3.RIGHT
		_tilts[side] = Quaternion(sideways.normalized(), -_shape.toes_up[side])
	_girth = _shape.girth() if own else SLIM * skeleton.motion_scale / 0.9167
	_add_springs()
	props = FighterProps.new(fighter, skeleton)
	add_child(props)


## `clock` runs with the picture, for movements the fight does not know about.
func show_state(sim: FightSim, i: int, clock: float, delta: float) -> void:
	if puppet != null:
		puppet.show_state(sim, i, clock, delta)
		return
	var fighter: FighterState = sim.fighters[i]
	_choose(sim, i)
	_follow(fighter.face < 0, delta)
	_land(sim, fighter, delta)
	_place(sim, i, clock, delta)
	_pose_body()
	_add_life(sim, i, clock, delta)
	_blow_cloth(delta)
	_face.show_state(sim, i, clip.name, clip_time, delta)
	var power: bool = fighter.with_power == 1 or (fighter.act == FighterState.Act.MOVE and Move.is_super(fighter.move))
	_show_light(FighterPaint.glow() if power else null)
	props.show_state(sim, i, clip, clip_time, clock, delta)
	_second_hand()


## He says something for some seconds. Only the picture knows, so no fight depends on it.
func talk(seconds: float) -> void:
	if _face != null:
		_face.talk(seconds)


# --- Which clip, and where in it ----------------------------------------------

func _wish(name: StringName, seconds: float, fade_ticks: float = 6.0) -> void:
	_want = _find(name)
	_want_time = seconds
	_want_fade = fade_ticks


## `<name>_<id>` goes before `<name>`: Gandhi Ji does most things with a stick in his hands.
func _find(name: StringName) -> FighterClip:
	if not _own.has(name):
		var own: StringName = StringName("%s_%s" % [name, id])
		_own[name] = FighterClips.find(own if FighterClips.has(own) else name)
	return _own[name]


## Everything here comes from the state of the fight.
func _choose(sim: FightSim, i: int) -> void:
	var fighter: FighterState = sim.fighters[i]
	var time: float = fighter.tick / FighterClips.RATE
	var phase_time: float = sim.phase_tick / FighterClips.RATE
	var idle: StringName = &"idle"
	_want_floor = Floor.FEET
	_want_look = 1.0
	_want_yaw = YAW
	_want_kick = 0.0
	_want_part = 1.0
	_choose_act(sim, i, fighter, idle, time, phase_time)
	if LEAPS.has(_want.name):
		var leap: Vector2 = LEAPS[_want.name]
		if _want_time * FighterClips.RATE >= leap.x and _want_time * FighterClips.RATE <= leap.y:
			_want_floor = Floor.AIR
	if FighterLooks.FLOORS.has(_want.name):
		var span: Array = FighterLooks.FLOORS[_want.name]
		if _want_time * FighterClips.RATE >= span[0] and _want_time * FighterClips.RATE <= span[1]:
			_want_floor = span[2]


func _choose_act(sim: FightSim, i: int, fighter: FighterState, idle: StringName, time: float, phase_time: float) -> void:
	match fighter.act:
		FighterState.Act.IDLE:
			if sim.phase == FightSim.Phase.INTRO and sim.round_number == 1:
				_wish(StringName("intro_" + id), 0.0, 8.0)
				_want_time = _fit(_want, sim.phase_tick, FightSim.INTRO_TICKS - 10.0)
				if sim.phase_tick > FightSim.INTRO_TICKS - 10:
					_wish(idle, phase_time, 10.0)
				_want_look = 0.4
			elif sim.phase >= FightSim.Phase.ROUND_END and fighter.health > 0:
				_wish(StringName("win_" + id), time, 10.0)
				_want_look = 0.0
				_want_yaw = 40.0
			elif _has_thrown(sim, i):
				# He looks after the one he threw.
				_wish(_throw_of(fighter), 0.0, 4.0)
				_want_time = minf(_want.length, (FightSim.HOLD_TICKS + fighter.tick) / FighterClips.RATE)
				_want_yaw = YAW_MOVE
			else:
				_wish(idle, time, 8.0)
		FighterState.Act.WALK:
			_choose_walk(sim, i, time)
		FighterState.Act.CROUCH:
			_wish(&"crouch", time, 7.0)
		FighterState.Act.DASH:
			_wish(&"dash_forward" if signi(fighter.vx) == fighter.face else &"dash_back", minf(time, FightSim.DASH_TICKS / FighterClips.RATE), 3.0)
			# Exactly along the way he goes, like in a walk.
			_want_yaw = YAW_HOLD
		FighterState.Act.JUMP_START:
			_wish(&"chase_start" if _chases(fighter) else &"jump_start", 0.0, 3.0)
			_want_time = _want.length * minf(1.0, fighter.tick / float(FightSim.JUMP_START_TICKS + 1))
		FighterState.Act.AIR:
			_wish(&"chase" if _chases(fighter) else &"jump", 0.0, 4.0)
			_want_time = _want.length * clampf(0.5 - fighter.vy / (2.0 * FightSim.JUMP_SPEED), 0.0, 1.0)
			_want_floor = Floor.AIR
		FighterState.Act.MOVE:
			_choose_move(sim, i, idle)
		FighterState.Act.HOLDING:
			_wish(_throw_of(fighter), time, 5.0)
			_want_yaw = YAW_HOLD
		FighterState.Act.BLOCK:
			if sim.is_low(i):
				_wish(&"block_low", time, 3.0)
			else:
				_wish(&"block_hit", 0.0, 2.0)
				_want_time = _after_peak(fighter.tick, fighter.stun)
			_want_yaw = YAW_MOVE
		FighterState.Act.GUARD:
			# The arms stay up as long as the button is held.
			_wish(&"block_hit", 0.0, 4.0)
			_want_time = _after_peak(6.0, 20)
			_want_yaw = YAW_MOVE
		FighterState.Act.HIT:
			_choose_hit(sim, i)
		FighterState.Act.FALL:
			_choose_fall(sim, fighter)
			_want_floor = Floor.BODY
			_want_look = 0.0
			_want_yaw = YAW_MOVE
		FighterState.Act.DOWN, FighterState.Act.GET_UP:
			# The rules leave little time: the back comes down, and then he begins to get up at once.
			const EARLY: int = 14
			var up: int = fighter.tick - (FightSim.DOWN_TICKS - EARLY)
			if fighter.act == FighterState.Act.GET_UP:
				up = fighter.tick + EARLY
			_want_floor = Floor.BODY
			_want_look = 0.0
			_want_yaw = YAW_MOVE
			if up < 0:
				_lie_down(time)
			else:
				_wish(&"get_up", 0.0, 4.0)
				_want_time = _want.length * minf(1.0, up / float(EARLY + FightSim.GET_UP_TICKS))
				if up > EARLY:
					_want_look = 0.5
		FighterState.Act.OUT:
			_lie_down(time)
			_want_floor = Floor.BODY
			_want_look = 0.0
			_want_yaw = YAW_MOVE
		FighterState.Act.HELD:
			_wish(&"held" if sim.fighters[1 - i].hold_move == Move.Id.SPECIAL_FORWARD else &"held_grab", time, 5.0)
			_want_look = 0.0
			_want_yaw = YAW_HOLD
			# He is lifted off his feet.
			_want_floor = Floor.HANG
		FighterState.Act.DIZZY:
			_want_look = 0.0
			var ends: Dictionary = FighterLooks.of(sim.defs[1 - i].id)
			if sim.phase == FightSim.Phase.FINISH or (sim.phase == FightSim.Phase.FINISHER and sim.phase_tick <= ends["loser_tick"]):
				_wish(&"dizzy", phase_time if sim.phase == FightSim.Phase.FINISHER else time, 12.0)
			elif ends["loser"] == &"fall":
				_topple(sim.phase_tick - ends["loser_tick"] if sim.phase == FightSim.Phase.FINISHER else 999.0 + sim.phase_tick)
			else:
				_wish(ends["loser"], phase_time if sim.phase == FightSim.Phase.FINISHER else time, 12.0)
		FighterState.Act.WIN:
			_want_look = 0.0
			_want_yaw = 50.0
			if sim.phase == FightSim.Phase.FINISHER:
				_wish(FighterLooks.of(id)["finisher"], phase_time, 10.0)
			else:
				_wish(StringName("win_" + id), time, 10.0)
		_:
			_wish(idle, time)


## He jumps after somebody he has launched: the sim keeps the move he jumped out of.
static func _chases(fighter: FighterState) -> bool:
	return fighter.move == Move.Id.PUNCH_3 and fighter.contact == 1


## How he flies follows from how he was sent off: the speeds are in the state, and gravity tells what they were at first.
func _choose_fall(sim: FightSim, fighter: FighterState) -> void:
	var rising: int = fighter.vy + FightSim.GRAVITY * fighter.tick
	var tick: float = fighter.tick + _creep(sim)
	var ticks: float = fighter.tick + _ticks_to_floor(fighter)
	if fighter.health <= 0 and sim.phase != FightSim.Phase.FINISH:
		# The world stands still for the last blow; the body bends on slowly until it moves again.
		_wish(&"fall_out", 0.0, 5.0)
		var still: float = 1.0 - minf(1.0, sim.freeze / float(FightSim.KNOCK_OUT_STOP)) if fighter.tick == 0 else 1.0
		if _want.name.begins_with("fall_out"):
			_want_time = lerpf(1.5, STRUCK, 1.0 - (1.0 - still) * (1.0 - still)) / FighterClips.RATE
			_want_time = lerpf(_want_time, _want.length, minf(1.0, fighter.tick / ticks))
			return
	if fighter.juggle > 1:
		# Hit again in the air: he is on his back already.
		_wish(&"fall_again", 0.0, 7.0)
	elif rising >= LAUNCHED:
		_wish(&"launch", 0.0, 4.0)
	elif absi(fighter.vx) >= WHIRLED:
		_wish(&"fall_fold" if absi(fighter.vx) >= SHOT_AWAY else &"fall_spin", 0.0, 4.0)
	else:
		_wish(&"fall", 0.0, 5.0)
	_want_time = _want.length * lerpf(0.07, 1.0, minf(1.0, tick / ticks))


## Nobody touched him: he simply tips over, slower than after a blow.
func _topple(ticks: float) -> void:
	const SLOW: float = 0.6
	_wish(&"fall", ticks * SLOW / FighterClips.RATE, 14.0)
	_want_floor = Floor.BODY
	_want_yaw = YAW_MOVE
	if _want_time > _want.length:
		_lie_down(_want_time / SLOW - _want.length / SLOW)


## The end of a fall, then a quiet breath.
func _lie_down(time: float) -> void:
	_wish(&"land", time, 3.0)
	if _want.name != &"lie" and time > _want.length:
		_wish(&"lie", time - _want.length, 8.0)


func _choose_walk(sim: FightSim, i: int, time: float) -> void:
	var fighter: FighterState = sim.fighters[i]
	var ahead: int = int(fighter.input & FightInput.RIGHT != 0) - int(fighter.input & FightInput.LEFT != 0)
	var forward: bool = ahead == fighter.face
	var name: StringName = &"walk_forward" if forward else &"walk_back"
	_wish(name, 0.0, 6.0)
	# Exactly along the way he goes, or the feet slip aside.
	_want_yaw = YAW_HOLD
	# As fast as the floor passes below, so that the feet do not slide.
	var speed: float = (sim.defs[i].walk if forward else sim.defs[i].walk_back) * FighterClips.RATE / 1000.0
	if _want.stride <= 0.0:
		_want.stride = _measure_stride(_want)
	var rate: float = speed * _want.length / (_want.stride * skeleton.motion_scale)
	_want_time = time * clampf(rate, 0.5, 2.6)


func _choose_move(sim: FightSim, i: int, idle: StringName) -> void:
	var fighter: FighterState = sim.fighters[i]
	var move: Move = sim.def_move(i)
	var tick: float = fighter.tick
	var first_hit: float = move.startup + 1
	var last_hit: float = move.startup + maxi(1, move.active)
	var last: float = move.length()
	_want_yaw = YAW_MOVE
	_want_look = 0.6
	if fighter.y > 0:
		_want_floor = Floor.AIR
	var name: StringName = clip_of(id, fighter.move)
	if move.counter_to > 0 and move.active == 0:
		# It has no blow, it only turns until somebody walks into it.
		if tick <= move.startup:
			_wish(name, tick / FighterClips.RATE, 5.0)
		else:
			_wish(idle, (tick - move.startup) / FighterClips.RATE, 8.0)
		return
	if Move.is_super(fighter.move):
		# The world stands still at the start of a Super; its wind-up fills that time.
		var stop: float = FightSim.SUPER_STOP
		tick = FighterLooks.super_tick(sim, i)
		first_hit += stop
		last_hit += stop
		last += stop
	if sim.freeze > 0 and fighter.contact != 0 and tick >= first_hit and move.shot == Move.Shot.NONE:
		# The world stands still for a hit, the body still leans into it.
		tick += _creep(sim) if sim.fighters[1 - i].health > 0 else _slow_push(sim)
	if move.landing:
		if fighter.tick < FightSim.LANDING_LOCK:
			_wish(&"landing_up", 0.0, 5.0)
			_want_time = FighterClips.attack_time(_want, tick, FightSim.SUPER_STOP + 6.0,
					FightSim.SUPER_STOP + 12.0, FightSim.SUPER_STOP + float(FightSim.LANDING_LOCK))
			_want_floor = Floor.FEET if fighter.y == 0 else Floor.AIR
			return
		_wish(&"landing_down", 0.0, 3.0)
		var begin: float = FightSim.SUPER_STOP + FightSim.LANDING_LOCK
		_want_time = FighterClips.attack_time(_want, tick - begin, first_hit - begin, last_hit - begin, last - begin)
		return
	if fighter.contact != 0 and tick >= first_hit and FighterLooks.STOPPED.has(name):
		_wish(FighterLooks.STOPPED[name], 0.0, 5.0)
		_want_time = _want.length * clampf((tick - first_hit) / (last - first_hit), 0.0, 1.0)
		return
	if move.counter_to > 0 and tick >= last - 6.0 and _has_caught(sim, i):
		# She caught a blow, and the rules are nearly at the end of the move at once: the blow is shown while the world stands still.
		_wish(name, 0.0, 3.0)
		var still: float = clampf(1.0 - sim.freeze / float(FightSim.HIT_STOP + 6), 0.0, 1.0)
		var after: float = lerpf(_want.hold, _want.length, 0.25)
		_want_time = lerpf(_want.hit, after, still) if sim.freeze > 0 else lerpf(after, _want.length, clampf((tick - last + 6.0) / 6.0, 0.0, 1.0))
		return
	# What is left of the pose before runs out well before the hit: longer in a slow move, so that no hand jumps.
	_wish(name, 0.0, clampf((move.startup + 1) * 0.6, 4.0, 8.0))
	var ramp: float = 0.0
	var before: float = 0.0
	if fighter.with_power == 1:
		ramp = FightSim.POWER_TICK - 1.0
		before = sim.defs[i].moves[fighter.move].startup + 1.0
	_want_time = FighterClips.attack_time(_want, tick, first_hit, last_hit, last, ramp, before)
	if _want.kick > 0.0:
		_want_kick = smoothstep(first_hit * 0.35, first_hit, tick) * (1.0 - smoothstep(last_hit + 1.0, lerpf(last_hit, last, 0.7), tick))


## The other ran into a move that catches, and has just begun to suffer from it; see FightSim._catch.
func _has_caught(sim: FightSim, i: int) -> bool:
	var other: FighterState = sim.fighters[1 - i]
	return (other.act == FighterState.Act.HIT and other.stun == FighterProps.CAUGHT_STUN or other.act == FighterState.Act.FALL) and other.tick <= 8


## Clip of a move. Public, so that tests can go through all of them.
static func clip_of(fighter: StringName, move: int) -> StringName:
	match move:
		Move.Id.PUNCH: return &"punch"
		Move.Id.PUNCH_2: return &"punch_2"
		Move.Id.KICK: return &"kick"
		Move.Id.LOW_PUNCH: return &"low_punch"
		Move.Id.LOW_KICK: return &"low_kick"
		Move.Id.AIR_PUNCH: return &"air_punch"
		Move.Id.AIR_KICK: return &"air_kick"
		Move.Id.GRAB: return &"grab"
		Move.Id.PUNCH_3: return &"uppercut"
		Move.Id.KICK_2: return &"spin_kick"
		Move.Id.DASH_PUNCH: return &"dash_punch"
		Move.Id.DASH_KICK: return &"flying_kick"
	return FighterLooks.of(fighter)["moves"].get(move, &"idle")


func _choose_hit(sim: FightSim, i: int) -> void:
	var fighter: FighterState = sim.fighters[i]
	_want_look = 0.3
	_want_yaw = YAW_MOVE
	# Long ones are wrapped in thread or stare at a Super: they sway after the blow.
	const SWAY: int = 40
	if fighter.stun > SWAY and fighter.tick > 16:
		_wish(&"dizzy", (fighter.tick - 16) / FighterClips.RATE, 10.0)
		return
	var name: StringName = &"hit_heavy"
	match _blow(sim, i):
		Move.Id.PUNCH:
			name = &"hit_high"
			_want_part = 0.72
		Move.Id.PUNCH_2, Move.Id.AIR_PUNCH:
			name = &"hit_high"
		Move.Id.LOW_PUNCH:
			name = &"hit_body"
			_want_part = 0.7
		Move.Id.SPECIAL_DOWN:
			name = &"hit_body"
		Move.Id.LOW_KICK:
			name = &"hit_low"
		Move.Id.DASH_PUNCH:
			# In the face and with the whole run behind it.
			name = &"hit_spin"
	if name == &"hit_heavy":
		# He folds over it, the head with him.
		_want_look = 0.3 * smoothstep(6.0, 16.0, float(fighter.tick))
	_wish(name, 0.0, 2.0)
	_want_time = _after_peak(fighter.tick + _creep(sim), mini(fighter.stun, SWAY))


## The blow this fighter suffers from. The state does not name it, but its stun tells, with or
## without the ticks for being surprised. The other may be in his next move already.
func _blow(sim: FightSim, i: int) -> int:
	var stun: int = sim.fighters[i].stun
	var other: FighterState = sim.fighters[1 - i]
	var found: int = Move.Id.NONE
	for id_: int in sim.defs[1 - i].moves:
		var hit: int = sim.defs[1 - i].moves[id_].hit_stun
		if stun == hit or stun == hit + 5:
			if id_ == other.move:
				return id_
			if found == Move.Id.NONE:
				found = id_
	return found


## A hit shows its strongest moment at once, because the world stops there for some ticks.
func _after_peak(tick: float, stun: int) -> float:
	return lerpf(_want.peak, _want.length, clampf(tick / maxf(1.0, stun), 0.0, 1.0))


## Part of the next tick that passes while everything stands still for a hit.
func _creep(sim: FightSim) -> float:
	return 0.9 * (1.0 - minf(1.0, sim.freeze / float(FightSim.HIT_STOP + 4))) if sim.freeze > 0 and sim.freeze <= FightSim.HIT_STOP + 6 else 0.0


## The same for the long standstill of a knock-out: he leans into his last blow all the time.
func _slow_push(sim: FightSim) -> float:
	return 0.95 * (1.0 - minf(1.0, sim.freeze / float(FightSim.KNOCK_OUT_STOP)))


## Has just let go of the other, who began to fly in the same tick.
func _has_thrown(sim: FightSim, i: int) -> bool:
	var fighter: FighterState = sim.fighters[i]
	var other: FighterState = sim.fighters[1 - i]
	return fighter.hold_move != Move.Id.NONE and other.act == FighterState.Act.FALL and other.tick - fighter.tick in [0, 1] \
			and sim.phase == FightSim.Phase.FIGHT


static func _throw_of(fighter: FighterState) -> StringName:
	return &"hug_squeeze" if fighter.hold_move == Move.Id.SPECIAL_FORWARD else &"throw"


## A clip once, faster if it does not fit.
func _fit(from: FighterClip, tick: float, ticks: float) -> float:
	return minf(from.length, tick / FighterClips.RATE * maxf(1.0, from.length * FighterClips.RATE / ticks))


func _ticks_to_floor(fighter: FighterState) -> int:
	var y: int = fighter.y
	var speed: int = fighter.vy
	var ticks: int = 0
	while y > 0 and ticks < 200:
		y += speed
		speed -= FightSim.GRAVITY
		ticks += 1
	return maxi(1, ticks)


# --- The pose -----------------------------------------------------------------

## Reads the wanted clip. If it does not simply go on, the difference to the pose shown before
## stays as an offset that runs out on a smooth curve and keeps its speed. The new move itself
## runs at full speed from its first tick, so nothing freezes and nothing jumps.
func _follow(mirrored: bool, delta: float) -> void:
	var ticks: float = delta * FighterClips.RATE
	var goes_on: bool = clip == _want and mirrored == _mirrored and _want_time >= clip_time - 0.001 \
			and _want_time <= clip_time + maxf(0.13, delta * 6.0)
	var turned: bool = mirrored != _mirrored
	clip = _want
	clip_time = _want_time
	_mirrored = mirrored
	_read_clip(clip, clip_time, mirrored)
	if _want_part < 1.0:
		_weaken(mirrored)
	if not goes_on and _started:
		_keep_offset(maxf(8.0, _want_fade) if turned else _want_fade, ticks)
	_fade_time += ticks
	_fade = minf(1.0, _fade_time / _fade_ticks)
	for k: int in _now.size():
		var angle: float = _left(_angles[k], _speeds[k], _lasts[k], _fade_time)
		var turn: Quaternion = _now[k] * Quaternion(_axes[k], angle) if absf(angle) > 0.0001 else _now[k]
		_before[k] = _shown[k]
		_shown[k] = turn
	_hips_before = _hips_shown
	_hips_shown = _hips_now
	for axis: int in 3:
		_hips_shown[axis] += signf(_hips_from[axis]) * _left(absf(_hips_from[axis]), _hips_speed[axis], _fade_ticks, _fade_time)


func _keep_offset(length: float, ticks: float) -> void:
	_fade_ticks = length
	_fade_time = 0.0
	# Slow changes ripple from the hips to the hands, quick ones have no time for that.
	var ripple: float = clampf((length - 4.0) / 3.0, 0.0, 1.0)
	for k: int in _now.size():
		var gap: Quaternion = (_now[k].inverse() * _shown[k]).normalized()
		if gap.w < 0.0:
			gap = -gap
		var angle: float = gap.get_angle()
		_angles[k] = angle
		_lasts[k] = length + _late[k] * ripple
		_speeds[k] = 0.0
		if angle < 0.001:
			_axes[k] = Vector3.UP
			_angles[k] = 0.0
			continue
		_axes[k] = gap.get_axis().normalized()
		if ticks > 0.0:
			var way: Quaternion = (_before[k].inverse() * _shown[k]).normalized()
			if way.w < 0.0:
				way = -way
			_speeds[k] = clampf(Vector3(way.x, way.y, way.z).dot(_axes[k]) * 2.0 / ticks, -0.5, 0.0)
	_hips_from = _hips_shown - _hips_now
	for axis: int in 3:
		var speed: float = (_hips_shown[axis] - _hips_before[axis]) * signf(_hips_from[axis]) / maxf(ticks, 0.01)
		_hips_speed[axis] = clampf(speed, -0.05, 0.0)


## What is left after `time` ticks of an offset that had this speed and must be gone after `length`:
## a curve of the fifth degree without a jerk at either end.
static func _left(offset: float, speed: float, length: float, time: float) -> float:
	if offset <= 0.0 or time >= length:
		return 0.0
	if speed < 0.0:
		length = minf(length, -5.0 * offset / speed)
		if time >= length:
			return 0.0
	var t1: float = length
	var a0: float = maxf(0.0, (-8.0 * speed * t1 - 20.0 * offset) / (t1 * t1))
	var a: float = -(a0 * t1 * t1 + 6.0 * speed * t1 + 12.0 * offset) / (2.0 * pow(t1, 5.0))
	var b: float = (3.0 * a0 * t1 * t1 + 16.0 * speed * t1 + 30.0 * offset) / (2.0 * pow(t1, 4.0))
	var c: float = -(3.0 * a0 * t1 * t1 + 12.0 * speed * t1 + 20.0 * offset) / (2.0 * pow(t1, 3.0))
	return ((((a * time + b) * time + c) * time + a0 * 0.5) * time + speed) * time + offset


## Brings the pose just read closer to the plain stance.
func _weaken(mirrored: bool) -> void:
	var bent: Array[Quaternion] = _now.duplicate()
	var hips: Vector3 = _hips_now
	_read_clip(_find(&"idle"), 0.0, mirrored)
	for k: int in _now.size():
		_now[k] = _now[k].slerp(bent[k], _want_part)
	_hips_now = _hips_now.lerp(hips, _want_part)


## After a jump the knees take the weight: the deepest moment of `jump_land` comes and goes on top
## of whatever he does. The clip and its time stay those of the state.
func _land(sim: FightSim, fighter: FighterState, delta: float) -> void:
	var stands: bool = _want_floor == Floor.FEET and fighter.y == 0
	if stands and _height > 0.05 and _landed > 3.0:
		_landed = 0.0
	elif not stands or fighter.act in [FighterState.Act.HIT, FighterState.Act.HELD, FighterState.Act.HOLDING] or clip.name == &"landing_down":
		_landed = 99.0
	_height = position.y if _want_floor == Floor.AIR or _want_floor == Floor.FEET else 0.0
	for k: int in _pose.size():
		_pose[k] = _shown[k]
	_hips_pose = _hips_shown
	if _landed >= LANDING_TICKS:
		return
	# The wind-up of a Super goes on while the world stands still, so the landing before it ends as well.
	if sim.freeze == 0 or (fighter.act == FighterState.Act.MOVE and Move.is_super(fighter.move) and fighter.tick <= 1):
		_landed += delta * FighterClips.RATE
	var part: float = sin(PI * pow(clampf(_landed / LANDING_TICKS, 0.0, 1.0), 0.62))
	if fighter.act == FighterState.Act.MOVE:
		part *= 0.35
	elif fighter.act != FighterState.Act.IDLE:
		part *= 0.6
	_read_clip(_find(&"jump_land"), LANDING_DEEP, _mirrored)
	for k: int in _pose.size():
		_pose[k] = _shown[k].slerp(_now[k], part)
	_hips_pose = _hips_shown.lerp(_hips_now, part)


## Fighters on the right are mirrored, so that both show their chest to the camera.
## Left and right rest alike in the profile, therefore turning one into the other is easy.
func _read_clip(from: FighterClip, time: float, mirrored: bool) -> void:
	var at: float = from.at(time)
	var animation: Animation = from.animation
	for k: int in _now.size():
		var track: int = from.turns[k]
		_now[k] = animation.rotation_track_interpolate(track, at) if track >= 0 else _rest(k)
	_hips_now = _hips_rest
	if from.hips >= 0:
		_hips_now = animation.position_track_interpolate(from.hips, at) * skeleton.motion_scale
		if from.still:
			_hips_now.x = _hips_rest.x
			_hips_now.z = _hips_rest.z
	if not mirrored:
		return
	_hips_now.x = -_hips_now.x
	for k: int in _now.size():
		var turn: Quaternion = _now[_twins[k]]
		_swap[k] = Quaternion(turn.x, -turn.y, -turn.z, turn.w)
	var free: Array[Quaternion] = _now
	_now = _swap
	_swap = free


func _rest(k: int) -> Quaternion:
	return skeleton.get_bone_rest(_ids[k]).basis.get_rotation_quaternion() if _ids[k] >= 0 else Quaternion.IDENTITY


func _pose_body() -> void:
	for fold: Array in FOLDS:
		if _folded.is_empty():
			break
		var gone: int = _bones.find(fold[0])
		if _ids[gone] < 0:
			var stays: int = _bones.find(fold[1])
			var both: Quaternion = _pose[gone] * _pose[stays] if fold[0] == &"Neck" else _pose[stays] * _pose[gone]
			_set_turn(_ids[stays], both)
	for k: int in _pose.size():
		if _ids[k] >= 0 and not _folded.has(k):
			skeleton.set_bone_pose_rotation(_ids[k], _pose[k])
	skeleton.set_bone_pose_position(_hips, _hips_pose)
	_level_feet()


func _level_feet() -> void:
	for side: StringName in _tilts:
		var leg: PackedInt32Array = _leg[side]
		skeleton.set_bone_pose_rotation(leg[2], skeleton.get_bone_pose_rotation(leg[2]) * _tilts[side])
		skeleton.set_bone_pose_rotation(leg[3], _tilts[side].inverse() * skeleton.get_bone_pose_rotation(leg[3]))


func _place(sim: FightSim, i: int, clock: float, delta: float) -> void:
	var fighter: FighterState = sim.fighters[i]
	var shaking: float = 0.0
	if sim.freeze > 0 and fighter.act in [FighterState.Act.HIT, FighterState.Act.FALL, FighterState.Act.BLOCK]:
		shaking = 0.022 * minf(1.0, sim.freeze / 8.0)
	position = Vector3((fighter.x + _lunge(sim, i)) / 1000.0 + sin(clock * 90.0) * shaking, fighter.y / 1000.0, 0.0)
	var wanted: float = _want_yaw * fighter.face
	_yaw = lerpf(_yaw, wanted, 1.0 - exp(-13.0 * delta)) if _started else wanted
	rotation_degrees.y = _yaw
	_started = true


# --- Life on top of the clips ---------------------------------------------------

func _add_life(sim: FightSim, i: int, clock: float, delta: float) -> void:
	var breath: float = sin(clock * 2.3 + i * 1.7)
	if _chest >= 0:
		_turn_bone(_chest, Quaternion(Vector3.RIGHT, -0.014 * breath))
	if _want_kick > 0.0 and _ground > 0.0:
		_turn_bone(_ids[_bones.find(&"Spine")], Quaternion(Vector3.RIGHT, -0.3 * _want_kick * clip.kick))
	_ground = move_toward(_ground, 0.0 if _want_floor == Floor.AIR else 1.0, delta * 14.0)
	_stand_on_floor()
	if _want_kick > 0.0:
		_kick_leg()
	if sim.fighters[i].act == FighterState.Act.MOVE:
		_lengthen_steps(sim, i)
	_free_arms(delta)
	_look = lerpf(_look, _want_look, 1.0 - exp(-12.0 * delta))
	_look_at_other(sim, i)
	for side: StringName in SIDES:
		if props.fist(side):
			for curl: Array in _curls[side]:
				skeleton.set_bone_pose_rotation(curl[0], curl[1])


## Other proportions than the clip's would let the feet float or sink.
func _stand_on_floor() -> void:
	var low: Array[float] = [_lowest(&"Left"), _lowest(&"Right")]
	var lowest: float = minf(low[0], low[1])
	if _want_floor == Floor.BODY:
		if not _shape.trunk.is_empty():
			lowest = minf(lowest, _shape.lowest(skeleton))
		for bone: Array in [[&"Hips", 0.115], [&"UpperChest", 0.12], [&"Head", 0.09], [&"LeftHand", 0.03], [&"RightHand", 0.03]]:
			if not _shape.trunk.is_empty() and bone[1] > 0.1:
				continue
			var at: int = _ids[_bones.find(bone[0])]
			if at >= 0:
				lowest = minf(lowest, skeleton.get_bone_global_pose(at).origin.y - bone[1] * skeleton.motion_scale)
	if _want_floor == Floor.BODY and lowest > 0.0:
		# In flight it may be anywhere above the floor, but on the floor it lies.
		lowest *= 1.0 - smoothstep(0.0, 0.5, position.y)
	elif _want_floor == Floor.HANG:
		lowest = minf(lowest, 0.0)
	elif _want_floor == Floor.SEAT:
		# On his way down he still stands on his feet.
		var seat: float = skeleton.get_bone_global_pose(_hips).origin.y - SEAT * skeleton.motion_scale
		lowest = lerpf(minf(lowest, seat), seat, _fade)
	if absf(lowest) > 0.0005:
		skeleton.set_bone_pose_position(_hips, skeleton.get_bone_pose_position(_hips) - Vector3(0, lowest * _ground, 0))
	if _want_floor != Floor.FEET or _want_kick > 0.0:
		return
	# A foot that almost stands gets the last bit too.
	for k: int in 2:
		var gap: float = low[k] - lowest
		if gap > 0.002 and gap < 0.05:
			var foot: Vector3 = skeleton.get_bone_global_pose(_leg[SIDES[k]][2]).origin
			_reach(_leg[SIDES[k]], foot - Vector3(0, gap * (1.0 - gap / 0.05) * _ground, 0))


func _lowest(side: StringName) -> float:
	var leg: PackedInt32Array = _leg[side]
	var soles: PackedVector3Array = _soles[side]
	var foot: Transform3D = skeleton.get_bone_global_pose(leg[2])
	var lowest: float = minf((foot * soles[0]).y, (foot * soles[1]).y)
	if leg[3] >= 0:
		lowest = minf(lowest, (skeleton.get_bone_global_pose(leg[3]) * soles[2]).y)
	return lowest


## Bends one leg or arm so that its end comes to a point of the skeleton; the end keeps its direction.
func _reach(leg: PackedInt32Array, target: Vector3) -> void:
	var hip: Transform3D = skeleton.get_bone_global_pose(leg[0])
	var knee: Transform3D = skeleton.get_bone_global_pose(leg[1])
	var foot: Transform3D = skeleton.get_bone_global_pose(leg[2])
	var upper: float = hip.origin.distance_to(knee.origin)
	var lower: float = knee.origin.distance_to(foot.origin)
	var to: Vector3 = target - hip.origin
	var far: float = clampf(to.length(), absf(upper - lower) + 0.01, upper + lower - 0.004)
	if to.length() < 0.01:
		return
	var way: Vector3 = to.normalized()
	# The knee stays on the side where it is.
	var bend: Vector3 = knee.origin - (hip.origin + foot.origin) * 0.5
	bend -= way * bend.dot(way)
	if bend.length() < 0.01:
		bend = Vector3.BACK - way * way.z
	var along: float = (upper * upper - lower * lower + far * far) / (2.0 * far)
	var new_knee: Vector3 = hip.origin + way * along + bend.normalized() * sqrt(maxf(0.0, upper * upper - along * along))
	var new_foot: Vector3 = hip.origin + way * far
	var turn: Quaternion = Quaternion((knee.origin - hip.origin).normalized(), (new_knee - hip.origin).normalized())
	_turn_bone(leg[0], turn)
	var old_shin: Vector3 = turn * (foot.origin - knee.origin)
	_turn_bone(leg[1], Quaternion(old_shin.normalized(), (new_foot - new_knee).normalized()))
	var shin: Quaternion = skeleton.get_bone_global_pose(leg[1]).basis.get_rotation_quaternion()
	_set_turn(leg[2], shin.inverse() * foot.basis.get_rotation_quaternion())


## A stout body is in the way of arms that a slim one was moved with: the hands come out to the
## skin, then the elbows swing around the line from shoulder to hand until they are free.
func _free_arms(delta: float) -> void:
	const HAND: float = 0.03
	var out: Array[Vector3] = [Vector3.ZERO]
	for side: StringName in SIDES:
		var arm: PackedInt32Array = _arm[side]
		var hand: Vector3 = skeleton.get_bone_global_pose(arm[2]).origin
		var deep: float = _shape.depth(skeleton, hand, HAND, out)
		if deep > 0.0:
			hand += out[0] * deep
			_reach(arm, hand)
		_free_elbow(side, side, delta)


## `memory` is where the angle shown last is kept; it follows quickly, but never jumps.
func _free_elbow(side: StringName, memory: StringName, delta: float, other: FighterModel = null) -> void:
	const STEPS: int = 6
	var arm: PackedInt32Array = _arm[side]
	var shoulder: Vector3 = skeleton.get_bone_global_pose(arm[0]).origin
	var axis: Vector3 = (skeleton.get_bone_global_pose(arm[2]).origin - shoulder).normalized()
	var needed: float = 0.0
	var now: float = _arm_depth(arm, other)
	if now > 0.0:
		# Always out to the side and the front, so that it never changes its mind.
		var elbow: Vector3 = skeleton.get_bone_global_pose(arm[1]).origin - shoulder
		var chest: Basis = skeleton.get_bone_global_pose(_chest).basis
		var free: Vector3 = chest * Vector3(1.0 if side == &"Left" else -1.0, 0.35, 0.6 if other == null else 0.0)
		var step: float = deg_to_rad(12.0) * (1.0 if axis.cross(elbow).dot(free) >= 0.0 else -1.0)
		var before: float = now
		while now > 0.0 and absf(needed) < absf(step) * STEPS:
			before = now
			_swing_elbow(arm, axis, step)
			needed += step
			now = _arm_depth(arm, other)
		if now < 0.0 and before > now:
			# Back to where it just touches.
			_swing_elbow(arm, axis, step * now / (before - now))
			needed += step * now / (before - now)
	var shown: float = needed
	if _swung.has(memory):
		shown = move_toward(_swung[memory], needed, 7.0 * delta)
	_swung[memory] = shown
	if absf(shown - needed) > 0.001:
		_swing_elbow(arm, axis, shown - needed)


## How deep an arm is inside the own trunk or that of the other.
func _arm_depth(arm: PackedInt32Array, other: FighterModel) -> float:
	const THICK: float = 0.045
	var out: Array[Vector3] = [Vector3.ZERO]
	var elbow: Vector3 = skeleton.get_bone_global_pose(arm[1]).origin
	var hand: Vector3 = skeleton.get_bone_global_pose(arm[2]).origin
	var deepest: float = -1.0
	var into: Transform3D = Transform3D.IDENTITY if other == null else other.global_transform.affine_inverse() * global_transform
	for part: float in [0.0, 0.33, 0.66] as Array[float]:
		var point: Vector3 = elbow.lerp(hand, part)
		deepest = maxf(deepest, _shape.depth(skeleton, point, THICK, out))
		if other != null:
			deepest = maxf(deepest, other._shape.depth(other.skeleton, into * point, THICK, out))
	return deepest


## Turns the whole arm around the line from the shoulder to the hand; the hand keeps its direction.
func _swing_elbow(arm: PackedInt32Array, axis: Vector3, angle: float) -> void:
	var hand: Quaternion = skeleton.get_bone_global_pose(arm[2]).basis.get_rotation_quaternion()
	_turn_bone(arm[0], Quaternion(axis, angle))
	var lower: Quaternion = skeleton.get_bone_global_pose(arm[1]).basis.get_rotation_quaternion()
	_set_turn(arm[2], lower.inverse() * hand)


## A held run is faster than its clip: longer steps instead of sliding feet.
func _lengthen_steps(sim: FightSim, i: int) -> void:
	var fighter: FighterState = sim.fighters[i]
	if not FighterLooks.RUNS.has(clip.name) or fighter.contact != 0:
		return
	var move: Move = sim.def_move(i)
	var part: float = clampf((fighter.tick - FightSim.POWER_TICK + 1) / 5.0, 0.0, 1.0) * clampf((move.startup + move.active + 5 - fighter.tick) / 5.0, 0.0, 1.0)
	var longer: float = move.rush / FighterLooks.RUNS[clip.name] - 1.0
	if longer <= 0.01 or part <= 0.0:
		return
	for side: StringName in SIDES:
		var foot: Vector3 = skeleton.get_bone_global_pose(_leg[side][2]).origin
		foot.z += foot.z * longer * part
		_reach(_leg[side], foot)


## Called after both fighters are posed: hands that hold somebody come to lie on his body, all
## others and the feet end at his skin, whatever the proportions of the two are.
func touch(sim: FightSim, i: int, other: FighterModel, delta: float) -> void:
	var fighter: FighterState = sim.fighters[i]
	if puppet != null or other.puppet != null:
		return
	if absf(position.x - other.position.x) < 2.0:
		_hold_somebody(sim, i, fighter, other, delta)
		if fighter.act not in [FighterState.Act.DOWN, FighterState.Act.OUT, FighterState.Act.GET_UP]:
			_stay_outside(other)
			_heads_apart(fighter, other)
	if props.stick != null and props.stick.visible:
		props.take_up(_tip_room(sim, i, other), delta)
		_second_hand()
	if props.wheel != null and props.wheel.visible:
		props.fit_wheel(absf(position.x - other.position.x) - other._girth)


## How far the stick may reach in front of the right fist before it meets the other's trunk or head.
func _tip_room(sim: FightSim, i: int, other: FighterModel) -> float:
	const AWAY: Array[FighterState.Act] = [FighterState.Act.DOWN, FighterState.Act.OUT, FighterState.Act.HELD]
	const STEP: float = 0.04
	if sim.fighters[1 - i].act in AWAY or sim.fighters[i].act in AWAY or absf(position.x - other.position.x) > 2.0:
		return INF
	var into: Transform3D = global_transform.affine_inverse() * other.global_transform
	var hips: Vector3 = into * other.skeleton.get_bone_global_pose(other._hips).origin
	var neck: Vector3 = into * other.skeleton.get_bone_global_pose(other._neck if other._neck >= 0 else other._chest).origin
	var head: Vector3 = into * (other.skeleton.get_bone_global_pose(other._head) * Vector3(0, 0.12, 0)) if other._head >= 0 else neck
	var way: float = 0.0
	while way < props.length:
		var spot: Vector3 = props.along(way)
		if spot.distance_to(Geometry3D.get_closest_point_to_segment(spot, hips, neck)) < other._girth * 0.85 \
				or spot.distance_to(Geometry3D.get_closest_point_to_segment(spot, neck, head)) < 0.09:
			return way
		way += STEP
	return INF


## The left fist (the right one of a mirrored fighter) closes around the stick where it is now, as far as the
## clip wants that. Bodies differ from the one the clips were made on, so it has to be brought there.
## With the same arms as everybody some reach further in the rules: that much they throw themselves behind a
## blow, in millimetres. The rules know nothing of it.
func _lunge(sim: FightSim, i: int) -> float:
	var fighter: FighterState = sim.fighters[i]
	var far: float = FighterLooks.of(id).get("lunge", 0.0)
	if far == 0.0 or fighter.act != FighterState.Act.MOVE or fighter.move not in LUNGES:
		return 0.0
	var move: Move = sim.def_move(i)
	var part: float = smoothstep(0.0, 1.0, float(fighter.tick) / (move.startup + 1))
	return far * fighter.face * part * (1.0 - smoothstep(0.0, 1.0, float(fighter.tick - move.startup - move.active) / move.recovery))


func _second_hand() -> void:
	if props.pull > 0.01:
		# The hand that holds something which stands in the room.
		var puller: PackedInt32Array = _arm[props.first_side()]
		var palm: Transform3D = skeleton.get_bone_global_pose(puller[2])
		_reach(puller, palm.origin.lerp(props.pull_at + palm.origin - (palm * props.grip_of(props.first_side())).origin, props.pull))
	var share: float = props.second_share()
	if share <= 0.01:
		return
	var side: StringName = props.free_side()
	var arm: PackedInt32Array = _arm[side]
	var hand: Transform3D = skeleton.get_bone_global_pose(arm[2])
	var hold: Transform3D = hand * props.grip_of(side)
	var turn: Quaternion = Quaternion(hold.basis.y.normalized(), props.stick.basis.y.normalized())
	var spot: Vector3 = props.near(hold.origin)
	var wrist: Vector3 = spot - turn * (hold.origin - hand.origin)
	_reach(arm, hand.origin.lerp(wrist, share))
	_turn_bone(arm[2], Quaternion.IDENTITY.slerp(turn, share))


func _stay_outside(other: FighterModel) -> void:
	var into: Transform3D = global_transform.affine_inverse() * other.global_transform
	var hips: Vector3 = into * other.skeleton.get_bone_global_pose(other._hips).origin
	var chest: Vector3 = into * (other.skeleton.get_bone_global_pose(other._chest) * Vector3(0, 0.12, 0))
	for limbs: Dictionary[StringName, PackedInt32Array] in [_arm, _leg]:
		var thick: float = other._girth + (0.055 if limbs == _arm else 0.045)
		for side: StringName in SIDES:
			var from: Vector3 = skeleton.get_bone_global_pose(limbs[side][0]).origin
			var end: Vector3 = skeleton.get_bone_global_pose(limbs[side][2]).origin
			# Fists and toes reach further than wrists and ankles, but they may press into the cloth.
			var near: Vector3 = Geometry3D.get_closest_point_to_segment(end, hips, chest)
			if near.distance_to(end) >= thick:
				continue
			# Back along the limb until it is outside.
			var part: float = 0.0
			for k: int in 6:
				var middle: float = part + pow(0.5, k + 1)
				var spot: Vector3 = from.lerp(end, middle)
				if spot.distance_to(Geometry3D.get_closest_point_to_segment(spot, hips, chest)) >= thick:
					part = middle
			if part > 0.3:
				_reach(limbs[side], from.lerp(end, part))


## Two heads never share one place: he who attacks leans his to the camera, the other away from it.
func _heads_apart(fighter: FighterState, other: FighterModel) -> void:
	if _neck < 0 or _head < 0 or other._head < 0:
		return
	const NEED: float = 0.20
	var size: float = skeleton.motion_scale / 0.9167
	var middle: Vector3 = Vector3(0, 0.09 * size, 0.02 * size)
	var mine: Vector3 = global_transform * (skeleton.get_bone_global_pose(_head) * middle)
	var his: Vector3 = other.global_transform * (other.skeleton.get_bone_global_pose(other._head) * middle)
	var gap: Vector3 = mine - his
	var flat: float = Vector2(gap.x, gap.y).length()
	if flat >= NEED:
		return
	var front: bool = fighter.act in [FighterState.Act.MOVE, FighterState.Act.HOLDING]
	var aside: float = sqrt(NEED * NEED - flat * flat)
	var miss: float = aside - (gap.z if front else -gap.z)
	if miss <= 0.0:
		return
	# Both take a part, the second one what is left.
	var angle: float = minf(0.6, miss * 0.6 / (0.24 * size))
	var ahead: Vector3 = global_transform.basis.inverse() * Vector3(1.0 if front else -1.0, 0, 0)
	_turn_bone(_neck, Quaternion(ahead.normalized(), angle * 0.6))
	_turn_bone(_head, Quaternion(ahead.normalized(), angle * 0.4))
	_turn_bone(_chest, Quaternion(ahead.normalized(), angle * 0.25))


func _hold_somebody(sim: FightSim, i: int, fighter: FighterState, other: FighterModel, delta: float) -> void:
	var holds: bool = fighter.act == FighterState.Act.HOLDING
	var held: bool = fighter.act == FighterState.Act.HELD and sim.fighters[1 - i].hold_move != Move.Id.SPECIAL_FORWARD
	if not holds and not held:
		return
	var into: Transform3D = global_transform.affine_inverse() * other.global_transform
	var size: float = other.skeleton.motion_scale / 0.9167
	var part: float = smoothstep(0.0, 6.0, fighter.tick + 1.0)
	# In the end the hands open and let him go.
	part *= 1.0 - smoothstep(FightSim.HOLD_TICKS - 5.0, FightSim.HOLD_TICKS, float(fighter.tick))
	if held:
		part *= 0.85
	for side: StringName in SIDES:
		var out: float = 1.0 if side == &"Left" else -1.0
		var goal: Vector3
		if held:
			# On the wrists of the one who holds him; his left is the other's right.
			var arm: PackedInt32Array = other._arm[&"Right" if side == &"Left" else &"Left"]
			var wrist: Vector3 = other.skeleton.get_bone_global_pose(arm[2]).origin
			var elbow: Vector3 = other.skeleton.get_bone_global_pose(arm[1]).origin
			goal = into * wrist.lerp(elbow, 0.3) + Vector3(out * 0.02, 0.05, -0.05) * size
		else:
			var chest: Transform3D = other.skeleton.get_bone_global_pose(other._chest)
			var flat: Vector3
			if fighter.hold_move == Move.Id.SPECIAL_FORWARD:
				# One arm above the other around his back. The mirrored one swaps them.
				var high: bool = (side == &"Left") != _mirrored
				flat = Vector3(-out * 0.085, 0.03 if high else -0.13, 0) * size + Vector3(0, 0, -other._girth - 0.01)
			else:
				flat = Vector3(-out * 0.115, 0.07, 0) * size + Vector3(0, 0, other._girth - 0.01)
			goal = into * (chest * flat)
		var hand: Vector3 = skeleton.get_bone_global_pose(_arm[side][2]).origin
		# The wrist stays behind the palm.
		var shoulder: Vector3 = skeleton.get_bone_global_pose(_arm[side][0]).origin
		goal += (shoulder - goal).normalized() * (0.0 if held else 0.05 * size)
		_reach(_arm[side], hand.lerp(goal, part))
		if holds and fighter.hold_move == Move.Id.SPECIAL_FORWARD:
			# Around him, not through him.
			_free_elbow(side, StringName("around " + side), delta, other)


## For stand-ins only: the free library has no kicks.
func _kick_leg() -> void:
	var side: StringName = &"Left" if _mirrored else &"Right"
	var leg: PackedInt32Array = _leg[side]
	var foot: Vector3 = skeleton.get_bone_global_pose(leg[2]).origin
	var hip: Vector3 = skeleton.get_bone_global_pose(leg[0]).origin
	var target: Vector3 = Vector3(hip.x * 0.3, clip.kick, hip.z + 1.2)
	target = hip + (target - hip).limit_length(0.84 * skeleton.motion_scale / 0.9167)
	# The knee comes up first.
	var chamber: Vector3 = Vector3(hip.x, lerpf(foot.y, target.y, 0.7), hip.z + 0.15)
	var part: float = _want_kick
	_reach(leg, foot.lerp(chamber, part).lerp(chamber.lerp(target, part), part))
	_turn_bone(leg[2], Quaternion(Vector3.RIGHT, -0.9 * part))


func _look_at_other(sim: FightSim, i: int) -> void:
	if _head < 0 or _look < 0.01:
		return
	var other: FighterState = sim.fighters[1 - i]
	var height: float = 1.5
	if other.act in [FighterState.Act.DOWN, FighterState.Act.OUT, FighterState.Act.FALL]:
		height = 0.4
	elif sim.is_low(1 - i):
		height = 1.05
	# Slightly past the opponent to the camera, so that the face can be seen.
	var target: Vector3 = Vector3(other.x / 1000.0, other.y / 1000.0 + height, 0.45)
	var head: Transform3D = skeleton.get_bone_global_pose(_head)
	var way: Vector3 = Basis(Vector3.UP, deg_to_rad(-_yaw)) * (target - position) - head.origin
	var ahead: Vector3 = head.basis.z.normalized()
	if way.length() < 0.2:
		return
	way = way.normalized()
	var angle: float = ahead.angle_to(way)
	if angle < 0.01:
		return
	# Nobody breaks his neck: far turns are cut off, impossible ones fade out.
	var part: float = _look * minf(1.0, 0.9 / angle) * clampf((2.6 - angle) / 0.6, 0.0, 1.0)
	var axis: Vector3 = ahead.cross(way)
	if axis.length() < 0.001:
		return
	axis = axis.normalized()
	if _neck >= 0:
		_turn_bone(_neck, Quaternion(axis, angle * part * 0.4))
		part *= 0.6
	_turn_bone(_head, Quaternion(axis, angle * part))


## Turns a bone by a rotation seen from the skeleton.
func _turn_bone(bone: int, turn: Quaternion) -> void:
	var now: Quaternion = skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	_set_turn(bone, skeleton.get_bone_pose_rotation(bone) * (now.inverse() * turn * now))


func _set_turn(bone: int, turn: Quaternion) -> void:
	skeleton.set_bone_pose_rotation(bone, turn.normalized())


# --- Building -------------------------------------------------------------------

func _open(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return false
	var scene: Node = packed.instantiate()
	var found: Array[Node] = scene.find_children("*", "Skeleton3D", true, false)
	var usable: bool = not found.is_empty()
	for bone: StringName in FighterImport.NEEDED:
		usable = usable and (found[0] as Skeleton3D).find_bone(bone) >= 0
	if not usable:
		push_warning("%s has no bone map, run view/fighter_import.gd" % path)
		scene.free()
		return false
	for player: Node in scene.find_children("*", "AnimationPlayer", true, false):
		player.free()
	skeleton = found[0]
	add_child(scene)
	return true


func _measure() -> void:
	var names: Array[StringName] = _bones
	for name: StringName in names:
		_ids.append(skeleton.find_bone(name))
		var twin: String = String(name)
		if twin.begins_with("Left"):
			twin = "Right" + twin.trim_prefix("Left")
		elif twin.begins_with("Right"):
			twin = "Left" + twin.trim_prefix("Right")
		_twins.append(names.find(StringName(twin)))
	for name: StringName in names:
		_late.append(LATE.get(name, 5.0 if String(name).ends_with("Proximal") or String(name).ends_with("Intermediate") or String(name).ends_with("Distal") else 0.0))
	_axes.resize(names.size())
	_angles.resize(names.size())
	_speeds.resize(names.size())
	_lasts.resize(names.size())
	for list: Array[Quaternion] in [_now, _swap, _before, _shown, _pose]:
		list.resize(names.size())
		list.fill(Quaternion.IDENTITY)
	for fold: Array in FOLDS:
		if skeleton.find_bone(fold[0]) < 0:
			_folded.append(names.find(fold[1]))
	_hips = skeleton.find_bone("Hips")
	_head = skeleton.find_bone("Head")
	_neck = skeleton.find_bone("Neck")
	_chest = skeleton.find_bone("UpperChest")
	if _chest < 0:
		_chest = skeleton.find_bone("Chest")
	_hips_rest = skeleton.get_bone_rest(_hips).origin
	var size: float = skeleton.motion_scale
	for side: StringName in SIDES:
		var foot: int = skeleton.find_bone(side + "Foot")
		var toes: int = skeleton.find_bone(side + "Toes")
		_leg[side] = [skeleton.find_bone(side + "UpperLeg"), skeleton.find_bone(side + "LowerLeg"), foot, toes]
		_arm[side] = [skeleton.find_bone(side + "UpperArm"), skeleton.find_bone(side + "LowerArm"), skeleton.find_bone(side + "Hand")]
		var ankle: Transform3D = skeleton.get_bone_global_rest(foot)
		var ball: Transform3D = skeleton.get_bone_global_rest(toes) if toes >= 0 else ankle.translated(Vector3(0, 0, 0.14 * size))
		_soles[side] = [
			ankle.affine_inverse() * Vector3(ankle.origin.x, 0, ankle.origin.z - 0.05 * size),
			ankle.affine_inverse() * Vector3(ball.origin.x, 0, ball.origin.z),
			ball.affine_inverse() * Vector3(ball.origin.x, 0, ball.origin.z + 0.07 * size),
		]
		_curls[side] = []
		for finger: StringName in FINGERS:
			for joint: Array in [[&"Proximal", 1.25], [&"Intermediate", 1.5], [&"Distal", 0.8]]:
				var bone: int = skeleton.find_bone(side + finger + joint[0])
				if bone >= 0:
					var rest: Quaternion = skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
					var axis: Vector3 = rest.inverse() * Vector3(0, 0, -1.0 if side == &"Left" else 1.0)
					_curls[side].append([bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * Quaternion(axis, joint[1])])


## Metres a standing foot goes back in one round of a walk, for a body with hips at one metre. The middle
## one of all speeds, because the moments when the weight changes the foot say nothing.
func _measure_stride(walk: FighterClip) -> float:
	const STEPS: int = 64
	var ways: PackedFloat32Array = []
	var before: Array[float] = [0.0, 0.0]
	var stood: int = -1
	for k: int in STEPS + 1:
		_read_clip(walk, walk.length * 0.9999 * k / STEPS, false)
		for b: int in _now.size():
			if _ids[b] >= 0:
				skeleton.set_bone_pose_rotation(_ids[b], _now[b])
		_level_feet()
		var stands: int = 0 if _lowest(&"Left") < _lowest(&"Right") else 1
		for side: int in 2:
			var z: float = skeleton.get_bone_global_pose(_leg[SIDES[side]][3 if _leg[SIDES[side]][3] >= 0 else 2]).origin.z
			if stood == side and side == stands:
				ways.append(absf(before[side] - z))
			before[side] = z
		stood = stands
	ways.sort()
	return maxf(0.3, ways[ways.size() / 2] * STEPS / skeleton.motion_scale)


func _show_light(light: ShaderMaterial) -> void:
	for mesh: MeshInstance3D in _meshes:
		mesh.material_overlay = light


## Cloth and hair: every chain of bones with a name of SWINGING.
func _add_springs() -> void:
	var chains: Array[Vector2i] = []
	for bone: int in skeleton.get_bone_count():
		if not _swings(bone) or not skeleton.get_bone_children(bone).is_empty():
			continue
		var top: int = bone
		while _swings(skeleton.get_bone_parent(top)):
			top = skeleton.get_bone_parent(top)
		if top != bone:
			chains.append(Vector2i(top, bone))
	if chains.is_empty():
		return
	_springs = SpringBoneSimulator3D.new()
	skeleton.add_child(_springs)
	_springs.setting_count = chains.size()
	for k: int in chains.size():
		var hair: bool = skeleton.get_bone_name(chains[k].x).to_lower().contains("hair")
		_springs.set_root_bone(k, chains[k].x)
		_springs.set_end_bone(k, chains[k].y)
		_springs.set_radius(k, CLOTH_THICK)
		# Follows its leg a little in a wide stance; all other cloth just hangs.
		var on_leg: bool = skeleton.get_bone_parent(chains[k].x) in [_leg[&"Left"][0], _leg[&"Right"][0]]
		_springs.set_stiffness(k, 2.5 if hair else (1.0 if on_leg else 0.5))
		_springs.set_drag(k, 0.45)
		_springs.set_gravity(k, 0.3 if hair else (2.5 if on_leg else 3.0))
		# A dash of six metres a second would tear the cloth over the head: it feels turns and bends
		# in full, but travel only as the wind of _blow_cloth.
		_springs.set_center_from(k, SpringBoneSimulator3D.CENTER_FROM_NODE)
		_springs.set_center_node(k, _springs.get_path_to(self))
	# The floor, for the cloth of those who lie or kneel.
	_carpet = SpringBoneCollisionPlane3D.new()
	_springs.add_child(_carpet)
	for k: int in chains.size():
		_keep_cloth_out(k, chains[k])


## Shapes that one chain lies on: the leg of its side, both for the middle, and the trunk. Each is made
## so small that it does not touch the chain at rest: a shape that does would spread the cloth like a skirt.
func _keep_cloth_out(chain: int, ends: Vector2i) -> void:
	var joints: PackedVector3Array = []
	var bone: int = ends.y
	while bone != ends.x:
		joints.append(skeleton.get_bone_global_rest(bone).origin)
		bone = skeleton.get_bone_parent(bone)
	var paths: Array[NodePath] = []
	for side: StringName in SIDES:
		var leg: PackedInt32Array = _leg[side]
		var hip: Transform3D = skeleton.get_bone_global_rest(leg[0])
		var knee: Vector3 = skeleton.get_bone_global_rest(leg[1]).origin
		var middle: bool = absf(joints[0].x) < absf(hip.origin.x) * 0.4
		if not middle and signf(joints[0].x) != signf(hip.origin.x):
			continue
		var most: float = _shape.thigh if _shape.thigh > 0.0 else 0.085 * skeleton.motion_scale
		paths.append(_add_shape(leg[0], hip.origin, knee, minf(most, _room(joints, hip.origin, knee))))
	for part: FighterShape.Part in _shape.trunk:
		# Lies across the body, so that back, belly and sides are round.
		var radius: float = (part.front + part.back) * 0.5 * 0.94
		var centre: Vector3 = skeleton.get_bone_global_rest(part.bone).origin + Vector3(0, (part.low + part.high) * 0.5, (part.front - part.back) * 0.5)
		var half: Vector3 = Vector3(maxf(part.wide - radius, 0.001), 0, 0)
		paths.append(_add_shape(part.bone, centre - half, centre + half, minf(radius, _room(joints, centre - half, centre + half))))
	paths.append(_springs.get_path_to(_carpet))
	paths = paths.filter(func(path: NodePath) -> bool: return not path.is_empty())
	_springs.set_enable_all_child_collisions(chain, false)
	_springs.set_collision_count(chain, paths.size())
	for k: int in paths.size():
		_springs.set_collision_path(chain, k, paths[k])


## Radius around a line that leaves the joints of a chain free.
func _room(joints: PackedVector3Array, from: Vector3, to: Vector3) -> float:
	var least: float = INF
	for joint: Vector3 in joints:
		least = minf(least, joint.distance_to(Geometry3D.get_closest_point_to_segment(joint, from, to)))
	return least - CLOTH_THICK - 0.005


## Air that meets the cloth, seen from the skeleton.
func _blow_cloth(delta: float) -> void:
	if _springs == null or delta <= 0.0:
		return
	var speed: Vector3 = ((position - _place_before) / delta).limit_length(8.0)
	_place_before = position
	_wind = _wind.lerp(global_transform.basis.inverse() * -speed, 1.0 - exp(-10.0 * delta))
	_springs.external_force = _wind * 0.10
	_carpet.position_offset.y = -position.y


## A capsule around a line of the rest pose, moved by the bone. Empty if it would be too thin to help.
func _add_shape(bone: int, from: Vector3, to: Vector3, radius: float) -> NodePath:
	if radius < 0.03:
		return NodePath()
	var rest: Transform3D = skeleton.get_bone_global_rest(bone).orthonormalized()
	var shape: SpringBoneCollisionCapsule3D = SpringBoneCollisionCapsule3D.new()
	_springs.add_child(shape)
	shape.radius = radius
	shape.height = from.distance_to(to) + radius * 2.0
	shape.bone_name = skeleton.get_bone_name(bone)
	shape.position_offset = rest.affine_inverse() * ((from + to) * 0.5)
	shape.rotation_offset = Quaternion(Vector3.UP, rest.basis.inverse() * from.direction_to(to))
	return _springs.get_path_to(shape)


func _swings(bone: int) -> bool:
	if bone < 0 or _ids.has(bone):
		return false
	var name: String = skeleton.get_bone_name(bone).to_lower()
	for word: String in SWINGING:
		if name.contains(word):
			return true
	return false


