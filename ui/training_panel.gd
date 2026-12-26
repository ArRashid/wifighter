class_name TrainingPanel
extends Dialog
## Lesson or free practice.

func _init(learn: Callable, practice: Callable) -> void:
	super("Training", 660.0, UiTheme.BLUE)
	Profile.load_once()
	var lesson: GameButton = _add("Learn to Fight", "Eight short steps: hit, block, grab, escape, powers.", learn)
	lesson.main = true
	if Profile.number(&"lessons") > 0:
		lesson.badge = "DONE"
	_add("Free Practice", "No clock. Try every move and combo.", practice)
	content.add_child(UiTheme.button("Back", close))


func _add(words: String, hint: String, action: Callable) -> GameButton:
	var button: GameButton = UiTheme.button(words, action)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.note = hint
	button.custom_minimum_size.y = 88
	button.font_size = 40
	content.add_child(button)
	return button
