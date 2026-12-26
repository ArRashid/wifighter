class_name ProfilePanel
extends Dialog
## Status, achievements and the skill with each fighter.

var _page: Container


func _init() -> void:
	super("Profile", 980.0, UiTheme.YELLOW)
	Profile.load_once()
	content.add_child(ProgressStrip.new())
	var tabs: HBoxContainer = UiTheme.row()
	content.add_child(tabs)
	SettingsPanel.add_group(tabs, ["Status", "Achievements", "Fighter skill"], 0, _show_page)
	_page = UiTheme.column(6)
	_page.custom_minimum_size.y = 302
	content.add_child(_page)
	content.add_child(UiTheme.button("Done", close, true))
	_show_page(0)


func _show_page(at: int) -> void:
	for child: Node in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	match at:
		0:
			_show_status()
		1:
			_show_achievements()
		2:
			_show_fighters()


func _show_status() -> void:
	var fights: int = Profile.number(&"fights")
	var grid: GridContainer = _grid(4, 14, 12)
	for fact: Array in [["Fights", str(fights)], ["Wins", str(Profile.number(&"wins"))],
			["Win rate", "%d %%" % (100 * Profile.number(&"wins") / fights) if fights > 0 else "-"],
			["Friend wins", str(Profile.number(&"friend_wins"))],
			["Best streak", str(Profile.number(&"best_streak"))], ["Longest combo", str(Profile.number(&"best_combo"))],
			["Blocks", str(Profile.number(&"blocks"))], ["Perfect blocks", str(Profile.number(&"perfects"))]]:
		var plate: PanelContainer = PanelContainer.new()
		plate.add_theme_stylebox_override("panel", UiTheme.box(Color("0f1530"), 0.0, UiTheme.LINE))
		plate.size_flags_horizontal = SIZE_EXPAND_FILL
		var column: VBoxContainer = UiTheme.column(-8)
		plate.add_child(column)
		for line: Array in [[fact[1], 54, Color.WHITE], [fact[0], 26, UiTheme.SOFT]]:
			var label: Label = UiTheme.label(line[0], line[1], line[2])
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(label)
		grid.add_child(plate)
	var note: Label = UiTheme.text("Level and skill are for showing off only. In a fight everybody is equally strong.", 22)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page.add_child(note)


func _show_achievements() -> void:
	var grid: GridContainer = _grid(2, 22, 2)
	for achievement: Array in Profile.ACHIEVEMENTS:
		grid.add_child(AchievementRow.new(achievement))


func _show_fighters() -> void:
	for id: StringName in Fighters.ALL:
		_page.add_child(SkillRow.new(id))


func _grid(columns: int, wide: int, high: int) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", wide)
	grid.add_theme_constant_override("v_separation", high)
	_page.add_child(grid)
	return grid


class AchievementRow extends Control:
	var _what: Array

	func _init(what: Array) -> void:
		_what = what
		custom_minimum_size = Vector2(440, 35)
		size_flags_horizontal = SIZE_EXPAND_FILL

	func _draw() -> void:
		var got: bool = Profile.has(_what)
		UiTheme.draw_star(self, Vector2(16, 19), 14.0, UiTheme.YELLOW if got else Color("2b3564"))
		draw_string(UiTheme.heading(), Vector2(40, 27), _what[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE if got else UiTheme.SOFT)
		var from: float = 40.0 + UiTheme.heading().get_string_size(_what[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 12.0
		var right: String = "" if got or _what[3] == 1 else "%d/%d" % [mini(Profile.number(_what[2]), _what[3]), _what[3]]
		draw_string(UiTheme.TEXT, Vector2(from, 26), _what[1], HORIZONTAL_ALIGNMENT_LEFT, size.x - from - 56.0, 19, Color(UiTheme.SOFT, 0.85))
		draw_string(UiTheme.heading(), Vector2(0, 27), right, HORIZONTAL_ALIGNMENT_RIGHT, size.x, 24, UiTheme.BLUE)


class SkillRow extends Control:
	var _id: StringName

	func _init(id: StringName) -> void:
		_id = id
		custom_minimum_size.y = 55

	func _draw() -> void:
		var row: Array = Profile.fighters.get(_id, [0, 0])
		var stars: int = Profile.stars(_id)
		draw_rect(Rect2(0, 0, 54, 54), Portraits.COLORS[_id].darkened(0.3))
		draw_texture_rect(Portraits.of(_id, Portraits.FACE), Rect2(0, 0, 54, 54), false)
		draw_string(UiTheme.heading(), Vector2(76, 38), Fighters.get_def(_id).title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
		for k: int in Profile.STARS.size():
			UiTheme.draw_star(self, Vector2(300 + k * 42, 28), 17.0, UiTheme.YELLOW if k < stars else Color("2b3564"))
		var next: String = "Master!" if stars >= Profile.STARS.size() else "next star: %d more" % (Profile.STARS[stars] - row[1])
		draw_string(UiTheme.TEXT, Vector2(530, 36), next, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UiTheme.SOFT)
		draw_string(UiTheme.heading(), Vector2(0, 37), "%d wins / %d fights" % [row[1], row[0]], HORIZONTAL_ALIGNMENT_RIGHT, size.x, 26, UiTheme.BLUE)
