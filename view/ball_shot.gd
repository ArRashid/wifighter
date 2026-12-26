class_name BallShot
extends Node3D
## A penalty kick, or the giant ball of "Khela Hobe" that rolls over the other. Place, spin and size follow from the age
## of the shot. The big one leaves her foot as an ordinary ball and is as big as the rules hit after seven ticks.

const GROWS: float = 7.0
const GO: float = 34.0
## The big one rolls a little behind the fighters, so that one sees who is hit.
const BEHIND: float = -0.62

var _big: bool
var _radius: float
var _middle: float
var _ball: Football = Football.new()
var _trails: Array[MeshInstance3D] = []
var _fire: Puffs
var _dust: Puffs
var _glow: MeshInstance3D
var _burns: bool = false
var _gone: float = -1.0
var _age: float = 0.0
var _speed: float = 0.0
var _way: float = 0.0


func _init(big: bool, half: float, low: float, high: float) -> void:
	_big = big
	_radius = high * 0.49 if big else half * 0.95
	_middle = _radius if big else (low + high) * 0.5
	add_child(_ball)
	for k: int in 3 if big else 1:
		var trail: MeshInstance3D = Puffs.trail(2.6 if big else 1.15, _radius * (0.8 if big else 1.9), Color(0.75, 0.88, 1.0), 0.5)
		add_child(trail)
		_trails.append(trail)
	_fire = Puffs.new(16, Color(1.0, 0.42, 0.06, 0.85), true)
	add_child(_fire)
	_dust = Puffs.new(14 if big else 7, Color(0.86, 0.80, 0.70, 0.55))
	add_child(_dust)
	_glow = HandThings.glint()
	add_child(_glow)


func animate(shot: ShotState, clock: float, total: int) -> void:
	_gone = -1.0
	_age = shot.age
	_burns = shot.with_power == 1
	_speed = absf(shot.speed) * 0.06
	# Slow ticks come only after hits, see CrowdView.
	var slow: float = clampf(CrowdView.HIT_WAIT * (total - shot.hits) - shot.wait, 0.0, _age)
	_way = absf(shot.speed) / 1000.0 * (_age - slow * 0.75)
	_show(clock, shot.wait > 0)


func _show(clock: float, hits: bool) -> void:
	var grown: float = smoothstep(0.0, GROWS, _age)
	var size: float = lerpf(Football.RADIUS * 1.3, _radius, grown)
	var at: Vector3 = Vector3(0, _middle, 0)
	if _big:
		at = Vector3(0, size, BEHIND * grown)
		# Three low jumps on its way, and it shakes on top of somebody.
		at.y += 0.10 * absf(sin(_way * 1.9)) * grown * (0.0 if hits else 1.0)
	else:
		at.y = lerpf(0.30, _middle + 0.09 * sin(_age * 0.36 - 1.2), smoothstep(0.0, 7.0, _age))
	_ball.position = at
	_ball.material_override = Football.paint(_burns)
	var flat: float = 0.10 * sin(clock * 60.0) if hits else 0.0
	_ball.scale = Vector3(1.0 + flat, 1.0 - flat, 1.0) * size
	_ball.rotation = Vector3(0.5, 0.35, -_way / size * (1.0 if _big else 0.8))
	var fast: float = smoothstep(1.0, 6.0, _age) * (0.35 if hits else 1.0)
	for k: int in _trails.size():
		_trails[k].visible = true
		_trails[k].position = at + Vector3(0.1 * size, (k - (_trails.size() - 1) * 0.5) * size * 0.85, 0.05 if not _big else size * 0.55)
		var paint: ShaderMaterial = _trails[k].material_override
		paint.set_shader_parameter(&"tint", Color(1.0, 0.45, 0.10) if _burns else Color(0.75, 0.88, 1.0))
		paint.set_shader_parameter(&"power", (1.1 if _burns else 0.8) * fast)
	_fire.visible = _burns
	if _burns:
		for k: int in _fire.count():
			var part: float = fposmod(k * 0.618 + _age * 0.085, 1.0)
			_fire.put(k, at + Vector3(-part * 0.95, 0.20 * part * part + 0.09 * sin(k * 2.4) * (1.0 - part * 0.4), 0.09 * cos(k * 3.7)), size * (2.9 - 1.9 * part), smoothstep(0.0, 4.0, _age) * (1.0 - part) * 0.8,
					Color(1.0, 0.72, 0.25, 0.8).lerp(Color(0.9, 0.16, 0.03, 0.7), part))
	for k: int in _dust.count():
		# Behind the big one it stays on the floor; the small one only blows it up at the kick.
		var part: float = fposmod(k / float(_dust.count()) + _way * 0.55, 1.0) if _big else clampf(_age / 18.0, 0.0, 1.0)
		if _big:
			_dust.put(k, Vector3(-0.15 - part * 1.5, 0.10 + 0.35 * part * absf(sin(k * 2.1)), at.z + 0.55 * sin(k * 4.3)), 0.35 + 0.65 * part, grown * smoothstep(0.0, 0.12, part) * (1.0 - part) * 0.75)
		else:
			_dust.put(k, Vector3(-_way + 0.12 * k * part, 0.08 + 0.10 * part, 0.10 * sin(k * 2.0)), 0.18 + 0.42 * part, (1.0 - part) * (1.0 - part) * 0.7)
	var bang: float = exp(-_age * 0.38)
	_glow.visible = bang > 0.03
	_glow.position = Vector3(-_way, 0.25, 0.1)
	_glow.scale = Vector3.ONE * (1.0 + (9.0 if _big else 5.0) * bang)
	(_glow.material_override as ShaderMaterial).set_shader_parameter(&"turn", _age * 0.2)


## Used up: the small one springs off him and away, the big one rolls out and loses its air. True when nothing is left.
func leave(delta: float) -> bool:
	_gone = maxf(_gone, 0.0) + delta * 60.0
	var t: float = _gone / 60.0
	var part: float = _gone / GO
	for trail: MeshInstance3D in _trails:
		trail.visible = false
	_fire.visible = false
	_glow.visible = false
	for k: int in _dust.count():
		_dust.put(k, Vector3(-0.5, 0.2, 0), 0.1, 0.0)
	var size: float = lerpf(Football.RADIUS * 1.3, _radius, smoothstep(0.0, GROWS, _age))
	if _big:
		var air: float = 1.0 - smoothstep(0.1, 1.0, part)
		_ball.position = Vector3(_speed * 0.55 * t, size * air + 0.30 * absf(sin(_gone * 0.33)) * air, BEHIND - 0.8 * t)
		_ball.scale = Vector3(1.0 + 0.22 * sin(_gone * 0.9) * air, 1.0 - 0.22 * sin(_gone * 0.9) * air, 1.0) * maxf(0.001, size * air)
	else:
		_ball.position = Vector3(-1.9 * t, _middle + 3.4 * t - 5.5 * t * t, -1.2 * t)
		_ball.scale = Vector3.ONE * size * maxf(0.001, 1.0 - smoothstep(0.7, 1.0, part))
	_ball.rotation.z += delta * 14.0
	return _gone >= GO
