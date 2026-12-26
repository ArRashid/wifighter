extends SceneTree
## Makes the two files of the crowd for the game out of the tables of `pack.py`.
## godot --headless --path . --script <copy of this file> -- <folder of pack.py> [crowd, fans or press]


func _initialize() -> void:
	var from: String = OS.get_cmdline_user_args()[0]
	var name: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "crowd"
	var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from + "/pack.json"))
	var read: Callable = func(part: String) -> PackedByteArray: return FileAccess.get_file_as_bytes(from + "/" + part + ".bin")
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = (read.call("points") as PackedByteArray).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = (read.call("normals") as PackedByteArray).to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV] = (read.call("uvs") as PackedByteArray).to_vector2_array()
	arrays[Mesh.ARRAY_CUSTOM0] = read.call("bones")
	arrays[Mesh.ARRAY_CUSTOM1] = read.call("weights")
	arrays[Mesh.ARRAY_CUSTOM2] = read.call("colors")
	arrays[Mesh.ARRAY_INDEX] = (read.call("corners") as PackedByteArray).to_int32_array()
	var kind: int = Mesh.ARRAY_CUSTOM_RGBA8_UNORM
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, kind << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			| kind << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | kind << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	assert(mesh.get_surface_count() == 1)
	# The shader puts the people into their places, far from where they were built.
	mesh.custom_aabb = AABB(Vector3(-2.2, -0.1, -2.2), Vector3(4.4, 3.0, 4.4))
	var moves: Image = Image.create_from_data(int(about["columns"]), int(about["rows"]), false, Image.FORMAT_RGBAH, read.call("moves"))
	print("MESH ", ResourceSaver.save(mesh, "res://assets/crowd/%s_mesh.res" % name, ResourceSaver.FLAG_COMPRESS))
	print("MOVES ", ResourceSaver.save(ImageTexture.create_from_image(moves), "res://assets/crowd/%s_moves.res" % name, ResourceSaver.FLAG_COMPRESS))
	quit()
