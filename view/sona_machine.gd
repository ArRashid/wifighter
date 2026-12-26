class_name SonaMachine
extends Node3D
## The comic machine of the Super: potatoes go in at the top, gold comes out at the front. Falls from above,
## swallows three potatoes, needs a blow, and works. Everything follows from the frame of the clip `machine`.
## Seen from him: it stands on his left, a little behind; the pipe looks at the other.

const PLACE: Vector3 = Vector3(0.80, 0, -0.42)
## Frames: it lands, he throws, the blow of the elbow, the first gold, it goes again.
const LANDS: float = 11.0
const THROWS: Array[float] = [22.0, 32.0, 42.0]
const FLIGHT: float = 9.0
const BLOW: float = 52.0
const FIRES: float = 64.0
const GOES: float = 98.0
## Where his hands let go of a potato: left, right, left.
const FROM: Array[Vector3] = [Vector3(0.42, 1.66, 0.12), Vector3(0.12, 1.66, 0.26), Vector3(0.42, 1.66, 0.12)]
const FUNNEL: Vector3 = Vector3(0, 1.50, 0.02)

var _body: Node3D = Node3D.new()
var _wheels: Array[Node3D] = []
var _lamps: Array[StandardMaterial3D] = []
var _flying: Array[MeshInstance3D] = []
var _pipe: Node3D
var _needle: Node3D
var _puffs: Array[MeshInstance3D] = []
var _flash: MeshInstance3D


func _init() -> void:
	_body.position = PLACE
	add_child(_body)
	_build()
	for k: int in THROWS.size():
		_flying.append(HandThings.potato(false))
		add_child(_flying[k])
	for k: int in 7:
		var paint: StandardMaterial3D = Toon.glow(Color(0.9, 0.9, 0.92, 0.0))
		paint.albedo_texture = ShotView.soft_spot()
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		paint.billboard_keep_scale = true
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE * 0.42
		var puff: MeshInstance3D = Toon.add(self, quad, paint)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_puffs.append(puff)
	_flash = HandThings.glint()
	_flash.scale = Vector3.ONE * 3.0
	add_child(_flash)


## Which of his throws has a potato in the hand at this frame, or -1.
func in_hand(frame: float) -> int:
	for k: int in THROWS.size():
		if frame > THROWS[k] - 5.5 and frame < THROWS[k]:
			return k
	return -1


