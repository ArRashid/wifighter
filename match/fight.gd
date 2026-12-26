class_name Fight
extends Node
## Runs one match: collects inputs, steps the rules 60 times a second, shows the result.
## In a friend battle the FriendLink steps them, because it may have to go back and play
## ticks again; this scene only gets each event once.

## The winner is seen and heard this long before the result covers him.
const RESULT_AFTER: float = 2.2
const VOICES: String = "res://match/voices.gd"

var sim: FightSim
var world: FightWorld
var hud: Hud
var pad: TouchPad
var practice: PracticePanel
## Only while learning to fight.
var lesson: Lesson
var dummy: Dummy = Dummy.new()
## Only in the mode against the computer.
var computer: Computer
## Only in a friend battle.
var link: FriendLink
## The fighter of the person at this device; the guest of a friend battle has the second one.
var own: int = 0
## Tests and pictures put inputs here instead of using the keyboard: [first, second]
var script_input: Array[int] = []

var _sounds: Sounds = Sounds.new()
## Null until match/voices.gd exists.
var _voices: Node
## Settings or moves over the pause.
var _above: Dialog
## Pause, question or result; while one is open this device's player does not fight.
var _result: Dialog
var _again_button: GameButton
var _result_soon: Tween
## The card with both names still covers the picture; nothing happens until it is gone.
var _held: bool = false
var _hits: Array[int] = [0, 0]
var _blocks: Array[int] = [0, 0]
var _combos: Array[int] = [0, 0]
var _line: Label
var _game: NetMatch
var _panel: FriendPanel
var _pause: GameButton
var _has_touch: bool = false
## The camera is close to a fighter because of a Super.
var _super_close: bool = false
var _screen: CanvasLayer = CanvasLayer.new()


func _ready() -> void:
	add_child(_sounds)
	if ResourceLoader.exists(VOICES):
		_voices = (load(VOICES) as GDScript).new()
		add_child(_voices)
	add_child(_screen)
	PlaySettings.load_once()
	_open_match()


func _open_match() -> void:
	if MatchSetup.mode == MatchSetup.Mode.FRIEND:
		_open_friend_battle()
	else:
		sim = FightSim.new(MatchSetup.fighters[0], MatchSetup.fighters[1], MatchSetup.mode == MatchSetup.Mode.PRACTICE)
	if MatchSetup.mode == MatchSetup.Mode.COMPUTER:
		computer = Computer.new(MatchSetup.level)
	world = FightWorld.new()
	add_child(world)
	world.setup(sim)
	hud = Hud.new()
	hud.sim = sim
	hud.camera = world.camera
	for def: FighterDef in sim.defs:
		hud.names.append(def.title)
	if link != null:
		hud.tags.assign([link.names[0], link.names[1]])
		hud.tags[own] = "You"
	elif computer != null:
		hud.tags = ["", Computer.NAMES[MatchSetup.level]]
	hud.helped.assign([0, 1] if MatchSetup.mode == MatchSetup.Mode.TWO_PLAYERS else [own])
	Profile.begin()
	_screen.add_child(hud)
	pad = TouchPad.new()
	_has_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	pad.visible = _has_touch and not PadFocus.by_pad
	PlayerKeys.mute()
	Input.joy_connection_changed.connect(_on_gamepad)
	_screen.add_child(pad)
	if sim.practice:
		practice = PracticePanel.new()
		practice.sim = sim
		practice.dummy = dummy
		practice.camera = world.camera
		practice.restart_wanted.connect(_to_middle)
		_screen.add_child(practice)
		if MatchSetup.lesson:
			_open_lesson()
	if link != null:
		_panel = FriendPanel.new()
		_panel.link = link
		_panel.game = _game
		_panel.camera = world.camera
		_screen.add_child(_panel)
	_add_top_buttons()
	if _voices != null:
		_voices.call(&"reset")
	if VersusCard.current != null:
		_held = true
		await VersusCard.current.over
		_held = false
	if link != null:
		link.begin_playing()
	if not sim.practice:
		# The first round began when the rules were made, before any step.
		for event: Array in sim.events.duplicate():
			_react(event)


func _open_lesson() -> void:
	practice.quiet = true
	lesson = Lesson.new()
	hud.help_top = 300.0
	lesson.sim = sim
	lesson.dummy = dummy
	lesson.done.connect(_on_lesson_done, CONNECT_DEFERRED)
	_screen.add_child(lesson)


func _on_lesson_done() -> void:
	var gain: Dictionary = Profile.finish_lesson()
	lesson.hide()
	_ask("Ready to fight!", [["Fight Solo", _solo_after_lesson], ["Once more", _again], ["Menu", _leave]],
			"Punch, block, grab: each one beats another. Now try it for real.")
	_result.content.add_child(ProgressStrip.new(gain))
	_result.content.move_child(_result.content.get_child(-1), 2)


