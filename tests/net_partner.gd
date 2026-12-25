extends SceneTree
## One device of a friend battle, played by the computer through the real screens. Used by
## test_net_two.gd for the second process; two of them can also be started by hand:
## godot --headless --path . --script tests/net_partner.gd -- <host|join> <port> <speed> <matches> [pictures folder]
## Prints one line "NET <role> <facts as JSON>" at the end.

const PlayerScript: String = "res://tests/net_player.gd"


func _initialize() -> void:
	await process_frame
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var player: RefCounted = load(PlayerScript).new()
	var facts: Dictionary = await player.play(self, words[0], int(words[1]), float(words[2]), int(words[3]),
			words[4] if words.size() > 4 else "")
	print("NET %s %s" % [words[0], JSON.stringify(facts)])
	# Time for the goodbye packets.
	await create_timer(1.0).timeout
	quit(0 if facts.get("problem", "") == "" else 1)
