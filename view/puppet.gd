class_name Puppet
extends Node3D
## Test character made of simple shapes. Only shows what the fight says; the real
## models of build step 4 replace this file and nothing else.

const HIP: float = 0.46
const KNEE: float = 0.44
const FOOT: float = 0.07
## Turned a little to the camera, so the face can be seen.
const YAW: float = 58.0

var id: StringName

var _pose: PackedFloat32Array = []
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _joints: Array[Node3D] = []
var _mic: Node3D
var _wheel: Node3D
var _thread: Node3D
var _stars: Node3D
var _plane: Node3D
var _aura: MeshInstance3D
var _yaw: float = 0.0
var _shake: float = 0.0


func _init(fighter: StringName, second_color: bool) -> void:
	id = fighter
	_pose.resize(Poses.COUNT)
	for i: int in Poses.COUNT:
		_pose[i] = Poses.STAND[i]
	_build(second_color)


## `clock` runs with the picture, for movements the fight does not know about.
func show_state(sim: FightSim, i: int, clock: float, delta: float) -> void:
	var fighter: FighterState = sim.fighters[i]
	var target: Array = _wanted_pose(sim, i, clock)
	var speed: float = 34.0 if fighter.act == FighterState.Act.MOVE else 20.0
	var part: float = 1.0 - exp(-speed * delta)
	for k: int in Poses.COUNT:
		_pose[k] = lerpf(_pose[k], target[k], part)
	_apply_pose()
	_shake = 0.035 if sim.freeze > 0 and fighter.act == FighterState.Act.HIT else 0.0
	position = Vector3(fighter.x / 1000.0 + sin(clock * 90.0) * _shake, fighter.y / 1000.0, 0.0)
	if fighter.act in [FighterState.Act.DOWN, FighterState.Act.OUT]:
		position.y += 0.16
	_yaw = lerpf(_yaw, YAW * fighter.face, 1.0 - exp(-18.0 * delta))
	rotation_degrees.y = _yaw
	_show_extras(sim, i, clock)


func _wanted_pose(sim: FightSim, i: int, clock: float) -> Array:
	var fighter: FighterState = sim.fighters[i]
	if sim.phase == FightSim.Phase.FINISHER:
		if fighter.act == FighterState.Act.WIN:
			return Poses.PRAY if id == Fighters.GANDHI else Poses.TALK
		return Poses.SORRY if sim.phase_tick > 90 else Poses.DIZZY
	if sim.phase >= FightSim.Phase.ROUND_END and fighter.health > 0 and fighter.act == FighterState.Act.IDLE:
		return Poses.WIN
	match fighter.act:
		FighterState.Act.WALK:
			return Poses.WALK_A if fmod(clock * 3.4, 1.0) < 0.5 else Poses.WALK_B
		FighterState.Act.CROUCH, FighterState.Act.JUMP_START, FighterState.Act.GET_UP:
			return Poses.CROUCH
		FighterState.Act.AIR:
			return Poses.JUMP
		FighterState.Act.BLOCK, FighterState.Act.GUARD:
			return Poses.BLOCK_LOW if sim.is_low(i) else Poses.BLOCK
		FighterState.Act.HIT:
			return Poses.HURT
		FighterState.Act.FALL:
			return Poses.FALLING
		FighterState.Act.DOWN, FighterState.Act.OUT:
			return Poses.LYING
		FighterState.Act.HELD:
			return Poses.HELD
		FighterState.Act.HOLDING:
			return Poses.HUG
		FighterState.Act.DIZZY:
			return Poses.DIZZY if sim.phase == FightSim.Phase.FINISH else Poses.SORRY
		FighterState.Act.WIN:
			return Poses.PRAY if id == Fighters.GANDHI else Poses.WIN
		FighterState.Act.MOVE:
			var move: Move = sim.def_move(i)
			var pair: Array = Poses.of_move(id, fighter.move)
			# Reach the hitting pose exactly when the hit can happen.
			if fighter.tick < move.startup - 2:
				return pair[0]
			return pair[1] if fighter.tick < move.startup + move.active + 8 else Poses.STAND
	var breath: Array = Poses.STAND.duplicate()
	breath[0] += sin(clock * 3.2) * 2.0
	breath[2] += sin(clock * 3.2) * 4.0
	breath[4] -= sin(clock * 3.2) * 4.0
	return breath


