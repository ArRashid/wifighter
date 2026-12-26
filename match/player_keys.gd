class_name PlayerKeys
extends RefCounted
## Turns keyboard and gamepads into the bits of FightInput.

const FIRST: Dictionary[int, int] = {
	KEY_A: FightInput.LEFT, KEY_D: FightInput.RIGHT, KEY_W: FightInput.UP, KEY_S: FightInput.DOWN,
	KEY_J: FightInput.PUNCH, KEY_K: FightInput.KICK, KEY_L: FightInput.SPECIAL,
	KEY_I: FightInput.GRAB, KEY_O: FightInput.SUPER, KEY_U: FightInput.DASH, KEY_SPACE: FightInput.BLOCK,
}
const SECOND: Dictionary[int, int] = {
	KEY_LEFT: FightInput.LEFT, KEY_RIGHT: FightInput.RIGHT, KEY_UP: FightInput.UP, KEY_DOWN: FightInput.DOWN,
	KEY_KP_1: FightInput.PUNCH, KEY_KP_2: FightInput.KICK, KEY_KP_3: FightInput.SPECIAL,
	KEY_KP_5: FightInput.GRAB, KEY_KP_6: FightInput.SUPER, KEY_KP_4: FightInput.DASH, KEY_KP_0: FightInput.BLOCK,
}
const PAD_WAYS: Dictionary[int, int] = {
	JOY_BUTTON_DPAD_LEFT: FightInput.LEFT, JOY_BUTTON_DPAD_RIGHT: FightInput.RIGHT,
	JOY_BUTTON_DPAD_UP: FightInput.UP, JOY_BUTTON_DPAD_DOWN: FightInput.DOWN,
}
## The triggers are axes; here they get button numbers behind all real ones.
const TRIGGER: int = 200
const LEFT_TRIGGER: int = TRIGGER + JOY_AXIS_TRIGGER_LEFT
const RIGHT_TRIGGER: int = TRIGGER + JOY_AXIS_TRIGGER_RIGHT
const TRIGGER_DOWN: float = 0.4
## Until the player changes them, see PlaySettings.pad.
const PAD: Dictionary[int, int] = {
	JOY_BUTTON_X: FightInput.PUNCH, JOY_BUTTON_A: FightInput.KICK, JOY_BUTTON_B: FightInput.SPECIAL,
	JOY_BUTTON_Y: FightInput.GRAB, JOY_BUTTON_RIGHT_SHOULDER: FightInput.SUPER,
	JOY_BUTTON_LEFT_SHOULDER: FightInput.DASH, RIGHT_TRIGGER: FightInput.BLOCK, LEFT_TRIGGER: FightInput.BLOCK,
}

## Two people at this device: the second gamepad belongs to the second. Otherwise every
## gamepad belongs to the one player.
static var two_players: bool = false

static var _latches: Array[InputLatch] = [InputLatch.new(), InputLatch.new()]
static var _sticks: Dictionary[int, StickReader] = {}


## Give it every event, so that no quick tap is missed between two ticks.
static func note(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey:
		var code: int = (event as InputEventKey).physical_keycode
		_latches[0].press(FIRST.get(code, 0))
		_latches[1].press(SECOND.get(code, 0))
	elif event is InputEventJoypadButton:
		var button: int = (event as InputEventJoypadButton).button_index
		_latches[player_of(event.device)].press(PAD_WAYS.get(button, 0) | PlaySettings.pad.get(button, 0))


## Call once per tick and player.
static func read(player: int) -> int:
	var bits: int = 0
	var keys: Dictionary[int, int] = FIRST if player == 0 else SECOND
	for key: int in keys:
		if Input.is_physical_key_pressed(key as Key):
			bits |= keys[key]
	for device: int in pads_of(player):
		bits |= _read_pad(device)
	return _latches[player].take(bits)


static func mute() -> void:
	for latch: InputLatch in _latches:
		latch.mute()


static func player_of(device: int) -> int:
	return mini(maxi(Input.get_connected_joypads().find(device), 0), 1) if two_players else 0


static func pads_of(player: int) -> Array[int]:
	var found: Array[int] = []
	for device: int in Input.get_connected_joypads():
		if player_of(device) == player:
			found.append(device)
	return found


static func _read_pad(device: int) -> int:
	var bits: int = 0
	for button: int in PAD_WAYS:
		if Input.is_joy_button_pressed(device, button as JoyButton):
			bits |= PAD_WAYS[button]
	for button: int in PlaySettings.pad:
		if is_down(device, button):
			bits |= PlaySettings.pad[button]
	if bits & FightInput.WAYS == 0:
		if not _sticks.has(device):
			_sticks[device] = StickReader.new()
		bits |= _sticks[device].read(Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y)))
	return bits


static func is_down(device: int, button: int) -> bool:
	if button >= TRIGGER:
		return Input.get_joy_axis(device, (button - TRIGGER) as JoyAxis) > TRIGGER_DOWN
	return Input.is_joy_button_pressed(device, button as JoyButton)


## What is printed on the button of this gamepad.
static func pad_name(button: int, device: int = 0) -> String:
	var brand: String = Input.get_joy_name(device).to_lower()
	var sony: bool = ["playstation", "dualshock", "dualsense", "sony", "ps3", "ps4", "ps5"].any(
			func(word: String) -> bool: return brand.contains(word))
	match button:
		JOY_BUTTON_A:
			return "Cross" if sony else "A"
		JOY_BUTTON_B:
			return "Circle" if sony else "B"
		JOY_BUTTON_X:
			return "Square" if sony else "X"
		JOY_BUTTON_Y:
			return "Triangle" if sony else "Y"
		JOY_BUTTON_LEFT_SHOULDER:
			return "L1" if sony else "LB"
		JOY_BUTTON_RIGHT_SHOULDER:
			return "R1" if sony else "RB"
		LEFT_TRIGGER:
			return "L2" if sony else "LT"
		RIGHT_TRIGGER:
			return "R2" if sony else "RT"
		JOY_BUTTON_LEFT_STICK:
			return "L3"
		JOY_BUTTON_RIGHT_STICK:
			return "R3"
	return "Button %d" % button
