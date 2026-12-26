class_name PadEditor
extends Dialog
## Drag each touch button, and the stick, to where the thumb reaches it best.

var pad: TouchPad = TouchPad.new()

var _before: Dictionary[int, Vector2] = PlaySettings.places.duplicate()


func _init() -> void:
	super("Move the buttons", 430.0, UiTheme.BLUE)
	content.add_child(UiTheme.text("Drag the buttons and the stick. They cannot lie on each other.", 23))
	content.add_child(UiTheme.button("Done", close, true))
	content.add_child(UiTheme.button("Usual places", func() -> void: PlaySettings.places.clear()))
	content.add_child(UiTheme.button("Cancel", _cancel))


func _ready() -> void:
	super()
	var middle: Control = plate.get_parent() as Control
	middle.size_flags_vertical = SIZE_SHRINK_BEGIN
	pad.editing = true
	add_child(pad)


func _cancel() -> void:
	PlaySettings.places.assign(_before)
	close()


func close() -> void:
	PlaySettings.save()
	super.close()
