class_name PracticePanel
extends Control
## Practice tools: what the opponent does, full bars, hit boxes, moves and timing.

signal restart_wanted

var sim: FightSim
var dummy: Dummy
var camera: Camera3D
var show_boxes: bool = false
## During a lesson only the lesson speaks.
var quiet: bool = false

var _plate: PanelContainer = UiTheme.panel(UiTheme.BLUE, 16.0)
var _advantage: String = "-"
var _free_at: Array[int] = [-1, -1]
var _watching: bool = false
var _history: Array[String] = []
var _last: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_plate.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_plate.grow_horizontal = GROW_DIRECTION_BOTH
	_plate.position.y = 160
	_plate.hide()
	add_child(_plate)
	var column: VBoxContainer = UiTheme.column(10)
	_plate.add_child(column)
	_add_line(column, "Opponent", Dummy.NAMES, dummy.task, func(at: int) -> void: dummy.task = at as Dummy.Task)
	_add_line(column, "Full bars", ["Off", "On"], int(sim.endless_power), _set_power)
	_add_line(column, "Hit boxes", ["Off", "On"], int(show_boxes), func(at: int) -> void: show_boxes = at == 1)
	var middle: GameButton = UiTheme.button("Back to the middle", func() -> void: restart_wanted.emit())
	middle.custom_minimum_size.y = 50
	middle.font_size = 28
	column.add_child(middle)


func _add_line(to: Container, words: String, names: Array, now: int, action: Callable) -> void:
	var row: HBoxContainer = UiTheme.row(10)
	var title: Label = UiTheme.label(words, 28)
	title.custom_minimum_size.x = 160
	row.add_child(title)
	var group: Container = row
	if names.size() > 4:
		group = GridContainer.new()
		(group as GridContainer).columns = 4
		group.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(group)
	SettingsPanel.add_group(group, names, now, action, 24)
	to.add_child(row)


func toggle() -> void:
	_plate.visible = not _plate.visible


## Call after every step of the fight.
func watch(input: int) -> void:
	if input != _last and input != 0:
		_history.push_front(_as_text(input))
		_history.resize(mini(_history.size(), 9))
	_last = input
	for event: Array in sim.events:
		if event[0] in [FightSim.Event.HIT, FightSim.Event.BLOCK]:
			_watching = true
			_free_at = [-1, -1]
	if not _watching:
		return
	for i: int in 2:
		if sim.fighters[i].is_free():
			if _free_at[i] < 0:
				_free_at[i] = sim.tick
		else:
			_free_at[i] = -1
	if _free_at[0] >= 0 and _free_at[1] >= 0:
		var ticks: int = _free_at[1] - _free_at[0]
		_advantage = "%+d" % ticks
		_watching = false


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if quiet:
		return
	if not _plate.visible:
		for k: int in _history.size():
			draw_string_outline(UiTheme.heading(), Vector2(30, 330 + k * 25), _history[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Toon.INK)
			draw_string(UiTheme.heading(), Vector2(30, 330 + k * 25), _history[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 1.0 - k * 0.09))
	UiTheme.draw_comic(self, "You act first by: %s ticks" % _advantage, Vector2(size.x / 2.0, size.y - 56), 26, Color.WHITE, UiTheme.heading())
	if not show_boxes:
		return
	for i: int in 2:
		_draw_box(sim.body_box(i), Color(0.2, 0.9, 0.4))
		_draw_box(sim.attack_box(i), Color(1, 0.15, 0.15))
	for shot: ShotState in sim.shots:
		_draw_box(sim.shot_box(shot), Color(1, 0.6, 0.1))


func _draw_box(box: Rect2i, color: Color) -> void:
	if not box.has_area():
		return
	var a: Vector2 = camera.unproject_position(Vector3(box.position.x, box.position.y, 0) / 1000.0)
	var b: Vector2 = camera.unproject_position(Vector3(box.end.x, box.end.y, 0) / 1000.0)
	var on_screen: Rect2 = Rect2(a, b - a).abs()
	draw_rect(on_screen, Color(color, 0.25))
	draw_rect(on_screen, color, false, 2.0)


func _set_power(at: int) -> void:
	sim.endless_power = at == 1
	for fighter: FighterState in sim.fighters:
		for k: int in 3:
			fighter.set_bar(k, FightSim.BAR_FULL if sim.endless_power else FightSim.BAR_START)
			fighter.set_used(k, false)


func _as_text(input: int) -> String:
	var parts: PackedStringArray = []
	var names: Dictionary[int, String] = {
		FightInput.UP: "Up", FightInput.DOWN: "Down", FightInput.LEFT: "Left", FightInput.RIGHT: "Right",
		FightInput.PUNCH: "PUNCH", FightInput.KICK: "KICK", FightInput.SPECIAL: "SPECIAL",
		FightInput.GRAB: "GRAB", FightInput.SUPER: "SUPER", FightInput.DASH: "DASH", FightInput.BLOCK: "BLOCK",
	}
	for bit: int in names:
		if input & bit:
			parts.append(names[bit])
	return " + ".join(parts)
