extends SceneTree
## Pictures of the studio from several camera places, with triangle and draw call counts.
## godot --path . --script assets/studio/build/shots.gd -- <folder> [names, comma]
## The name "backdrop" writes assets/studio/backdrop.png, the blurred reflection on the floor.

var _folder: String = ""
var _only: PackedStringArray = []
var _fight: Fight
var _studio: Studio


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_folder = args[0]
	if args.size() > 1:
		_only = args[1].split(",")
	await process_frame
	if _only.has("backdrop"):
		await _backdrop()
		quit()
		return
	MatchSetup.mode = MatchSetup.Mode.TWO_PLAYERS
	change_scene_to_file("res://match/fight.tscn")
	await _frames(3)
	_fight = current_scene as Fight
	_fight.script_input = [0, 0]
	_studio = _fight.world.get_children().filter(func(n: Node) -> bool: return n is Studio)[0]
	if OS.get_environment("STUDIO_HUMANS") != "":
		_add_humans()
	if OS.get_environment("STUDIO_EMPTY") != "":
		for body: Node3D in _fight.world.puppets:
			body.visible = false
	while _fight.sim.phase != FightSim.Phase.FIGHT:
		await physics_frame
	await _shot("middle", -700, 700)
	await _shot("wide", -3000, 3000)
	await _shot("near", -350, 350)
	await _shot("left", -5000, -3900)
	await _shot("right", 3900, 5000)
	await _shot("left_far", -5000, 900)
	_studio.react([FightSim.Event.SUPER, 0])
	await _shot("super", -1200, 1200, 50)
	await _frames(150)
	_studio.react([FightSim.Event.THROW, 0, 0, 0])
	await _shot("throw", -900, 900, 12)
	await _frames(100)
	_studio.react([FightSim.Event.FINISH_HIM, 0])
	await _shot("alarm", -1000, 1000, 95)
	root.get_node("Fight" if root.has_node("Fight") else str(root.get_path_to(_fight)))._screen.visible = false
	await _shot("clean_alarm", -2200, 2200, 90)
	_studio.react([FightSim.Event.MATCH_WON, 0])
	await _frames(150)
	await _shot("clean", -700, 700)
	quit()


## Lifelike bodies instead of the test characters, to judge the light.
func _add_humans() -> void:
	for i: int in 2:
		var source: Node = Studio.CREW.instantiate()
		var body: MeshInstance3D = source.get_node("camerawoman" if i == 1 else "cameraman") as MeshInstance3D
		var skin: StandardMaterial3D = StandardMaterial3D.new()
		skin.albedo_texture = Studio.PICTURE_CREW
		skin.roughness = 0.6
		body.owner = null
		source.remove_child(body)
		source.free()
		body.material_override = skin
		body.rotation_degrees.y = 0
		for child: Node in _fight.world.puppets[i].get_children():
			if child is Node3D:
				(child as Node3D).visible = false
		_fight.world.puppets[i].add_child(body)


func _shot(title: String, first: int, second: int, wait: int = 70) -> void:
	if not _only.is_empty() and not _only.has(title):
		return
	_fight.sim.fighters[0].x = first
	_fight.sim.fighters[1].x = second
	await _frames(wait)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_folder.path_join(title + ".jpg"), 0.9)
	if OS.get_environment("STUDIO_MIRROR") != "" and _studio._mirror != null:
		_studio._mirror.get_texture().get_image().save_png(_folder.path_join(title + "_mirror.png"))
	var id: RID = root.get_viewport_rid()
	var text: String = ""
	for kind: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		text += " | %d triangles, %d calls" % [
			RenderingServer.viewport_get_render_info(id, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			RenderingServer.viewport_get_render_info(id, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)]
	print("SHOT ", title, text)


func _backdrop() -> void:
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(1024, 256)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	Studio.mirror_on = false
	var studio: Studio = Studio.new()
	view.add_child(studio)
	(studio.get_node("floor") as Node3D).visible = false
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 7.0
	camera.position = Vector3(0, 3.5, 3)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color.BLACK
	view.add_child(camera)
	await _frames(30)
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	image.resize(512, 128, Image.INTERPOLATE_LANCZOS)
	image.save_png("res://assets/studio/backdrop.png")


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
