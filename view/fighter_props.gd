class_name FighterProps
extends Node3D
## Things a fighter holds or has around him. Which ones he has stands in FighterLooks. Things in a hand
## hang on its bone; the grip is worked out from the fingers, so it fits any body. Everything that comes
## and goes follows from the ticks of the fight, so a jump back in time shows it right again.

const STICK: float = 1.5
## Both hands are needed: the stick lies on the floor beside him.
const PUT_DOWN: Array[StringName] = [&"pray", &"sorry"]
## Things lie across the fist: this far from the fingers towards the thumb, in degrees.
const TILT: float = 55.0
## Only the Charkha stuns for this long, see FightSim._catch. The move itself is over sooner.
const CAUGHT_STUN: int = 46

static var _paints: Dictionary[StringName, StandardMaterial3D] = {}

var id: StringName
var skeleton: Skeleton3D
var mic: Node3D
## The long thing in his hands now: stick, broom or placard, and how long it is.
var stick: Node3D
var length: float = STICK
var wheel: Node3D
var thread: Node3D
var stars: Node3D
var plane: Node3D
var sparks: CPUParticles3D
var potato: MeshInstance3D
var machine: SonaMachine
var power_switch: PowerSwitch
var flames: RocketFlames
var glint: MeshInstance3D
var breath: CoughCloud
var snap: MeshInstance3D
var aura: Node3D
var ball: HandBall
var scooty: Scooty
var air: AirRing
var whistle: Node3D
var hug: HugAir
var trail: StickTrail
var sweep: Puffs
## Where the first hand has to be to hold something that stands in the room, and how much it does.
var pull: float = 0.0
var pull_at: Vector3

var _long: Dictionary[StringName, Node3D] = {}
var _size: float = 1.0
var _holds: Dictionary[StringName, Transform3D] = {}
var _bones: Dictionary[StringName, int] = {}
var _wheel_turns: Node3D
## From the lower end of the stick to the fist, as the clip says, and how much the second fist holds.
var _grip: float = 0.6
var _second: float = 0.0
## Where the stick is held now, before it is pushed back by a body in front of it.
var _at: Transform3D
var _held_at: float = 0.6
## How far it is pushed back through the hands.
var _taken: float = 0.0
## Breast to breast there is no room in front of the fist at all: how far he has raised the tip past the other.
var _raised: float = 0.0
## How he is held or holds somebody, or did so last.
var _close: FighterState.Act = FighterState.Act.HELD
var _holding: bool = true
var _laid: float = 0.0
## Size of a thing that comes and goes, and where its flat side looks (zero: as the hand turns it).
var _swells: float = 1.0
var _flat: Vector3
var _upright: float = 0.0
var _wheel_size: float = 0.0
var _started: bool = false
var _hand: StringName = &"Right"
## He turned around, so the other fist leads now: where the stick was then, and how much of that is left.
var _turned_from: Transform3D
var _turned: float = 0.0


func _init(fighter: StringName, bones: Skeleton3D) -> void:
	id = fighter
	skeleton = bones
	_size = skeleton.motion_scale / 0.9167
	for bone: StringName in [&"LeftHand", &"RightHand", &"Head", &"UpperChest", &"Hips", &"Spine"]:
		_bones[bone] = skeleton.find_bone(bone)
	for side: StringName in [&"Left", &"Right"]:
		_holds[side] = _find_grip(side)
	var looks: Dictionary = FighterLooks.of(id)
	for thing: StringName in looks["things"]:
		match thing:
			&"mic": mic = _build_mic()
			&"plane": plane = _build_plane()
			&"wheel": wheel = _build_wheel()
			&"potato": potato = HandThings.potato(false)
			&"flames": flames = RocketFlames.new(_size)
			&"machine": machine = SonaMachine.new()
			&"glint": glint = HandThings.glint()
			&"breath": breath = CoughCloud.new(0.17, 7)
			&"power_switch": power_switch = PowerSwitch.new()
			&"snap": snap = HandThings.glint()
			&"aura": aura = _build_aura()
			&"crowds":
				CrowdView.files_of(Move.Shot.MEDIA)
				CrowdView.files_of(Move.Shot.BHAKT)
			&"ball": ball = HandBall.new()
			&"scooty": scooty = Scooty.new()
			&"air": air = AirRing.new()
			&"whistle": whistle = HandThings.whistle()
			&"hug": hug = HugAir.new()
			&"trail":
				trail = StickTrail.new()
				sweep = Puffs.new(12, Color(0.86, 0.80, 0.70, 0.55))
	for clip: StringName in looks["long"]:
		var long: Node3D = null
		match looks["long"][clip]:
			&"stick": long = _build_stick()
			&"broom": long = HandThings.broom()
			&"placard": long = HandThings.placard()
		_long[clip] = long
	stick = _long.get(&"", _long.values()[0] if not _long.is_empty() else null)
	thread = _build_thread()
	stars = _build_stars()
	sparks = _build_sparks()
	for part: Node3D in [mic, wheel, thread, stars, plane, potato, machine, power_switch, flames, glint, breath, snap, aura, ball, scooty, air, whistle, hug, trail, sweep] + _long.values():
		if part != null:
			part.visible = false
			add_child(part)
	add_child(sparks)
	if scooty != null:
		scooty.helmet.visible = false
		add_child(scooty.helmet)


