class_name PlaySettings
extends RefCounted
## Settings of the controls and the picture on this device. Sound has its own: SoundSettings.

const FILE: String = "user://settings.cfg"
## Size of the touch buttons.
const SIZES: Array[float] = [0.85, 1.0, 1.15]
const SIZE_NAMES: Array[String] = ["Small", "Normal", "Large"]

static var vibration: bool = true
static var shaking: bool = true
static var button_size: int = 1
static var look_for_updates: bool = true
## Seconds since 1970; asks GitHub once a day.
static var last_update_check: int = 0
## Tests must not change what the player saved.
static var remember: bool = true

static var _loaded: bool = false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	var file: ConfigFile = ConfigFile.new()
	if not remember or file.load(FILE) != OK:
		return # First start: the values above.
	vibration = bool(file.get_value("play", "vibration", true))
	shaking = bool(file.get_value("play", "shaking", true))
	button_size = clampi(int(file.get_value("play", "button_size", 1)), 0, SIZES.size() - 1)
	look_for_updates = bool(file.get_value("update", "look", true))
	last_update_check = int(file.get_value("update", "last_check", 0))


static func save() -> void:
	if not remember:
		return
	var file: ConfigFile = ConfigFile.new()
	file.set_value("play", "vibration", vibration)
	file.set_value("play", "shaking", shaking)
	file.set_value("play", "button_size", button_size)
	file.set_value("update", "look", look_for_updates)
	file.set_value("update", "last_check", last_update_check)
	if file.save(FILE) != OK:
		push_warning("The settings could not be saved.")
