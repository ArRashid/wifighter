class_name PlayerKeys
extends RefCounted
## Turns keyboard and gamepad into the bits of FightInput.

const FIRST: Dictionary[int, int] = {
	KEY_A: FightInput.LEFT, KEY_D: FightInput.RIGHT, KEY_W: FightInput.UP, KEY_S: FightInput.DOWN,
	KEY_J: FightInput.PUNCH, KEY_K: FightInput.KICK, KEY_L: FightInput.SPECIAL,
	KEY_I: FightInput.GRAB, KEY_O: FightInput.SUPER,
}
const SECOND: Dictionary[int, int] = {
	KEY_LEFT: FightInput.LEFT, KEY_RIGHT: FightInput.RIGHT, KEY_UP: FightInput.UP, KEY_DOWN: FightInput.DOWN,
	KEY_KP_1: FightInput.PUNCH, KEY_KP_2: FightInput.KICK, KEY_KP_3: FightInput.SPECIAL,
	KEY_KP_5: FightInput.GRAB, KEY_KP_6: FightInput.SUPER,
}
const PAD: Dictionary[int, int] = {
	JOY_BUTTON_DPAD_LEFT: FightInput.LEFT, JOY_BUTTON_DPAD_RIGHT: FightInput.RIGHT,
	JOY_BUTTON_DPAD_UP: FightInput.UP, JOY_BUTTON_DPAD_DOWN: FightInput.DOWN,
	JOY_BUTTON_X: FightInput.PUNCH, JOY_BUTTON_A: FightInput.KICK, JOY_BUTTON_B: FightInput.SPECIAL,
	JOY_BUTTON_Y: FightInput.GRAB, JOY_BUTTON_RIGHT_SHOULDER: FightInput.SUPER,
}
const STICK: float = 0.5


static func read(player: int) -> int:
	var bits: int = 0
	var keys: Dictionary[int, int] = FIRST if player == 0 else SECOND
	for key: int in keys:
		if Input.is_physical_key_pressed(key as Key):
			bits |= keys[key]
	var pads: Array[int] = Input.get_connected_joypads()
	if player < pads.size():
		bits |= _read_pad(pads[player])
	return bits


static func _read_pad(device: int) -> int:
	var bits: int = 0
	for button: int in PAD:
		if Input.is_joy_button_pressed(device, button as JoyButton):
			bits |= PAD[button]
	var x: float = Input.get_joy_axis(device, JOY_AXIS_LEFT_X)
	var y: float = Input.get_joy_axis(device, JOY_AXIS_LEFT_Y)
	if absf(x) > STICK:
		bits |= FightInput.RIGHT if x > 0.0 else FightInput.LEFT
	if absf(y) > STICK:
		bits |= FightInput.DOWN if y > 0.0 else FightInput.UP
	return bits