func _solo_after_lesson() -> void:
	MatchSetup.lesson = false
	MatchSetup.mode = MatchSetup.Mode.COMPUTER
	MatchSetup.level = Computer.Level.EASY
	_again()


func _open_friend_battle() -> void:
	link = FriendLink.shared(get_tree())
	link.match_started.connect(_on_friend_rematch)
	link.ended.connect(_on_friend_gone)
	link.changed.connect(_show_friend_ready)
	own = link.me
	_game = link.current
	if _game == null:
		# The friend left while this scene was loading; there is still something to look at.
		_game = NetMatch.new(link.fighters[0], link.fighters[1], own)
		_on_friend_gone.call_deferred(link.last_reason)
	sim = _game.sim


func _add_top_buttons() -> void:
	var row: HBoxContainer = UiTheme.row(12)
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	row.position.y = 100
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_screen.add_child(row)
	if link != null:
		row.add_child(UiTheme.button("Leave", _ask_to_leave))
		_line = UiTheme.label("", 24)
		_line.add_theme_constant_override("outline_size", 8)
		_line.add_theme_color_override("font_outline_color", Toon.INK)
		row.add_child(_line)
	else:
		_pause = UiTheme.button("", _toggle_pause)
		_pause.icon = preload("res://assets/ui/icon_pause.png")
		_pause.expand_icon = true
		_pause.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pause.custom_minimum_size.x = 76
		row.add_child(_pause)
		if sim.practice:
			row.add_child(UiTheme.button("Next step", func() -> void: lesson.skip()) if lesson != null else UiTheme.button("Tools", _toggle_tools))
	for child: Node in row.find_children("*", "Button", true, false):
		(child as GameButton).custom_minimum_size.y = 46
		(child as GameButton).font_size = 26
		(child as GameButton).focus_mode = Control.FOCUS_NONE # The keys belong to the fight.
		(child as GameButton).modulate.a = 0.85


func _toggle_tools() -> void:
	practice.toggle()


