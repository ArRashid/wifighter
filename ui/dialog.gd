class_name Dialog
extends Control
## A plate over a darkened screen: settings, move list, pause. Only one thing to do at a time.

signal closed

var plate: PanelContainer
var content: VBoxContainer
## Back key and gamepad B close it. A result has to be answered instead.
var closes: bool = true
## A dialog opened from this one, over it.
var above: Dialog

var _heading: String
var _wide: float


func _init(heading: String, wide: float = 620.0, accent: Color = UiTheme.RED) -> void:
	_heading = heading
	_wide = wide
	plate = UiTheme.panel(accent, 26.0)
	content = UiTheme.column(14)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.08, 0.72)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var frame: SafeFrame = SafeFrame.new()
	add_child(frame)
	var middle: CenterContainer = CenterContainer.new()
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(middle)
	plate.custom_minimum_size.x = _wide
	middle.add_child(plate)
	plate.add_child(content)
	if _heading != "":
		var title: Label = UiTheme.label(_heading.to_upper(), 52, UiTheme.YELLOW)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(title)
		content.move_child(title, 0)
	shade.modulate.a = 0.0
	shade.create_tween().tween_property(shade, "modulate:a", 1.0, 0.15)
	UiTheme.slam(plate, 0.0, 0.8)
	focus_first()


## Keys and gamepad need a place to start; a finger does not.
func focus_first() -> void:
	PadFocus.first_button(content)


## Covers this dialog until the other is closed.
func open_above(next: Dialog) -> void:
	above = next
	plate.hide()
	next.closed.connect(func() -> void:
		above = null
		plate.show()
		focus_first())
	add_child(next)


## Back key: only the topmost dialog closes.
func go_back() -> void:
	if above != null:
		above.go_back()
	else:
		close()


func close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if above == null:
		PadFocus.wake(event, plate, focus_first)


func _unhandled_input(event: InputEvent) -> void:
	if closes and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		UiSound.play(&"back")
		close()