## The wheel stands between him and the other: with little room it is a small one.
func fit_wheel(room: float) -> void:
	const RIM: float = 0.44
	const BELLY: float = 0.18
	var radius: float = clampf((room - BELLY * _size) * 0.5, 0.24, RIM * _size)
	wheel.scale = Vector3.ONE * maxf(0.01, _wheel_size * radius / RIM)
	wheel.position.z = skeleton.get_bone_global_pose(_bones[&"Hips"]).origin.z + BELLY * _size + radius


## The hand of this side is closed around something. Asked before the thing is placed.
func fist(side: StringName) -> bool:
	if side != _hand and _second < 0.7:
		return false
	return (mic != null and mic.visible and side == _hand) or (stick != null and stick.visible and _holding)


func show_state(sim: FightSim, i: int, clip: FighterClip, time: float, clock: float, delta: float) -> void:
	var fighter: FighterState = sim.fighters[i]
	var in_move: bool = fighter.act == FighterState.Act.MOVE
	var finisher: bool = sim.phase == FightSim.Phase.FINISHER and fighter.act == FighterState.Act.WIN
	# A mirrored fighter holds his things in the other hand.
	var before: StringName = _hand
	_hand = &"Left" if fighter.face < 0 else &"Right"
	if _hand != before and _started:
		_turned = 1.0
		_second = 0.0
		if stick != null:
			_turned_from = stick.transform
	_started = true
	_turned = move_toward(_turned, 0.0, delta * 6.0)
	if mic != null:
		mic.visible = finisher or (in_move and fighter.move == Move.Id.SPECIAL and fighter.tick < 34)
		if mic.visible:
			mic.transform = _in_hand(0.0)
			if finisher:
				# A speaker turns it to his mouth, as far as a wrist can.
				var mouth: Vector3 = skeleton.get_bone_global_pose(_bones[&"Head"]) * Vector3(0, 0.03, 0.12)
				var up: Vector3 = mic.basis.y.normalized()
				var way: Vector3 = (mouth - mic.position).normalized()
				mic.basis = Basis(Quaternion(up, up.slerp(way, minf(1.0, 0.8 / maxf(0.01, up.angle_to(way)))).normalized())) * mic.basis
	if wheel != null:
		var spins: bool = in_move and sim.def_move(i).counter_to > 0 and fighter.tick <= sim.def_move(i).counter_to
		_wheel_size = move_toward(_wheel_size, 1.0 if spins else 0.0, delta * 9.0)
		wheel.visible = _wheel_size > 0.01
		wheel.scale = Vector3.ONE * maxf(0.01, _wheel_size) * _size
		var hips: Vector3 = skeleton.get_bone_global_pose(_bones[&"Hips"]).origin
		wheel.position = Vector3(0, hips.y + 0.22 * _size, hips.z + 0.62 * _size)
		_wheel_turns.rotation.x = clock * 15.0
	if stick != null:
		_show_long(sim, i, clip, time, delta)
	var frame: float = time * FighterClips.RATE
	pull = 0.0
	if potato != null:
		_show_potato(fighter, clip, frame)
	if machine != null:
		_stand(machine, fighter, clip.name == &"machine")
		if machine.visible:
			machine.show_at(frame, clock)
	if power_switch != null:
		_stand(power_switch, fighter, clip.name == &"bijli")
		if power_switch.visible:
			power_switch.show_at(frame, clock)
			pull = smoothstep(12.0, 18.0, frame) * (1.0 - smoothstep(53.0, 57.0, frame))
			pull_at = power_switch.transform * power_switch.grip()
	if flames != null:
		flames.visible = clip.name == &"escape_up"
		if flames.visible:
			flames.show_at(frame, clock, skeleton)
	if glint != null:
		_show_glint(clip, frame)
	if breath != null:
		_show_breath(clip, frame, clock)
	if snap != null:
		_show_snap(clip, frame)
	if aura != null:
		_show_aura(clip, frame)
	if hug != null:
		_show_hug(sim, i, clip, frame)
	if trail != null:
		_show_swing(fighter, clip, frame)
	if ball != null:
		_show_ball(fighter, clip, frame)
	if scooty != null:
		_show_scooty(fighter, clip, frame, clock)
	if air != null:
		air.visible = clip.name == &"cholbe_na"
		if air.visible:
			air.show_at(frame, _palm(_hand), _size, sim.def_move(i).reach / 1000.0 if in_move else 0.9, fighter.with_power == 1)
		elif clip.name == &"hamba" and frame > FighterLooks.SHOUT and frame < FighterLooks.SHOUT + 40.0:
			air.visible = true
			air.shout(frame - FighterLooks.SHOUT, skeleton.get_bone_global_pose(_bones[&"Head"]) * (Vector3(0, 0.03, 0.10) * _size), _size)
	if whistle != null:
		whistle.visible = clip.name == &"khela" and frame > 3.0 and frame < 25.0
		if whistle.visible:
			var head: Transform3D = skeleton.get_bone_global_pose(_bones[&"Head"])
			whistle.transform = Transform3D(head.basis.orthonormalized().scaled(Vector3.ONE * _size), head * (Vector3(0, 0.022, 0.125) * _size))
	thread.visible = fighter.act == FighterState.Act.HIT and fighter.stun == CAUGHT_STUN \
			and FighterLooks.of(sim.defs[1 - i].id)["things"].has(&"wheel")
	if thread.visible:
		# From the hips to the shoulders, however he bends.
		var low: Transform3D = skeleton.get_bone_global_pose(_bones[&"Spine"])
		var up: Vector3 = (skeleton.get_bone_global_pose(_bones[&"Head"]).origin - low.origin).normalized()
		var side: Vector3 = up.cross(low.basis.z).normalized()
		thread.transform = Transform3D(Basis(side, up, side.cross(up)) * _size, low.origin)
	stars.visible = fighter.act == FighterState.Act.DIZZY and sim.phase == FightSim.Phase.FINISH
	if stars.visible:
		var head: Transform3D = skeleton.get_bone_global_pose(_bones[&"Head"])
		stars.position = head * Vector3(0, 0.27 * _size, 0)
		stars.rotation = Vector3(0.16, clock * 3.4, 0)
		for k: int in stars.get_child_count():
			(stars.get_child(k) as Node3D).rotation.y = clock * 5.0 + k
	if plane != null:
		plane.visible = sim.is_away(i)
		plane.rotation = Vector3(-0.35 if fighter.tick < FightSim.LANDING_LOCK else 0.5, 0, 0.06 * sin(clock * 9.0))
	sparks.emitting = fighter.with_power == 1 or (in_move and Move.is_super(fighter.move))


