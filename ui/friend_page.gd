class_name FriendPage
extends HBoxContainer
## Base of the pages of the friend screen: two columns in the style of the menu.

signal go(page: StringName)

var link: FriendLink
var screen: FriendScreen
var left: VBoxContainer
var right: VBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", 44)
	left = _column()
	right = _column()


func _column() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_vertical = SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	add_child(column)
	return column


## Called whenever the connection changed.
func refresh() -> void:
	pass


func back() -> void:
	go.emit(&"find")


static func text(words: String, font_size: int = 26, color: Color = Color.WHITE) -> Label:
	var label: Label = UiTheme.label(words, font_size, color, UiTheme.TEXT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 100
	return label


static func space() -> Control:
	var gap: Control = Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	return gap


static func card(color: Color) -> PanelContainer:
	var made: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = UiTheme.box(color, 0.0)
	box.set_content_margin_all(18)
	made.add_theme_stylebox_override("panel", box)
	return made


static func field(hint: String, value: String, most: int) -> LineEdit:
	var made: LineEdit = LineEdit.new()
	made.placeholder_text = hint
	made.text = value
	made.max_length = most
	made.custom_minimum_size = Vector2(0, UiTheme.TOUCH_HEIGHT)
	made.size_flags_horizontal = SIZE_EXPAND_FILL
	made.add_theme_font_override("font", UiTheme.TEXT)
	made.add_theme_font_size_override("font_size", 28)
	for style: String in ["normal", "focus"]:
		var box: StyleBoxFlat = UiTheme.box(Color("0b0f22"), 0.0, UiTheme.LINE)
		box.border_color = UiTheme.YELLOW if style == "focus" else UiTheme.LINE
		made.add_theme_stylebox_override(style, box)
	return made
