class_name FriendLobby
extends FriendPage
## Both choose a fighter and press Ready. The host stands on the left, as in the fight.

var _names: Array[Label] = []
var _picks: Array[Label] = []
var _marks: Array[Label] = []
var _pictures: Array[TextureRect] = []
var _choices: Dictionary[StringName, GameButton] = {}
var _ready_button: GameButton
var _line: Label
var _clock: float = 1.0


func _ready() -> void:
	for i: int in 2:
		_add_player([left, right][i], i)
	var mine: VBoxContainer = [left, right][link.me]
	var other: VBoxContainer = [left, right][1 - link.me]
	var row: GridContainer = GridContainer.new()
	row.columns = 2
	row.add_theme_constant_override("h_separation", 14)
	row.add_theme_constant_override("v_separation", 10)
	mine.add_child(row)
	for id: StringName in Fighters.ALL:
		var choice: GameButton = UiTheme.button(Fighters.get_def(id).title, link.choose.bind(id))
		choice.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(choice)
		_choices[id] = choice
	_ready_button = UiTheme.button("Ready", _toggle_ready, true)
	_ready_button.custom_minimum_size.y = 84
	_ready_button.font_size = 50
	mine.add_child(_ready_button)
	_line = text("")
	other.add_child(_line)
	var leave: Button = UiTheme.button("Leave", back)
	leave.custom_minimum_size.y = 84
	other.add_child(leave)
	link.choose(FriendSettings.fighter)
	refresh()


func _add_player(column: VBoxContainer, i: int) -> void:
	var panel: PanelContainer = UiTheme.panel(UiTheme.YELLOW if i == link.me else UiTheme.LINE, 18.0)
	panel.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(panel)
	var inside: HBoxContainer = UiTheme.row(10)
	panel.add_child(inside)
	var words: VBoxContainer = UiTheme.column(2)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var picture: TextureRect = Portraits.rect(link.fighters[i], Portraits.BUST, i == 1)
	picture.size_flags_horizontal = SIZE_EXPAND_FILL
	_pictures.append(picture)
	for part: Control in ([picture, words] if i == 0 else [words, picture]):
		inside.add_child(part)
	for list: Array in [[_names, 32, UiTheme.SOFT], [_picks, 58, Color.WHITE], [_marks, 34, UiTheme.BLUE]]:
		var label: Label = UiTheme.label("", list[1], list[2])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		label.clip_text = true
		words.add_child(label)
		list[0].append(label)


func _process(delta: float) -> void:
	_clock += delta
	if _clock > 0.5:
		_clock = 0.0
		_line.text = describe_line(link)


func refresh() -> void:
	if link.state != FriendLink.State.LOBBY:
		return
	for i: int in 2:
		_names[i].text = link.names[i] + (" (you)" if i == link.me else "")
		_picks[i].text = Fighters.get_def(link.fighters[i]).title.to_upper()
		_pictures[i].texture = Portraits.of(link.fighters[i], Portraits.BUST)
		_marks[i].text = "READY!" if link.ready_marks[i] else "is choosing..."
		if i != link.me and link.friend_away:
			_marks[i].text = "has another app open"
		_marks[i].add_theme_color_override("font_color", UiTheme.YELLOW if link.ready_marks[i] else UiTheme.BLUE)
	for id: StringName in _choices:
		_choices[id].chosen = id == link.fighters[link.me]
		_choices[id].disabled = false
	_ready_button.text = "Wait, not ready" if link.ready_marks[link.me] else "Ready"


static func describe_line(of: FriendLink) -> String:
	var ms: int = of.ping()
	var word: String = "very good"
	if ms > 160 or of.loss() > 0.12:
		word = "weak. Go closer to the Wi-Fi"
	elif ms > 80 or of.loss() > 0.05:
		word = "okay"
	elif ms > 40:
		word = "good"
	return "Connection: %s (%d ms)" % [word, ms]


func _toggle_ready() -> void:
	FriendSettings.fighter = link.fighters[link.me]
	FriendSettings.save()
	link.set_ready(not link.ready_marks[link.me])


func back() -> void:
	link.leave()
	super.back()
