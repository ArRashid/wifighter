class_name FriendScan
extends FriendPage
## Join with the camera. Android asks for the camera only when this page opens.

var _camera: QrCamera = QrCamera.new()
var _status: Label


func _ready() -> void:
	left.size_flags_stretch_ratio = 0.55
	left.add_child(UiTheme.label("SCAN QR CODE", 58, UiTheme.YELLOW))
	_status = text("Point the camera at the code on your friend's screen.")
	left.add_child(_status)
	left.add_child(space())
	left.add_child(UiTheme.button("Back", back))
	var frame: PanelContainer = card(Color.BLACK)
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(frame)
	frame.add_child(_camera)
	_camera.found.connect(use_code)
	_camera.failed.connect(func(reason: String) -> void: _status.text = reason)
	_camera.start()


## Returns false when the code does not lead to a fight.
func use_code(code: String) -> bool:
	var found: JoinLink = JoinLink.parse(code)
	if found == null:
		_status.text = "This QR code is not from WiFighter."
		return false
	if found.protocol != NetConfig.PROTOCOL:
		_status.text = FriendLink.REASONS["version"]
		return false
	go.emit(&"find")
	screen.join(found.ordered_for(LanScanner.local_addresses()), found.port)
	return true