## Something as long as a stick. Gandhi Ji always has his; broom and placard grow out of the fists and shrink again.
func _show_long(sim: FightSim, i: int, clip: FighterClip, time: float, delta: float) -> void:
	var fighter: FighterState = sim.fighters[i]
	var always: bool = _long.has(&"")
	if not always:
		var now: Node3D = _long.get(clip.name)
		for other: Node3D in _long.values():
			other.visible = other == now
		if now == null:
			_second = 0.0
			return
		stick = now
		length = now.get_meta(&"length")
	else:
		stick.visible = wheel == null or not wheel.visible
	var hold: Vector2 = clip.hold_at(time)
	if fighter.act == FighterState.Act.HELD:
		# Only its end shows in front of the fist, the rest is behind his shoulder.
		hold = Vector2(0.08, 0.0)
		_taken = move_toward(_taken, 0.0, delta * 9.0)
	var quick: float = 1.0 - exp(-22.0 * delta)
	_grip = lerpf(_grip, hold.x, quick) if always else hold.x
	_second = lerpf(_second, hold.y, quick if _turned <= 0.0 else 1.0 - exp(-7.0 * delta))
	var near: bool = fighter.act in [FighterState.Act.HELD, FighterState.Act.HOLDING]
	if near:
		_close = fighter.act
	_upright = move_toward(_upright, 1.0 if near else 0.0, delta * 9.0)
	var lies: bool = fighter.act in [FighterState.Act.DOWN, FighterState.Act.OUT] or (fighter.act == FighterState.Act.FALL and fighter.vy < 0)
	_laid = move_toward(_laid, 1.0 if lies else 0.0, delta * 7.0)
	_holding = clip.name not in PUT_DOWN
	_swells = 1.0
	if not always:
		var frame: float = time * FighterClips.RATE
		_swells = smoothstep(0.0, 5.0, frame) * (1.0 - smoothstep(clip.length * FighterClips.RATE - 12.0, clip.length * FighterClips.RATE - 5.0, frame))
		stick.visible = _swells > 0.02
		_flat = _flat_side(clip.name, frame)
	_hold_stick()
	if not _holding:
		stick.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(89.3)), Vector3(0.42 if fighter.face > 0 else -0.42, 0.03, -0.7) * _size)


## Where the flat side of the broom or the board looks, seen from him.
func _flat_side(clip: StringName, frame: float) -> Vector3:
	if clip == &"jhaadu":
		return Vector3(0, 1, -0.35)
	# To the camera and a little to the other; for the blow the board comes down flat.
	var camera: Vector3 = Vector3(-0.8 if _hand == &"Right" else 0.8, 0.0, 0.6)
	return camera.lerp(Vector3(0, -0.6, 1), smoothstep(24.0, 28.0, frame)).lerp(camera, smoothstep(38.0, 46.0, frame))


func _show_potato(fighter: FighterState, clip: FighterClip, frame: float) -> void:
	potato.visible = (clip.name == &"aloo" and frame > 4.0 and frame < clip.hit * FighterClips.RATE - 0.4) or (clip.name == &"machine" and machine != null and machine.in_hand(frame) >= 0)
	if not potato.visible:
		return
	potato.material_override = HandThings.potato_paint(fighter.with_power == 1)
	var side: StringName = _hand if clip.name == &"aloo" or machine.in_hand(frame) % 2 == 1 else free_side()
	var hand: Transform3D = skeleton.get_bone_global_pose(_bones[side + "Hand"]) * _holds[side]
	potato.transform = Transform3D(hand.basis.scaled(Vector3.ONE * _size), hand.origin - hand.basis.z.normalized() * 0.015)


## Stands on the floor beside or behind him, on the side away from the camera.
func _stand(thing: Node3D, fighter: FighterState, shown: bool) -> void:
	thing.visible = shown
	if shown:
		thing.scale = Vector3(fighter.face, 1, 1) * _size


