class_name FriendFind
extends FriendPage
## Fights found on the network, and the other ways in: host, QR code, address.

var scanner: LanScanner
var _list: VBoxContainer = VBoxContainer.new()
var _status: Label
var _name: LineEdit
var _address: LineEdit
var _buttons: Array[Button] = []


func _ready() -> void:
	left.add_child(UiTheme.label("FRIEND BATTLE", 58, UiTheme.YELLOW))
	left.add_child(text("Both devices need the same Wi-Fi, or one uses the other's hotspot. No internet needed."))
	left.add_child(space())
	left.add_child(UiTheme.label("Your name", 24, UiTheme.YELLOW))
	_name = field("Your name", FriendSettings.player_name, NetConfig.MAX_NAME_LENGTH)
	_name.text_changed.connect(func(new: String) -> void: FriendSettings.player_name = NetConfig.clean_name(new))
	left.add_child(_name)
	_add(left, UiTheme.button("Host a fight", _host, true))
	_add(left, UiTheme.button("Scan QR code", func() -> void: go.emit(&"scan")))
	left.add_child(space())
	left.add_child(UiTheme.button("Back", back))
	var plate: PanelContainer = UiTheme.panel(UiTheme.BLUE)
	plate.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(plate)
	var near: VBoxContainer = UiTheme.column(12)
	plate.add_child(near)
	near.add_child(UiTheme.label("FIGHTS NEAR YOU", 42))
	_status = text("")
	near.add_child(_status)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	near.add_child(scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_list)
	near.add_child(text("Not in the list? Type the address shown on the other screen.", 22, Color(1, 1, 1, 0.7)))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	near.add_child(row)
	_address = field("192.168.1.20", FriendSettings.last_address, 15)
	_address.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	_address.text_submitted.connect(func(_text: String) -> void: _join_typed())
	row.add_child(_address)
	_add(row, UiTheme.button("Join", _join_typed))
	scanner = LanScanner.new()
	scanner.hosts_changed.connect(refresh)
	add_child(scanner)
	if scanner.open(FriendSettings.discovery_port) != OK:
		screen.say("Searching does not work here. Use the QR code or the address.")
	refresh()


func _add(parent: Control, button: Button) -> void:
	_buttons.append(button)
	parent.add_child(button)


func refresh() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var joining: bool = link.state == FriendLink.State.JOINING
	for button: Button in _buttons:
		button.disabled = joining
	if joining:
		_status.text = "Connecting..."
	elif scanner.hosts.is_empty():
		_status.text = "Searching... Your friend has to press \"Host a fight\"."
	else:
		_status.text = "Tap a fight to join."
	for host: Dictionary in scanner.hosts.values():
		var note: String = ""
		if not host["fits"]:
			note = ": other game version"
		elif not host["open"]:
			note = ": already fighting"
		var button: Button = UiTheme.button("%s%s" % [host["host"], note], _join.bind(host), true)
		button.custom_minimum_size.y = 76
		button.clip_text = true
		button.disabled = joining or note != ""
		_list.add_child(button)


func back() -> void:
	if link.state == FriendLink.State.JOINING:
		link.leave()
		refresh()
	else:
		screen.leave()


func _host() -> void:
	FriendSettings.save()
	var error: Error = link.host_fight(FriendSettings.player_name, FriendSettings.game_port, FriendSettings.discovery_port)
	if error == OK:
		go.emit(&"host")
	else:
		screen.say("Could not host here. Is WiFighter already open on this device?")


func _join(host: Dictionary) -> void:
	FriendSettings.save()
	screen.join([host["address"]], host["port"])


func _join_typed() -> void:
	var address: String = _address.text.strip_edges().replace(",", ".")
	if not address.is_valid_ip_address() or address.count(".") != 3:
		screen.say("That is not an address. Example: 192.168.1.20")
		return
	FriendSettings.last_address = address
	FriendSettings.save()
	screen.join([address], FriendSettings.game_port)
