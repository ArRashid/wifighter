class_name ScreenWipe
extends CanvasLayer
## Slanted bars cover the picture while the next scene loads, then run on.

const COVER: float = 0.26

static var _running: bool = false

var _part: float = 0.0
var _leaving: bool = false
var _cover: Control = Control.new()


static func to(path: String) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if DisplayServer.get_name() == "headless":
		tree.change_scene_to_file(path) # Nobody watches.
		return
	if _running:
		return
	_running = true
	var wipe: ScreenWipe = ScreenWipe.new()
	tree.root.add_child(wipe)
	UiSound.play(&"wipe")
	var tween: Tween = wipe.create_tween()
	tween.tween_method(wipe._show, 0.0, 1.0, COVER)
	tween.tween_callback(func() -> void: tree.change_scene_to_file(path))
	# Two frames for the new scene to stand, so the loading pause stays hidden.
	tween.tween_interval(0.08)
	tween.tween_callback(func() -> void: wipe._leaving = true)
	tween.tween_method(wipe._show, 0.0, 1.0, COVER)
	tween.tween_callback(func() -> void:
		_running = false
		wipe.queue_free())


func _init() -> void:
	layer = 100
	_cover.draw.connect(_paint)
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	add_child(_cover)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _show(part: float) -> void:
	_part = part
	_cover.queue_redraw()


func _paint() -> void:
	var size: Vector2 = _cover.size
	var lean: float = size.y * 0.35
	var way: float = size.x + lean * 2.0 + 160.0
	# Each colour runs a little behind the one before.
	for k: int in 3:
		var at: float = clampf(_part * 1.3 - k * 0.15, 0.0, 1.0) * way
		var from: float = -lean if not _leaving else -lean + at
		var until: float = -lean + at if not _leaving else size.x + lean + 160.0
		if _leaving:
			from = -lean + clampf(_part * 1.3 - (2 - k) * 0.15, 0.0, 1.0) * way
		var color: Color = [UiTheme.YELLOW, UiTheme.RED, UiTheme.NIGHT][k]
		if until > from:
			_cover.draw_colored_polygon(PackedVector2Array([Vector2(from + lean, 0), Vector2(until + lean, 0),
					Vector2(until - lean, size.y), Vector2(from - lean, size.y)]), color)
