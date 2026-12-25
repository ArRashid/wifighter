class_name MenuTitle
extends MenuPage
## Logo and "tap to start".

var _logo: Logo = Logo.new()
var _call: Label


func _init() -> void:
	super()
	aside = 0.0
	low = -0.45


func _ready() -> void:
	_logo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_logo.anchor_bottom = 0.44
	_logo.wide = 760.0
	add_child(_logo)
	UiTheme.slam(_logo, 0.25, 2.6)
	get_tree().create_timer(0.35).timeout.connect(func() -> void: UiSound.play(&"slam"))
	_call = UiTheme.label("TAP TO START" if DisplayServer.is_touchscreen_available() else "PRESS ANY KEY", 46)
	_call.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_call.offset_top = -120
	_call.offset_bottom = -50
	_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_call)
	_call.modulate.a = 0.0
	var blink: Tween = _call.create_tween().set_loops()
	blink.tween_property(_call, "modulate:a", 1.0, 0.5).set_delay(0.3)
	blink.tween_property(_call, "modulate:a", 0.25, 0.6)


func shade() -> Texture2D:
	return fade(Vector2(0, 0), Vector2(0, 1), [Color(UiTheme.NIGHT, 0.75), Color(UiTheme.NIGHT, 0.35), Color(UiTheme.NIGHT, 0.92)])


func _input(event: InputEvent) -> void:
	var tapped: bool = (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey \
			or event is InputEventJoypadButton) and event.is_pressed()
	if not tapped or event.is_action(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	set_process_input(false)
	UiSound.play(&"confirm")
	menu.show_home.call_deferred()


func back() -> void:
	get_tree().quit()
