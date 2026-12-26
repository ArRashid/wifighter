class_name UpdatePanel
extends Dialog
## Looks for a newer version, downloads it and starts the installation.

var _updater: Updater
var _status: Label
var _notes: Label
var _bar: ProgressBar = ProgressBar.new()
var _main: GameButton


func _init(updater: Updater) -> void:
	super("Update", 760.0, UiTheme.BLUE)
	_updater = updater
	_status = UiTheme.label("", 30)
	_notes = UiTheme.text("", 24)
	for words: Label in [_status, _notes]:
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size.x = 700
		content.add_child(words)
	_notes.max_lines_visible = 9 # The buttons stay on the screen, however long the text is.
	_notes.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 18
	_bar.add_theme_stylebox_override("background", UiTheme.box(UiTheme.NIGHT, 0.0, UiTheme.LINE))
	_bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.BLUE, 0.0))
	content.add_child(_bar)
	var row: HBoxContainer = UiTheme.row()
	content.add_child(row)
	_main = UiTheme.button("", _on_main_pressed, true)
	var back: GameButton = UiTheme.button("Back", close)
	for button: GameButton in [back, _main]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(button)


func _ready() -> void:
	super._ready()
	_updater.changed.connect(_refresh)
	if _updater.state in [Updater.State.IDLE, Updater.State.CURRENT, Updater.State.FAILED]:
		_updater.check(true)
	_refresh()


func _process(_delta: float) -> void:
	if _updater.state == Updater.State.DOWNLOADING:
		_bar.value = _updater.progress()
		_status.text = "Downloading: %d of %d MB" % [roundi(_bar.value * _megabytes()), _megabytes()]


func _on_main_pressed() -> void:
	match _updater.state:
		Updater.State.AVAILABLE:
			_updater.download()
		Updater.State.DOWNLOADING:
			_updater.cancel()
		Updater.State.READY:
			_updater.install()
		Updater.State.FAILED when _updater.release:
			_updater.download()
		_:
			_updater.check(true)


func _refresh() -> void:
	var release: ReleaseInfo = _updater.release
	var texts: Dictionary[Updater.State, Array] = {
		Updater.State.IDLE: ["", "Check now"],
		Updater.State.CHECKING: ["Asking GitHub...", "Check now"],
		Updater.State.CURRENT: ["You have the newest version, %s." % Updater.own_version(), "Check again"],
		Updater.State.AVAILABLE: ["", "Open folder" if Updater.by_folder else "Download"],
		Updater.State.DOWNLOADING: ["Downloading...", "Stop"],
		Updater.State.TESTING: ["Checking the file...", "Install"],
		Updater.State.READY: ["Ready. Android asks before it installs. Your settings stay.", "Install"],
		Updater.State.FAILED: [_updater.problem, "Try again"],
	}
	_status.text = texts[_updater.state][0]
	_main.text = texts[_updater.state][1]
	if _updater.state == Updater.State.AVAILABLE:
		_status.text = "Version %s is here (%d MB). You have %s." % [release.version, _megabytes(), Updater.own_version()]
		if Updater.by_folder:
			_status.text = "Version %s is here. You have %s. Download it from the folder and open it; your level stays. Do not remove this one first." % [release.version, Updater.own_version()]
	elif _updater.state == Updater.State.READY and _updater.problem:
		_status.text = _updater.problem
	_main.disabled = _updater.state in [Updater.State.CHECKING, Updater.State.TESTING]
	_bar.visible = _updater.state in [Updater.State.DOWNLOADING, Updater.State.TESTING]
	_notes.text = release.notes if release and _updater.state != Updater.State.CURRENT else ""
	_notes.visible = _notes.text != ""


func _megabytes() -> int:
	return ceili(_updater.release.size / 1048576.0)
