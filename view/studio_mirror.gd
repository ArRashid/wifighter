class_name StudioMirror
extends SubViewport
## A small picture of the fighters seen from below the floor, for their reflection.

const PART: float = 0.3
const MAX_WIDTH: int = 512

var camera: Camera3D = Camera3D.new()


func _init(layers: int) -> void:
	transparent_bg = true
	msaa_3d = Viewport.MSAA_DISABLED
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	camera.cull_mask = layers
	# Without glow and tone mapping: the floor is part of the main picture and gets both there.
	var plain: Environment = Environment.new()
	plain.background_mode = Environment.BG_CLEAR_COLOR
	plain.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	plain.ambient_light_color = Color("aab4e0")
	plain.ambient_light_energy = 0.7
	camera.environment = plain
	add_child(camera)


func follow(real: Camera3D, screen: Vector2) -> void:
	var wide: int = clampi(int(screen.x * PART), 64, MAX_WIDTH)
	var wanted: Vector2i = Vector2i(wide, maxi(36, int(wide * screen.y / maxf(screen.x, 1.0))))
	if size != wanted:
		size = wanted
	var from: Transform3D = real.global_transform
	var flip: Basis = Basis.from_scale(Vector3(1, -1, 1))
	camera.global_transform = Transform3D(flip * from.basis * flip, from.origin * Vector3(1, -1, 1))
	camera.fov = real.fov
	camera.near = real.near
	camera.far = 20.0
	camera.h_offset = real.h_offset
	camera.v_offset = -real.v_offset
