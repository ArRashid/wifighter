class_name ShotView
extends Node3D
## Looks of one flying thing. Sound wave and salt are built here, the others have files of their own.

var kind: Move.Shot
var _crowd: CrowdView
var _potatoes: PotatoShot
var _bolt: BoltShot
var _cough: CoughCloud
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
			_build_wave(half, high)
		Move.Shot.SALT:
			_build_salt(half)
		Move.Shot.CROWD:
			_crowd = CrowdView.new()
			add_child(_crowd)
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
		_word.scale = Vector3(scale.x, 1, 1) * (1.0 + 0.06 * sin(clock * 38.0))
	if _crowd != null:
		_crowd.position.x = 0.0
		_crowd.show_state(shot, _hits, delta)
	if _potatoes != null:
		_potatoes.animate(shot, shot.with_power == 1, clock, _hits)
	if _bolt != null:
		_bolt.animate(shot)
	if _cough != null:
		_gone = -1.0
		_age = shot.age
		# Small at the mouth, then as wide as the rules say.
		_cough.show_at(_age, 1.0, lerpf(0.35, 1.0, smoothstep(0.0, 14.0, _age)) * (1.12 if shot.wait > 0 else 1.0))


## Called when the fight no longer knows this shot. True when it can be taken away.
func leave(delta: float) -> bool:
	if _crowd != null:
		return _crowd.leave(delta)
	if _potatoes != null:
		return _potatoes.leave(delta)
	if _bolt != null:
		return _bolt.leave(delta)
	if _cough != null:
		_gone = maxf(_gone, 0.0) + delta * 60.0
		_cough.show_at(_age + _gone, 1.0 - _gone / 24.0, 1.0 + _gone * 0.02)
		return _gone >= 24.0
	return true


func _build_wave(half: float, high: float) -> void:
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = preload("res://view/shot_wave.gdshader")
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(half * 4.6, half * 4.6)
	# The bright front of the wave is where the rules hit.
	Toon.add(self, quad, paint, Vector3(-half * 1.2, high - 0.2, 0.05))
	_word = Label3D.new()
	_word.text = "MITRON!"
	_word.font = preload("res://assets/fonts/Bangers-Regular.ttf")
	_word.font_size = int(100.0 * half / 0.25)
	_word.pixel_size = 0.003
	_word.outline_size = 22
	_word.outline_modulate = Toon.INK
	_word.modulate = Color("ffe27a")
	_word.position = Vector3(-half * 0.6, high + half * 2.0, 0.1)
	add_child(_word)


## A handful of salt: fine grains, some lumps and a cloud of dust behind.
func _build_salt(half: float) -> void:
	var dust: StandardMaterial3D = Toon.glow(Color(0.93, 0.96, 1.0, 0.42))
	dust.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dust.albedo_texture = soft_spot()
	dust.vertex_color_use_as_albedo = true
	var puff: QuadMesh = QuadMesh.new()
	puff.size = Vector2.ONE * half * 1.7
	puff.material = dust
	var cloud: CPUParticles3D = _salt_part(puff, 30, 0.45, half * 0.5)
	cloud.initial_velocity_max = 0.7
	cloud.scale_amount_min = 0.5
	add_child(cloud)
	var white: StandardMaterial3D = StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.97, 1.0)
	white.roughness = 0.25
	white.emission_enabled = true
	white.emission = Color(0.4, 0.42, 0.46)
	for lump: bool in [false, true]:
		var grain: BoxMesh = BoxMesh.new()
		grain.size = Vector3.ONE * (0.035 if lump else 0.016)
		grain.material = white
		var grains: CPUParticles3D = _salt_part(grain, 24 if lump else 170, 0.38, half * 0.8)
		grains.initial_velocity_min = 0.4
		grains.initial_velocity_max = 1.7
		grains.gravity = Vector3(0, -4, 0)
		grains.angle_max = 360.0
		grains.scale_amount_min = 0.4
		add_child(grains)


func _salt_part(mesh: Mesh, amount: int, life: float, wide: float) -> CPUParticles3D:
	var part: CPUParticles3D = CPUParticles3D.new()
	part.mesh = mesh
	part.amount = amount
	part.lifetime = life
	part.preprocess = life
	part.position = Vector3(0, 0.22, 0)
	part.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	part.emission_sphere_radius = wide
	part.direction = Vector3(0.3, 1, 0)
	part.spread = 60.0
	part.gravity = Vector3.ZERO
	return part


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
