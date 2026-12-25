class_name FriendSettings
extends RefCounted
## What the friend screen remembers on this device.

const FILE: String = "user://friend.cfg"

static var player_name: String = ""
static var last_address: String = ""
static var fighter: StringName = Fighters.MODI
## Tests use other ports, so that several can run at once.
static var game_port: int = NetConfig.GAME_PORT
static var discovery_port: int = NetConfig.DISCOVERY_PORT
## Tests must not change what the player saved.
static var remember: bool = true


static func load_once() -> void:
	if player_name != "":
		return
	var file: ConfigFile = ConfigFile.new()
	if remember:
		file.load(FILE) # Missing on the first start; the defaults below apply.
	var phone: String = OS.get_model_name() if OS.has_feature("mobile") else "Player"
	player_name = NetConfig.clean_name(str(file.get_value("friend", "name", phone)))
	last_address = str(file.get_value("friend", "address", ""))
	var saved: StringName = StringName(str(file.get_value("friend", "fighter", Fighters.MODI)))
	fighter = saved if Fighters.ALL.has(saved) else Fighters.MODI


static func save() -> void:
	if not remember:
		return
	var file: ConfigFile = ConfigFile.new()
	file.set_value("friend", "name", player_name)
	file.set_value("friend", "address", last_address)
	file.set_value("friend", "fighter", String(fighter))
	if file.save(FILE) != OK:
		push_warning("The friend settings could not be saved.")
