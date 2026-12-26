extends SceneTree
## Pictures of every screen.
## godot --path . --script tools/screen_pictures.gd -- <folder> [menu|fight|friend]

var _folder: String


func _initialize() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	PlaySettings.remember = false
	FriendSettings.remember = false
	if OS.get_cmdline_user_args().size() > 2: # As on a phone with a camera hole on the left; add --resolution 1600x720 before --script.
		SafeFrame.pretend = Vector4(70, 0, 0, 0)
	await process_frame
	match OS.get_cmdline_user_args()[1]:
		"menu":
			await _menu()
		"fight":
			await _fights()
		"friend":
			await _friends()
	quit()


func _menu() -> void:
	change_scene_to_file(Menu.SCENE)
	await _wait(1.6)
	await _save("1_title")
	var menu: Menu = current_scene as Menu
	menu.show_home()
	await _wait(1.2)
	await _save("2_home")
	menu.open_dialog(SettingsPanel.new())
	await _wait(0.5)
	await _save("3_settings")
	menu.dialog.close()
	menu.open_dialog(MovesPanel.new())
	await _wait(0.5)
	await _save("4_moves")
	menu.dialog.close()
	menu.choose_fighters(MatchSetup.Mode.COMPUTER)
	await _wait(1.2)
	await _save("5_select")
	(menu.page as MenuSelect)._pick(Fighters.GANDHI, 0)
	await _wait(1.0)
	await _save("6_select_same")
	(menu.page as MenuSelect)._pick(Fighters.MODI, 0)
	menu.fight()
	await _wait(1.3)
	await _save("7_versus")
	await _wait(1.6)
	await _save("8_round")


func _fights() -> void:
	MatchSetup.mode = MatchSetup.Mode.COMPUTER
	change_scene_to_file(Menu.FIGHT)
	await _wait(0.8)
	var fight: Fight = current_scene as Fight
	fight.pad.visible = true
	fight.script_input = [0, 0]
	await _save("1_banner")
	await _wait(2.6)
	fight.sim.fighters[0].x = -400
	fight.sim.fighters[1].x = 400
	fight.sim.fill_bars(0)
	fight.sim.fighters[1].bar_0 = 80
	fight.sim.fighters[1].bar_1 = 45
	fight.sim.fighters[1].used_1 = 1
	fight.sim.fighters[1].health = 240
	fight.sim.fighters[0].wins = 1
	for button: int in [FightInput.PUNCH, FightInput.PUNCH, FightInput.KICK]:
		fight.script_input = [button, 0]
		await _wait(0.04)
		fight.script_input = [0, 0]
		await _wait(0.15)
	fight.hud.show_line("Sab changa si!", 0, 2.0)
	await _save("2_combo")
	await _wait(0.3)
	fight.hud.show_line("Wah Modi Ji, wah!", 2, 2.0)
	await _wait(0.2)
	fight._toggle_pause()
	await _wait(0.5)
	await _save("3_pause")
	fight._toggle_pause()
	fight._show_own_result(0)
	await _wait(0.7)
	await _save("4_result")
	MatchSetup.mode = MatchSetup.Mode.PRACTICE
	change_scene_to_file(Menu.FIGHT)
	await _wait(1.0)
	fight = current_scene as Fight
	fight._toggle_tools()
	await _wait(0.4)
	await _save("5_practice")


func _friends() -> void:
	change_scene_to_file(FriendScreen.SCENE)
	await _wait(1.0)
	FriendSettings.game_port = 52110
	FriendSettings.discovery_port = 52111
	FriendSettings.player_name = "Ben"
	await _save("1_find")
	var screen: FriendScreen = current_scene as FriendScreen
	(screen.page as FriendFind)._host()
	await _wait(0.8)
	await _save("2_host")
	var friend: FriendLink = FriendLink.new()
	root.add_child(friend)
	friend.join(["127.0.0.1"], "Anna", 52110)
	await _wait(1.5)
	friend.choose(Fighters.GANDHI)
	friend.set_ready(true)
	await _wait(0.8)
	await _save("3_lobby")
	screen.link.leave()
	friend.leave()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _save(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_folder.path_join("%s_%s.jpg" % [OS.get_cmdline_user_args()[1], title]), 0.9)