func _apply_pose() -> void:
	var lowest: float = maxf(_leg_length(_pose[6], _pose[7]), _leg_length(_pose[8], _pose[9]))
	_hips.position.y = lowest + FOOT
	_torso.rotation_degrees.x = _pose[0]
	_head.rotation_degrees.x = _pose[1]
	for k: int in 4:
		# Shoulders, elbows and hips swing forward, knees bend back.
		_joints[k].rotation_degrees.x = -_pose[2 + k]
	_joints[4].rotation_degrees.x = -_pose[6]
	_joints[5].rotation_degrees.x = _pose[7]
	_joints[6].rotation_degrees.x = -_pose[8]
	_joints[7].rotation_degrees.x = _pose[9]
	rotation_degrees.x = 0.0
	_hips.rotation_degrees.x = _pose[10]
	if _pose[10] < -20.0:
		_hips.position.y = lerpf(_hips.position.y, 0.12, clampf(-_pose[10] / 88.0, 0.0, 1.0))


func _leg_length(hip: float, knee: float) -> float:
	return HIP * cos(deg_to_rad(hip)) + KNEE * cos(deg_to_rad(hip - knee))


func _show_extras(sim: FightSim, i: int, clock: float) -> void:
	var fighter: FighterState = sim.fighters[i]
	var other: FighterState = sim.fighters[1 - i]
	var in_move: bool = fighter.act == FighterState.Act.MOVE
	if _mic != null:
		_mic.visible = sim.phase == FightSim.Phase.FINISHER \
				or (in_move and fighter.move == Move.Id.SPECIAL and fighter.tick < 20)
	if _wheel != null:
		_wheel.visible = in_move and fighter.move == Move.Id.SPECIAL_DOWN \
				and fighter.tick <= sim.def_move(i).counter_to
		_wheel.rotation.x = clock * 16.0
	_thread.visible = fighter.act == FighterState.Act.HIT and fighter.stun >= 46 \
			and other.move == Move.Id.SPECIAL_DOWN and sim.defs[1 - i].id == Fighters.GANDHI
	_stars.visible = fighter.act == FighterState.Act.DIZZY and sim.phase == FightSim.Phase.FINISH
	_stars.rotation.y = clock * 5.0
	if _plane != null:
		_plane.visible = sim.is_away(i)
	_aura.visible = fighter.with_power == 1 or (in_move and Move.is_super(fighter.move))
	_aura.scale = Vector3(0.55, 1.12, 0.55) * (1.0 + sin(clock * 24.0) * 0.05)


# --- Building ---------------------------------------------------------------

func _build(second_color: bool) -> void:
	if id not in [Fighters.MODI, Fighters.GANDHI]:
		_build_plain(second_color)
		return
	var modi: bool = id == Fighters.MODI
	var skin: Material = Toon.paint(FighterLooks.of(id)["colors"][2])
	var white: Material = Toon.paint(Color("f6f1e4"))
	var cloth: Material = Toon.paint(Color("f3efe6") if not second_color else Color("bcd7f5"))
	var vest: Material = Toon.paint(Color("f07d1a") if not second_color else Color("1f7a4d"))
	var shoe: Material = Toon.paint(Color("3b2a20"))
	_hips = Node3D.new()
	add_child(_hips)
	_torso = Node3D.new()
	_hips.add_child(_torso)
	if modi:
		Toon.add(_torso, Toon.pill(0.25, 0.68), cloth, Vector3(0, 0.27, 0), Vector3(1.05, 1, 0.92))
		Toon.add(_torso, Toon.pill(0.262, 0.6), vest, Vector3(0, 0.33, 0.0), Vector3(1.05, 1, 0.96))
		Toon.add(_torso, Toon.box(Vector3(0.05, 0.42, 0.04)), cloth, Vector3(0, 0.34, 0.245))
		Toon.add(_hips, Toon.pill(0.25, 0.52), cloth, Vector3(0, -0.12, 0), Vector3(1.0, 1, 0.9))
	else:
		Toon.add(_torso, Toon.pill(0.18, 0.62), skin, Vector3(0, 0.27, 0), Vector3(1.1, 1, 0.85))
		Toon.add(_torso, Toon.pill(0.11, 0.72), cloth, Vector3(0.02, 0.3, 0.05), Vector3(1, 1, 1.4), Vector3(0, 0, 34))
		Toon.add(_hips, Toon.pill(0.21, 0.44), cloth, Vector3(0, -0.05, 0), Vector3(1.05, 1, 0.95))
	var wide: float = 0.3 if modi else 0.23
	var thick: float = 0.085 if modi else 0.06
	for side: int in [-1, 1]:
		_add_limb(_torso, Vector3(wide * side, 0.5, 0), 0.3, 0.28, thick, cloth if modi else skin, skin, 0.1 if modi else 0.085)
	for side: int in [-1, 1]:
		_add_limb(_hips, Vector3(0.12 * side, 0, 0), HIP, KNEE, thick + 0.02, cloth, white if modi else skin, 0.0)
		Toon.add(_joints[-1], Toon.pill(0.075, 0.27), shoe, Vector3(0, -KNEE, 0.06), Vector3.ONE, Vector3(90, 0, 0))
	_build_head(modi, skin, white)
	_build_props(modi)