func show_at(frame: float, clock: float) -> void:
	# Down from the ceiling, flat for a moment, and up again.
	var drop: float = clampf((frame - 3.0) / (LANDS - 3.0), 0.0, 1.0)
	var since: float = frame - LANDS
	var squash: float = 0.22 * exp(-since * 0.28) * cos(since * 0.9) if since >= 0.0 else -0.10
	var gulp: float = 0.0
	for hit: float in [THROWS[0] + FLIGHT, THROWS[1] + FLIGHT, THROWS[2] + FLIGHT]:
		if frame > hit:
			gulp += 0.10 * exp(-(frame - hit) * 0.3) * cos((frame - hit) * 0.9)
	var blow: float = exp(-(frame - BLOW) * 0.16) * sin((frame - BLOW) * 1.1) if frame > BLOW else 0.0
	var works: float = smoothstep(BLOW + 2.0, FIRES - 2.0, frame) * (1.0 - smoothstep(GOES - 10.0, GOES, frame))
	var tall: float = 1.0 - squash - gulp + works * 0.025 * sin(clock * 75.0)
	var away: float = smoothstep(GOES, 107.0, frame)
	_body.visible = frame > 3.0 and away < 0.99
	_body.position = PLACE + Vector3(0, 3.2 * (1.0 - drop * drop) + away * away * 3.4, 0) + Vector3(works * 0.008 * sin(clock * 91.0), 0, works * 0.008 * sin(clock * 83.0))
	_body.scale = Vector3(1.0 + (1.0 - tall) * 0.5, tall, 1.0 + (1.0 - tall) * 0.5)
	_body.rotation = Vector3(0, 0, -0.16 * blow)
	var turns: float = maxf(0.0, frame - BLOW)
	for k: int in _wheels.size():
		_wheels[k].rotation.x = (turns * 0.35 + 0.5 * gulp) * (1.0 if k % 2 == 0 else -1.5)
	for k: int in _lamps.size():
		var on: bool = works > 0.1 and int(frame / 3.0) % _lamps.size() == k or frame >= FIRES and frame < GOES - 8.0
		_lamps[k].emission_energy_multiplier = 2.2 if on else 0.15
	_needle.rotation.z = lerpf(1.1, -1.1, clampf(works * (0.85 + 0.15 * sin(clock * 40.0)) + gulp, 0.0, 1.0))
	# Every shot pushes the pipe back.
	var kick: float = 0.0
	if frame >= FIRES and frame < GOES - 8.0:
		kick = exp(-fmod(frame - FIRES, 5.0) * 0.7)
	_pipe.position.z = 0.30 - 0.07 * kick
	_pipe.scale = Vector3(1.0 + 0.12 * kick, 1.0 + 0.12 * kick, 1.0)
	_flash.visible = kick > 0.05
	_flash.position = PLACE + Vector3(0, 0.98, 0.72)
	_flash.scale = Vector3.ONE * (0.5 + 3.0 * kick)
	(_flash.material_override as ShaderMaterial).set_shader_parameter(&"turn", frame * 0.4)
	for k: int in THROWS.size():
		var part: float = (frame - THROWS[k]) / FLIGHT
		_flying[k].visible = part >= 0.0 and part < 1.0
		if _flying[k].visible:
			var to: Vector3 = PLACE + FUNNEL
			_flying[k].position = FROM[k].lerp(to, part) + Vector3(0, 0.42 * 4.0 * part * (1.0 - part), 0)
			_flying[k].rotation = Vector3(part * 9.0, part * 5.0, k)
	for k: int in _puffs.size():
		# Dust where it lands, then steam from the chimney.
		var floor_dust: float = clampf(since / 20.0, 0.0, 1.0)
		var age: float = fposmod(frame * 0.05 + k / float(_puffs.size()), 1.0)
		var way: float = TAU * k / _puffs.size()
		var alpha: float = 0.55 * (1.0 - floor_dust) if since >= 0.0 else 0.0
		_puffs[k].position = PLACE + Vector3(cos(way), 0, sin(way)) * (0.35 + 0.5 * sqrt(floor_dust)) + Vector3(0, 0.12, 0)
		_puffs[k].scale = Vector3.ONE * (0.7 + floor_dust)
		if works > 0.0:
			alpha = 0.45 * works * sin(PI * age)
			_puffs[k].position = PLACE + Vector3(0.05 * sin(k * 2.0), 1.62 + age * 0.75, -0.24 - age * 0.15)
			_puffs[k].scale = Vector3.ONE * (0.35 + age * 0.9)
		_puffs[k].visible = alpha > 0.01
		(_puffs[k].material_override as StandardMaterial3D).albedo_color.a = alpha


