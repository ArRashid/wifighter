class_name Puffs
extends MultiMeshInstance3D
## Soft balls of dust, smoke or fire in one draw call. They have no life of their own: whoever owns them sets
## place, size and strength for every picture, so a jump back in time shows them right again.

var tint: Color


func _init(count: int, color: Color, burns: bool = false) -> void:
	tint = color
	var paint: StandardMaterial3D = Toon.glow(Color(1, 1, 1, 0.99))
	paint.albedo_texture = ShotView.soft_spot()
	paint.vertex_color_use_as_albedo = true
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.billboard_keep_scale = true
	if burns:
		paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Not in the mirror of the floor.
	layers = Studio.LAYER_STUDIO
	var quad: QuadMesh = QuadMesh.new()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = count
	custom_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	clear()


func count() -> int:
	return multimesh.instance_count


func clear() -> void:
	for k: int in count():
		put(k, Vector3.ZERO, 0.0, 0.0)


func put(k: int, at: Vector3, size: float, strength: float, color: Color = tint) -> void:
	multimesh.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(size, 0.001)), at))
	multimesh.set_instance_color(k, Color(color.r, color.g, color.b, color.a * clampf(strength, 0.0, 1.0)))


## A ring of dust that runs out over the floor. `part` 0 to 1 is its whole life.
func ring(part: float, middle: Vector3, far: float, size: float, strength: float = 1.0) -> void:
	var out: float = 1.0 - pow(1.0 - clampf(part, 0.0, 1.0), 3.0)
	for k: int in count():
		var way: float = TAU * (k + 0.3) / count()
		put(k, middle + Vector3(cos(way) * far * out, (0.05 + 0.12 * part) * (1.0 + 0.6 * sin(k * 2.7)), sin(way) * far * out * 0.7),
				size * (0.6 + 1.1 * part + 0.25 * sin(k * 4.1)), strength * smoothstep(0.0, 0.08, part) * (1.0 - part) if part > 0.0 and part < 1.0 else 0.0)


## A band of air behind something quick, bright in front; the front is its right end.
static func trail(long: float, high: float, color: Color, power: float) -> MeshInstance3D:
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = preload("res://view/shot_trail.gdshader")
	paint.set_shader_parameter(&"tint", color)
	paint.set_shader_parameter(&"power", power)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(long, high)
	quad.center_offset = Vector3(-long * 0.5, 0, 0)
	var band: MeshInstance3D = MeshInstance3D.new()
	band.mesh = quad
	band.material_override = paint
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	band.layers = Studio.LAYER_STUDIO
	return band
