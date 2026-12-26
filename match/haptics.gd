class_name Haptics
extends RefCounted
## Lets the phone and the gamepads shake with the fight.

## Rank of a hit -> [strength 0 to 1, seconds]
const HITS: Array[Array] = [[0.35, 0.06], [0.2, 0.04], [0.25, 0.05], [0.45, 0.08], [0.7, 0.14], [1.0, 0.3]]


## Player 0 is the one who holds this device.
static func feel(player: int, strength: float, seconds: float) -> void:
	if not PlaySettings.vibration:
		return
	for device: int in PlayerKeys.pads_of(player):
		Input.start_joy_vibration(device, strength * 0.7, strength, seconds)
	if player == 0 and not PadFocus.by_pad:
		Input.vibrate_handheld(int(seconds * 350.0), strength)
