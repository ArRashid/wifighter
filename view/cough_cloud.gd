class_name CoughCloud
extends MultiMeshInstance3D
## A greenish cloud of soft balls that roll around each other. Its look follows from an age alone.

var _paint: ShaderMaterial = ShaderMaterial.new()


## `half`: half its width in metres. `count` soft balls.
func _init(half: float, count: int) -> void:
	_paint.shader = preload("res://view/cough_cloud.gdshader")
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = Studio.LAYER_STUDIO
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = count
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = count
	for k: int in count:
		# Evenly over a ball, the big ones in the middle.
		var high: float = 1.0 - 2.0 * (k + 0.5) / count
		var turn: float = k * 2.39996
		var far: float = half * random.randf_range(0.35, 0.78)
		var at: Vector3 = Vector3(cos(turn) * sqrt(1.0 - high * high), high, sin(turn) * sqrt(1.0 - high * high)) * far
		var size: float = half * random.randf_range(0.95, 1.35) * (1.25 - 0.5 * far / half)
		multimesh.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), at))
		multimesh.set_instance_custom_data(k, Color(random.randf(), random.randf(), high * 0.5 + 0.5, 0))
	custom_aabb = AABB(Vector3.ONE * -half * 2.5, Vector3.ONE * half * 5.0)


## `ticks` moves it, `seen` 0 to 1, `spread` blows it apart.
func show_at(ticks: float, seen: float, spread: float = 1.0) -> void:
	_paint.set_shader_parameter(&"ticks", ticks)
	_paint.set_shader_parameter(&"seen", seen)
	_paint.set_shader_parameter(&"spread", spread)
