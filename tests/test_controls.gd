extends FightCase
## Quick taps, gamepads, and how forgiving the rules are to thumbs.

const L: int = FightInput.LEFT
const R: int = FightInput.RIGHT


func after_each() -> void:
	PlaySettings.places.clear()
	PlaySettings.pad.assign(PlayerKeys.PAD)
	PadFocus.by_pad = false


func test_quick_taps_are_never_lost() -> void:
	var latch: InputLatch = InputLatch.new()
	latch.press(FightInput.PUNCH)
	equal(latch.take(0), FightInput.PUNCH, "over before the tick")
	equal(latch.take(0), 0, "only once")
	latch.press(FightInput.PUNCH)
	equal(latch.take(FightInput.PUNCH), FightInput.PUNCH, "held")
	latch.press(FightInput.PUNCH) # Let go and pressed again between two ticks.
	equal(latch.take(FightInput.PUNCH), 0, "a gap")
	equal(latch.take(FightInput.PUNCH), FightInput.PUNCH, "then the second press")
	latch.mute()
	equal(latch.take(FightInput.PUNCH), 0, "held since the pause")
	equal(latch.take(0), 0, "let go")
	equal(latch.take(FightInput.PUNCH), FightInput.PUNCH, "counts again")


func test_stick_keeps_its_direction_at_the_edge() -> void:
	var stick: StickReader = StickReader.new()
	equal(stick.read(Vector2.RIGHT.rotated(deg_to_rad(-30))), R, "slightly up is still walking")
	equal(stick.read(Vector2.RIGHT.rotated(deg_to_rad(-36))), R, "no flicker into a jump")
	equal(stick.read(Vector2.RIGHT.rotated(deg_to_rad(-45))), R | FightInput.UP, "a real jump")
	equal(stick.read(Vector2.RIGHT.rotated(deg_to_rad(-30))), R | FightInput.UP, "no flicker back")
	equal(stick.read(Vector2(0.3, 0) * 0.5), 0, "middle")
	equal(stick.read(Vector2.LEFT.rotated(deg_to_rad(-30))), L | FightInput.DOWN, "low block is easy")


func test_dash_button() -> void:
	start()
	tap(FightInput.DASH)
	equal(count(FightSim.Event.DASH, 0), 1, "dashes")
	check(sim.fighters[0].vx > 0, "forward")
	start()
	tap(FightInput.DASH | L)
	check(sim.fighters[0].act == FighterState.Act.DASH and sim.fighters[0].vx < 0, "back with the stick")
	start()
	step(FightInput.DASH)
	step(0, 0, 3)
	tap(FightInput.PUNCH)
	step(0, 0, 3)
	equal(sim.fighters[0].move, Move.Id.DASH_PUNCH, "running punch")


func test_late_direction_still_counts() -> void:
	start()
	step(FightInput.SPECIAL)
	step(FightInput.SPECIAL)
	step(FightInput.SPECIAL | R)
	equal(sim.fighters[0].move, Move.Id.SPECIAL_FORWARD, "two ticks late")
	start()
	step(FightInput.SPECIAL, 0, 7)
	step(FightInput.SPECIAL | R)
	equal(sim.fighters[0].move, Move.Id.SPECIAL, "too late")


func test_direction_is_remembered_with_the_button() -> void:
	start(Fighters.MODI, Fighters.GANDHI, 600)
	step(FightInput.PUNCH)
	until_event(FightSim.Event.HIT)
	step(FightInput.SPECIAL | FightInput.DOWN)
	step(0, 0, FightSim.HIT_STOP + 2)
	equal(sim.fighters[0].move, Move.Id.SPECIAL_DOWN, "pressed while the hit froze everything")


func test_gamepad_buttons_can_be_changed() -> void:
	ControlsPanel.assign(FightInput.PUNCH, JOY_BUTTON_A)
	equal(PlaySettings.pad[JOY_BUTTON_A], FightInput.PUNCH, "new")
	equal(PlaySettings.pad[JOY_BUTTON_X], FightInput.KICK, "kick moves to the free button")
	for action: Array in ControlsPanel.ACTIONS:
		check(PlaySettings.pad.values().has(action[0]), "%s has a button" % action[1])


func test_settings_survive_a_damaged_file() -> void:
	equal(PlaySettings._whole("x", TYPE_INT, {1: 2}), {1: 2}, "no table")
	equal(PlaySettings._whole({"a": 1}, TYPE_INT, {1: 2}), {1: 2}, "wrong key")
	equal(PlaySettings._whole({3: 4}, TYPE_INT, {1: 2}), {3: 4}, "good")


func _button(button: JoyButton, down: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)


func test_gamepad_pauses_and_goes_on() -> void:
	MatchSetup.mode = MatchSetup.Mode.PRACTICE
	tree.change_scene_to_file(Menu.FIGHT)
	await until(func() -> bool: return tree.current_scene is Fight and tree.current_scene.is_node_ready(), "fight")
	var fight: Fight = tree.current_scene
	_button(JOY_BUTTON_START, true)
	_button(JOY_BUTTON_START, false)
	await until(func() -> bool: return fight._result != null, "Start opens the pause")
	await until(func() -> bool: return tree.root.gui_get_focus_owner() is GameButton, "a button is chosen")
	fight._show_settings()
	var settings: Dialog = fight._above
	settings.open_above(ControlsPanel.new())
	fight._go_back()
	check(fight._above == settings and settings.above == null, "back closes only the controls")
	fight._go_back()
	check(fight._above == null and fight._result != null, "then the settings")
	_button(JOY_BUTTON_B, true)
	_button(JOY_BUTTON_B, false)
	await until(func() -> bool: return fight._result == null, "B goes on")
	for i: int in 5:
		await tree.physics_frame
	check(fight.sim.fighters[0].act != FighterState.Act.MOVE, "and is no attack")
	tree.current_scene.queue_free()
	tree.current_scene = null
	await tree.process_frame
