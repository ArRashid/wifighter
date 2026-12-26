extends SceneTree
## Photographs all fighters for the screens, without background. Run again after a change
## of a character, then tools/make_portraits.py cuts and outlines them.
## godot --path . --script tools/make_portraits.gd -- <folder> [fighter...]

const SHOTS: Array[Dictionary] = [
	{name = "bust", size = Vector2i(900, 900), aim = Vector3(0.05, 1.5, 0), far = 2.3, turn = 58.0, act = FighterState.Act.IDLE},
	{name = "full", size = Vector2i(1000, 1300), aim = Vector3(0.0, 0.92, 0), far = 4.6, turn = 48.0, act = FighterState.Act.IDLE},
	{name = "win", size = Vector2i(1000, 1300), aim = Vector3(0.0, 1.0, 0), far = 5.0, turn = 62.0, act = FighterState.Act.WIN},
]
## Win poses that look best from another side or at another moment.
const WIN_TURN: Dictionary[StringName, float] = {&"kejriwal": 5.0}
const WIN_TICKS: Dictionary[StringName, int] = {&"kejriwal": 170}


func _initialize() -> void:
	var wanted: PackedStringArray = OS.get_cmdline_user_args()
	var folder: String = wanted[0]
	await process_frame
	for id: StringName in Fighters.ALL:
		if wanted.size() > 1 and not wanted.has(String(id)):
			continue
		for shot: Dictionary in SHOTS:
			var view: SubViewport = SubViewport.new()
			view.size = shot["size"]
			view.transparent_bg = true
			view.own_world_3d = true
			view.msaa_3d = Viewport.MSAA_4X
			view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(view)
			_light(view, Vector3(-28, 70, 0), Color("fff1df"), 1.5)
			_light(view, Vector3(-10, -30, 0), Color("ff5a4a"), 0.7)
			_light(view, Vector3(-15, 170, 0), Color("6aa8ff"), 1.6)
			var plain: WorldEnvironment = WorldEnvironment.new()
			plain.environment = Environment.new()
			plain.environment.background_mode = Environment.BG_CLEAR_COLOR
			plain.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			plain.environment.ambient_light_color = Color("aab4e0")
			plain.environment.ambient_light_energy = 0.55
			view.add_child(plain)
			var camera: Camera3D = Camera3D.new()
			camera.fov = 26.0
			view.add_child(camera)
			var winning: bool = shot["act"] == FighterState.Act.WIN
			var turn: float = deg_to_rad(WIN_TURN.get(id, shot["turn"]) if winning else shot["turn"])
			var way: Vector3 = Vector3(sin(turn), 0.03, cos(turn))
			camera.look_at_from_position(shot["aim"] + way * shot["far"], shot["aim"])
			var sim: FightSim = FightSim.new(id, id, true)
			sim.fighters[0].x = 0
			sim.fighters[1].x = 1500
			sim.fighters[0].act = shot["act"]
			var model: FighterModel = FighterModel.new(id, false)
			view.add_child(model)
			for i: int in WIN_TICKS.get(id, 100) if winning else 100:
				if not winning:
					sim.step(0, 0)
				else:
					sim.fighters[0].tick = i
				model.show_state(sim, 0, i / 60.0, 1.0 / 60.0)
				await process_frame
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_png(folder.path_join("%s_%s.png" % [id, shot["name"]]))
			view.queue_free()
	quit()


func _light(to: Node, turn: Vector3, color: Color, energy: float) -> void:
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = turn
	light.light_color = color
	light.light_energy = energy
	to.add_child(light)
