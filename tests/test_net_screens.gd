extends TestCase
## The screens of the friend battle on one device; the other device is a bare FriendLink.

## Own ports for each run: other copies of the project may be tested on this PC at the same time.
static var PORT: int = 50000 + (OS.get_process_id() % 2500) * 2

var _friend: FriendLink


func _open() -> FriendScreen:
	FriendSettings.remember = false
	FriendSettings.load_once()
	FriendSettings.player_name = "Ben"
	FriendSettings.game_port = PORT
	FriendSettings.discovery_port = PORT + 1
	_friend = FriendLink.new()
	tree.root.add_child(_friend)
	tree.change_scene_to_file(FriendScreen.SCENE)
	await until(func() -> bool: return tree.current_scene is FriendScreen and tree.current_scene.is_node_ready(), "screen")
	return tree.current_scene


func after_each() -> void:
	FriendLink.shared(tree).leave()
	FriendLink.shared(tree)._drop_lingering()
	_friend.leave()
	_friend._drop_lingering()
	_friend.free()
	if tree.current_scene != null:
		tree.current_scene.queue_free()
		tree.current_scene = null
	await tree.process_frame


## The guest's side: own fighter on the right, normal controls, leaving, and being left.
func test_guest_by_code_until_the_friend_leaves() -> void:
	var screen: FriendScreen = await _open()
	equal(_friend.host_fight("Anna", PORT, PORT + 1), OK, "friend hosts")
	screen.show_page(&"scan")
	check(not (screen.page as FriendScan).use_code("https://example.com"), "other codes are refused")
	check(not (screen.page as FriendScan).use_code("wifighter://join/99/24670/10.0.0.1"), "other versions too")
	screen.show_page(&"find")
	var find: FriendFind = screen.page
	find._address.text = "nonsense"
	find._join_typed()
	check(screen._message.visible, "bad address is explained")
	find._address.text = "127,0,0,1" # Some phone keyboards have no point.
	find._join_typed()
	await until(func() -> bool: return screen.page_name == &"lobby", "lobby")
	(screen.page as FriendLobby)._toggle_ready()
	_friend.set_ready(true)
	await until(func() -> bool: return tree.current_scene is Fight and tree.current_scene.is_node_ready(), "fight opens")
	_friend.begin_playing()
	var fight: Fight = tree.current_scene
	equal(fight.own, 1, "guest has the second fighter")
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_A
	key.pressed = true
	Input.parse_input_event(key)
	var start: int = fight.sim.fighters[1].x
	for i: int in 118: # Until shortly before they touch
		_friend.play(0)
		await tree.physics_frame
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	check(fight.sim.fighters[1].x < start - 150, "player 1 keys move the own fighter: %d to %d" % [start, fight.sim.fighters[1].x])
	equal(fight.sim.fighters[0].x, -FightSim.START_APART / 2, "the friend's stands still")
	fight.sim.fighters[1].power = FightSim.POWER_MAX
	await tree.process_frame
	await tree.process_frame
	check(fight.pad.super_ready, "Super button follows the own fighter")
	fight._go_back()
	check(fight._result != null, "asks before leaving")
	fight._go_back()
	check(fight._result == null, "back again")
	_friend.leave()
	await until(func() -> bool: return fight._result != null, "hears that the friend left")
	fight._leave_friend()
	await until(func() -> bool: return tree.current_scene is FriendScreen, "back at the search")


func test_both_press_host() -> void:
	var screen: FriendScreen = await _open()
	equal(_friend.host_fight("Anna", PORT + 2, PORT + 3), OK, "friend hosts")
	(screen.page as FriendFind)._host()
	equal(screen.page_name, &"host", "waits")
	var page: FriendHost = screen.page
	var row: Dictionary = {host = "Anna", address = "127.0.0.1", port = PORT + 2, open = true, fits = true, seen = Time.get_ticks_msec()}
	var mine: int = screen.link.token
	page.scanner.hosts = {mine + 1: row}
	page.refresh()
	equal(page._others.find_children("*", "Button", true, false).size(), 0, "one of the two only waits")
	page.scanner.hosts = {mine - 1: row}
	page.refresh()
	var buttons: Array[Node] = page._others.find_children("*", "Button", true, false)
	equal(buttons.size(), 1, "the other may join")
	(buttons[0] as Button).pressed.emit()
	await until(func() -> bool: return screen.page_name == &"lobby", "both are together")
	equal(screen.link.me, 1, "as the guest")
	screen.page.back()
	equal(screen.page_name, &"find", "back leaves the lobby")
	await until(func() -> bool: return _friend.state == FriendLink.State.OFF, "the friend hears it")


func test_friend_leaves_while_loading() -> void:
	var screen: FriendScreen = await _open()
	(screen.page as FriendFind)._host()
	_friend.join(["127.0.0.1"], "Anna", PORT)
	await until(func() -> bool: return screen.page_name == &"lobby", "lobby")
	_friend.set_ready(true)
	var link: FriendLink = screen.link
	await until(func() -> bool: return link.ready_marks[1], "friend is ready")
	link.set_ready(true)
	equal(link.state, FriendLink.State.FIGHT, "starts at once")
	link._finish("Anna has left.")
	await until(func() -> bool: return tree.current_scene is Fight and (tree.current_scene as Fight)._result != null, "the fight explains it")


func test_pages_fit_small_screens() -> void:
	var screen: FriendScreen = await _open()
	for page: StringName in [&"find", &"host", &"scan"]:
		if page == &"host":
			(screen.page as FriendFind)._host()
		else:
			screen.show_page(page)
		screen.say(FriendLink.REASONS["differs"])
		await tree.process_frame
		await tree.process_frame
		var need: Vector2 = screen._column.get_combined_minimum_size()
		check(need.x <= 1280 - 128 and need.y <= 720 - 70, "%s needs %s" % [page, need])