## Notes every press at once, and changes between touch buttons and gamepad by itself.
func _input(event: InputEvent) -> void:
	PadFocus.watch(event)
	if _has_touch and (event is InputEventScreenTouch or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		pad.visible = not PadFocus.by_pad
	if event.is_action_pressed(&"ui_cancel") and event is InputEventJoypadButton and _result != null and _above == null:
		_go_back() # B closes the pause; in the fight it is an attack.
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.is_pressed() and event.button_index == JOY_BUTTON_START:
		_go_back()
		get_viewport().set_input_as_handled()
	elif _result == null:
		PlayerKeys.note(event)


func _on_gamepad(_device: int, connected: bool) -> void:
	if not connected and PadFocus.by_pad:
		PadFocus.by_pad = false
		pad.visible = _has_touch
		if link == null and _result == null and sim.phase != FightSim.Phase.MATCH_END:
			_toggle_pause()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		_go_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED and _pause != null and _result == null \
			and sim.phase != FightSim.Phase.MATCH_END:
		_toggle_pause()


func _go_back() -> void:
	if _above != null:
		_above.go_back()
	elif link != null:
		_ask_to_leave()
	elif sim.phase != FightSim.Phase.MATCH_END:
		_toggle_pause()


func _physics_process(_delta: float) -> void:
	if _held:
		return
	if link != null:
		_step_with_friend()
		return
	if _result != null:
		return
	PlayerKeys.two_players = MatchSetup.mode == MatchSetup.Mode.TWO_PLAYERS \
			or (sim.practice and dummy.task == Dummy.Task.SECOND_PLAYER)
	var first: int = PlayerKeys.read(0) | pad.take()
	var second: int = _second_input()
	if not script_input.is_empty():
		first = script_input[0]
		second = script_input[1]
	sim.step(first, second)
	for event: Array in sim.events:
		_react(event)
	if practice != null:
		practice.watch(first)
	if lesson != null:
		lesson.watch(first)


## Goes on behind every question and result: the friend may still need inputs from here.
func _step_with_friend() -> void:
	PlayerKeys.two_players = false
	var bits: int = PlayerKeys.read(0) | pad.take() if _result == null else 0
	if not script_input.is_empty():
		bits = script_input[0]
	for event: Array in link.play(bits):
		_react(event)


func _second_input() -> int:
	if computer != null:
		return computer.input(sim)
	return dummy.input(sim) if sim.practice else PlayerKeys.read(1)


func _process(delta: float) -> void:
	world.show_state(sim, delta)
	_sounds.watch(sim)
	pad.modulate.a = move_toward(pad.modulate.a, _pad_strength(), delta * 6.0)
	pad.super_ready = sim.super_ready(own) or sim.phase == FightSim.Phase.FINISH
	pad.super_part = 0.0
	for k: int in 3:
		pad.super_part += 1.0 / 3.0 if sim.fighters[own].is_used(k) else sim.fighters[own].bar(k) / 3.0 / FightSim.BAR_FULL
	_show_hints()
	pad.wanted = hud.answer(own) if hud.answer(own) != 0 or lesson == null else lesson.wanted()
	if _line != null:
		_line.text = "%d ms" % link.ping()
		_panel.quiet = _result != null


## Out of the way in the close-ups, when no button counts anyway.
func _pad_strength() -> float:
	if _result != null or sim.phase not in [FightSim.Phase.FIGHT, FightSim.Phase.FINISH]:
		return 0.0
	_super_close = _super_close and sim.freeze > 0
	return 0.15 if _super_close else 1.0


## The name of the power under the thumb changes with the stick.
func _show_hints() -> void:
	if not pad.visible:
		return
	var held: int = pad.bits & FightInput.WAYS
	var moves: Dictionary = sim.defs[own].moves
	var special: Move.Id = sim.special_of(own, held)
	var bar: int = sim.defs[own].bar_of(special)
	pad.special_part = 1.0 if bar < 0 else sim.fighters[own].bar(bar) / float(FightSim.BAR_FULL)
	pad.special_color = Color.TRANSPARENT if bar < 0 else Hud.BAR_COLORS[bar]
	pad.hints[FightInput.SPECIAL] = moves[special].title
	pad.hints[FightInput.SUPER] = moves[Move.Id.SUPER].title if sim.phase == FightSim.Phase.FIGHT else ""


## Shakes the hand of the one who is hit, and a little the one who hits.
func _feel(event: Array) -> void:
	var who: int = event[1]
	match event[0]:
		FightSim.Event.HIT:
			var felt: Array = Haptics.HITS[clampi(event[4], 0, Haptics.HITS.size() - 1)]
			_shake_hand(1 - who, felt[0], felt[1])
			_shake_hand(who, felt[0] * 0.4, felt[1] * 0.6)
		FightSim.Event.BLOCK:
			_shake_hand(1 - who, 0.15, 0.04)
		FightSim.Event.THROW, FightSim.Event.COUNTER:
			_shake_hand(1 - who, 0.8, 0.18)
			_shake_hand(who, 0.4, 0.1)
		FightSim.Event.KNOCK_OUT:
			for i: int in 2:
				_shake_hand(i, 1.0, 0.4)


func _shake_hand(fighter: int, strength: float, seconds: float) -> void:
	if MatchSetup.mode == MatchSetup.Mode.TWO_PLAYERS:
		Haptics.feel(fighter, strength, seconds)
	elif fighter == own:
		Haptics.feel(0, strength, seconds)


func _react(event: Array) -> void:
	_count(event)
	Profile.note(event, own, sim)
	hud.on_event(event)
	world.react(sim, event)
	if _voices != null:
		_voices.call(&"on_event", sim, event)
	_sounds.on_event(event)
	_feel(event)
	_super_close = _super_close or event[0] == FightSim.Event.SUPER
	match event[0]:
		FightSim.Event.HIT:
			_shake([0.03, 0.015, 0.02, 0.045, 0.08, 0.11][event[4]])
		FightSim.Event.THROW, FightSim.Event.COUNTER:
			_shake(0.07)
		FightSim.Event.ARMOR:
			_shake(0.03)
		FightSim.Event.KNOCK_OUT:
			_shake(0.12)
		FightSim.Event.MATCH_WON:
			if link != null:
				_show_soon(_show_friend_result.bind(event[1]))
				return
			_show_soon(_show_own_result.bind(event[1]))


func _shake(strength: float) -> void:
	if PlaySettings.shaking:
		world.shake(strength)


## For the table after the match.
func _count(event: Array) -> void:
	var who: int = event[1]
	match event[0]:
		FightSim.Event.HIT, FightSim.Event.THROW, FightSim.Event.COUNTER:
			_hits[who] += 1
			_combos[who] = maxi(_combos[who], sim.fighters[1 - who].combo)
		FightSim.Event.BLOCK:
			_blocks[1 - who] += 1


func _facts() -> Array[Array]:
	return [["Rounds", sim.fighters[0].wins, sim.fighters[1].wins], ["Hits", _hits[0], _hits[1]],
			["Longest combo", _combos[0], _combos[1]], ["Blocked", _blocks[0], _blocks[1]]]


func _show_soon(action: Callable) -> void:
	_result_soon = create_tween()
	_result_soon.tween_interval(RESULT_AFTER)
	_result_soon.tween_callback(action)


func _winner_id(winner: int) -> StringName:
	return &"" if winner == 2 else sim.defs[winner].id


## Two people at one device have no common profile.
func _progress(winner: int) -> Dictionary:
	if MatchSetup.mode not in [MatchSetup.Mode.COMPUTER, MatchSetup.Mode.FRIEND]:
		return {}
	return Profile.finish(winner, own, sim.defs[own].id, link != null, MatchSetup.level)


func _show_own_result(winner: int) -> void:
	var text: String = "DRAW!" if winner == 2 else hud.names[winner].to_upper() + " JEET GAYE!"
	_open(ResultCard.new(text, _winner_id(winner), hud.names, _facts(),
			[["Play again", _again], ["Change fighters", _choose_again], ["Menu", _leave]], "", _progress(winner)))


# --- Friend battle ----------------------------------------------------------

func _show_friend_result(winner: int) -> void:
	_close_result()
	var text: String = "DRAW!" if winner == 2 else link.names[winner].to_upper() + " JEET GAYE!"
	var card: ResultCard = ResultCard.new(text, _winner_id(winner), hud.tags, _facts(),
			[["Play again", _toggle_again], ["Lobby", _to_lobby], ["Leave", _leave_friend]], " ", _progress(winner))
	_open(card)
	_again_button = card.buttons[0]
	_line.get_parent().hide() # Its Leave button would be there twice.
	_show_friend_ready()


func _toggle_again() -> void:
	link.set_ready(not link.ready_marks[own])


func _show_friend_ready() -> void:
	if _again_button == null or not is_inside_tree() or link.state != FriendLink.State.LOBBY:
		return
	_again_button.text = "Waiting for %s..." % link.friend_name() if link.ready_marks[own] else "Play again"
	(_result as ResultCard).note.text = "%s wants to play again!" % link.friend_name() if link.ready_marks[1 - own] else " "


func _to_lobby() -> void:
	link.set_ready(false)
	get_tree().change_scene_to_file(FriendScreen.SCENE)


## There is no pause with a friend: the fight goes on behind the question.
func _ask_to_leave() -> void:
	if _again_button != null or link.state == FriendLink.State.OFF:
		return
	if _result != null:
		_close_result()
	else:
		_ask("Leave?", [["Keep fighting", _close_result], ["Leave", _leave_friend]], "The fight goes on meanwhile!")


func _leave_friend() -> void:
	link.leave()
	get_tree().change_scene_to_file(FriendScreen.SCENE)


func _on_friend_rematch() -> void:
	# After "Lobby" was pressed this scene still exists for a moment; the lobby goes on.
	if is_inside_tree():
		_again()


func _on_friend_gone(reason: String) -> void:
	if not is_inside_tree():
		return
	_close_result()
	link.last_reason = ""
	_line.get_parent().hide()
	_ask("Fight over", [["Friend Battle", _leave_friend], ["Menu", _leave]], reason)


func _close_result() -> void:
	if _result_soon != null:
		_result_soon.kill()
	if _result != null:
		_result.queue_free()
	_result = null
	_above = null
	PlayerKeys.mute()
	pad.release_all()
	_again_button = null


func _toggle_pause() -> void:
	if _result == null and not _held:
		_ask("Pause", [["Continue", _toggle_pause], ["Moves", _show_moves], ["Settings", _show_settings],
				["Change fighters", _choose_again], ["Menu", _leave]])
	elif sim.phase != FightSim.Phase.MATCH_END:
		_close_result()


func _show_moves() -> void:
	_open_above(MovesPanel.new(sim.defs[own].id))


func _show_settings() -> void:
	_open_above(SettingsPanel.new())


## The pause stays open under it.
func _open_above(dialog: Dialog) -> void:
	_result.hide()
	_above = dialog
	dialog.closed.connect(func() -> void:
		_above = null
		if _result != null:
			_result.show()
			_result.focus_first())
	_screen.add_child(dialog)


func _ask(title: String, actions: Array[Array], note: String = "") -> void:
	var dialog: Dialog = Dialog.new(title, 460.0)
	dialog.closes = false # The back key is handled here, see _go_back.
	if note != "":
		var words: Label = UiTheme.text(note, 25)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dialog.content.add_child(words)
	for entry: Array in actions:
		dialog.content.add_child(UiTheme.button(entry[0], entry[1], entry == actions[0]))
	_open(dialog)


func _open(dialog: Dialog) -> void:
	pad.release_all()
	_result = dialog
	_screen.add_child(dialog)


func _to_middle() -> void:
	for i: int in 2:
		sim.fighters[i].x = -750 if i == 0 else 750


func _again() -> void:
	if link != null:
		get_tree().reload_current_scene() # At once: the friend's phone does the same.
	else:
		ScreenWipe.to("res://match/fight.tscn")


func _choose_again() -> void:
	Menu.open_choice = true
	_leave()


func _leave() -> void:
	ScreenWipe.to(Menu.SCENE)
