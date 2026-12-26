class_name PlaySettings
extends RefCounted
## Settings of the controls and the picture on this device. Sound has its own: SoundSettings.

const FILE: String = "user://settings.cfg"
## Size of the touch buttons.
const SIZES: Array[float] = [0.85, 1.0, 1.15]
const SIZE_NAMES: Array[String] = ["Small", "Normal", "Large"]
## How much of the fight the touch buttons hide.
const SEE_THROUGH: Array[float] = [1.0, 0.65, 0.38]
const SEE_NAMES: Array[String] = ["Strong", "Light", "Faint"]

static var vibration: bool = true
static var shaking: bool = true
static var button_size: int = 1
static var see_through: int = 0
## Signs in the fight that say when and how to defend.
static var warnings: bool = true
## The stick comes to the thumb; otherwise it stays in its place.
static var stick_follows: bool = true
## Where the player moved touch buttons, see TouchPad.spot(). Empty: all in their usual place.
static var places: Dictionary[int, Vector2] = {}
## Button of the gamepad -> bit of FightInput
static var pad: Dictionary[int, int] = PlayerKeys.PAD.duplicate()
static var look_for_updates: bool = true
## The player agreed to DisclaimerPanel.
static var disclaimer_read: bool = false
## Seconds since 1970; asks GitHub once a day.
static var last_update_check: int = 0
## Tests must not change what the player saved.
static var remember: bool = true

static var _loaded: bool = false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	PadFocus.add_buttons()
	var file: ConfigFile = ConfigFile.new()
	if not remember or file.load(FILE) != OK:
		return # First start: the values above.
	vibration = bool(file.get_value("play", "vibration", true))
	shaking = bool(file.get_value("play", "shaking", true))
	button_size = clampi(int(file.get_value("play", "button_size", 1)), 0, SIZES.size() - 1)
	see_through = clampi(int(file.get_value("play", "see_through", 0)), 0, SEE_THROUGH.size() - 1)
	warnings = bool(file.get_value("play", "warnings", true))
	stick_follows = bool(file.get_value("play", "stick_follows", true))
	places.assign(_whole(file.get_value("play", "places", {}), TYPE_VECTOR2, {}))
	pad.assign(_whole(file.get_value("play", "pad", {}), TYPE_INT, PlayerKeys.PAD))
	if not pad.values().has(FightInput.BLOCK): # Saved before there was a Block button.
		pad[PlayerKeys.RIGHT_TRIGGER] = FightInput.BLOCK
	look_for_updates = bool(file.get_value("update", "look", true))
	disclaimer_read = bool(file.get_value("play", "disclaimer_read", false))
	last_update_check = int(file.get_value("update", "last_check", 0))


## A damaged file must not break the controls.
static func _whole(read: Variant, type: Variant.Type, otherwise: Dictionary) -> Dictionary:
	if read is not Dictionary or (read as Dictionary).is_empty():
		return otherwise
	for key: Variant in read:
		if key is not int or typeof(read[key]) != type:
			return otherwise
	return read


static func save() -> void:
	if not remember:
		return
	var file: ConfigFile = ConfigFile.new()
	file.set_value("play", "vibration", vibration)
	file.set_value("play", "shaking", shaking)
	file.set_value("play", "button_size", button_size)
	file.set_value("play", "see_through", see_through)
	file.set_value("play", "warnings", warnings)
	file.set_value("play", "stick_follows", stick_follows)
	file.set_value("play", "places", Dictionary(places))
	file.set_value("play", "pad", Dictionary(pad))
	file.set_value("play", "disclaimer_read", disclaimer_read)
	file.set_value("update", "look", look_for_updates)
	file.set_value("update", "last_check", last_update_check)
	if file.save(FILE) != OK:
		push_warning("The settings could not be saved.")
