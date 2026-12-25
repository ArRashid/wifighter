class_name TouchPad
extends Control
## Touch controls in the style of Shadow Fight: joystick on the left, see-through round
## buttons in an arc on the right. Each finger belongs to what it touched first, but may
## slide from one button to the next for fast combos.

const STICK_RADIUS: float = 92.0
const DEAD_ZONE: float = 0.32
const VIBRATION_MS: int = 14
## Button -> [distance from the bottom right corner, radius]
const BUTTONS: Dictionary[int, Array] = {
	FightInput.PUNCH: [Vector2(118, 214), 56.0],
	FightInput.KICK: [Vector2(214, 104), 56.0],
	FightInput.SPECIAL: [Vector2(258, 232), 52.0],
	FightInput.GRAB: [Vector2(150, 342), 46.0],
	FightInput.SUPER: [Vector2(300, 366), 54.0],
}
const STICK: int = -1
const ICONS: Dictionary[int, Texture2D] = {
	FightInput.PUNCH: preload("res://assets/ui/icon_punch.png"),
	FightInput.KICK: preload("res://assets/ui/icon_kick.png"),
	FightInput.SPECIAL: preload("res://assets/ui/icon_special.png"),
	FightInput.GRAB: preload("res://assets/ui/icon_grab.png"),
}
const COLORS: Dictionary[int, Color] = {
	FightInput.PUNCH: Color("ff5a4a"), FightInput.KICK: Color("ffb020"),
	FightInput.SPECIAL: Color("38bdf8"), FightInput.GRAB: Color("b07cff"), FightInput.SUPER: Color("ffd21f"),
}

## Bits of FightInput that are held now.
var bits: int = 0
var super_ready: bool = false

var _fingers: Dictionary[int, int] = {}
var _nub: Vector2 = Vector2.ZERO
var _base: Vector2 = Vector2.ZERO
var _clock: float = 0.0
## Keeps the buttons away from camera holes.
var _frame: SafeFrame = SafeFrame.new()
## How brightly each button still shines after a press.
var _glow: Dictionary[int, float] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	PlaySettings.load_once()
	add_child(_frame)
	visibility_changed.connect(release_all)
	resized.connect(release_all)
	release_all()


func _process(delta: float) -> void:
	_clock += delta
	for button: int in BUTTONS:
		_glow[button] = 1.0 if bits & button else maxf(0.0, _glow.get(button, 0.0) - delta * 5.0)
	queue_redraw()


func _notification(what: int) -> void:
	# Android may never report the release when a call or another app takes over.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		release_all()


func release_all() -> void:
	_fingers.clear()
	_base = _home()
	_nub = Vector2.ZERO
	bits = 0


func _home() -> Vector2:
	return Vector2(150.0 + _frame.get_theme_constant(&"margin_left"), size.y - 168)


func _zoom() -> float:
	return PlaySettings.SIZES[PlaySettings.button_size]


func place_of(button: int) -> Vector2:
	return size - (BUTTONS[button][0] as Vector2) * _zoom() - Vector2(_frame.get_theme_constant(&"margin_right") - SafeFrame.EDGE, 0)


# Moves and releases first, so a finger that slides over a menu still lets go.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenDrag and _fingers.has(event.index):
		_move_finger(event.index, event.position)
	elif event is InputEventScreenTouch and not event.pressed and _fingers.has(event.index):
		_lift(event.index)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event is not InputEventScreenTouch or not event.pressed:
		return
	var at: Vector2 = event.position
	if at.x < size.x * 0.45:
		if not _fingers.values().has(STICK):
			_fingers[event.index] = STICK
			# The stick comes to the thumb, unless the thumb already is on it.
			_base = _home() if at.distance_to(_home()) < STICK_RADIUS else at
			_move_finger(event.index, at)
		return
	_fingers[event.index] = 0
	_move_finger(event.index, at)


func _move_finger(finger: int, at: Vector2) -> void:
	if _fingers[finger] == STICK:
		_nub = (at - _base).limit_length(STICK_RADIUS)
	else:
		var button: int = _button_at(at)
		if button != 0 and button != _fingers[finger]:
			_fingers[finger] = button
			if PlaySettings.vibration:
				Input.vibrate_handheld(VIBRATION_MS)
	_collect()


