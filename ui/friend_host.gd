class_name FriendHost
extends FriendPage
## Waiting for a friend: name, address and QR code. Also notices a friend who hosts as well.

var scanner: LanScanner
var _hint: Label
var _addresses_label: Label
var _others: VBoxContainer = VBoxContainer.new()
var _code: TextureRect = TextureRect.new()
var _panel: PanelContainer
var _addresses: PackedStringArray = []
var _clock: float = 0.0


func _ready() -> void:
	left.add_child(UiTheme.label("WAITING FOR YOUR FRIEND", 58, UiTheme.YELLOW))
	_hint = text("")
	left.add_child(_hint)
	_addresses_label = text("", 26, UiTheme.BLUE)
	left.add_child(_addresses_label)
	_others.add_theme_constant_override("separation", 10)
	left.add_child(_others)
	left.add_child(space())
	left.add_child(UiTheme.button("Back", back))
	_panel = card(Color.WHITE)
	_panel.size_flags_horizontal = SIZE_SHRINK_CENTER
	right.add_child(_panel)
	_code.custom_minimum_size = Vector2(400, 400)
	_code.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_code.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_code.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.add_child(_code)
	var below: Label = text("Or scan this: Friend battle, then Scan QR code.")
	below.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(below)
	scanner = LanScanner.new()
	scanner.own_token = link.token
	scanner.hosts_changed.connect(refresh)
	add_child(scanner)
	scanner.open(FriendSettings.discovery_port)
	refresh()


func _process(delta: float) -> void:
	_clock += delta
	if _clock > 2.0:
		_clock = 0.0
		if LanScanner.local_addresses() != _addresses:
			refresh() # Wi-Fi or hotspot was switched on meanwhile.


func refresh() -> void:
	_addresses = LanScanner.local_addresses()
	var data: String = JoinLink.build(_addresses, link.port)
	_code.texture = ImageTexture.create_from_image(QrEncoder.image(data)) if data else null
	_panel.visible = data != ""
	if _addresses.is_empty():
		_hint.text = "No network found. Connect to Wi-Fi or switch on your hotspot."
		_addresses_label.text = ""
	else:
		_hint.text = "Your friend opens Friend battle and taps \"%s\"." % link.names[0]
		if link.hidden:
			_hint.text = "Your friend cannot find this fight in the list. Use the QR code or the address."
		_addresses_label.text = "Address: %s" % " or ".join(_addresses)
	_show_other_hosts()


## Both pressed Host. Only one of them gets the button, so they cannot swap places for ever.
func _show_other_hosts() -> void:
	for child: Node in _others.get_children():
		_others.remove_child(child)
		child.queue_free()
	for token: int in scanner.hosts:
		var host: Dictionary = scanner.hosts[token]
		if not host["open"] or not host["fits"]:
			continue
		if link.token > token:
			_others.add_child(text("%s is hosting too:" % host["host"]))
			var button: Button = UiTheme.button("Join %s" % host["host"], _join.bind(host), true)
			button.clip_text = true
			_others.add_child(button)
		else:
			_others.add_child(text("%s is hosting too and can join you with one tap." % host["host"]))


func _join(host: Dictionary) -> void:
	go.emit(&"find")
	screen.join([host["address"]], host["port"])


func back() -> void:
	link.leave()
	super.back()
