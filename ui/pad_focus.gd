class_name PadFocus
extends RefCounted
## Menus need a chosen button for keys and gamepads, but not for fingers. This notices
## which of them is used, so a gamepad also works on a phone.

const PUSHED: float = 0.6
const WAYS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_focus_next"]

## The last thing used was a gamepad.
static var by_pad: bool = false


## The engine only gives keys to these two; without this A and B do nothing in menus.
static func add_buttons() -> void:
	for pair: Array in [[&"ui_accept", JOY_BUTTON_A], [&"ui_cancel", JOY_BUTTON_B]]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = pair[1]
		event.device = -1 # Every gamepad.
		if not InputMap.action_has_event(pair[0], event):
			InputMap.action_add_event(pair[0], event)


static func watch(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		by_pad = false
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > PUSHED):
		by_pad = true


static func is_wanted() -> bool:
	return by_pad or not DisplayServer.is_touchscreen_available()


## The first push only shows where one is. True if the event is used up by that.
static func wake(event: InputEvent, page: Control, focus_first: Callable) -> bool:
	watch(event)
	if not page.is_visible_in_tree() or page.get_viewport().gui_get_focus_owner() != null:
		return false
	if not WAYS.any(func(way: StringName) -> bool: return event.is_action_pressed(way)):
		return false
	by_pad = by_pad or event is InputEventKey
	focus_first.call()
	if page.get_viewport().gui_get_focus_owner() == null:
		return false
	page.get_viewport().set_input_as_handled()
	return true


static func first_button(under: Node) -> void:
	if not is_wanted():
		return
	for each: Node in under.find_children("*", "Button", true, false):
		var button: Button = each as Button
		if not button.disabled and button.is_visible_in_tree() and button.focus_mode != Control.FOCUS_NONE:
			button.grab_focus(true)
			return
