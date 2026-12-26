class_name ShotView
extends Node3D
## Looks of one flying thing. Each kind has a file of its own.

var kind: Move.Shot
var _crowd: CrowdView
var _potatoes: PotatoShot
var _bolt: BoltShot
var _ball: BallShot
var _cough: CoughCloud
var _wave: WaveShot
var _salt: SaltShot
## For the cough: ticks since it is over, below 0 while it flies, and how big it is.
var _gone: float = -1.0
var _age: float = 0.0
var _hits: int
var _word: Label3D


func _init(shot_kind: Move.Shot, half: float, high: float, hits: int = 1, low: float = 0.0) -> void:
	kind = shot_kind
	_hits = hits
	match kind:
		Move.Shot.WAVE:
			_wave = WaveShot.new(half, low, high)
			add_child(_wave)
			_add_word("MITRON!", int(100.0 * half / 0.25), Color("ffe27a"), Vector3(-half * 0.6, high + half * 2.0, 0.1))
		Move.Shot.SALT:
			_salt = SaltShot.new(half, high)
			add_child(_salt)
		Move.Shot.CROWD, Move.Shot.MEDIA, Move.Shot.BHAKT:
			_crowd = CrowdView.new(kind)
			add_child(_crowd)
			if kind == Move.Shot.MEDIA:
				_add_word("BREAKING!", 84, Color.WHITE, Vector3(-0.1, 2.25, -0.2))
				_word.outline_modulate = Color("d0141c")
				_word.outline_size = 34
			elif kind == Move.Shot.BHAKT:
				_add_word("WAAH! WAAH!", 92, Color("ffd24a"), Vector3(-0.1, 2.22, -0.2))
		Move.Shot.BALL, Move.Shot.BIG_BALL:
			_ball = BallShot.new(kind == Move.Shot.BIG_BALL, half, low, high)
			add_child(_ball)
		Move.Shot.POTATO, Move.Shot.GOLD:
			_potatoes = PotatoShot.new(kind == Move.Shot.GOLD, half, low, high)
			add_child(_potatoes)
		Move.Shot.BOLT:
			_bolt = BoltShot.new(half, high)
			add_child(_bolt)
		Move.Shot.COUGH:
			_cough = CoughCloud.new(half, 18)
			_cough.position.y = (low + high) * 0.5
			add_child(_cough)


func animate(shot: ShotState, clock: float, delta: float) -> void:
	position.x = shot.x / 1000.0
	scale.x = signf(shot.speed)
	if _word != null:
		# Letters must not be mirrored.
		_word.visible = true
		_word.scale = Vector3(scale.x, 1, 1) * (1.0 + 0.06 * sin(clock * 38.0))
	if _crowd != null:
		_crowd.position.x = 0.0
		_crowd.show_state(shot, _hits, delta)
	if _wave != null:
		_wave.animate(shot)
	if _salt != null:
		_salt.animate(shot)
	if _potatoes != null:
		_potatoes.animate(shot, shot.with_power == 1, clock, _hits)
	if _bolt != null:
		_bolt.animate(shot)
	if _ball != null:
		_ball.animate(shot, clock, _hits)
	if _cough != null:
		_gone = -1.0
		_age = shot.age
		# Small at the mouth, then as wide as the rules say.
		_cough.show_at(_age, 1.0, lerpf(0.35, 1.0, smoothstep(0.0, 14.0, _age)) * (1.12 if shot.wait > 0 else 1.0))


## Called when the fight no longer knows this shot. True when it can be taken away.
func leave(delta: float) -> bool:
	if _word != null:
		_word.visible = false
	if _crowd != null:
		return _crowd.leave(delta)
	if _ball != null:
		return _ball.leave(delta)
	if _wave != null:
		return _wave.leave(delta)
	if _salt != null:
		return _salt.leave(delta)
	if _potatoes != null:
		return _potatoes.leave(delta)
	if _bolt != null:
		return _bolt.leave(delta)
	if _cough != null:
		_gone = maxf(_gone, 0.0) + delta * 60.0
		_cough.show_at(_age + _gone, 1.0 - _gone / 24.0, 1.0 + _gone * 0.02)
		return _gone >= 24.0
	return true


func _add_word(text: String, size: int, color: Color, at: Vector3) -> void:
	_word = Label3D.new()
	_word.text = text
	_word.font = preload("res://assets/fonts/Bangers-Regular.ttf")
	_word.font_size = size
	_word.pixel_size = 0.003
	_word.outline_size = 22
	_word.outline_modulate = Toon.INK
	_word.modulate = color
	_word.position = at
	add_child(_word)


static func soft_spot() -> GradientTexture2D:
	var spot: GradientTexture2D = GradientTexture2D.new()
	spot.width = 64
	spot.height = 64
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	spot.gradient = Gradient.new()
	spot.gradient.set_color(0, Color.WHITE)
	spot.gradient.set_color(1, Color(1, 1, 1, 0))
	return spot
