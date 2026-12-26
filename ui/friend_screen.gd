class_name FriendScreen
extends Control
## Everything before a friend battle: find or host, scan, lobby. Shows one page at a time.

const SCENE: String = "res://ui/friend_screen.tscn"

var link: FriendLink
var page: FriendPage
var page_name: StringName

var _column: VBoxContainer = VBoxContainer.new()
var _message: PanelContainer
var _message_label: Label
var _message_time: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	FriendSettings.load_once()
	link = FriendLink.shared(get_tree())
	link.changed.connect(_on_changed)
	link.match_started.connect(_fight)
	link.ended.connect(_on_ended)
	var frame: SafeFrame = SafeFrame.new()
	add_child(frame)
	_column.add_theme_constant_override("separation", 12)
	frame.add_child(_column)
	# Above the page, which moves down, so that nothing is covered.
	_message = FriendPage.card(UiTheme.RED)
	_message_label = FriendPage.text("", 28)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_child(_message_label)
	_message.hide()
	_column.add_child(_message)
	match link.state:
		FriendLink.State.FIGHT:
			_fight.call_deferred() # The friend was faster than this screen.
			show_page(&"lobby")
		FriendLink.State.LOBBY:
			show_page(&"lobby")
		_:
			show_page(&"find")
			if link.last_reason != "":
				say(link.last_reason)
	link.last_reason = ""


func _process(delta: float) -> void:
	_message_time -= delta
	if _message_time < 0.0:
		_message.hide()


func _draw() -> void:
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)],
			[UiTheme.NIGHT, Color("1a2350"), UiTheme.NIGHT, UiTheme.NIGHT])
	for k: int in 3:
		var x: float = size.x * (0.62 + k * 0.17)
		UiTheme.slab(self, Rect2(x - size.y * 0.35, 0, 90 - k * 22, size.y), Color(UiTheme.RED, 0.16 - k * 0.035), 0.7)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		page.back()


func _input(event: InputEvent) -> void:
	PadFocus.wake(event, page, func() -> void: PadFocus.first_button(page))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		page.back()


func show_page(id: StringName) -> void:
	if page != null:
		_column.remove_child(page)
		page.queue_free()
	page_name = id
	page = _make_page(id)
	page.link = link
	page.screen = self
	page.go.connect(show_page)
	page.size_flags_vertical = SIZE_EXPAND_FILL
	_column.add_child(page)
	UiTheme.enter([page.left, page.right], Vector2(0, 50), 0.0, 0.07)


func _make_page(id: StringName) -> FriendPage:
	match id:
		&"host":
			return FriendHost.new()
		&"scan":
			return FriendScan.new()
		&"lobby":
			return FriendLobby.new()
	return FriendFind.new()


func say(text: String) -> void:
	_message_label.text = text
	_message.show()
	_message_time = 6.0


func join(addresses: PackedStringArray, port: int) -> void:
	_message.hide()
	if link.join(addresses, FriendSettings.player_name, port) != OK:
		say("Could not start the connection.")
	page.refresh()


func leave() -> void:
	FriendSettings.save()
	link.leave()
	ScreenWipe.to(Menu.SCENE)


# After change_scene the old scene still exists for a moment, outside the tree.

func _on_changed() -> void:
	if not is_inside_tree():
		return
	if link.state == FriendLink.State.LOBBY and page_name != &"lobby":
		show_page(&"lobby")
	else:
		page.refresh()


func _on_ended(reason: String) -> void:
	if not is_inside_tree():
		return # The next scene shows link.last_reason.
	link.last_reason = ""
	show_page(&"find")
	say(reason)


func _fight() -> void:
	if not is_inside_tree():
		return # The next scene looks at link.state.
	MatchSetup.mode = MatchSetup.Mode.FRIEND
	MatchSetup.fighters.assign([link.fighters[0], link.fighters[1]])
	VersusCard.open("res://match/fight.tscn", [link.names[0], link.names[1]], "Best of 3")
