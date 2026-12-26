class_name ResultCard
extends Dialog
## After a match: the winner, how it went, and what to do next.

var note: Label
var buttons: Array[GameButton] = []

var _winner: StringName
var _facts: Array[Array]


## `facts`: rows of [what, first fighter, second fighter]. `winner` may be empty for a draw.
func _init(title: String, winner: StringName, names: Array[String], facts: Array[Array], actions: Array[Array], words: String = "", gain: Dictionary = {}) -> void:
	super("", 560.0, UiTheme.YELLOW)
	closes = false
	content.add_theme_constant_override("separation", 9)
	_winner = winner
	_facts = facts
	var heading: Label = UiTheme.label(title, _fitting(title), UiTheme.YELLOW)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_constant_override("line_spacing", -14)
	content.add_child(heading)
	if not facts.is_empty():
		_add_facts(names)
	if not gain.is_empty():
		content.add_child(ProgressStrip.new(gain))
	note = UiTheme.text(words, 24)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.visible = words != ""
	content.add_child(note)
	var others: HBoxContainer = UiTheme.row(10)
	for entry: Array in actions:
		var button: GameButton = UiTheme.button(entry[0], entry[1], entry == actions[0])
		if buttons.is_empty():
			content.add_child(button)
		else: # Side by side, or a card with new achievements is too high.
			button.size_flags_horizontal = SIZE_EXPAND_FILL
			button.font_size = 30
			others.add_child(button)
		buttons.append(button)
	content.add_child(others)


## Long names get smaller letters instead of a second line.
static func _fitting(title: String) -> int:
	var wide: float = UiTheme.heading().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x
	return clampi(int(60.0 * 500.0 / wide), 32, 60)


func _ready() -> void:
	super()
	if _winner == &"":
		return
	# The plate goes to the right, the winner stands beside it.
	var middle: Control = plate.get_parent() as Control
	middle.size_flags_horizontal = SIZE_SHRINK_END
	middle.custom_minimum_size.x = 640
	var picture: TextureRect = Portraits.rect(_winner, Portraits.WIN)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	picture.anchor_right = 0.5
	picture.offset_top = 20
	picture.offset_bottom = -34
	add_child(picture)
	move_child(picture, 1)
	UiTheme.enter([picture], Vector2(-500, 0))
	UiSound.play(&"slam")


func _add_facts(names: Array[String]) -> void:
	var table: GridContainer = GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 12)
	table.add_theme_constant_override("v_separation", -8)
	content.add_child(table)
	for row: Array in [[names[0], "", names[1]]] + _facts.map(func(fact: Array) -> Array: return [str(fact[1]), fact[0], str(fact[2])]):
		for k: int in 3:
			var head: bool = row[1] == ""
			var cell: Label = UiTheme.label(row[k], 28 if head or k != 1 else 24, UiTheme.BLUE if head else (UiTheme.SOFT if k == 1 else Color.WHITE))
			cell.size_flags_horizontal = SIZE_EXPAND_FILL
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.clip_text = head
			cell.custom_minimum_size.x = 120
			table.add_child(cell)
