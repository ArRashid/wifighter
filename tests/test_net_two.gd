extends TestCase
## Two real Godot processes find each other, join, fight two matches and part, through the
## real screens. Faster than real time, so that it ends soon.

const SPEED: float = 4.0

## Own ports for each run: other copies of the project may be tested on this PC at the same time.
var _port: int = 26000 + (OS.get_process_id() % 9000) * 2


func after_each() -> void:
	FriendLink.shared(tree).leave()
	if tree.current_scene != null:
		tree.current_scene.queue_free()
		tree.current_scene = null
	await tree.process_frame


func test_two_programs_fight() -> void:
	var file: String = ProjectSettings.globalize_path("user://net_two_%d.log" % OS.get_process_id())
	var partner: int = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"--log-file", file, "--script", "tests/net_partner.gd", "--", "join", str(_port), str(SPEED), "2"])
	check(partner > 0, "second program starts")
	var mine: Dictionary = await NetPlayer.new().play(tree, "host", _port, SPEED, 2)
	equal(mine.get("problem"), "", "host")
	await until(func() -> bool: return not OS.is_process_running(partner), "second program ends", 25.0)
	if OS.is_process_running(partner):
		OS.kill(partner)
	var text: String = FileAccess.get_file_as_string(file)
	DirAccess.remove_absolute(file)
	check(not text.contains("ERROR"), "second program had errors:\n" + text)
	var at: int = text.find("NET join ")
	check(at >= 0, "second program says nothing:\n" + text)
	if at < 0 or not failures.is_empty():
		return
	var theirs: Dictionary = JSON.parse_string(text.substr(at + 9).get_slice("\n", 0))
	equal(theirs["problem"], "", "guest")
	equal(theirs["matches"].size(), 2, "matches")
	for k: int in 2:
		var a: Dictionary = mine["matches"][k]
		var b: Dictionary = theirs["matches"][k]
		for key: String in ["tick", "state", "winner"]:
			equal(int(b[key]), int(a[key]), "match %d: %s" % [k, key])
		equal(str(b["big"]), str(JSON.parse_string(JSON.stringify(a["big"]))), "match %d: the same big events" % k)
		equal(a["big"].filter(func(e: Array) -> bool: return e[0] == FightSim.Event.MATCH_WON).size(), 1, "one result")
		print("     match %d: %d ticks, winner %d, host again %d (most %d) waited %d, guest again %d (most %d) waited %d, %d sums, ping %d ms" % [
				k, a["tick"], a["winner"], a["went_back"], a["most"], a["waited"], b["went_back"], b["most"], b["waited"], a["checked"], a["ping"]])
