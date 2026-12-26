class_name GameButton
extends Button
## The slanted button of all screens. Works with touch, mouse, keys and gamepad.

## Red: the one thing most people want on this screen.
var main: bool = false
## Stays yellow while it is the chosen one of a group.
var chosen: bool = false: set = _set_chosen
## A small second line that explains the button.
var note: String = ""
## Picture on the left, one of Sign.
var sign_kind: int = Sign.NONE
## A small yellow mark on the right, like "COMING SOON".
var badge: String = ""
var font_size: int = 34: set = _set_font_size

var _shine: float = -1.0
var _lift: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(0, UiTheme.TOUCH_HEIGHT)
	offset_transform_enabled = true
	offset_transform_visual_only = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	add_theme_font_override("font", UiTheme.heading())
	font_size = font_size
	button_down.connect(func() -> void: _scale_to(0.95, 0.05))
	button_up.connect(func() -> void: _scale_to(1.0, 0.2))
	mouse_entered.connect(_wake)
	focus_entered.connect(_wake)
	pressed.connect(func() -> void: UiSound.play(&"confirm" if main else &"tap"))


func _ready() -> void:
	_dress()


func _set_chosen(value: bool) -> void:
	chosen = value
	_dress()


func _set_font_size(value: int) -> void:
	font_size = value
	add_theme_font_size_override("font_size", value)


func _dress() -> void:
	var base: Color = UiTheme.RED if main else Color("222c5a")
	var edge: Color = UiTheme.RED.lightened(0.25) if main else UiTheme.LINE
	var ink: Color = Color.WHITE
	if chosen:
		base = UiTheme.YELLOW
		edge = Color.WHITE
		ink = UiTheme.NIGHT
	for style: Array in [["normal", base, edge], ["hover", base.lightened(0.1), UiTheme.YELLOW],
			["pressed", base.darkened(0.2), UiTheme.YELLOW], ["disabled", Color("171c33"), Color("232a4a")]]:
		var box: StyleBoxFlat = UiTheme.box(style[1], UiTheme.SLANT, style[2])
		box.shadow_color = Color(0, 0, 0, 0.35)
		box.shadow_size = 5
		box.shadow_offset = Vector2(0, 4)
		if note != "":
			box.content_margin_bottom = 32
		if sign_kind != Sign.NONE:
			box.content_margin_left = _words_from()
		add_theme_stylebox_override(style[0], box)
	add_theme_stylebox_override("hover_pressed", get_theme_stylebox("pressed"))
	var ring: StyleBoxFlat = UiTheme.box(Color.TRANSPARENT, UiTheme.SLANT, UiTheme.YELLOW)
	ring.set_border_width_all(3)
	ring.set_expand_margin_all(3)
	add_theme_stylebox_override("focus", ring)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(state, ink)
	add_theme_color_override("font_disabled_color", Color("5b658f"))
	queue_redraw()


func _wake() -> void:
	if disabled:
		return
	_shine = 0.0
	if not DisplayServer.is_touchscreen_available():
		UiSound.play(&"move")


func _scale_to(size_: float, seconds: float) -> void:
	create_tween().tween_property(self, "offset_transform_scale", Vector2.ONE * size_, seconds) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if main and _shine < 0.0 and not disabled:
		# The main button blinks by itself now and then.
		_lift += delta
		if _lift > 3.2:
			_lift = 0.0
			_shine = 0.0
	if _shine >= 0.0:
		_shine += delta * 2.6
		if _shine > 1.0:
			_shine = -1.0
		queue_redraw()


func _words_from() -> float:
	return 92.0 if sign_kind != Sign.NONE else 26.0


## A streak of light runs over the button once.
func _draw() -> void:
	if note != "":
		draw_string(UiTheme.TEXT, Vector2(_words_from(), size.y - 13), note, HORIZONTAL_ALIGNMENT_LEFT, size.x - _words_from() - 14, 19, Color(1, 1, 1, 0.78))
	if sign_kind != Sign.NONE:
		Sign.draw(self, sign_kind, Vector2(52, size.y / 2.0), 23.0, Color.WHITE if main else UiTheme.YELLOW)
	if badge != "":
		var wide: float = UiTheme.heading().get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 24.0
		UiTheme.slab(self, Rect2(size.x - wide - 12.0, 10, wide, 26), UiTheme.YELLOW)
		draw_string(UiTheme.heading(), Vector2(size.x - wide, 30), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UiTheme.NIGHT)
	if _shine < 0.0:
		return
	var streak: float = minf(60.0, size.x * 0.25)
	var x: float = lerpf(0.0, size.x - streak, _shine)
	UiTheme.slab(self, Rect2(x - size.y * UiTheme.SLANT * 0.5, 2, streak, size.y - 4), Color(1, 1, 1, 0.22 * sin(_shine * PI)))