## The little star beside the eye of somebody who winks: always his left one, see the shape in the models.
func _show_glint(clip: FighterClip, frame: float) -> void:
	var since: float = -1.0
	for row: Array in FighterLooks.FACES.get(clip.name, []):
		if row[2] == &"wink" and clip.name == FighterLooks.ROWS[Fighters.RAHUL]["finisher"]:
			since = frame - row[0]
	glint.visible = since > 7.0 and since < 23.0
	if glint.visible:
		var head: Transform3D = skeleton.get_bone_global_pose(_bones[&"Head"])
		glint.position = head * (Vector3(0.062, 0.070, 0.095) * _size)
		glint.scale = Vector3.ONE * maxf(0.01, sin(PI * (since - 7.0) / 16.0)) * 0.75 * _size
		(glint.material_override as ShaderMaterial).set_shader_parameter(&"turn", since * 0.09)


## Middle of a flat hand.
func _palm(side: StringName) -> Vector3:
	return skeleton.get_bone_global_pose(_bones[side + "Hand"]) * _holds[side].origin


## A spark between his fingers calls the reporters.
func _show_snap(clip: FighterClip, frame: float) -> void:
	var since: float = frame - 11.0
	snap.visible = clip.name == &"godi_media" and since > 0.0 and since < 8.0
	if snap.visible:
		snap.position = _palm(_hand) + Vector3(0, 0.05, 0.04) * _size
		snap.scale = Vector3.ONE * (0.5 + 5.5 * exp(-since * 0.45)) * _size
		(snap.material_override as ShaderMaterial).set_shader_parameter(&"turn", since * 0.12)


## The light in which he sees himself.
func _show_aura(clip: FighterClip, frame: float) -> void:
	var light: float = smoothstep(18.0, 38.0, frame) * (1.0 - smoothstep(54.0, 66.0, frame)) if clip.name == &"bhakt" else 0.0
	aura.visible = light > 0.01
	if aura.visible:
		var chest: Vector3 = skeleton.get_bone_global_pose(_bones[&"UpperChest"] if _bones[&"UpperChest"] >= 0 else _bones[&"Spine"]).origin
		# Behind him as the camera sees it.
		aura.position = chest + Vector3(0.45 if _hand == &"Right" else -0.45, 0.12, -0.1)
		aura.scale = Vector3.ONE * _size
		var rays: MeshInstance3D = aura.get_child(0)
		rays.scale = Vector3.ONE * (0.4 + 0.6 * light) * (1.0 + 0.03 * sin(frame * 0.5))
		(rays.material_override as ShaderMaterial).set_shader_parameter(&"light", light)
		(rays.material_override as ShaderMaterial).set_shader_parameter(&"turn", frame * 0.012)


func _show_hug(sim: FightSim, i: int, clip: FighterClip, frame: float) -> void:
	var fighter: FighterState = sim.fighters[i]
	var hold: float = -1.0
	if fighter.act == FighterState.Act.HOLDING and fighter.hold_move == Move.Id.SPECIAL_FORWARD:
		hold = fighter.tick
	var run: float = frame if clip.name == &"jhappi" and fighter.act == FighterState.Act.MOVE else -1.0
	hug.visible = hold >= 0.0 or (run > HugAir.RUNS.x and run < HugAir.RUNS.y)
	if hug.visible:
		hug.show_at(run, hold, FightSim.HOLD_TICKS - 5.0, 1.0 if _hand == &"Right" else -1.0, _size, fighter.with_power == 1)


## Air behind the stick, and dust where it sweeps the floor.
func _show_swing(fighter: FighterState, clip: FighterClip, frame: float) -> void:
	if fighter.act == FighterState.Act.MOVE and stick != null and stick.visible and _turned <= 0.0 and _taken < 0.2:
		trail.follow(clip.name, frame, stick.transform.orthonormalized(), length * _swells,
				smoothstep(clip.hit * FighterClips.RATE - 9.0, clip.hit * FighterClips.RATE - 5.0, frame) * float(clip.name != &"salt"), fighter.with_power == 1)
	else:
		trail.forget()
	var far: float = FighterLooks.SWEEPS.get(clip.name, 0.0)
	var part: float = (frame - clip.hit * FighterClips.RATE + 1.0) / 20.0
	sweep.visible = far > 0.0 and part > 0.0 and part < 1.0
	if sweep.visible:
		sweep.ring(part, Vector3(0, 0.02, far * _size), 0.75, 0.34, 0.9)


func _build_aura() -> Node3D:
	var root: Node3D = Node3D.new()
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = preload("res://view/aura.gdshader")
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 3.4
	var rays: MeshInstance3D = Toon.add(root, quad, paint)
	rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rays.layers = Studio.LAYER_STUDIO
	return root


func _show_ball(fighter: FighterState, clip: FighterClip, frame: float) -> void:
	ball.visible = ball.shown(clip, frame)
	if ball.visible:
		var toes: int = skeleton.find_bone(_hand + "Toes")
		var foot: Vector3 = skeleton.get_bone_global_pose(toes if toes >= 0 else skeleton.find_bone(_hand + "Foot")).origin
		ball.show_at(clip.name, frame, 1.0 if _hand == &"Right" else -1.0, _size, foot, (_palm(&"Left") + _palm(&"Right")) * 0.5, fighter.with_power == 1)


