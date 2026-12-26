extends SceneTree
## Watches the moves in the game itself: real rules, real FighterModel, two bodies.
## Draws strips of pictures from the side camera and measures sliding feet, speeds and
## bodies inside each other.
##
## godot --path . --script tools/blender/moves/watch.gd -- <out folder> [every=2] [cols=10] [tile=170]
##     [from=0] [to=999] [side=0|1] [fighters=modi,gandhi,rahul,kejriwal] [yaw=0] [wide=0] [follow=0|1|2] [tall=2.15] [quiet] [scene ...]
## With --headless it only measures. Without a scene all are done. Scenes: see SCENES.

const FRAME: float = 1.0 / 60.0
const L: int = FightInput.LEFT
const R: int = FightInput.RIGHT
const U: int = FightInput.UP
const D: int = FightInput.DOWN
const P: int = FightInput.PUNCH
const K: int = FightInput.KICK
const G: int = FightInput.GRAB
const S: int = FightInput.SPECIAL
const X: int = FightInput.SUPER
## Name -> [who attacks ("" both), distance, ticks, inputs of the attacker, of the other].
## Inputs: [tick, buttons, ticks held]; R means towards the other, L away.
const SCENES: Dictionary[String, Array] = {
	"idle": ["", 2000, 80, [], []],
	"walk": ["", 3600, 60, [[4, R, 50]], []],
	"back": ["", 1200, 60, [[4, L, 50]], []],
	"jump": ["", 2600, 70, [[2, U, 3]], []],
	"crouch": ["", 2000, 60, [[2, D, 40]], []],
	"punch": ["", 1000, 40, [[2, P, 2]], []],
	"punch_2": ["", 1000, 70, [[2, P, 2], [12, P, 2]], []],
	"dash_forward": ["", 3600, 40, [[2, R, 2], [6, R, 2]], []],
	"dash_back": ["", 1200, 40, [[2, L, 2], [6, L, 2]], []],
	"dash_punch": ["", 2400, 70, [[2, R, 2], [6, R, 2], [14, P, 2]], []],
	"flying_kick": ["", 2700, 100, [[2, R, 2], [6, R, 2], [14, K, 2]], []],
	"flying_miss": ["", 5000, 70, [[2, R, 2], [6, R, 2], [14, K, 2]], []],
	"uppercut": ["", 900, 130, [[2, P, 2], [14, P, 2], [30, P, 2]], []],
	"air_combo": ["", 900, 130, [[2, P, 2], [14, P, 2], [30, P, 2], [48, U, 8], [66, P, 2], [84, K, 2]], []],
	"spin_kick": ["", 900, 120, [[2, K, 2], [22, K, 2]], []],
	"spin_miss": ["", 900, 120, [[2, K, 2], [22, K, 2]], [[20, L, 90]]],
	"knock_out": ["", 1100, 100, [[2, K, 2]], []],
	"knock_out_punch": ["", 1000, 100, [[2, P, 2]], []],
	"stand_up": ["", 900, 160, [[2, K, 2], [22, K, 2]], []],
	"combo": ["", 900, 110, [[2, P, 2], [14, P, 2], [28, K, 2]], []],
	"kick": ["", 1200, 60, [[2, K, 2]], []],
	"low_punch": ["", 1000, 50, [[2, D, 40], [8, P | D, 2]], []],
	"low_kick": ["", 1100, 60, [[2, D, 40], [8, K | D, 2]], []],
	"air_punch": ["", 700, 70, [[2, U, 3], [28, P, 2]], []],
	"air_kick": ["", 1500, 70, [[2, U | R, 3], [26, K, 2]], []],
	"blocked": ["", 1000, 50, [[2, K, 2]], [[0, R, 50]]],
	"blocked_low": ["", 1000, 50, [[2, D | K, 2]], [[0, R | D, 50]]],
	"grab": ["", 720, 120, [[2, G, 2]], []],
	"grab_miss": ["", 2000, 50, [[2, G, 2]], []],
	"jhappi": ["modi", 1700, 130, [[2, R | S, 3]], []],
	"jhappi_miss": ["modi", 3800, 75, [[2, R | S, 3]], []],
	"chest": ["modi", 900, 100, [[2, D | S, 3]], []],
	"mic": ["modi", 2600, 60, [[2, S, 3]], []],
	"landing": ["modi", 1800, 200, [[2, X, 2]], []],
	"salt": ["gandhi", 2600, 60, [[2, S, 3]], []],
	"lathi": ["gandhi", 1500, 100, [[2, R | S, 3]], []],
	"charkha": ["gandhi", 800, 90, [[2, D | S, 3]], [[9, P, 2]]],
	"dandi": ["gandhi", 1700, 200, [[2, X, 2]], []],
	"aloo": ["rahul", 2600, 60, [[2, S, 2]], []],
	"aloo_power": ["rahul", 2600, 60, [[2, S, 16]], []],
	"dash": ["rahul", 2100, 70, [[2, R | S, 3]], []],
	"dash_miss": ["rahul", 4000, 60, [[2, R | S, 3]], []],
	"escape": ["rahul", 900, 80, [[2, D | S, 3]], []],
	"machine": ["rahul", 2200, 190, [[2, X, 2]], []],
	"cough": ["kejriwal", 2600, 80, [[2, S, 2]], []],
	"jhaadu": ["kejriwal", 1500, 80, [[2, R | S, 3]], []],
	"dharna": ["kejriwal", 1000, 90, [[2, D | S, 3]], []],
	"dharna_hit": ["kejriwal", 900, 90, [[2, D | S, 3]], [[9, P, 2]]],
	"bijli": ["kejriwal", 2200, 180, [[2, X, 2]], []],
	"intro": ["", 1500, 110, [], []],
	"finish": ["", 900, 420, [[2, P, 2], [100, X, 2]], []],
	"win": ["", 900, 150, [[2, P, 2]], []],
}
## Capsules of a body: bone, bone (or ""), radius in metres for hips at 0.9167 m.
const BODY: Array[Array] = [
	["Hips", "UpperChest", 0.125], ["UpperChest", "Neck", 0.10], ["Head", "", 0.10],
	["LeftUpperLeg", "LeftLowerLeg", 0.075], ["LeftLowerLeg", "LeftFoot", 0.05],
	["RightUpperLeg", "RightLowerLeg", 0.075], ["RightLowerLeg", "RightFoot", 0.05],
	["LeftUpperArm", "LeftLowerArm", 0.045], ["LeftLowerArm", "LeftHand", 0.038],
	["RightUpperArm", "RightLowerArm", 0.045], ["RightLowerArm", "RightHand", 0.038],
]
const WATCHED: Array[StringName] = [&"Hips", &"UpperChest", &"Head", &"LeftUpperArm", &"LeftLowerArm", &"RightUpperArm",
	&"RightLowerArm", &"LeftHand", &"RightHand", &"LeftUpperLeg", &"LeftLowerLeg", &"RightUpperLeg", &"RightLowerLeg", &"LeftFoot", &"RightFoot"]

