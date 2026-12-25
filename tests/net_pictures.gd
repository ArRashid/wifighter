extends SceneTree
## Saves pictures of the friend battle screens in two phone sizes, without a second device.
## godot --path . --script tests/net_pictures.gd -- <folder>

## Width and height, and what the camera hole and round corners take away (left, top, right, bottom).
const PHONES: Dictionary[String, Array] = {
	"16x9": [Vector2i(1280, 720), Vector4(0, 0, 0, 0)],
	"20x9": [Vector2i(1600, 720), Vector4(70, 0, 30, 14)],
}

var _folder: String
var _phone: String
var _guest: FriendLink = FriendLink.new()


func _initialize() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	await process_frame
	FriendSettings.remember = false
	FriendSettings.load_once()
	FriendSettings.player_name = "Anna"
	FriendSettings.game_port = 24740
	FriendSettings.discovery_port = 24741
	root.add_child(_guest)
	for phone: String in PHONES:
		_phone = phone
		SafeFrame.pretend = PHONES[phone][1]
		DisplayServer.window_set_size(PHONES[phone][0])
		await _take_all()
	quit()


func _take_all() -> void:
	change_scene_to_file("res://ui/menu.tscn")
	await _frames(8)
	await _save("menu")
	change_scene_to_file(FriendScreen.SCENE)
	await _frames(8)
	var screen: FriendScreen = current_scene
	await _save("find_empty")
	var find: FriendFind = screen.page
	var row: Dictionary = {host = "Rahul", address = "192.168.1.7", port = 24670, open = true, fits = true, seen = Time.get_ticks_msec()}
	find.scanner.hosts[1] = row
	find.scanner.hosts[2] = row.merged({host = "WWWWWWWWWWWWWW", fits = false}, true)
	find.scanner.hosts[3] = row.merged({host = "Priya", open = false}, true)
	find.refresh()
	screen.say(FriendLink.REASONS["version"])
	await _save("find")
	screen._message.hide()
	find._host()
	await _frames(6)
	var host: FriendHost = screen.page
	host.scanner.hosts[1] = row
	host.refresh()
	await _save("host")
	screen.show_page(&"find")
	screen.show_page(&"scan")
	await _frames(6)
	await _save("scan")
	_guest.join(["127.0.0.1"], "WWWWWWWWWWWWWW", 24740)
	while screen.page_name != &"lobby" or _guest.state != FriendLink.State.LOBBY:
		await process_frame
	await _frames(30)
	_guest.set_ready(true)
	await _frames(30)
	await _save("lobby")
	screen.link.set_ready(true)
	while current_scene is not Fight or _guest.state != FriendLink.State.FIGHT:
		await process_frame
	_guest.begin_playing()
	var fight: Fight = current_scene
	fight.pad.visible = true
	fight.script_input = [0, 0]
	await _play(60)
	await _save("fight_intro")
	await _play(170)
	await _save("fight")
	fight._ask_to_leave()
	await _play(5)
	await _save("fight_leave")
	fight._close_result()
	await _frames(70)
	await _save("fight_waiting")
	fight._close_result()
	fight._again_button = null
	fight._show_friend_result(0)
	await _frames(3)
	await _save("fight_result")
	_guest.leave()
	await _frames(20)
	await _save("fight_over")


func _play(count: int) -> void:
	for i: int in count:
		_guest.play(0)
		await physics_frame


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _save(title: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_folder.path_join("%s_%s.jpg" % [title, _phone]), 0.88)
