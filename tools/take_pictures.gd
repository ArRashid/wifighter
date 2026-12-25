extends SceneTree
## Plays scripted scenes and saves pictures, to check the looks without playing.
## godot --path . --script tools/take_pictures.gd -- <folder>

const F: GDScript = preload("res://sim/fight_input.gd")

var _folder: String = ""
var _fight: Fight


func _initialize() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	await process_frame
	change_scene_to_file("res://ui/menu.tscn")
	await _frames(6)
	await _save("menu")
	await _open(MatchSetup.Mode.TWO_PLAYERS)
	await _frames(20)
	await _save("intro")
	await _until_fight()
	_place(800)
	for button: int in [FightInput.PUNCH, FightInput.PUNCH, FightInput.KICK]:
		await _tap(button)
		await _frames(9)
	await _save("combo")
	await _frames(90)
	_place(2600)
	await _tap(FightInput.SPECIAL)
	await _frames(24)
	await _save("mic_drop")
	await _frames(90)
	_place(2600)
	await _tap(0, FightInput.SPECIAL)
	await _frames(26)
	await _save("salt")
	await _frames(100)
	_place(1500)
	await _tap(0, FightInput.SPECIAL | FightInput.LEFT)
	await _frames(17)
	await _save("lathi")
	await _frames(100)
	_place(700)
	await _tap(0, FightInput.SPECIAL | FightInput.DOWN)
	await _frames(5)
	await _tap(FightInput.KICK)
	await _frames(14)
	await _save("charkha")
	await _frames(100)
	_place(1200)
	await _tap(FightInput.SPECIAL | FightInput.RIGHT)
	await _frames(34)
	await _save("jhappi")
	await _frames(120)
	_place(1500)
	_fight.sim.fighters[1].power = 300
	await _tap(0, FightInput.SUPER)
	await _frames(74)
	await _save("dandi_march")
	await _frames(230)
	_place(1500)
	_fight.sim.fighters[0].power = 300
	await _tap(FightInput.SUPER)
	await _frames(96)
	await _save("landing")
	await _frames(120)
	_fight.sim.fighters[0].wins = 1
	_fight.sim.fighters[1].health = 5
	_fight.sim.fighters[1].wins = 0
	_place(800)
	await _tap(FightInput.PUNCH)
	await _frames(110)
	await _save("finish_him")
	await _tap(FightInput.SUPER)
	await _frames(150)
	await _save("note_bandi")
	await _frames(320)
	await _save("result")
	await _open(MatchSetup.Mode.PRACTICE)
	_fight.pad.visible = true
	_fight.practice.show_boxes = true
	_place(800)
	_fight.sim.fighters[0].power = 300
	await _tap(FightInput.KICK)
	await _frames(9)
	await _save("practice")
	quit()


func _open(mode: MatchSetup.Mode) -> void:
	MatchSetup.mode = mode
	change_scene_to_file("res://match/fight.tscn")
	await _frames(3)
	_fight = current_scene as Fight
	_fight.script_input = [0, 0]


func _until_fight() -> void:
	while _fight.sim.phase != FightSim.Phase.FIGHT:
		await physics_frame


func _place(apart: int) -> void:
	_fight.sim.fighters[0].x = -apart / 2
	_fight.sim.fighters[1].x = apart / 2


func _tap(first: int, second: int = 0) -> void:
	_fight.script_input = [first, second]
	await _frames(2)
	_fight.script_input = [0, 0]


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _save(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_folder.path_join(title + ".jpg"), 0.88)
