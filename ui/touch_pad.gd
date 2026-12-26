class_name TouchPad
extends Control
## Touch controls in the style of Shadow Fight: joystick on the left, see-through round
## buttons in an arc on the right. Each finger belongs to what it touched first, but may
## slide from one button to the next for fast combos. The player can move and fade them.

const STICK_RADIUS: float = 92.0
const VIBRATION_MS: int = 14
## Button -> [distance from the bottom right corner, radius]
const BUTTONS: Dictionary[int, Array] = {
	FightInput.PUNCH: [Vector2(118, 214), 56.0],
	FightInput.KICK: [Vector2(214, 104), 56.0],
	FightInput.SPECIAL: [Vector2(258, 232), 52.0],
	FightInput.GRAB: [Vector2(150, 342), 46.0],
	FightInput.SUPER: [Vector2(300, 366), 54.0],
	FightInput.DASH: [Vector2(346, 100), 42.0],
	FightInput.BLOCK: [Vector2(80, 88), 50.0],
}
## The usual place of the stick, from the bottom left corner.
const STICK_AT: Vector2 = Vector2(150, 168)
## The base follows a thumb that slides this far out, so turning back is quick.
const LEASH: float = 1.25
## A second push this soon after letting go uses the same base: two flicks are a dash.
const SAME_BASE: float = 0.35
const STICK: int = -1
## A special whose bar is not full.
const LOCKED: Color = Color("8d93a8")
const ICONS: Dictionary[int, Texture2D] = {
	FightInput.PUNCH: preload("res://assets/ui/icon_punch.png"),
	FightInput.KICK: preload("res://assets/ui/icon_kick.png"),
	FightInput.SPECIAL: preload("res://assets/ui/icon_special.png"),
	FightInput.GRAB: preload("res://assets/ui/icon_grab.png"),
}
const COLORS: Dictionary[int, Color] = {
	FightInput.PUNCH: Color("ff5a4a"), FightInput.KICK: Color("ffb020"),
	FightInput.SPECIAL: Color("38bdf8"), FightInput.GRAB: Color("b07cff"), FightInput.SUPER: Color("ffd21f"),
	FightInput.DASH: Color("5ee6a8"), FightInput.BLOCK: Color("7fb4ff"),
}

## Bits of FightInput that are held now.
var bits: int = 0
var super_ready: bool = false
## How much of the way to the Super is done, 0 to 1.
var super_part: float = 0.0
## How full the bar of the special under the thumb is, and its colour; transparent: a move without a bar.
var special_part: float = 1.0
var special_color: Color = Color.TRANSPARENT
## Button -> name of the move it would do now.
var hints: Dictionary[int, String] = {}
## Fingers move the buttons instead of pressing them, see PadEditor.
var editing: bool = false
## This button beats what comes now; it shines so that the thumb finds it. 0: none.
var wanted: int = 0

var _fingers: Dictionary[int, int] = {}
var _nub: Vector2 = Vector2.ZERO
var _base: Vector2 = Vector2.ZERO
var _clock: float = 0.0
var _reader: StickReader = StickReader.new()
var _latch: InputLatch = InputLatch.new()
var _let_go_at: float = -9.0
## While editing: where the dragged thing was before.
var _came_from: Vector2 = Vector2.ZERO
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
	_reader.bits = 0
	_latch.mute()
	bits = 0


## The bits for one tick of the rules, with taps that were too quick for `bits`.
func take() -> int:
	return _latch.take(bits)


func _left_edge() -> float:
	return _frame.get_theme_constant(&"margin_left") - SafeFrame.EDGE


func _home() -> Vector2:
	var at: Vector2 = spot(STICK)
	return Vector2(at.x + _left_edge(), size.y - at.y)


## Distance from the corner: bottom right for buttons, bottom left for the stick.
static func spot(button: int) -> Vector2:
	return PlaySettings.places.get(button, STICK_AT if button == STICK else BUTTONS[button][0])


func _zoom() -> float:
	return PlaySettings.SIZES[PlaySettings.button_size]


func place_of(button: int) -> Vector2:
	return size - spot(button) * _zoom() - Vector2(_frame.get_theme_constant(&"margin_right") - SafeFrame.EDGE, 0)


# Moves and releases first, so a finger that slides over a menu still lets go.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if editing:
		_edit(event)
		return
	if event is InputEventScreenDrag and _fingers.has(event.index):
		_move_finger(event.index, event.position)
	elif event is InputEventScreenTouch and not event.pressed and _fingers.has(event.index):
		_lift(event.index)