func _show_scooty(fighter: FighterState, clip: FighterClip, frame: float, clock: float) -> void:
	_stand(scooty, fighter, clip.name in Scooty.CLIPS)
	if scooty.visible:
		scooty.show_at(clip.name, frame, clock, fighter.with_power == 1)
	var worn: float = scooty.wears(clip.name, frame)
	scooty.helmet.visible = worn > 0.02
	if scooty.helmet.visible:
		var head: Transform3D = skeleton.get_bone_global_pose(_bones[&"Head"])
		scooty.helmet.transform = Transform3D(head.basis.orthonormalized().scaled(Vector3.ONE * _size * worn * 1.06), head.origin)


## Little clouds of the cough that has no harm in it.
func _show_breath(clip: FighterClip, frame: float, clock: float) -> void:
	var since: float = 99.0
	for row: Array in FighterLooks.FACES.get(clip.name, []):
		if row[2] == &"mouth_open" and row[3] >= 0.7 and frame >= row[0] and clip.name in [&"cough", &"sab_mile", &"win_kejriwal"]:
			since = minf(since, frame - row[0])
	breath.visible = since < 32.0
	if breath.visible:
		var head: Transform3D = skeleton.get_bone_global_pose(_bones[&"Head"])
		breath.position = head * (Vector3(0, 0.02, 0.15) * _size) + head.basis.z.normalized() * 0.35 * (1.0 - exp(-since * 0.11))
		breath.show_at(clock * 60.0, smoothstep(0.0, 3.0, since) * (1.0 - smoothstep(12.0, 32.0, since)), 0.6 + since * 0.035)


func _in_hand(grip: float) -> Transform3D:
	var hand: Transform3D = skeleton.get_bone_global_pose(_bones[_hand + "Hand"])
	return hand * _holds[_hand] * Transform3D(Basis.IDENTITY, Vector3(0, -grip, 0))


## The stick lies in the fist. Called again when the arms were moved for the other's body.
func _hold_stick() -> void:
	var at: Transform3D = _in_hand(0.0)
	var up: Vector3 = at.basis.y.normalized()
	if _upright > 0.0:
		var steep: Vector3
		if _close == FighterState.Act.HOLDING:
			# Across the other's chest, from fist to fist.
			var side: StringName = free_side()
			steep = (skeleton.get_bone_global_pose(_bones[side + "Hand"]) * _holds[side]).origin - at.origin
		else:
			# Pressed against somebody there is no room for it: it leans back over the shoulder.
			steep = Vector3(0.45 if _hand == &"Left" else -0.45, 0.5, -0.75)
		at.basis = Basis(Quaternion(up, up.slerp(steep.normalized(), _upright).normalized())) * at.basis
		up = at.basis.y.normalized()
	if _laid > 0.0:
		# Beside a fallen fighter it lies on the floor too.
		var flat: Vector3 = Vector3(up.x, 0, up.z).normalized() if absf(up.y) < 0.98 else Vector3.BACK
		at.basis = Basis(Quaternion(up, up.slerp(flat, _laid).normalized())) * at.basis
		up = at.basis.y.normalized()
	var grip: float = _grip
	# It never goes through the floor: the hand slides instead.
	for k: int in 2:
		var end: float = grip if k == 0 else grip - length
		var height: float = at.origin.y - up.y * end + get_parent_node_3d().position.y
		if height < 0.02 and absf(up.y) > 0.05:
			grip -= (0.02 - height) / up.y
	_at = at
	_held_at = clampf(grip, 0.05, length - 0.05)
	if _turned > 0.0:
		var part: float = smoothstep(0.0, 1.0, _turned)
		var old: Vector3 = _turned_from.basis.y.normalized()
		var end: Vector3 = (at.origin - up * _held_at).lerp(_turned_from.origin, part)
		_at.basis = Basis(Quaternion(up, up.slerp(old, part).normalized())) * at.basis
		_at.origin = end + _at.basis.y.normalized() * _held_at
	_put_stick()


func _put_stick() -> void:
	var at: Transform3D = _at
	if _flat != Vector3.ZERO:
		var up: Vector3 = at.basis.y.normalized()
		var side: Vector3 = up.cross(_flat).normalized()
		at.basis = Basis(side, up, side.cross(up))
	stick.transform = at * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * _swells), Vector3(0, -minf(_held_at + _taken, length - 0.05) * _swells, 0))


## After the other body is known: the stick ends at his skin, the hands slide along it. It comes back slowly.
func take_up(room: float, delta: float) -> void:
	const PRESS: float = 0.03
	const LEAST: float = 0.3
	if not _holding:
		return
	_hold_stick()
	var needed: float = maxf(0.0, length - _held_at - maxf(LEAST, room + PRESS))
	_taken = needed if needed > _taken else move_toward(_taken, needed, delta * 2.5)
	_raised = move_toward(_raised, clampf((LEAST - PRESS - room) / 0.12, 0.0, 1.0), delta * 7.0)
	if _raised > 0.0:
		# To the camera and up, so that it passes in front of him.
		var now: Vector3 = _at.basis.y.normalized()
		var past: Vector3 = Vector3(0.55 if _hand == &"Left" else -0.55, 0.8, 0.1).normalized()
		_at.basis = Basis(Quaternion(now, now.slerp(past, smoothstep(0.0, 1.0, _raised)).normalized())) * _at.basis
	var behind: float = minf(_held_at + _taken, length - 0.05)
	var up: Vector3 = _at.basis.y.normalized()
	var height: float = _at.origin.y + get_parent_node_3d().position.y - 0.02
	if _taken > 0.01 and up.y * behind > height and height > 0.0:
		# The end behind him would go through the floor: he holds it flatter.
		var flat: Vector3 = Vector3(up.x, 0, up.z).normalized()
		var rise: float = height / behind
		var free: Vector3 = flat * sqrt(1.0 - rise * rise) + Vector3.UP * rise
		_at.basis = Basis(Quaternion(up, free)) * _at.basis
	_put_stick()


