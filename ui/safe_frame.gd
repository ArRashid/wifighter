class_name SafeFrame
extends MarginContainer
## Fills the screen but keeps its content away from camera holes, round corners and,
## while typing, the on-screen keyboard.

const EDGE: float = 28.0

## Pictures and tests pretend a phone here: left, top, right, bottom in screen units.
static var pretend: Vector4 = Vector4.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_fit)
	_fit()


func _process(_delta: float) -> void:
	if OS.has_feature("mobile"):
		_make_room_for_keyboard()


func _fit() -> void:
	var cut: Vector4 = pretend
	if OS.has_feature("mobile"):
		var window: Vector2 = Vector2(DisplayServer.window_get_size())
		var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var unit: float = get_viewport_rect().size.x / maxf(1.0, window.x)
		cut = Vector4(safe.position.x, safe.position.y, window.x - safe.end.x, window.y - safe.end.y) * unit
	for side: Array in [["left", cut.x], ["top", cut.y], ["right", cut.z], ["bottom", cut.w]]:
		add_theme_constant_override("margin_" + side[0], int(maxf(EDGE, side[1] + 8.0)))


func _make_room_for_keyboard() -> void:
	var shift: float = 0.0
	var field: LineEdit = get_viewport().gui_get_focus_owner() as LineEdit
	if field != null:
		var unit: float = get_viewport_rect().size.y / maxf(1.0, DisplayServer.window_get_size().y)
		var free: float = get_viewport_rect().size.y - DisplayServer.virtual_keyboard_get_height() * unit
		shift = maxf(0.0, field.global_position.y - position.y + field.size.y + 12.0 - free)
	position.y = -shift