func _lift(finger: int) -> void:
	if _fingers[finger] == STICK:
		_nub = Vector2.ZERO
		_base = _home()
	_fingers.erase(finger)
	_collect()


func _button_at(at: Vector2) -> int:
	var best: int = 0
	var nearest: float = 1.35
	for button: int in BUTTONS:
		if button == FightInput.SUPER and not super_ready:
			continue
		var distance: float = at.distance_to(place_of(button)) / ((BUTTONS[button][1] as float) * _zoom())
		if distance < nearest:
			nearest = distance
			best = button
	return best


func _collect() -> void:
	bits = 0
	for finger: int in _fingers:
		if _fingers[finger] > 0:
			bits |= _fingers[finger]
	var push: Vector2 = _nub / STICK_RADIUS
	if push.length() < DEAD_ZONE:
		return
	# Eight equal directions.
	var sector: int = posmod(roundi(push.angle() / (PI / 4.0)), 8)
	if sector in [7, 0, 1]:
		bits |= FightInput.RIGHT
	if sector in [1, 2, 3]:
		bits |= FightInput.DOWN
	if sector in [3, 4, 5]:
		bits |= FightInput.LEFT
	if sector in [5, 6, 7]:
		bits |= FightInput.UP


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	draw_circle(_base, STICK_RADIUS, Color(UiTheme.NIGHT, 0.42))
	draw_arc(_base, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0, true)
	for k: int in 4:
		var way: Vector2 = Vector2.RIGHT.rotated(k * PI / 2.0)
		var lit: bool = _nub.length() > STICK_RADIUS * DEAD_ZONE and _nub.normalized().dot(way) > 0.38
		var tip: Vector2 = _base + way * (STICK_RADIUS - 10.0)
		var side: Vector2 = way.orthogonal() * 11.0
		draw_colored_polygon([tip, tip - way * 14.0 + side, tip - way * 14.0 - side], UiTheme.YELLOW if lit else Color(1, 1, 1, 0.5))
	var knob: Vector2 = _base + _nub * 0.6
	draw_circle(knob, 40.0, Color(UiTheme.NIGHT, 0.6))
	draw_circle(knob, 36.0, Color(1, 1, 1, 0.82))
	draw_circle(knob, 27.0, Color("cdd5f2"))
	for button: int in BUTTONS:
		if button != FightInput.SUPER or super_ready:
			_draw_button(button)


func _draw_button(button: int) -> void:
	var at: Vector2 = place_of(button)
	var glow: float = _glow.get(button, 0.0)
	var radius: float = (BUTTONS[button][1] as float) * _zoom() * (1.0 - 0.08 * glow)
	var color: Color = COLORS[button]
	if glow > 0.0:
		draw_circle(at, radius + 14.0 * glow, Color(color, 0.3 * glow))
	if button == FightInput.SUPER:
		var beat: float = 0.5 + 0.5 * sin(_clock * 9.0)
		draw_circle(at, radius + 8.0 + 6.0 * beat, Color(UiTheme.YELLOW, 0.35))
		draw_circle(at, radius, UiTheme.RED.lerp(UiTheme.ORANGE, beat * 0.6))
		draw_arc(at, radius, 0, TAU, 40, UiTheme.YELLOW, 5.0, true)
		UiTheme.draw_comic(self, "SUPER", at, int(radius * 0.72), Color.WHITE, UiTheme.heading())
		return
	draw_circle(at, radius, Color(UiTheme.NIGHT, 0.5).lerp(Color(color, 0.85), glow))
	draw_arc(at, radius, 0, TAU, 40, color, 4.0, true)
	draw_arc(at, radius - 6.0, PI * 1.1, PI * 1.9, 24, Color(1, 1, 1, 0.22), 3.0, true)
	var half: float = radius * 0.6
	draw_texture_rect(ICONS[button], Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0), false, Color(1, 1, 1, 0.92))
