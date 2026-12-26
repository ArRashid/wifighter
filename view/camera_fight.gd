class_name FightCamera
extends Camera3D
## Films the fight. CameraShots says what is wanted for the state; this glides there, shakes, and
## never lets a fighter leave the picture while the fight is on.

## Room around a fighter that has to be in the picture, in metres.
const BODY_HALF: float = 0.72
const BODY_HIGH: float = 1.88
const FLYING_HIGH: float = 1.6
## Part of the picture that may be used; the rest is room for shaking.
const PART: float = 0.95

var eyes: Array[float] = [1.55, 1.55]
## Name of the shot on the screen.
var shot: StringName = &""

var _now: PackedFloat32Array = []
var _speed: PackedFloat32Array = [0, 0, 0, 0, 0, 0, 0, 0]
var _clock: float = 0.0
var _kick: float = 0.0


func shake(strength: float) -> void:
	_kick = maxf(_kick, strength)


func show_state(sim: FightSim, delta: float) -> void:
	var calm: bool = not PlaySettings.shaking
	var wanted: CameraPose = CameraShots.of(sim, eyes, calm)
	var goal: PackedFloat32Array = wanted.to_numbers()
	var fresh: bool = _now.is_empty()
	if fresh or wanted.exact or (wanted.cut and wanted.shot != shot):
		_now = goal
		_speed.fill(0.0)
	else:
		_glide(goal, wanted.speed, delta)
	shot = wanted.shot
	var pose: CameraPose = CameraPose.from_numbers(_now)
	transform = pose.place()
	fov = pose.fov
	if shot == &"fight":
		_keep_both(sim)
	_shake(delta)


## Springs without overshoot; they keep their speed when the goal changes.
func _glide(goal: PackedFloat32Array, speed: float, delta: float) -> void:
	var rest: float = exp(-speed * delta)
	for k: int in _now.size():
		var off: float = _now[k] - goal[k]
		var push: float = (_speed[k] + speed * off) * delta
		_speed[k] = (_speed[k] - speed * push) * rest
		_now[k] = goal[k] + (off + push) * rest


## Steps back as far as is needed to see both from head to foot.
func _keep_both(sim: FightSim) -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
	var up: float = tan(deg_to_rad(fov * 0.5)) * PART
	var side: float = up * screen.x / maxf(screen.y, 1.0)
	var into: Transform3D = transform.affine_inverse()
	var back: float = 0.0
	for i: int in 2:
		if sim.is_away(i):
			continue
		var fighter: FighterState = sim.fighters[i]
		var high: float = FLYING_HIGH if fighter.act == FighterState.Act.FALL else BODY_HIGH
		for corner: int in 4:
			var at: Vector3 = into * Vector3(fighter.x / 1000.0 + (BODY_HALF if corner & 1 else -BODY_HALF),
					fighter.y / 1000.0 + (high if corner & 2 else -0.06), 0)
			back = maxf(back, maxf(absf(at.x) / side, absf(at.y) / up) + at.z)
	position += basis.z * back


func _shake(delta: float) -> void:
	_clock += delta
	_kick = move_toward(_kick, 0.0, delta * (0.25 + _kick * 5.0))
	h_offset = (sin(_clock * 71.0) + 0.5 * sin(_clock * 113.0 + 1.0)) * _kick * 0.7
	v_offset = (cos(_clock * 83.0) + 0.5 * sin(_clock * 127.0)) * _kick * 0.7