## Everybody without a body of his own here: shirt, trousers and dark hair in the colours of FighterLooks.
func _build_plain(second_color: bool) -> void:
	var colors: Array = FighterLooks.of(id)["colors"]
	var skin: Material = Toon.paint(colors[2])
	var shirt: Material = Toon.paint(colors[1 if second_color else 0])
	var trousers: Material = Toon.paint(Color("2b3040"))
	var shoe: Material = Toon.paint(Color("2a2422"))
	_hips = Node3D.new()
	add_child(_hips)
	_torso = Node3D.new()
	_hips.add_child(_torso)
	Toon.add(_torso, Toon.pill(0.22, 0.66), shirt, Vector3(0, 0.27, 0), Vector3(1.08, 1, 0.86))
	Toon.add(_hips, Toon.pill(0.2, 0.42), trousers, Vector3(0, -0.02, 0), Vector3(1.05, 1, 0.9))
	for side: int in [-1, 1]:
		_add_limb(_torso, Vector3(0.27 * side, 0.5, 0), 0.3, 0.28, 0.07, shirt, skin, 0.09)
	for side: int in [-1, 1]:
		_add_limb(_hips, Vector3(0.12 * side, 0, 0), HIP, KNEE, 0.09, trousers, trousers, 0.0)
		Toon.add(_joints[-1], Toon.pill(0.075, 0.27), shoe, Vector3(0, -KNEE, 0.06), Vector3.ONE, Vector3(90, 0, 0))
	_build_head(false, skin, Toon.paint(Color("2a2624")))
	Toon.add(_head, Toon.ball(0.275), Toon.paint(Color("2a2624")), Vector3(0, 0.3, -0.05), Vector3(0.99, 0.98, 0.98))
	_build_signs()


func _add_limb(parent: Node3D, at: Vector3, upper: float, lower: float, radius: float,
		first: Material, second: Material, fist: float) -> void:
	var root_joint: Node3D = Node3D.new()
	root_joint.position = at
	parent.add_child(root_joint)
	Toon.add(root_joint, Toon.pill(radius, upper + radius), first, Vector3(0, -upper / 2.0, 0))
	var middle: Node3D = Node3D.new()
	middle.position.y = -upper
	root_joint.add_child(middle)
	Toon.add(middle, Toon.pill(radius * 0.9, lower + radius), second, Vector3(0, -lower / 2.0, 0))
	if fist > 0.0:
		Toon.add(middle, Toon.ball(fist), second, Vector3(0, -lower - 0.03, 0))
	_joints.append(root_joint)
	_joints.append(middle)


