class_name RocketFlames
extends Node3D
## Fire under both shoes while Rahul Ji leaves the planet, and the dust it blows off the floor.

const FEET: Array[StringName] = [&"LeftFoot", &"RightFoot"]
## Frames of the clip `escape_up`: ignition, full, nearly out, out.
const TIMES: Array[float] = [3.0, 6.0, 18.0, 25.0]

var _cones: Array[Node3D] = []
var _dust: Array[MeshInstance3D] = []
var _size: float


func _init(size: float) -> void:
	_size = size
	var shape: ArrayMesh = FighterProps.turned([Vector2(0.0, -1.0), Vector2(0.13, -0.8), Vector2(0.36, -0.42), Vector2(0.42, -0.2), Vector2(0.24, 0.0)], 12)
	for side: int in 2:
		var root: Node3D = Node3D.new()
		add_child(root)
		_cones.append(root)
		for layer: Array in [[1.0, Color(1.0, 0.32, 0.05, 0.55)], [0.68, Color(1.0, 0.68, 0.12, 0.8)], [0.38, Color(1.0, 0.97, 0.8, 1.0)]]:
			var paint: StandardMaterial3D = Toon.glow(layer[1])
			paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var cone: MeshInstance3D = Toon.add(root, shape, paint, Vector3.ZERO, Vector3(layer[0], lerpf(layer[0], 1.0, 0.2), layer[0]))
			cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k: int in 8:
		var paint: StandardMaterial3D = Toon.glow(Color(0.85, 0.82, 0.78, 0.0))
		paint.albedo_texture = ShotView.soft_spot()
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		paint.billboard_keep_scale = true
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE * 0.4
		var puff: MeshInstance3D = Toon.add(self, quad, paint)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dust.append(puff)


func show_at(frame: float, clock: float, skeleton: Skeleton3D) -> void:
	var power: float = smoothstep(TIMES[0], TIMES[1], frame) * (1.0 - smoothstep(TIMES[2], TIMES[3], frame))
	for k: int in 2:
		var foot: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(FEET[k]))
		var toes: int = skeleton.find_bone("LeftToes" if k == 0 else "RightToes")
		var ball: Vector3 = skeleton.get_bone_global_pose(toes).origin if toes >= 0 else foot.origin
		_cones[k].visible = power > 0.02
		# Not longer than there is room to the floor.
		var long: float = minf((0.62 if k == 1 else 0.44) * _size * (1.0 + 0.16 * sin(clock * 71.0 + k * 2.0)), maxf(0.12, ball.y + 0.03))
		_cones[k].position = ball.lerp(foot.origin, 0.25) + Vector3(0, -0.02, 0)
		_cones[k].rotation = Vector3(0.10 * sin(clock * 43.0 + k), 0, 0.08 * sin(clock * 57.0))
		_cones[k].scale = Vector3(0.30, long, 0.30) * maxf(0.01, power) * Vector3(1.0 + 0.1 * sin(clock * 90.0), 1.0, 1.0)
	var age: float = frame - TIMES[0]
	for k: int in _dust.size():
		var part: float = clampf(age / 26.0, 0.0, 1.0)
		var way: float = TAU * (k + 0.3) / _dust.size()
		var far: float = 0.15 + 0.62 * (1.0 - pow(1.0 - part, 3.0))
		_dust[k].visible = part > 0.0 and part < 1.0
		_dust[k].position = Vector3(cos(way) * far, 0.10 + 0.16 * part, sin(way) * far)
		_dust[k].scale = Vector3.ONE * (0.6 + 1.2 * part)
		(_dust[k].material_override as StandardMaterial3D).albedo_color.a = 0.5 * smoothstep(0.0, 0.1, part) * (1.0 - part)
