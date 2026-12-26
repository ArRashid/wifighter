class_name HandBall
extends Node3D
## The football while it is still hers: slapped down for the penalty, fallen from above for the Super, and juggled when she
## has won. Its way follows from the frame of the clip, whose hands and feet do the same (tools/blender/moves2/mamata.py).

const CLIPS: Array[StringName] = [&"penalty", &"khela", &"win_mamata"]
## The spot where it is kicked, for a body with hips at 0.92 m, seen from her.
const SPOT: Vector3 = Vector3(-0.03, Football.RADIUS, 0.62)
## Frames of `win_mamata`: under the toe, up again and again, and on the floor.
const KICKS: Array[float] = [32.0, 50.0, 68.0, 86.0]
const TOE: float = 24.0
const REST: float = 98.0

var _ball: Football = Football.new()
var _glow: MeshInstance3D = HandThings.glint()
var _dust: Puffs = Puffs.new(9, Color(0.86, 0.80, 0.70, 0.5))


func _init() -> void:
	add_child(_ball)
	add_child(_dust)
	add_child(_glow)


func shown(clip: FighterClip, frame: float) -> bool:
	return clip.name in CLIPS and frame > 2.5 and (clip.name == &"win_mamata" or frame < clip.hit * FighterClips.RATE - 0.4)


## `side` is 1 when he looks to the right, -1 when everything is mirrored. `foot`: the toes that kick, `hands`: between both hands.
func show_at(clip: StringName, frame: float, side: float, size: float, foot: Vector3, hands: Vector3, burns: bool) -> void:
	var at: Vector3
	var spin: float = 0.0
	var spot: Vector3 = Vector3(SPOT.x * side, SPOT.y, SPOT.z) * size
	var landed: float = -1.0
	_glow.visible = false
	var tall: float = 1.0
	if clip == &"penalty":
		var fall: float = clampf((frame - 5.0) / 3.0, 0.0, 1.0)
		at = hands.lerp(spot, fall * fall)
		landed = (frame - 8.0) / 9.0
		at.y += 0.05 * maxf(0.0, sin((frame - 8.0) / 4.0 * PI)) if frame > 8.0 and frame < 12.0 else 0.0
		_glow.visible = burns and frame > 9.0
		_glow.scale = Vector3.ONE * (3.0 + sin(frame))
	elif clip == &"khela":
		var fall: float = clampf((frame - 22.0) / 8.0, 0.0, 1.0)
		at = spot + Vector3(0, 3.6 * (1.0 - fall * fall), 0)
		for bounce: Array in [[30.0, 8.0, 0.34], [38.0, 6.0, 0.14], [44.0, 4.0, 0.05]]:
			var part: float = (frame - bounce[0]) / bounce[1]
			if part > 0.0 and part < 1.0:
				at.y = spot.y + bounce[2] * 4.0 * part * (1.0 - part)
		landed = (frame - 30.0) / 16.0
		tall = 1.0 - 0.3 * exp(-(frame - 30.0) * 0.6) * cos((frame - 30.0) * 1.2) if frame > 30.0 else 1.0
		spin = frame * 0.25 if frame < 30.0 else 7.5
		# It swells with every step of her run-up.
		size *= 1.0 + 0.45 * smoothstep(42.0, 62.0, frame) + (0.10 * sin(frame * 1.3) if frame > 44.0 else 0.0)
		at.y += Football.RADIUS * (size - 1.0) * 0.5
		_glow.visible = frame > 44.0
		_glow.scale = Vector3.ONE * (2.0 + 5.0 * smoothstep(44.0, 64.0, frame))
	else:
		var on_toe: Vector3 = foot + Vector3(0, Football.RADIUS * 0.9 + 0.035, 0.02) * size
		at = on_toe
		if frame < TOE:
			at = Vector3(spot.x, spot.y, lerpf(2.6, foot.z + 0.10, sqrt(clampf(frame / TOE, 0.0, 1.0))))
			spin = -frame * 0.35
		elif frame < TOE + 5.0:
			at = Vector3(spot.x, spot.y, foot.z + 0.10).lerp(on_toe, smoothstep(0.0, 1.0, (frame - TOE) / 5.0))
		for k: int in KICKS.size() - 1:
			var part: float = (frame - KICKS[k]) / (KICKS[k + 1] - KICKS[k])
			if part > 0.0 and part < 1.0:
				# At both ends it is where the toe is then; between them it flies.
				var near: float = maxf(smoothstep(0.12, 0.0, part), smoothstep(0.88, 1.0, part))
				var free: Vector3 = Vector3(-0.09 * side, 0.60, 0.46) * size + Vector3(0, (0.42 + 0.14 * k) * 4.0 * part * (1.0 - part), 0)
				at = free.lerp(on_toe, near)
				spin = part * TAU
		if frame > KICKS[-1] + 4.0:
			var down: float = clampf((frame - KICKS[-1] - 4.0) / (REST - KICKS[-1] - 4.0), 0.0, 1.0)
			at = on_toe.lerp(Vector3(foot.x, spot.y, foot.z), down * down)
	_ball.position = at
	_ball.scale = Vector3(1.0 + (1.0 - tall) * 0.5, tall, 1.0 + (1.0 - tall) * 0.5) * Football.RADIUS * size
	_ball.rotation = Vector3(-spin, 0.4, 0.3)
	_ball.material_override = Football.paint(burns or (clip == &"khela" and frame > 56.0))
	_glow.position = at
	(_glow.material_override as ShaderMaterial).set_shader_parameter(&"turn", frame * 0.15)
	_dust.ring(landed, Vector3(spot.x, 0.02, spot.z), 0.55, 0.30, 0.9)