## Big heads: easy to recognise on a phone.
func _build_head(modi: bool, skin: Material, white: Material) -> void:
	_head = Node3D.new()
	_head.position = Vector3(0, 0.62, 0.02)
	_torso.add_child(_head)
	var ink: Material = Toon.paint(Toon.INK, false)
	var eye: Material = Toon.paint(Color.WHITE, false)
	Toon.add(_head, Toon.ball(0.27), skin, Vector3(0, 0.22, 0), Vector3(0.94, 1.08, 0.98))
	for side: int in [-1, 1]:
		Toon.add(_head, Toon.ball(0.07), skin, Vector3(0.25 * side, 0.2, 0), Vector3(0.6, 1.25 if modi else 1.6, 1))
		Toon.add(_head, Toon.ball(0.055), eye, Vector3(0.095 * side, 0.27, 0.235), Vector3(1.1, 1.1, 0.6))
		Toon.add(_head, Toon.ball(0.026), ink, Vector3(0.09 * side, 0.265, 0.272))
		var brow: Material = white if modi else Toon.paint(Color("8d8a86"), false)
		Toon.add(_head, Toon.pill(0.018, 0.12), brow, Vector3(0.1 * side, 0.36, 0.235), Vector3.ONE, Vector3(0, 0, 90 + 12 * side))
		var frame: float = 0.078 if modi else 0.092
		Toon.add(_head, Toon.ring(frame - 0.013, frame), ink, Vector3(0.1 * side, 0.27, 0.272), Vector3.ONE, Vector3(90, 0, 0))
	Toon.add(_head, Toon.ball(0.05), skin, Vector3(0, 0.2, 0.285), Vector3(1, 1.1, 1))
	if modi:
		Toon.add(_head, Toon.ball(0.275), white, Vector3(0, 0.3, -0.05), Vector3(0.99, 0.98, 0.98))
		Toon.add(_head, Toon.ball(0.22), white, Vector3(0, 0.05, 0.09), Vector3(1.02, 0.86, 0.95))
		Toon.add(_head, Toon.pill(0.034, 0.2), white, Vector3(0, 0.135, 0.285), Vector3.ONE, Vector3(0, 0, 90))
		Toon.add(_head, Toon.pill(0.014, 0.11), Toon.paint(Color("7a2f26"), false), Vector3(0, 0.085, 0.297), Vector3.ONE, Vector3(0, 0, 90))
	else:
		Toon.add(_head, Toon.pill(0.026, 0.19), Toon.paint(Color("d8d4cc")), Vector3(0, 0.12, 0.262), Vector3.ONE, Vector3(0, 0, 90))
		Toon.add(_head, Toon.pill(0.014, 0.13), Toon.paint(Color("7a2f26"), false), Vector3(0, 0.055, 0.25), Vector3.ONE, Vector3(0, 0, 90))


func _build_props(modi: bool) -> void:
	var hand: Node3D = _joints[1]
	if modi:
		_mic = Node3D.new()
		hand.add_child(_mic)
		Toon.add(_mic, Toon.pill(0.03, 0.22), Toon.paint(Color("33343c")), Vector3(0, -0.32, 0.1), Vector3.ONE, Vector3(90, 0, 0))
		Toon.add(_mic, Toon.ball(0.065), Toon.paint(Color("9aa0ad")), Vector3(0, -0.32, 0.24))
		_plane = Node3D.new()
		_plane.position = Vector3(0, -0.35, 0)
		_hips.add_child(_plane)
		var body: Material = Toon.paint(Color("f4f4f4"))
		var tail: Material = Toon.paint(Color("f07d1a"))
		Toon.add(_plane, Toon.pill(0.3, 2.6), body, Vector3.ZERO, Vector3.ONE, Vector3(90, 0, 0))
		Toon.add(_plane, Toon.box(Vector3(3.0, 0.07, 0.55)), body, Vector3(0, -0.05, 0.1))
		Toon.add(_plane, Toon.box(Vector3(0.07, 0.6, 0.4)), tail, Vector3(0, 0.4, -1.1))
	else:
		# The lathi: long enough to explain the reach of the sweep.
		Toon.add(hand, Toon.pill(0.022, 1.5), Toon.paint(Color("8a5a2b")), Vector3(0, -0.72, 0.02))
		_wheel = Node3D.new()
		_wheel.position = Vector3(0, 0.3, 0.62)
		_torso.add_child(_wheel)
		var wood: Material = Toon.paint(Color("a8662b"))
		Toon.add(_wheel, Toon.ring(0.44, 0.52), wood, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, 90))
		for k: int in 4:
			Toon.add(_wheel, Toon.pill(0.022, 0.96), wood, Vector3.ZERO, Vector3.ONE, Vector3(45 * k, 0, 0))
	_build_signs()


## What the fight does to anybody.
func _build_signs() -> void:
	_thread = Node3D.new()
	_torso.add_child(_thread)
	for k: int in 6:
		Toon.add(_thread, Toon.ring(0.3, 0.325), Toon.paint(Color("fff7dd")), Vector3(0, -0.02 + k * 0.1, 0), Vector3(1.15, 1, 1), Vector3(8 - k * 3, 0, 6))
	_stars = Node3D.new()
	_stars.position = Vector3(0, 0.6, 0)
	_head.add_child(_stars)
	for k: int in 5:
		var angle: float = TAU * k / 5.0
		Toon.add(_stars, Toon.ball(0.05), Toon.glow(Color("ffd21f")), Vector3(cos(angle), 0, sin(angle)) * 0.36)
	_aura = Toon.add(self, Toon.ball(1.0), Toon.glow(Color(1.0, 0.75, 0.15, 0.2)), Vector3(0, 0.95, 0), Vector3(0.75, 1.15, 0.75))
	for extra: Node3D in [_mic, _wheel, _thread, _stars, _plane, _aura]:
		if extra != null:
			extra.visible = false