## A point of the stick this far in front of the first fist.
func along(way: float) -> Vector3:
	return _at.origin + _at.basis.y.normalized() * way


## The point of the stick next to a fist that wants to close around it.
func near(point: Vector3) -> Vector3:
	var way: float = (point - _at.origin).dot(_at.basis.y.normalized())
	return along(clampf(way, 0.12, length - 0.08 - _held_at - _taken))


func first_side() -> StringName:
	return _hand


func free_side() -> StringName:
	return &"Right" if _hand == &"Left" else &"Left"


func grip_of(side: StringName) -> Transform3D:
	return _holds[side]


## How much the second fist holds the stick; not while he lies or holds somebody.
func second_share() -> float:
	return _second * (1.0 - _upright) * (1.0 - _laid) if stick != null and stick.visible and _holding else 0.0


## Where a fist closes, seen from the hand: y is the way a stick in it points.
func _find_grip(side: StringName) -> Transform3D:
	var hand: Transform3D = skeleton.get_bone_global_rest(_bones[side + "Hand"])
	var out: Vector3 = Vector3(1.0 if side == &"Left" else -1.0, 0, 0)
	var middle: int = skeleton.find_bone(side + "MiddleProximal")
	var length: float = 0.11 * _size
	if middle >= 0:
		length = hand.origin.distance_to(skeleton.get_bone_global_rest(middle).origin)
	# At rest the arms are held out with the palms down and the thumbs ahead.
	var thumb: Vector3 = Vector3.BACK
	var place: Vector3 = hand.origin + out * length * 0.95 + Vector3.DOWN * 0.035 * _size
	var along: Vector3 = out * cos(deg_to_rad(TILT)) + thumb * sin(deg_to_rad(TILT))
	return hand.affine_inverse() * Transform3D(Basis(along.cross(Vector3.UP), along, Vector3.UP), place)


# --- Building -------------------------------------------------------------------

