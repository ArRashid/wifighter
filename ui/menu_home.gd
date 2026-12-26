class_name MenuHome
extends MenuPage
## The ways to play, one below the other.

var _hint: Label
var _entries: Array[GameButton] = []
## Only there when GitHub has a newer version.
var _update: GameButton
var _quit_asked: float = -9.0


func _ready() -> void:
	var left: VBoxContainer = UiTheme.column(9)
	left.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	left.custom_minimum_size.x = 430
	left.offset_left = 22
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(left)
	var logo: Logo = Logo.new()
	logo.custom_minimum_size = Vector2(430, 212)
	left.add_child(logo)
	_add(left, "Friend Battle", "Fight a friend on the same Wi-Fi.", Sign.WIFI, menu.open_friends, true)
	_add(left, "Solo", "You against a rival. Best of 3.", Sign.FIST, menu.choose_fighters.bind(MatchSetup.Mode.COMPUTER))
	_add(left, "Tournament", "One cup, many rivals.", Sign.CUP, func() -> void: menu.open_dialog(TournamentPanel.new()))
	_entries[-1].badge = "COMING SOON"
	_add(left, "Training", "Learn to fight, or practise freely.", Sign.TARGET, menu.open_training)
	if not OS.has_feature("mobile") or Input.get_connected_joypads().size() > 1:
		_add(left, "Two Players", "Both on this device.", Sign.TWO, menu.choose_fighters.bind(MatchSetup.Mode.TWO_PLAYERS))
	if _entries.size() > 4: # Five ways to play need the room.
		logo.custom_minimum_size.y = 158
		left.add_theme_constant_override("separation", 7)
	_hint = UiTheme.text("", 23)
	_hint.hide()
	left.add_child(_hint)
	var corner: HBoxContainer = UiTheme.row(12)
	corner.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	corner.grow_horizontal = GROW_DIRECTION_BEGIN
	add_child(corner)
	var chip: ProfileChip = ProfileChip.new()
	chip.pressed.connect(func() -> void: menu.open_dialog(ProfilePanel.new()))
	_update = UiTheme.button("", menu.open_update, true)
	_update.custom_minimum_size = Vector2(210, 54)
	_update.font_size = 28
	corner.add_child(_update)
	corner.add_child(chip)
	var small: Array[Array] = [["Moves", func() -> void: menu.open_dialog(MovesPanel.new(MatchSetup.fighters[0]))],
			["Settings", func() -> void: menu.open_dialog(SettingsPanel.new(menu.open_update))]]
	if not OS.has_feature("mobile"):
		small.append(["Quit", get_tree().quit])
	for entry: Array in small:
		var button: GameButton = UiTheme.button(entry[0], entry[1])
		button.custom_minimum_size = Vector2(130, 54)
		button.font_size = 28
		corner.add_child(button)
	UiTheme.enter([logo] + _entries, Vector2(-340, 0), 0.05)
	UiTheme.enter(corner.get_children(), Vector2(0, -90), 0.25)
	focus_first()
	var updater: Updater = Updater.shared(get_tree())
	updater.changed.connect(_show_update.bind(updater))
	updater.check_if_due.call_deferred()
	_show_update(updater)


func _show_update(updater: Updater) -> void:
	_update.visible = updater.state in [Updater.State.AVAILABLE, Updater.State.DOWNLOADING, Updater.State.TESTING, Updater.State.READY]
	if _update.visible:
		_update.text = "Update to %s" % updater.release.version


func _add(to: Container, words: String, hint: String, picture: int, action: Callable, main: bool = false) -> void:
	var button: GameButton = UiTheme.button(words, action, main)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.note = hint
	button.sign_kind = picture
	button.custom_minimum_size.y = 84 if main else 72
	button.font_size = 44 if main else 36
	to.add_child(button)
	_entries.append(button)


func focus_first() -> void:
	if PadFocus.is_wanted():
		_entries[0].grab_focus()


## A phone's back gesture happens by mistake easily, so it has to come twice.
func back() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _quit_asked < 2.5:
		get_tree().quit()
	_quit_asked = now
	_hint.text = "Go back once more to quit."
	_hint.show()
