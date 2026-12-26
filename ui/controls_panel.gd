class_name ControlsPanel
extends Dialog
## Touch buttons, vibration, and which button of a gamepad does what.

const ACTIONS: Array[Array] = [[FightInput.BLOCK, "Block"], [FightInput.PUNCH, "Punch"], [FightInput.KICK, "Kick"], [FightInput.SPECIAL, "Special"],
	[FightInput.GRAB, "Grab"], [FightInput.SUPER, "Super"], [FightInput.DASH, "Dash"]]

var _keys: Dictionary[int, GameButton] = {}
var _hint: Label
## The action that waits for a button of the gamepad, or 0.
var _asking: int = 0


func _init() -> void:
	super("Controls", 1080.0, UiTheme.BLUE)
	var first: HBoxContainer = UiTheme.row(26)
	content.add_child(first)
	_add_choice(first, "Touch size", PlaySettings.SIZE_NAMES, PlaySettings.button_size,
			func(at: int) -> void: PlaySettings.button_size = at)
	_add_choice(first, "Look", PlaySettings.SEE_NAMES, PlaySettings.see_through,
			func(at: int) -> void: PlaySettings.see_through = at)
	var second: HBoxContainer = UiTheme.row(26)
	content.add_child(second)
	_add_choice(second, "Touch stick", ["Fixed", "Follows thumb"], int(PlaySettings.stick_follows),
			func(at: int) -> void: PlaySettings.stick_follows = at == 1)
	_add_choice(second, "Warnings", ["Off", "On"], int(PlaySettings.warnings),
			func(at: int) -> void: PlaySettings.warnings = at == 1)
	_add_choice(second, "Vibration", ["Off", "On"], int(PlaySettings.vibration), _set_vibration)
	content.add_child(UiTheme.button("Move the touch buttons", func() -> void: open_above(PadEditor.new())))
	_hint = UiTheme.text("", 24)
	content.add_child(_hint)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	content.add_child(grid)
	for action: Array in ACTIONS:
		var button: GameButton = UiTheme.button("", _ask.bind(action[0]))
		button.custom_minimum_size.y = 52
		button.font_size = 25
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(button)
		_keys[action[0]] = button
	var last: HBoxContainer = UiTheme.row()
	content.add_child(last)
	for entry: Array in [["Usual gamepad buttons", _reset, false], ["Done", close, true]]:
		var button: GameButton = UiTheme.button(entry[0], entry[1], entry[2])
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		last.add_child(button)
	_show_keys()


func _add_choice(to: Container, words: String, names: Array, now: int, action: Callable) -> void:
	var row: HBoxContainer = UiTheme.row(10)
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(UiTheme.label(words, 28))
	to.add_child(row)
	SettingsPanel.add_group(row, names, now, action, 25)


func _set_vibration(at: int) -> void:
	PlaySettings.vibration = at == 1
	Haptics.feel(0, 0.7, 0.15)


func _show_keys() -> void:
	var pads: Array[int] = Input.get_connected_joypads()
	_hint.text = "Gamepad: choose an action, then press its new button." if not pads.is_empty() \
			else "Gamepad: connect one by Bluetooth or cable. Start is the pause."
	for action: Array in ACTIONS:
		var names: PackedStringArray = []
		for button: int in PlaySettings.pad:
			if PlaySettings.pad[button] == action[0]:
				names.append(PlayerKeys.pad_name(button, pads[0] if not pads.is_empty() else 0))
		_keys[action[0]].text = "%s:  %s" % [action[1], " / ".join(names) if not names.is_empty() else "none"]
		_keys[action[0]].chosen = _asking == action[0]


func _ask(action: int) -> void:
	_asking = 0 if _asking == action or Input.get_connected_joypads().is_empty() else action
	_show_keys()
	if _asking != 0:
		_keys[action].text = "Press a button..."


func _input(event: InputEvent) -> void:
	if _asking == 0 or above != null:
		super(event)
		return
	var button: int = -1
	if event is InputEventJoypadButton and event.is_pressed():
		button = (event as InputEventJoypadButton).button_index
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and event.axis_value > 0.6:
		button = PlayerKeys.TRIGGER + event.axis
	if button < 0:
		return
	get_viewport().set_input_as_handled()
	# Start stays the pause and the cross stays the direction.
	if button not in PlayerKeys.PAD_WAYS and button not in [JOY_BUTTON_START, JOY_BUTTON_BACK, JOY_BUTTON_GUIDE]:
		assign(_asking, button)
	_asking = 0
	_show_keys()


## The action gets only this button. One that loses its last button gets the old one instead.
static func assign(action: int, button: int) -> void:
	var before: Array = PlaySettings.pad.keys().filter(func(each: int) -> bool: return PlaySettings.pad[each] == action)
	var loser: int = PlaySettings.pad.get(button, 0)
	for each: int in before:
		PlaySettings.pad.erase(each)
	PlaySettings.pad[button] = action
	if loser != 0 and loser != action and not PlaySettings.pad.values().has(loser) and not before.is_empty():
		PlaySettings.pad[before[0]] = loser


func _reset() -> void:
	_asking = 0
	PlaySettings.pad.assign(PlayerKeys.PAD)
	_show_keys()


func close() -> void:
	PlaySettings.save()
	super.close()