static func paint(name: StringName, color: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	if not _paints.has(name):
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = rough
		material.metallic = metal
		material.rim_enabled = true
		material.rim = 0.25
		_paints[name] = material
	return _paints[name]


static func _wood() -> StandardMaterial3D:
	var material: StandardMaterial3D = paint(&"wood", Color.WHITE, 0.6)
	if material.albedo_texture == null:
		# Long grain; made here, so it costs no file.
		var image: Image = Image.create(32, 128, false, Image.FORMAT_RGB8)
		for x: int in 32:
			for y: int in 128:
				var grain: float = 0.5 + 0.3 * sin(x * 1.37 + sin(y * 0.09) * 1.5) + 0.2 * sin(x * 4.1 + y * 0.13)
				image.set_pixel(x, y, Color("5f3a1c").lerp(Color("a87440"), grain))
		image.generate_mipmaps()
		material.albedo_texture = ImageTexture.create_from_image(image)
	return material


## A round body along y: points of (radius, height) from the bottom to the top.
static func turned(points: PackedVector2Array, around: int = 20) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in points.size():
		for a: int in around + 1:
			var angle: float = TAU * a / around
			tool.set_uv(Vector2(float(a) / around, points[k].y))
			tool.add_vertex(Vector3(cos(angle) * points[k].x, points[k].y, sin(angle) * points[k].x))
	for k: int in points.size() - 1:
		for a: int in around:
			var at: int = k * (around + 1) + a
			var above: int = at + around + 1
			for corner: int in [at, above, at + 1, at + 1, above, above + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	return tool.commit()


func _build_mic() -> Node3D:
	var root: Node3D = Node3D.new()
	var black: Material = paint(&"mic", Color("15161a"), 0.35, 0.3)
	var steel: Material = paint(&"steel", Color("b9bec8"), 0.3, 0.9)
	Toon.add(root, turned([Vector2(0, -0.1), Vector2(0.013, -0.1), Vector2(0.015, -0.09), Vector2(0.021, 0.07), Vector2(0.024, 0.085), Vector2(0, 0.085)]), black)
	Toon.add(root, turned([Vector2(0.024, 0.082), Vector2(0.034, 0.105), Vector2(0.036, 0.112), Vector2(0.03, 0.12)]), black)
	Toon.add(root, Toon.ball(0.037), paint(&"mesh", Color("7d828c"), 0.55, 0.8), Vector3(0, 0.138, 0), Vector3(1, 1.1, 1))
	Toon.add(root, Toon.ring(0.034, 0.0395), steel, Vector3(0, 0.133, 0))
	Toon.add(root, Toon.box(Vector3(0.006, 0.022, 0.004)), paint(&"switch", Color("d23a2e"), 0.5), Vector3(0, 0.05, 0.0205))
	return root


func _build_stick() -> Node3D:
	var root: Node3D = Node3D.new()
	var points: PackedVector2Array = [Vector2(0, 0), Vector2(0.013, 0.0)]
	# Bamboo: thicker at its knots.
	for k: int in 6:
		var y: float = 0.12 + k * 0.25
		var radius: float = 0.0145 + 0.0012 * k
		points.append_array([Vector2(radius, y - 0.02), Vector2(radius + 0.004, y), Vector2(radius, y + 0.02)])
	points.append_array([Vector2(0.022, STICK - 0.01), Vector2(0.016, STICK), Vector2(0, STICK)])
	Toon.add(root, turned(points, 12), _wood())
	Toon.add(root, turned([Vector2(0.0155, 0.0), Vector2(0.017, 0.045)], 12), paint(&"brass", Color("b98a3c"), 0.35, 0.9))
	return root


## The charkha: a big wheel with spokes and thread, a stand and a spindle.
func _build_wheel() -> Node3D:
	var root: Node3D = Node3D.new()
	_wheel_turns = Node3D.new()
	root.add_child(_wheel_turns)
	var wood: Material = _wood()
	var across: Vector3 = Vector3(0, 0, 90)
	for side: float in [-0.035, 0.035]:
		Toon.add(_wheel_turns, Toon.ring(0.4, 0.44), wood, Vector3(side, 0, 0), Vector3.ONE, across)
	Toon.add(_wheel_turns, Toon.ring(0.405, 0.418), paint(&"thread", Color("fff6df"), 0.9), Vector3.ZERO, Vector3(1, 5, 1), across)
	for k: int in 8:
		var angle: float = 45.0 * k
		var way: Vector3 = Vector3(0, cos(deg_to_rad(angle)), sin(deg_to_rad(angle)))
		Toon.add(_wheel_turns, turned([Vector2(0.018, -0.19), Vector2(0.011, 0.0), Vector2(0.018, 0.19)], 8), wood, way * 0.22, Vector3.ONE, Vector3(angle, 0, 0))
	Toon.add(_wheel_turns, turned([Vector2(0, -0.07), Vector2(0.03, -0.07), Vector2(0.055, -0.03), Vector2(0.055, 0.03), Vector2(0.03, 0.07), Vector2(0, 0.07)]), wood, Vector3.ZERO, Vector3.ONE, across)
	Toon.add(_wheel_turns, Toon.ball(0.022), paint(&"brass", Color("b98a3c"), 0.35, 0.9), Vector3(0.075, 0, 0))
	return root


## Thread around the body: one long spiral and some crossing turns.
func _build_thread() -> Node3D:
	var root: Node3D = Node3D.new()
	var white: Material = paint(&"thread", Color("fff6df"), 0.9)
	Toon.add(root, _spiral(11.0, -0.18, 0.4, 0.0), white)
	Toon.add(root, _spiral(7.0, 0.4, -0.18, 1.3), white)
	return root


func _spiral(rounds: float, from: float, to: float, start: float) -> ArrayMesh:
	const AROUND: int = 5
	const THICK: float = 0.007
	var steps: int = int(rounds * 26.0)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in steps + 1:
		var part: float = float(k) / steps
		var angle: float = start + TAU * rounds * part
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var wide: float = 1.0 + 0.03 * sin(angle * 2.7)
		var middle: Vector3 = Vector3(out.x * 0.31 * wide, lerpf(from, to, part) + 0.02 * sin(angle * 1.7), out.z * 0.235 * wide)
		for a: int in AROUND + 1:
			var around: float = TAU * a / AROUND
			var normal: Vector3 = out * cos(around) + Vector3.UP * sin(around)
			tool.set_normal(normal)
			tool.add_vertex(middle + normal * THICK)
	for k: int in steps:
		for a: int in AROUND:
			var at: int = k * (AROUND + 1) + a
			var next: int = at + AROUND + 1
			for corner: int in ([at, next, at + 1, at + 1, next, next + 1] if from < to else [at, at + 1, next, at + 1, next + 1, next]):
				tool.add_index(corner)
	return tool.commit()


func _build_stars() -> Node3D:
	var root: Node3D = Node3D.new()
	var gold: StandardMaterial3D = paint(&"gold", Color("ffc928"), 0.3, 0.6)
	gold.emission_enabled = true
	gold.emission = Color("ff9d00")
	gold.emission_energy_multiplier = 0.7
	for k: int in 5:
		var angle: float = TAU * k / 5.0
		Toon.add(root, _star(0.062, 0.022), gold, Vector3(cos(angle), 0, sin(angle)) * 0.25 * _size)
	return root


func _star(radius: float, thick: float) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 10:
		var points: Array[Vector3] = []
		for n: int in 2:
			var angle: float = TAU * (k + n) / 10.0
			var far: float = radius if (k + n) % 2 == 0 else radius * 0.45
			points.append(Vector3(sin(angle) * far, cos(angle) * far, 0))
		for corner: Vector3 in [Vector3(0, 0, thick), points[0], points[1], Vector3(0, 0, -thick), points[1], points[0]]:
			tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()


func _build_sparks() -> CPUParticles3D:
	var root: CPUParticles3D = CPUParticles3D.new()
	root.emitting = false
	root.amount = 22
	root.lifetime = 0.55
	root.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	root.emission_box_extents = Vector3(0.32, 0.75, 0.32)
	root.position.y = 0.9
	root.direction = Vector3.UP
	root.spread = 12.0
	root.gravity = Vector3(0, 2.5, 0)
	root.initial_velocity_min = 0.6
	root.initial_velocity_max = 1.6
	root.scale_amount_min = 0.5
	var fading: Curve = Curve.new()
	fading.add_point(Vector2(0, 1))
	fading.add_point(Vector2(1, 0))
	root.scale_amount_curve = fading
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(0.05, 0.1)
	mesh.material = _spark_paint()
	root.mesh = mesh
	return root


static func _spark_paint() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_color = Color(1.0, 0.7, 0.2)
	# A soft round spot.
	var spot: GradientTexture2D = GradientTexture2D.new()
	spot.width = 32
	spot.height = 32
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	spot.gradient = Gradient.new()
	spot.gradient.set_color(0, Color.WHITE)
	spot.gradient.set_color(1, Color(1, 1, 1, 0))
	material.albedo_texture = spot
	return material


func _build_plane() -> Node3D:
	var root: Node3D = Node3D.new()
	var body: Node3D = Node3D.new()
	# He stands on its back.
	body.position.y = -0.3
	root.add_child(body)
	var white: Material = paint(&"plane", Color("f4f6f9"), 0.25, 0.1)
	var dark: Material = paint(&"window", Color("1b2433"), 0.1, 0.4)
	var orange: Material = paint(&"orange", Color("f07d1a"), 0.4)
	var green: Material = paint(&"green", Color("178243"), 0.4)
	var along: Vector3 = Vector3(90, 0, 0)
	Toon.add(body, turned([Vector2(0, -1.75), Vector2(0.05, -1.7), Vector2(0.2, -1.1), Vector2(0.3, -0.5), Vector2(0.3, 0.8), Vector2(0.25, 1.15), Vector2(0.13, 1.4), Vector2(0, 1.47)], 24), white, Vector3.ZERO, Vector3.ONE, along)
	Toon.add(body, turned([Vector2(0.304, -0.45), Vector2(0.304, -0.38)], 24), orange, Vector3.ZERO, Vector3.ONE, along)
	Toon.add(body, turned([Vector2(0.304, -0.3), Vector2(0.304, -0.23)], 24), green, Vector3.ZERO, Vector3.ONE, along)
	Toon.add(body, Toon.box(Vector3(0.3, 0.07, 0.12)), dark, Vector3(0, 0.13, 1.17), Vector3.ONE, Vector3(35, 0, 0))
	for side: int in [-1, 1]:
		for k: int in 8:
			Toon.add(body, Toon.box(Vector3(0.02, 0.075, 0.055)), dark, Vector3(0.293 * side, 0.06, 0.8 - k * 0.14))
		Toon.add(body, _wing(1.75, 0.62, 0.24, 0.6, side), white, Vector3(0.2 * side, -0.1, 0.35))
		Toon.add(body, _wing(0.62, 0.32, 0.16, 0.25, side), white, Vector3(0.08 * side, 0.06, -1.3))
		var engine: MeshInstance3D = Toon.add(body, turned([Vector2(0.05, -0.22), Vector2(0.1, -0.12), Vector2(0.115, 0.12), Vector2(0.095, 0.2), Vector2(0.0, 0.16)]), white, Vector3(0.75 * side, -0.25, 0.3), Vector3.ONE, along)
		Toon.add(engine, Toon.ring(0.09, 0.118), dark, Vector3(0, 0.19, 0))
	var fin: MeshInstance3D = Toon.add(body, _wing(0.62, 0.42, 0.22, 0.3, 1), orange, Vector3(0, 0.1, -1.25))
	fin.rotation_degrees.z = 90.0
	return root


## A flat swept wing to one side: how far out, depth at the body and at its end, swept back.
func _wing(far: float, deep: float, narrow: float, swept: float, side: int) -> ArrayMesh:
	const THICK: float = 0.03
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flat: Array[Vector3] = [
		Vector3(0, 0, deep * 0.5), Vector3(far * side, 0, -swept + narrow * 0.5),
		Vector3(far * side, 0, -swept - narrow * 0.5), Vector3(0, 0, -deep * 0.5),
	]
	var top: Vector3 = Vector3(0, THICK, 0)
	var faces: Array[Array] = [[flat[0] + top, flat[1] + top * 0.4, flat[2] + top * 0.4, flat[3] + top],
			[flat[3] - top, flat[2] - top * 0.4, flat[1] - top * 0.4, flat[0] - top]]
	for k: int in 4:
		var n: int = (k + 1) % 4
		var a: Vector3 = top * (0.4 if k in [1, 2] else 1.0)
		var b: Vector3 = top * (0.4 if n in [1, 2] else 1.0)
		faces.append([flat[k] - a, flat[n] - b, flat[n] + b, flat[k] + a])
	for face: Array in faces:
		var order: Array = [0, 1, 2, 0, 2, 3] if side < 0 else [0, 2, 1, 0, 3, 2]
		for corner: int in order:
			tool.add_vertex(face[corner])
	tool.generate_normals()
	return tool.commit()