func _unhandled_input(event: InputEvent) -> void:
	if editing or not is_visible_in_tree() or event is not InputEventScreenTouch or not event.pressed:
		return
	var at: Vector2 = event.position
	if at.x < size.x * 0.45:
		if not _fingers.values().has(STICK):
			_fingers[event.index] = STICK
			# The stick comes to the thumb, unless the thumb already is on it.
			var again: bool = _clock - _let_go_at < SAME_BASE and at.distance_to(_base) < STICK_RADIUS * LEASH
			if not again:
				_base = _home() if not PlaySettings.stick_follows or at.distance_to(_home()) < STICK_RADIUS else at
			_move_finger(event.index, at)
		return
	_fingers[event.index] = 0
	_move_finger(event.index, at)


func _move_finger(finger: int, at: Vector2) -> void:
	if _fingers[finger] == STICK:
		var pull: Vector2 = at - _base
		if PlaySettings.stick_follows and pull.length() > STICK_RADIUS * LEASH:
			_base = at - pull.limit_length(STICK_RADIUS * LEASH)
		_nub = (at - _base).limit_length(STICK_RADIUS)
	else:
		var button: int = _button_at(at)
		if button != 0 and button != _fingers[finger]:
			_fingers[finger] = button
			_latch.press(button)
			if PlaySettings.vibration:
				Input.vibrate_handheld(VIBRATION_MS)
	_collect()


func _lift(finger: int) -> void:
	if _fingers[finger] == STICK:
		_nub = Vector2.ZERO
		_let_go_at = _clock
	_fingers.erase(finger)
	_collect()


# --- Moving the buttons -------------------------------------------------------

