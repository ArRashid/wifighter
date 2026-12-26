class_name FighterPaint
extends RefCounted
## Materials of a fighter: the model's own with a soft light at the edges, stand-ins in plain colours
## with a thin line, and the second colour for two of the same.

const LINE: float = 0.0035
## Second colours for two of the same: [colour, what of the picture of the clothes is dyed]. What is a colour
## that only this piece has, or the places where the piece is in the picture.
const SECOND: Dictionary[StringName, Array] = {
	Fighters.MODI: [[Color("2f62b5"), Part.ORANGE]],
	Fighters.GANDHI: [[Color("a8583a"), [Rect2(0.0, 0.386, 1.0, 0.276), Rect2(0.0, 0.664, 0.455, 0.336)]]],
	Fighters.RAHUL: [[Color("2a3f78"), Part.WHITE]],
	Fighters.KEJRIWAL: [
		[Color("d2553a"), [Rect2(0.0, 0.46, 0.665, 0.54)]],
		[Color("3a66b4"), [Rect2(0.0, 0.0, 0.667, 0.456), Rect2(0.668, 0.652, 0.332, 0.256),
			Rect2(0.900, 0.910, 0.100, 0.090), Rect2(0.805, 0.930, 0.050, 0.060)]]],
	Fighters.MAMATA: [[Color("7fb59a"), Part.BLUE]],
}
enum Part { ORANGE, WHITE, BLUE }
const SMALL: int = 256

static var _line: StandardMaterial3D
static var _glow: ShaderMaterial
## Painted copies of the models' materials, made once for each look.
static var _painted: Dictionary[String, BaseMaterial3D] = {}


## Dresses all meshes of a body and returns them.
static func dress(skeleton: Skeleton3D, id: StringName, second_color: bool, standin: bool) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		meshes.append(mesh)
		# Limbs leave the box the mesh has at rest.
		mesh.extra_cull_margin = 1.0
		for k: int in mesh.mesh.get_surface_count():
			var source: BaseMaterial3D = mesh.get_active_material(k) as BaseMaterial3D
			if source == null:
				continue
			var key: String = "%d %s %d %s" % [source.get_instance_id(), id, k, second_color]
			if not _painted.has(key):
				var material: BaseMaterial3D = source.duplicate()
				# Keeps the source alive, so that its number is not given away.
				material.set_meta(&"source", source)
				if standin:
					_paint_standin(material, id, k, second_color)
				else:
					_paint_own(material, id, second_color)
				_painted[key] = material
			mesh.set_surface_override_material(k, _painted[key])
	return meshes


## Light of power that runs over the body.
static func glow() -> ShaderMaterial:
	if _glow == null:
		_glow = ShaderMaterial.new()
		_glow.shader = preload("res://view/fighter_glow.gdshader")
	return _glow


static func _paint_standin(material: BaseMaterial3D, id: StringName, k: int, second_color: bool) -> void:
	var main: Color = FighterLooks.of(id)["colors"][int(second_color)]
	material.albedo_color = main if k == 0 else Color("3a3f4a")
	material.roughness = 0.55
	material.rim_enabled = true
	material.rim = 0.35
	material.rim_tint = 0.4
	if material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		material.next_pass = _outline()


## Real faces and clothes need no drawn line, and white cloth no more light at its edges than the lamps give.
static func _paint_own(material: BaseMaterial3D, id: StringName, second_color: bool) -> void:
	material.rim_enabled = false
	if _is_cloth(material.resource_name):
		# Rough cloth hardly shines, whatever the angle.
		material.metallic_specular = minf(material.metallic_specular, 0.2)
		if second_color:
			_dye(material, SECOND.get(id, []))


## Lays the second colours over their pieces of the clothes; folds and weave stay.
static func _dye(material: BaseMaterial3D, rows: Array) -> void:
	if material.albedo_texture == null or rows.is_empty():
		return
	var picture: Image = material.albedo_texture.get_image()
	if picture == null or picture.is_compressed() and picture.decompress() != OK:
		return
	picture.clear_mipmaps()
	picture.convert(Image.FORMAT_RGBA8)
	picture.resize(SMALL, SMALL, Image.INTERPOLATE_BILINEAR)
	var bytes: PackedByteArray = picture.get_data()
	for k: int in range(0, bytes.size(), 4):
		var color: Color = Color8(bytes[k], bytes[k + 1], bytes[k + 2])
		var spot: Vector2 = Vector2((k / 4) % SMALL + 0.5, (k / 4) / SMALL + 0.5) / SMALL
		var part: float = 0.0
		var dye: Color
		for row: Array in rows:
			dye = row[0]
			if row[1] is Array:
				for place: Rect2 in row[1]:
					part = maxf(part, 1.0 if place.has_point(spot) else 0.0)
			elif row[1] == Part.WHITE:
				part = smoothstep(0.45, 0.62, color.v) * (1.0 - smoothstep(0.14, 0.24, color.s))
			elif row[1] == Part.BLUE:
				# Border and blouse; the shadows of the white cloth are only a little blue.
				part = smoothstep(0.18, 0.34, color.s) * smoothstep(0.50, 0.55, color.h) * (1.0 - smoothstep(0.70, 0.75, color.h))
			else:
				# The only strong orange in the picture.
				part = smoothstep(0.55, 0.75, color.s) * (1.0 - smoothstep(0.10, 0.14, color.h)) * smoothstep(0.2, 0.34, color.v)
			if part > 0.0:
				break
		var light: float = clampf(color.v * 1.15, 0.0, 1.0)
		bytes[k] = int(dye.r * light * 255.0)
		bytes[k + 1] = int(dye.g * light * 255.0)
		bytes[k + 2] = int(dye.b * light * 255.0)
		bytes[k + 3] = int(part * 255.0)
	picture = Image.create_from_data(SMALL, SMALL, false, Image.FORMAT_RGBA8, bytes)
	picture.generate_mipmaps()
	material.detail_enabled = true
	material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	material.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	material.detail_albedo = ImageTexture.create_from_image(picture)


static func _is_cloth(title: String) -> bool:
	for word: String in ["cloth", "kurta", "vest", "jacket", "shirt", "tee", "muffler", "scarf", "trouser", "cargo", "dhoti", "shawl", "pants", "churidar"]:
		if title.to_lower().contains(word):
			return true
	return false


static func _outline() -> StandardMaterial3D:
	if _line == null:
		_line = StandardMaterial3D.new()
		_line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_line.albedo_color = Color(0.07, 0.05, 0.06)
		_line.cull_mode = BaseMaterial3D.CULL_FRONT
		_line.grow = true
		_line.grow_amount = LINE
	return _line