var _args: Dictionary[String, String] = {"every": "2", "cols": "10", "tile": "170", "from": "0", "to": "999", "side": "0", "fighters": "", "yaw": "0", "wide": "0", "follow": "0", "tall": "2.15"}
var _view: SubViewport
var _stage: Node3D = Node3D.new()
var _camera: Camera3D
var _label: Label


func _initialize() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var scenes: Array[String] = []
	var quiet: bool = false
	for word: String in words.slice(1):
		if word.contains("="):
			_args[word.get_slice("=", 0)] = word.get_slice("=", 1)
		elif word == "quiet":
			quiet = true
		else:
			scenes.append(word)
	var draw: bool = DisplayServer.get_name() != "headless"
	if scenes.is_empty():
		scenes.assign(SCENES.keys())
	await process_frame
	if draw:
		_build()
	for scene: String in scenes:
		for who: StringName in Fighters.ALL:
			if SCENES[scene][0] != "" and SCENES[scene][0] != String(who):
				continue
			if _args["fighters"] != "" and not _args["fighters"].contains(who):
				continue
			for side: int in ([0, 1] if _args["side"] == "both" else [int(_args["side"])]):
				await _play(scene, who, side, words[0], draw, quiet)
	if not draw:
		_stage.free()
	quit()


func _build() -> void:
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.msaa_3d = Viewport.MSAA_4X
	root.add_child(_view)
	_view.add_child(_stage)
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("c4ccd6")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.55
	_view.add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	_view.add_child(sun)
	# A stripe every 25 cm shows sliding feet.
	for k: int in 57:
		Toon.add(_stage, Toon.box(Vector3(0.12, 0.01, 1.6)), Toon.paint(Color("6b7686") if k % 4 else Color("38414f")), Vector3((k - 28) * 0.25, -0.006, 0))
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_color", Color.BLACK)
	_view.add_child(_label)


