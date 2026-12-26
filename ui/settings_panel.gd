class_name SettingsPanel
extends Dialog
## Sound, controls, camera. The same in the menu and during a pause.

const SOUNDS: Array[Array] = [
	[SoundSettings.VOICE, "Voices"], [SoundSettings.FIGHT, "Effects"], [SoundSettings.MUSIC, "Music"]]


## `check_updates` opens the update panel; without it, as in a fight, the row has no such button.
func _init(check_updates: Callable = Callable()) -> void:
	super("Settings", 680.0, UiTheme.BLUE)
	PlaySettings.load_once()
	for entry: Array in SOUNDS:
		_add_volume(entry[0], entry[1])
	_line("Controls").add_child(_wide_button("Touch buttons and gamepad", func() -> void: open_above(ControlsPanel.new())))
	_add_choice("Camera shake", ["Off", "On"], int(PlaySettings.shaking),
			func(at: int) -> void: PlaySettings.shaking = at == 1)
	if Updater.is_offered():
		var row: HBoxContainer = _add_choice("Look for updates", ["Off", "On"], int(PlaySettings.look_for_updates),
				func(at: int) -> void: PlaySettings.look_for_updates = at == 1)
		if check_updates.is_valid():
			var now: GameButton = UiTheme.button("Check now", check_updates)
			now.custom_minimum_size.y = 52
			now.font_size = 28
			row.add_child(now)
	_line("About").add_child(_wide_button("Disclaimer", func() -> void: open_above(DisclaimerPanel.new())))
	content.add_child(UiTheme.button("Done", close, true))


func close() -> void:
	PlaySettings.save()
	super.close()


func _wide_button(words: String, action: Callable) -> GameButton:
	var button: GameButton = UiTheme.button(words, action)
	button.custom_minimum_size.y = 52
	button.font_size = 28
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	return button


func _line(words: String) -> HBoxContainer:
	var row: HBoxContainer = UiTheme.row(16)
	var name_label: Label = UiTheme.label(words, 30)
	name_label.custom_minimum_size.x = 190
	row.add_child(name_label)
	content.add_child(row)
	return row


func _add_volume(kind: StringName, words: String) -> void:
	var row: HBoxContainer = _line(words)
	var slider: HSlider = HSlider.new()
	slider.name = String(kind)
	slider.max_value = 100
	slider.step = 5
	slider.value = SoundSettings.volume(kind) * 100.0
	slider.custom_minimum_size.y = 48
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	var track: StyleBoxFlat = UiTheme.box(Color("0b0f22"), 0.0, UiTheme.LINE)
	track.content_margin_top = 8
	track.content_margin_bottom = 8
	var filled: StyleBoxFlat = UiTheme.box(UiTheme.BLUE, 0.0)
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	for icon: String in ["grabber", "grabber_highlight"]:
		slider.add_theme_icon_override(icon, _knob())
	row.add_child(slider)
	var number: Label = UiTheme.label("", 30, UiTheme.YELLOW)
	number.custom_minimum_size.x = 64
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	var show_number: Callable = func(value: float) -> void: number.text = "%d" % value if value > 0.0 else "Off"
	show_number.call(slider.value)
	slider.value_changed.connect(func(value: float) -> void:
		SoundSettings.set_volume(kind, value / 100.0)
		show_number.call(value)
		UiSound.play(&"move"))


func _add_choice(words: String, names: Array, now: int, action: Callable) -> HBoxContainer:
	var row: HBoxContainer = _line(words)
	add_group(row, names, now, action)
	return row


## Buttons of which one is chosen.
static func add_group(row: Container, names: Array, now: int, action: Callable, size: int = 28) -> Array[GameButton]:
	var group: Array[GameButton] = []
	for k: int in names.size():
		var button: GameButton = UiTheme.button(names[k], Callable())
		button.custom_minimum_size.y = 52
		button.font_size = size
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.chosen = k == now
		button.pressed.connect(func() -> void:
			for other: GameButton in group:
				other.chosen = other == button
			action.call(k))
		group.append(button)
		row.add_child(button)
	return group


static func _knob() -> Texture2D:
	var ramp: GradientTexture2D = GradientTexture2D.new()
	ramp.width = 34
	ramp.height = 34
	ramp.fill = GradientTexture2D.FILL_RADIAL
	ramp.fill_from = Vector2(0.5, 0.5)
	ramp.fill_to = Vector2(1.0, 0.5)
	ramp.gradient = Gradient.new()
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.88, 0.96, 1.0])
	ramp.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0), Color(1, 1, 1, 0)])
	return ramp