func _edit(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and _fingers.is_empty():
		var found: int = STICK if at_stick(event.position) else _button_at(event.position, 1.1)
		if found != 0:
			_fingers[event.index] = found
			_came_from = spot(found)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		_put(_fingers[event.index], event.position)
	elif event is InputEventScreenTouch and not event.pressed and _fingers.has(event.index):
		var moved: int = _fingers[event.index]
		if not _has_room(moved):
			PlaySettings.places[moved] = _came_from
		_fingers.clear()


func at_stick(at: Vector2) -> bool:
	return at.distance_to(_home()) < STICK_RADIUS


## Keeps the stick in the left part and the buttons in the right one, all on the screen.
func _put(button: int, at: Vector2) -> void:
	if button == STICK:
		at = at.clamp(Vector2(STICK_RADIUS + 8.0 + _left_edge(), size.y * 0.35), Vector2(size.x * 0.45 - STICK_RADIUS, size.y - STICK_RADIUS - 8.0))
		PlaySettings.places[STICK] = Vector2(at.x - _left_edge(), size.y - at.y)
		return
	var edge: float = (BUTTONS[button][1] as float) * _zoom() + 6.0
	var right: float = _frame.get_theme_constant(&"margin_right") - SafeFrame.EDGE
	at = at.clamp(Vector2(size.x * 0.5 + edge, size.y * 0.28), size - Vector2(edge + right, edge))
	PlaySettings.places[button] = (size - Vector2(right, 0) - at) / _zoom()


func _has_room(button: int) -> bool:
	if button == STICK:
		return true
	for other: int in BUTTONS:
		if other != button and spot(other).distance_to(spot(button)) < BUTTONS[other][1] + BUTTONS[button][1] + 4.0:
			return false
	return true


func _button_at(at: Vector2, nearest: float = 1.35) -> int:
	var best: int = 0
	for button: int in BUTTONS:
		if button == FightInput.SUPER and not super_ready and not editing:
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
	bits |= _reader.read(_nub / STICK_RADIUS)


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	if not _fingers.values().has(STICK) and (editing or _clock - _let_go_at > SAME_BASE):
		_base = _home()
	self_modulate.a = 1.0 if editing else PlaySettings.SEE_THROUGH[PlaySettings.see_through]
	draw_circle(_base, STICK_RADIUS, Color(UiTheme.NIGHT, 0.42))
	draw_arc(_base, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0, true)
	for k: int in 4:
		var way: Vector2 = Vector2.RIGHT.rotated(k * PI / 2.0)
		var lit: bool = _reader.bits & [FightInput.RIGHT, FightInput.DOWN, FightInput.LEFT, FightInput.UP][k] != 0
		var tip: Vector2 = _base + way * (STICK_RADIUS - 10.0)
		var side: Vector2 = way.orthogonal() * 11.0
		draw_colored_polygon([tip, tip - way * 14.0 + side, tip - way * 14.0 - side], UiTheme.YELLOW if lit else Color(1, 1, 1, 0.5))
	var knob: Vector2 = _base + _nub * 0.6
	draw_circle(knob, 40.0, Color(UiTheme.NIGHT, 0.6))
	draw_circle(knob, 36.0, Color(1, 1, 1, 0.82))
	draw_circle(knob, 27.0, Color("cdd5f2"))
	for button: int in BUTTONS:
		if button == FightInput.SUPER and not super_ready and not editing:
			_draw_missing()
		else:
			_draw_button(button)
	for button: int in hints:
		if button != FightInput.SUPER or super_ready:
			_draw_hint(button)


## Shows where the Super will be, and how much is missing.
func _draw_missing() -> void:
	var at: Vector2 = place_of(FightInput.SUPER)
	var radius: float = (BUTTONS[FightInput.SUPER][1] as float) * _zoom() * 0.8
	draw_circle(at, radius, Color(UiTheme.NIGHT, 0.3))
	draw_arc(at, radius, 0, TAU, 40, Color(1, 1, 1, 0.16), 5.0, true)
	if super_part > 0.0:
		draw_arc(at, radius, -PI / 2.0, -PI / 2.0 + TAU * minf(super_part, 1.0), 40, Color(UiTheme.YELLOW, 0.75), 5.0, true)
	UiTheme.draw_comic(self, "SUPER", at, int(radius * 0.55), Color(1, 1, 1, 0.45), UiTheme.heading())


func _draw_hint(button: int) -> void:
	var words: String = hints.get(button, "")
	if words != "":
		var wide: float = UiTheme.heading().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
		var at: Vector2 = place_of(button) - Vector2((BUTTONS[button][1] as float) * _zoom() + 14.0 + wide / 2.0, 0)
		UiTheme.draw_comic(self, words, at, 25, LOCKED if _is_locked(button) else COLORS[button].lightened(0.35), UiTheme.heading())


func _is_locked(button: int) -> bool:
	return button == FightInput.SPECIAL and special_part < 1.0 and not editing


func _draw_button(button: int) -> void:
	var at: Vector2 = place_of(button)
	var glow: float = _glow.get(button, 0.0)
	var radius: float = (BUTTONS[button][1] as float) * _zoom() * (1.0 - 0.08 * glow)
	var locked: bool = _is_locked(button)
	var color: Color = LOCKED if locked else COLORS[button]
	if glow > 0.0:
		draw_circle(at, radius + 14.0 * glow, Color(color, 0.3 * glow))
	if button == FightInput.SUPER:
		var beat: float = 0.5 + 0.5 * sin(_clock * 9.0)
		draw_circle(at, radius + 8.0 + 6.0 * beat, Color(UiTheme.YELLOW, 0.35))
		draw_circle(at, radius, UiTheme.RED.lerp(UiTheme.ORANGE, beat * 0.6))
		draw_arc(at, radius, 0, TAU, 40, UiTheme.YELLOW, 5.0, true)
		UiTheme.draw_comic(self, "SUPER", at, int(radius * 0.72), Color.WHITE, UiTheme.heading())
		return
	if button == wanted and glow <= 0.0:
		var call: float = 0.5 + 0.5 * sin(_clock * 18.0)
		draw_circle(at, radius + 8.0 + 8.0 * call, Color(color, 0.35 + 0.25 * call))
		draw_arc(at, radius + 10.0 + 8.0 * call, 0, TAU, 40, Color.WHITE, 4.0, true)
	draw_circle(at, radius, Color(UiTheme.NIGHT, 0.5).lerp(Color(color, 0.85), glow))
	draw_arc(at, radius, 0, TAU, 40, color, 4.0, true)
	draw_arc(at, radius - 6.0, PI * 1.1, PI * 1.9, 24, Color(1, 1, 1, 0.22), 3.0, true)
	if button == FightInput.SPECIAL and special_color.a > 0.0 and special_part > 0.0 and not editing:
		var shine: Color = special_color if locked else special_color.lerp(Color.WHITE, 0.5 + 0.5 * sin(_clock * 9.0))
		draw_arc(at, radius + 7.0, -PI / 2.0, -PI / 2.0 + TAU * special_part, 40, shine, 6.0, true)
	if button == FightInput.BLOCK:
		UiTheme.draw_shield(self, at, radius * 0.6, Color(1, 1, 1, 0.92))
		return
	if button == FightInput.DASH:
		for k: int in 2:
			var tip: Vector2 = at + Vector2(radius * (0.05 + 0.4 * k), 0)
			var arm: float = radius * 0.36
			draw_polyline([tip - Vector2(arm, arm), tip, tip - Vector2(arm, -arm)], Color(1, 1, 1, 0.92), radius * 0.17, true)
		return
	var half: float = radius * 0.6
	draw_texture_rect(ICONS[button], Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0), false, Color(1, 1, 1, 0.35 if locked else 0.92))