func _input(list: Array, tick: int, face: int) -> int:
	var input: int = 0
	for entry: Array in list:
		if tick >= entry[0] and tick < entry[0] + entry[2]:
			input |= entry[1]
	if face < 0 and input & (L | R) in [L, R]:
		input ^= L | R
	return input


func _play(scene: String, who: StringName, side: int, folder: String, draw: bool, quiet: bool) -> void:
	var plan: Array = SCENES[scene]
	var other: StringName = Fighters.ALL[1 - Fighters.ALL.find(who)]
	var sim: FightSim = FightSim.new(who if side == 0 else other, other if side == 0 else who)
	if scene != "intro":
		sim.phase = FightSim.Phase.FIGHT
	sim.fighters[0].x = -int(plan[1]) / 2
	sim.fighters[1].x = int(plan[1]) / 2
	sim.fill_bars(0)
	sim.fill_bars(1)
	if scene in ["finish", "win", "knock_out", "knock_out_punch"]:
		sim.fighters[side].wins = 1 if scene == "finish" else 0
		sim.fighters[1 - side].health = 1
	var parent: Node = _stage if draw else root
	var models: Array[FighterModel] = []
	for k: int in 2:
		models.append(FighterModel.new(sim.defs[k].id, false))
		parent.add_child(models[k])
	var crowd: Array[ShotView] = []
	var tiles: Array[Image] = []
	var worst: Dictionary[String, Array] = {}
	var last: Array[Dictionary] = [{}, {}]
	var tile: int = int(_args["tile"])
	for tick: int in range(-6, plan[2]):
		if tick >= 0:
			var one: int = _input(plan[3], tick, sim.fighters[side].face)
			var two: int = _input(plan[4], tick, 1 if side == 0 else -1)
			sim.step(one if side == 0 else two, two if side == 0 else one)
		for k: int in 2:
			models[k].show_state(sim, k, maxf(0.0, tick * FRAME), FRAME)
		for k: int in 2:
			if models[k].has_method(&"touch"):
				models[k].call(&"touch", sim, k, models[1 - k], 1.0 / 60.0)
			var now: Dictionary = _look(models[k])
			if tick > 0:
				_measure(worst, "%s %s" % ["A" if k == side else "B", models[k].clip.name], last[k], now, tick)
			last[k] = now
		if tick > 0:
			_inside(worst, models, side, tick)
		if not draw or tick < int(_args["from"]) or tick > int(_args["to"]) or tick % int(_args["every"]) != 0:
			continue
		if sim.shots.size() != crowd.size():
			for view: ShotView in crowd:
				view.free()
			crowd.clear()
			for shot: ShotState in sim.shots:
				var move: Move = sim.shot_move(shot)
				crowd.append(ShotView.new(move.shot, move.shot_half / 1000.0, move.high / 1000.0, move.shot_hits, move.low / 1000.0))
				parent.add_child(crowd[-1])
		for k: int in crowd.size():
			crowd[k].animate(sim.shots[k], tick * FRAME, FRAME)
		var apart: float = absf(sim.fighters[0].x - sim.fighters[1].x) / 1000.0
		var wide: float = float(_args["wide"]) if float(_args["wide"]) > 0.0 else minf(plan[1] / 1000.0 + 1.5, 4.2)
		var tall: float = float(_args["tall"])
		_view.size = Vector2i(int(tile * wide / tall), tile)
		_camera.size = tall
		var middle: Vector3 = Vector3((sim.fighters[0].x + sim.fighters[1].x) / 2000.0, tall / 2 - 0.12, 0)
		if _args["follow"] == "1":
			middle.x = models[side].position.x + 0.15 * sim.fighters[side].face
			middle.y += minf(models[side].position.y, 1.4)
		elif _args["follow"] == "2":
			# The one who is hit.
			middle.x = models[1 - side].position.x
		_camera.basis = Basis(Vector3.UP, deg_to_rad(float(_args["yaw"])))
		_camera.position = middle + _camera.basis.z * 6.0
		var a: FighterModel = models[side]
		_label.text = "%d %s %.0f" % [tick, a.clip.name, a.clip_time * 60.0]
		await process_frame
		await RenderingServer.frame_post_draw
		tiles.append(_view.get_texture().get_image())
	if draw and not tiles.is_empty():
		_save(tiles, folder.path_join("%s_%s%s.png" % [scene, who, "_left" if side == 1 else ""]))
	if not quiet:
		var names: Array = worst.keys()
		names.sort()
		for name: String in names:
			print("%-12s %-7s %d %-28s %s" % [scene, who, side, name, worst[name]])
	for node: Node in models + crowd:
		node.free()


