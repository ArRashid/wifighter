class_name FighterCard
extends PanelContainer
## One side of the choice: whose fighter it is, the faces to choose from, and his strengths.

signal picked(id: StringName)

var _faces: Dictionary[StringName, FaceButton] = {}
var _title: Label
var _style: Label
var _ratings: RatingBars = RatingBars.new()
var _bars: Array[Label] = []


func _init(role: String, mirrored: bool) -> void:
	var plate: StyleBoxFlat = UiTheme.box(Color(UiTheme.PANEL, 0.9), 0.0)
	plate.border_width_top = 4
	plate.border_color = UiTheme.BLUE if mirrored else UiTheme.RED
	plate.set_content_margin_all(20)
	add_theme_stylebox_override("panel", plate)
	var column: VBoxContainer = UiTheme.column(4)
	add_child(column)
	column.add_child(UiTheme.label(role.to_upper(), 30, UiTheme.SOFT))
	var row: GridContainer = GridContainer.new()
	row.columns = 3
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	column.add_child(row)
	for id: StringName in Fighters.ALL:
		var face: FaceButton = FaceButton.new(id, mirrored)
		face.pressed.connect(func() -> void: picked.emit(id))
		row.add_child(face)
		_faces[id] = face
	_title = UiTheme.label("", 62)
	column.add_child(_title)
	_style = UiTheme.text("", 22)
	_style.custom_minimum_size.y = 56
	column.add_child(_style)
	column.add_child(_ratings)
	var names: HBoxContainer = UiTheme.row()
	column.add_child(names)
	for k: int in 3:
		_bars.append(UiTheme.label("", 25))
		names.add_child(_bars[k])


func show_fighter(id: StringName) -> void:
	for each: StringName in _faces:
		_faces[each].chosen = each == id
	_title.text = Fighters.get_def(id).title.to_upper()
	_title.add_theme_color_override("font_color", Portraits.COLORS[id].lightened(0.25))
	_style.text = Portraits.STYLES[id]
	_ratings.show_fighter(id)
	_show_bars(Fighters.get_def(id))
	UiTheme.enter([_title, _style], Vector2(-40, 0))


## His own three bars, the fastest first.
func _show_bars(def: FighterDef) -> void:
	for k: int in 3:
		_bars[k].text = def.bars[k].title.to_upper()
		_bars[k].add_theme_color_override("font_color", Hud.BAR_COLORS[k].lightened(0.3))


class FaceButton extends Button:
	## A square with the face of a fighter.
	var chosen: bool = false:
		set(value):
			chosen = value
			queue_redraw()

	var _id: StringName
	var _mirrored: bool

	func _init(id: StringName, mirrored: bool) -> void:
		_id = id
		_mirrored = mirrored
		custom_minimum_size = Vector2(96, 96)
		tooltip_text = Fighters.get_def(id).title
		for style: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(style, StyleBoxEmpty.new())
		pressed.connect(func() -> void: UiSound.play(&"tap"))
		for change: Signal in [focus_entered, focus_exited, mouse_entered, mouse_exited]:
			change.connect(queue_redraw)

	func _draw() -> void:
		var area: Rect2 = Rect2(Vector2.ZERO, size)
		var color: Color = Portraits.COLORS[_id]
		draw_rect(area, color if chosen else color.darkened(0.6))
		var picture: Rect2 = Rect2(0, 0, -size.x if _mirrored else size.x, size.y)
		draw_texture_rect(Portraits.of(_id, Portraits.FACE), picture, false, Color.WHITE if chosen else Color(0.6, 0.6, 0.68))
		var edge: Color = UiTheme.YELLOW if chosen else (Color.WHITE if has_focus() or is_hovered() else UiTheme.LINE)
		draw_rect(area, edge, false, 6.0 if chosen else 3.0)
		if has_focus():
			draw_rect(area.grow(5.0), Color.WHITE, false, 2.0)


class RatingBars extends Control:
	## Power, speed, reach as five steps each.
	var _id: StringName = Fighters.MODI
	var _part: float = 1.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 104)

	func show_fighter(id: StringName) -> void:
		_id = id
		_part = 0.0

	func _process(delta: float) -> void:
		if _part < 1.0:
			_part = minf(1.0, _part + delta * 3.0)
			queue_redraw()

	func _draw() -> void:
		var y: float = 0.0
		for quality: String in Portraits.RATINGS[_id]:
			draw_string(UiTheme.TEXT, Vector2(0, y + 21), quality, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UiTheme.SOFT)
			var wide: float = (size.x - 88.0) / 5.0
			for k: int in 5:
				var lit: bool = k < (Portraits.RATINGS[_id][quality] as int) * _part
				UiTheme.slab(self, Rect2(80 + k * wide, y + 6, wide - 6.0, 16), UiTheme.YELLOW if lit else Color("2a3360"))
			y += 34.0
