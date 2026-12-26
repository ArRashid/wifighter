class_name NetPlayer
extends RefCounted
## Presses the real buttons: menu, find or host, lobby, fight, play again, leave.

var problem: String = ""

var _tree: SceneTree
var _role: String
var _folder: String = ""


func play(tree: SceneTree, role: String, port: int, speed: float, matches: int, folder: String = "") -> Dictionary:
	_tree = tree
	_role = role
	_folder = folder
	FriendSettings.remember = false
	FriendSettings.load_once()
	FriendSettings.player_name = "Anna" if role == "host" else "Ben"
	FriendSettings.fighter = Fighters.MODI if role == "host" else Fighters.GANDHI
	FriendSettings.game_port = port
	FriendSettings.discovery_port = port + 1
	# More ticks a second; the line gets no faster, so it counts as a slower one.
	Engine.physics_ticks_per_second = int(60 * speed)
	Engine.max_physics_steps_per_frame = 16
	var facts: Dictionary = {matches = []}
	tree.change_scene_to_file("res://ui/menu.tscn")
	await _until(func() -> bool: return tree.current_scene != null and tree.current_scene.is_node_ready(), "menu")
	await _press("Friend Battle")
	await _until(func() -> bool: return tree.current_scene is FriendScreen, "friend screen")
	if role == "host":
		await _press("Host a fight")
	else:
		await _press("Anna", 20.0)
	await _until(func() -> bool: return tree.current_scene is FriendScreen and (tree.current_scene as FriendScreen).page_name == &"lobby", "lobby", 40.0)
	await _save("lobby")
	await _press("Ready")
	# The fight before this one. Noted before pressing: if the friend is ready already, the
	# scene changes at once and there is none for a moment.
	var last: int = 0
	for k: int in matches:
		await _until(func() -> bool: return tree.current_scene is Fight and (tree.current_scene as Fight).sim != null \
				and tree.current_scene.get_instance_id() != last, "fight %d" % k, 30.0)
		if problem != "":
			break
		facts["matches"].append(await _fight(tree.current_scene as Fight, k))
		if k < matches - 1:
			last = tree.current_scene.get_instance_id()
			await _press("Play again")
	facts["fighters"] = FriendLink.shared(tree).fighters
	if role == "host" and problem == "":
		# The guest has to notice this by itself.
		await tree.create_timer(1.0).timeout
		await _press("Leave")
	elif problem == "":
		await _until(func() -> bool: return tree.current_scene is Fight and _button("Friend Battle") != null, "hears that the host left", 15.0)
		await _save("left")
	facts["problem"] = problem
	Engine.physics_ticks_per_second = 60
	return facts


func _fight(fight: Fight, count: int) -> Dictionary:
	var computer: Computer = Computer.new(Computer.Level.HARD, fight.own, 40 + count * 2 + fight.own)
	var game: NetMatch = fight._game
	var voices: Array[Array] = []
	fight._voices = FakeVoices.new(voices)
	fight.add_child(fight._voices)
	var end: int = Time.get_ticks_msec() + 280000
	var shots: Dictionary[int, String] = {60: "intro", 500: "fight"}
	fight.script_input = [0, 0]
	while not game.over and problem == "":
		if Time.get_ticks_msec() > end or not is_instance_valid(fight) or FriendLink.shared(_tree).current != game:
			problem = "match %d did not end, tick %d, %s" % [count, game.sim.tick, FriendLink.shared(_tree).last_reason]
			break
		fight.script_input[0] = computer.input(game.sim)
		for tick: int in shots.keys():
			if game.sim.tick > tick:
				await _save(shots[tick] + str(count))
				shots.erase(tick)
		await _tree.physics_frame
	await _until(func() -> bool: return _button("Play again") != null, "result is shown")
	await _save("result%d" % count)
	return {
		tick = game.sim.tick, state = NetRules.sum(game.sim.save()), winner = game.sim.winner,
		went_back = game.played_again, most = game.longest_again, waited = game.waited, left_out = game.left_out,
		checked = game.checked, ping = FriendLink.shared(_tree).ping(),
		big = voices.filter(func(e: Array) -> bool: return e[0] in NetMatch.BIG),
		small = voices.size(),
	}


class FakeVoices extends Node:
	var heard: Array[Array]

	func _init(into: Array[Array]) -> void:
		heard = into

	func reset() -> void:
		heard.clear()

	func on_event(_sim: FightSim, event: Array) -> void:
		heard.append(event.duplicate())


func _button(text: String) -> Button:
	if _tree.current_scene == null:
		return null
	for button: Node in _tree.current_scene.find_children("*", "Button", true, false):
		if (button as Button).text == text and not (button as Button).disabled and (button as Button).is_visible_in_tree():
			return button
	return null


func _press(text: String, seconds: float = 8.0) -> void:
	await _until(func() -> bool: return _button(text) != null, "button '%s'" % text, seconds)
	if problem == "":
		_button(text).pressed.emit()


func _until(condition: Callable, what: String, seconds: float = 10.0) -> void:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while problem == "" and not condition.call():
		if Time.get_ticks_msec() > end:
			problem = "%s: timed out: %s" % [_role, what]
		await _tree.process_frame


func _save(title: String) -> void:
	if _folder == "":
		return
	await RenderingServer.frame_post_draw
	_tree.root.get_texture().get_image().save_jpg(_folder.path_join("%s_%s.jpg" % [_role, title]), 0.88)