func _save(tiles: Array[Image], path: String) -> void:
	var cols: int = mini(int(_args["cols"]), tiles.size())
	var size: Vector2i = tiles[0].get_size()
	var rows: int = ceili(tiles.size() / float(cols))
	var sheet: Image = Image.create(cols * size.x, rows * size.y, false, Image.FORMAT_RGB8)
	for k: int in tiles.size():
		tiles[k].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(tiles[k], Rect2i(Vector2i.ZERO, size), Vector2i(k % cols, k / cols) * size)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	sheet.save_png(path)


func _look(model: FighterModel) -> Dictionary:
	var seen: Dictionary = {}
	var skeleton: Skeleton3D = model.skeleton
	for bone: StringName in WATCHED:
		seen[bone] = model.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	for side: StringName in FighterModel.SIDES:
		var leg: PackedInt32Array = model._leg[side]
		var foot: Transform3D = model.global_transform * skeleton.get_bone_global_pose(leg[2])
		seen["heel " + side] = foot * model._soles[side][0]
		seen["ball " + side] = foot * model._soles[side][1]
	return seen


func _note(worst: Dictionary[String, Array], name: String, value: float, tick: int) -> void:
	if not worst.has(name) or worst[name][0] < value:
		worst[name] = [snappedf(value, 0.1), "@%d" % tick]


## Millimetres a standing foot moves in a tick, degrees a limb turns, and how sharply that changes.
func _measure(worst: Dictionary[String, Array], name: String, before: Dictionary, now: Dictionary, tick: int) -> void:
	for side: StringName in FighterModel.SIDES:
		var slide: float = INF
		for point: String in ["heel ", "ball "]:
			var a: Vector3 = before[point + side]
			var b: Vector3 = now[point + side]
			if a.y < 0.012 and b.y < 0.012:
				slide = minf(slide, Vector2(b.x - a.x, b.z - a.z).length() * 1000.0)
		if slide < INF:
			_note(worst, name + " slide", slide, tick)
	for bone: StringName in WATCHED:
		var turn: float = rad_to_deg((before[bone] as Transform3D).basis.get_rotation_quaternion().angle_to((now[bone] as Transform3D).basis.get_rotation_quaternion()))
		if bone in [&"LeftHand", &"RightHand", &"LeftFoot", &"RightFoot"]:
			_note(worst, name + " hands,feet cm", (before[bone] as Transform3D).origin.distance_to((now[bone] as Transform3D).origin) * 100.0, tick)
		elif bone in [&"Hips", &"UpperChest", &"Head"]:
			_note(worst, name + " trunk deg", turn, tick)
		else:
			_note(worst, name + " limbs deg", turn, tick)


## Centimetres the two bodies are inside each other.
func _inside(worst: Dictionary[String, Array], models: Array[FighterModel], side: int, tick: int) -> void:
	var parts: Array[Array] = [[], []]
	for k: int in 2:
		var skeleton: Skeleton3D = models[k].skeleton
		var size: float = skeleton.motion_scale / 0.9167
		for part: Array in BODY:
			var a: Vector3 = models[k].global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(part[0])).origin
			var b: Vector3 = models[k].global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(part[1])).origin if part[1] != "" \
					else models[k].global_transform * (skeleton.get_bone_global_pose(skeleton.find_bone(part[0])) * Vector3(0, 0.09 * size, 0.01))
			var wide: float = part[2] * size
			# The belly of Modi Ji is rounder than the stand-in's.
			if part[0] == "Hips" and models[k].id == Fighters.MODI:
				wide *= 1.3
			parts[k].append([a, b, wide, part[0]])
	for a: Array in parts[side]:
		for b: Array in parts[1 - side]:
			var points: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a[0], a[1], b[0], b[1])
			var deep: float = (a[2] + b[2] - points[0].distance_to(points[1])) * 100.0
			if deep > 3.0:
				_note(worst, "%s in %s: %s-%s" % [models[side].clip.name, models[1 - side].clip.name, a[3], b[3]], deep, tick)