func _build() -> void:
	var red: Material = FighterProps.paint(&"machine body", Color("b8322b"), 0.38, 0.25)
	var cream: Material = FighterProps.paint(&"machine cream", Color("efe2c0"), 0.5)
	var brass: Material = FighterProps.paint(&"brass", Color("b98a3c"), 0.35, 0.9)
	var iron: Material = FighterProps.paint(&"machine iron", Color("3b4048"), 0.45, 0.7)
	var along: Vector3 = Vector3(90, 0, 0)
	# A fat boiler on four feet, with rings.
	for x: float in [-0.2, 0.2]:
		for z: float in [-0.26, 0.22]:
			Toon.add(_body, FighterProps.turned([Vector2(0.05, 0.0), Vector2(0.055, 0.02), Vector2(0.03, 0.08), Vector2(0.035, 0.36)], 10), iron, Vector3(x, 0, z))
	Toon.add(_body, FighterProps.turned([Vector2(0, -0.42), Vector2(0.2, -0.41), Vector2(0.31, -0.34), Vector2(0.34, -0.2), Vector2(0.34, 0.2), Vector2(0.31, 0.32), Vector2(0.2, 0.38), Vector2(0, 0.39)], 24), red, Vector3(0, 0.66, -0.02), Vector3.ONE, along)
	for z: float in [-0.24, 0.2]:
		Toon.add(_body, Toon.ring(0.325, 0.36), brass, Vector3(0, 0.66, z), Vector3.ONE, along)
	# Two wheels on the side that is seen, a scale between lamps.
	for wheel: Array in [[0.17, Vector3(-0.36, 0.56, -0.16)], [0.11, Vector3(-0.375, 0.62, 0.125)]]:
		var root: Node3D = Node3D.new()
		root.position = wheel[1]
		_body.add_child(root)
		_wheels.append(root)
		Toon.add(root, _gear(wheel[0], 12 if wheel[0] > 0.15 else 8), brass)
	Toon.add(_body, Toon.box(Vector3(0.30, 0.26, 0.36)), cream, Vector3(0, 1.08, -0.04))
	Toon.add(_body, FighterProps.turned([Vector2(0, 0), Vector2(0.09, 0.0), Vector2(0.095, 0.02), Vector2(0.08, 0.025), Vector2(0, 0.025)], 20), brass, Vector3(-0.145, 1.09, -0.06), Vector3.ONE, Vector3(0, 0, 90))
	Toon.add(_body, FighterProps.turned([Vector2(0, 0), Vector2(0.075, 0.0)], 20), FighterProps.paint(&"placard card", Color("f7f5ee"), 0.95), Vector3(-0.1715, 1.09, -0.06), Vector3.ONE, Vector3(0, 0, 90))
	var dial: Node3D = Node3D.new()
	dial.position = Vector3(-0.176, 1.075, -0.06)
	dial.rotation_degrees.y = -90.0
	_body.add_child(dial)
	_needle = Node3D.new()
	dial.add_child(_needle)
	Toon.add(_needle, Toon.box(Vector3(0.010, 0.07, 0.004)), iron, Vector3(0, 0.03, 0))
	for k: int in 3:
		var paint: StandardMaterial3D = StandardMaterial3D.new()
		paint.albedo_color = [Color("ff5a3c"), Color("ffc62e"), Color("5ee06a")][k]
		paint.emission_enabled = true
		paint.emission = paint.albedo_color
		_lamps.append(paint)
		Toon.add(_body, Toon.ball(0.024), paint, Vector3(-0.155, 1.02 + 0.07 * k, 0.10))
	# The funnel swallows, the chimney smokes, the pipe spits.
	Toon.add(_body, FighterProps.turned([Vector2(0.06, 1.2), Vector2(0.07, 1.28), Vector2(0.24, 1.47), Vector2(0.255, 1.49), Vector2(0.24, 1.50), Vector2(0.06, 1.30), Vector2(0, 1.3)], 24), brass, Vector3(0, 0, 0.02))
	Toon.add(_body, FighterProps.turned([Vector2(0.035, 0.9), Vector2(0.035, 1.52), Vector2(0.055, 1.54), Vector2(0.055, 1.6), Vector2(0.03, 1.6)], 12), iron, Vector3(0, 0, -0.27))
	_pipe = Node3D.new()
	_pipe.position = Vector3(0, 0.98, 0.30)
	_body.add_child(_pipe)
	Toon.add(_pipe, FighterProps.turned([Vector2(0.07, -0.2), Vector2(0.075, 0.18), Vector2(0.125, 0.34), Vector2(0.135, 0.36), Vector2(0.115, 0.365), Vector2(0.06, 0.2), Vector2(0, 0.2)], 20), brass, Vector3.ZERO, Vector3.ONE, along)


## A flat toothed wheel around x.
func _gear(radius: float, teeth: int) -> ArrayMesh:
	const HALF: float = 0.022
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge: PackedVector2Array = []
	for k: int in teeth:
		for part: Array in [[0.0, 0.84], [0.18, 1.0], [0.5, 1.0], [0.68, 0.84]]:
			var angle: float = TAU * (k + part[0]) / teeth
			edge.append(Vector2(cos(angle), sin(angle)) * radius * part[1])
	for k: int in edge.size():
		var a: Vector2 = edge[k]
		var b: Vector2 = edge[(k + 1) % edge.size()]
		for side: float in [-HALF, HALF]:
			var corners: Array[Vector3] = [Vector3(side, 0, 0), Vector3(side, a.x, a.y), Vector3(side, b.x, b.y)]
			if side > 0.0:
				corners.reverse()
			for corner: Vector3 in corners:
				tool.add_vertex(corner)
		for corner: Vector3 in [Vector3(-HALF, a.x, a.y), Vector3(HALF, a.x, a.y), Vector3(HALF, b.x, b.y), Vector3(-HALF, a.x, a.y), Vector3(HALF, b.x, b.y), Vector3(-HALF, b.x, b.y)]:
			tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()
