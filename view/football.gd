class_name Football
extends MeshInstance3D
## The football of Mamata Ji. In her hands it is an ordinary one, in flight as big as the rules say.

const PICTURE: Texture2D = preload("res://assets/things/football.png")
## Half its width while she handles it: the way of her foot in tools/blender/moves2/mamata.py counts on it.
const RADIUS: float = 0.125

static var _paints: Dictionary[bool, StandardMaterial3D] = {}


func _init() -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 32
	ball.rings = 16
	mesh = ball
	material_override = paint(false)
	scale = Vector3.ONE * RADIUS


static func paint(burns: bool) -> StandardMaterial3D:
	if not _paints.has(burns):
		var one: StandardMaterial3D = StandardMaterial3D.new()
		one.albedo_texture = PICTURE
		one.roughness = 0.42
		one.rim_enabled = true
		one.rim = 0.35
		if burns:
			one.albedo_color = Color(1.0, 0.72, 0.42)
			one.emission_enabled = true
			one.emission = Color(1.0, 0.36, 0.04)
			one.emission_energy_multiplier = 0.55
		_paints[burns] = one
	return _paints[burns]
