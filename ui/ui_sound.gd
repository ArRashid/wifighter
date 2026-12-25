class_name UiSound
extends Node
## Sounds of the screens. Lives above the scenes, so a tap is heard to its end.

const FOLDER: String = "res://assets/audio/ui/%s.wav"
const ALL: Array[StringName] = [&"tap", &"move", &"confirm", &"back", &"wipe", &"slam"]

static var _one: UiSound

var _players: Dictionary[StringName, AudioStreamPlayer] = {}


static func play(id: StringName) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if DisplayServer.get_name() == "headless":
		return
	if _one == null:
		_one = UiSound.new()
		tree.root.add_child.call_deferred(_one)
		_one.ready.connect(func() -> void: _one._players[id].play())
	elif _one.is_node_ready():
		_one._players[id].play()


func _ready() -> void:
	for id: StringName in ALL:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.stream = load(FOLDER % id)
		player.bus = SoundSettings.bus(SoundSettings.FIGHT)
		player.volume_db = -9.0 if id == &"move" else -4.0
		add_child(player)
		_players[id] = player
