extends TestCase
## From the menu into a fight with real key events, as a player does it.


func after_each() -> void:
	if tree.current_scene != null:
		tree.current_scene.queue_free()
		tree.current_scene = null
	await tree.process_frame


func _key(code: Key, down: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _press(text: String) -> void:
	for button: Node in tree.current_scene.find_children("*", "Button", true, false):
		if (button as Button).text == text and not button.is_queued_for_deletion():
			(button as Button).pressed.emit()
			return
	check(false, "button '%s'" % text)


## Presses one button after the other, from the menu to the fight.
func _open(buttons: Array[String]) -> Fight:
	tree.change_scene_to_file(Menu.SCENE)
	await until(func() -> bool: return tree.current_scene is Menu and tree.current_scene.is_node_ready(), "menu")
	for text: String in buttons:
		_press(text)
	await until(func() -> bool: return tree.current_scene is Fight, "fight opens")
	return tree.current_scene as Fight


func test_practice_with_keys() -> void:
	var fight: Fight = await _open(["Practice", "Start practice"])
	var start: int = fight.sim.fighters[0].x
	_key(KEY_D, true)
	await until(func() -> bool: return fight.sim.fighters[0].x > start + 500, "walks")
	await until(func() -> bool: return fight.sim.fighters[1].x - fight.sim.fighters[0].x < 700, "arrives")
	_key(KEY_D, false)
	_key(KEY_J, true)
	await until(func() -> bool: return fight.sim.fighters[1].combo == 1, "punch hits")
	_key(KEY_J, false)
	fight.practice.toggle()
	for button: Node in fight.practice.find_children("*", "Button", true, false):
		(button as Button).pressed.emit()
	check(fight.sim.endless_power, "tools work")


func test_pause_stops_the_fight() -> void:
	var fight: Fight = await _open(["Two players", "Fight!"])
	fight._toggle_pause()
	var tick: int = fight.sim.tick
	for i: int in 10:
		await tree.physics_frame
	equal(fight.sim.tick, tick, "paused")
	fight._toggle_pause()
	await until(func() -> bool: return fight.sim.tick > tick, "goes on")


func test_computer_fights_by_itself() -> void:
	var fight: Fight = await _open(["Fight the computer", "Hard", "Fight!"])
	equal(MatchSetup.level, Computer.Level.HARD, "level")
	check(fight.computer != null, "has a computer")
	Engine.time_scale = 4.0
	await until(func() -> bool: return fight.sim.fighters[0].health < 1000, "it attacks", 20.0)
	Engine.time_scale = 1.0


func test_choice_of_fighters_reaches_the_fight() -> void:
	var before: Array[StringName] = MatchSetup.fighters.duplicate()
	tree.change_scene_to_file(Menu.SCENE)
	await until(func() -> bool: return tree.current_scene is Menu and tree.current_scene.is_node_ready(), "menu")
	var menu: Menu = tree.current_scene
	_press("Two players")
	var select: MenuSelect = menu.page as MenuSelect
	select._pick(Fighters.GANDHI, 0)
	check(menu._voice.playing, "he greets")
	select._pick(Fighters.MODI, 1)
	_press("Fight!")
	await until(func() -> bool: return tree.current_scene is Fight, "fight opens")
	var fight: Fight = tree.current_scene
	equal([fight.sim.defs[0].id, fight.sim.defs[1].id], [Fighters.GANDHI, Fighters.MODI], "fighters")
	fight._choose_again()
	await until(func() -> bool: return tree.current_scene is Menu and tree.current_scene.is_node_ready(), "menu again")
	check((tree.current_scene as Menu).page is MenuSelect, "back at the choice")
	(tree.current_scene as Menu)._go_back()
	check((tree.current_scene as Menu).page is MenuHome, "back at home")
	MatchSetup.fighters = before


func test_settings_from_the_pause() -> void:
	var before: float = SoundSettings.volume(SoundSettings.VOICE)
	PlaySettings.remember = false
	var fight: Fight = await _open(["Two players", "Fight!"])
	fight._toggle_pause()
	fight._show_settings()
	var panel: SettingsPanel = fight._screen.get_child(-1) as SettingsPanel
	check(panel != null and not fight._result.visible, "settings cover the pause")
	(panel.find_child("Voice", true, false) as HSlider).value = 35
	equal(roundi(SoundSettings.volume(SoundSettings.VOICE) * 100.0), 35, "voice volume")
	panel.close()
	check(fight._result.visible, "the pause is back")
	SoundSettings.set_volume(SoundSettings.VOICE, before)


func test_result_shows_the_match() -> void:
	var fight: Fight = await _open(["Two players", "Fight!"])
	fight._react([FightSim.Event.MATCH_WON, 0])
	check(fight._result == null, "the winner is seen first")
	await until(func() -> bool: return fight._result is ResultCard, "result")
	equal((fight._result as ResultCard).buttons.size(), 3, "ways to go on")


func test_dialogs_fit_the_screen() -> void:
	PlaySettings.remember = false
	tree.root.size = Vector2i(1280, 720)
	for dialog: Dialog in [SettingsPanel.new(), MovesPanel.new()] as Array[Dialog]:
		tree.root.add_child(dialog)
		await tree.process_frame
		await tree.process_frame
		var need: Vector2 = dialog.plate.get_combined_minimum_size()
		check(need.x <= 1280 - 60 and need.y <= 720 - 56, "%s needs %s" % [dialog.get_script().get_global_name(), need])
		dialog.free()
