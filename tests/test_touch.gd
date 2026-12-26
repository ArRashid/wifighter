extends TestCase
## The touch controls: directions, buttons, sliding and lost fingers.

var pad: TouchPad


func _open() -> void:
	pad = TouchPad.new()
	tree.root.size = Vector2i(1280, 720)
	tree.root.add_child(pad)
	await tree.process_frame


func after_each() -> void:
	if pad != null:
		pad.queue_free()


func _touch(finger: int, at: Vector2, down: bool = true) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = down
	if down:
		pad._unhandled_input(event)
	else:
		pad._input(event)


func _drag(finger: int, at: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = finger
	event.position = at
	pad._input(event)


func test_fills_the_screen() -> void:
	await _open()
	check(pad.size.x >= 1200.0 and pad.size.y >= 700.0, "size %s" % pad.size)


func test_eight_directions() -> void:
	await _open()
	var home: Vector2 = pad._home()
	_touch(0, home)
	var wanted: Dictionary[Vector2, int] = {
		Vector2(1, 0): FightInput.RIGHT, Vector2(1, 1): FightInput.RIGHT | FightInput.DOWN,
		Vector2(0, 1): FightInput.DOWN, Vector2(-1, 1): FightInput.LEFT | FightInput.DOWN,
		Vector2(-1, 0): FightInput.LEFT, Vector2(-1, -1): FightInput.LEFT | FightInput.UP,
		Vector2(0, -1): FightInput.UP, Vector2(1, -1): FightInput.RIGHT | FightInput.UP,
	}
	for way: Vector2 in wanted:
		_drag(0, home + way.normalized() * 80.0)
		equal(pad.bits, wanted[way], "direction %s" % way)
	_touch(0, home, false)
	equal(pad.bits, 0, "let go")


func test_stick_and_slide_between_buttons() -> void:
	await _open()
	_touch(0, pad._home())
	_drag(0, pad._home() + Vector2(80, 0))
	_touch(1, pad.place_of(FightInput.PUNCH))
	equal(pad.bits, FightInput.RIGHT | FightInput.PUNCH, "two fingers")
	_drag(1, pad.place_of(FightInput.KICK))
	equal(pad.bits, FightInput.RIGHT | FightInput.KICK, "slid to kick")
	_touch(1, pad.place_of(FightInput.KICK), false)
	equal(pad.bits, FightInput.RIGHT, "stick stays")
	pad.release_all()
	equal(pad.bits, 0, "all released")


func test_two_flicks_are_a_dash() -> void:
	await _open()
	var sim: FightSim = FightSim.new(Fighters.MODI, Fighters.GANDHI, true)
	var home: Vector2 = pad._home()
	_touch(0, home)
	for out: bool in [true, false, true]:
		_drag(0, home + Vector2(90 if out else 0, 0))
		for i: int in 4:
			sim.step(pad.bits, 0)
	equal(sim.fighters[0].act, FighterState.Act.DASH, "act")


func test_super_only_when_ready() -> void:
	await _open()
	_touch(1, pad.place_of(FightInput.SUPER))
	check(pad.bits & FightInput.SUPER == 0, "hidden button does nothing")
	pad.super_ready = true
	_touch(2, pad.place_of(FightInput.SUPER))
	check(pad.bits & FightInput.SUPER != 0, "works when ready")


func test_buttons_do_not_overlap() -> void:
	await _open()
	var ids: Array = TouchPad.BUTTONS.keys()
	for a: int in ids.size():
		for b: int in range(a + 1, ids.size()):
			var room: float = pad.place_of(ids[a]).distance_to(pad.place_of(ids[b]))
			check(room > TouchPad.BUTTONS[ids[a]][1] + TouchPad.BUTTONS[ids[b]][1] + 4.0, "%d and %d" % [ids[a], ids[b]])


func test_tap_shorter_than_a_tick() -> void:
	await _open()
	_touch(1, pad.place_of(FightInput.PUNCH))
	_touch(1, pad.place_of(FightInput.PUNCH), false)
	equal(pad.bits, 0, "over")
	equal(pad.take(), FightInput.PUNCH, "still counts")
	equal(pad.take(), 0, "once")


func test_base_follows_a_long_push() -> void:
	await _open()
	var home: Vector2 = pad._home()
	_touch(0, home)
	_drag(0, home + Vector2(200, 0))
	_drag(0, home + Vector2(20, 0))
	equal(pad.bits, FightInput.LEFT, "turns back without crossing the old middle")


func test_buttons_can_be_moved() -> void:
	await _open()
	pad.editing = true
	var from: Vector2 = pad.place_of(FightInput.GRAB)
	for target: Vector2 in [from + Vector2(-10, -40), pad.place_of(FightInput.PUNCH)]:
		var touch: InputEventScreenTouch = InputEventScreenTouch.new()
		touch.position = pad.place_of(FightInput.GRAB)
		touch.pressed = true
		pad._input(touch)
		_drag(0, target)
		_touch(0, target, false)
	check(pad.place_of(FightInput.GRAB).distance_to(from + Vector2(-10, -40)) < 2.0, "moved, but not onto another button")
	PlaySettings.places.clear()
	check(pad.place_of(FightInput.GRAB).distance_to(from) < 1.0, "usual place")
