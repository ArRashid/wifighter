class_name VersusCard
extends CanvasLayer
## "Modi Ji VS Gandhi Ji" while the fight loads behind it. The fight waits for `over`.

signal over

const SLIDE: float = 0.38
const HOLD: float = 1.5

## The card on the screen now, or null.
static var current: VersusCard

var _names: Array[String] = []
var _note: String = ""
var _split: Control = Control.new()
var _part: float = 0.0


## `names` are written above the fighters: players of a friend battle, or who is the computer.
static func open(path: String, names: Array[String], note: String) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if DisplayServer.get_name() == "headless":
		tree.change_scene_to_file(path) # Nobody watches.
		return
	if current != null:
		return
	current = VersusCard.new()
	current._names = names
	current._note = note
	tree.root.add_child(current)
	current._run(path)


func _init() -> void:
	layer = 90


func _run(path: String) -> void:
	UiSound.play(&"wipe")
	await get_tree().create_timer(SLIDE + 0.25).timeout
	get_tree().change_scene_to_file(path)
	await get_tree().create_timer(HOLD).timeout
	current = null
	over.emit()
	var tween: Tween = create_tween()
	tween.tween_method(_show, 1.0, 0.0, 0.25)
	tween.tween_callback(queue_free)


func _ready() -> void:
	_split.mouse_filter = Control.MOUSE_FILTER_STOP
	_split.draw.connect(_paint)
	add_child(_split)
	_split.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	create_tween().tween_method(_show, 0.0, 1.0, SLIDE).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var screen: Vector2 = _split.size
	for i: int in 2:
		_add_side(i, screen)
	var versus: Label = UiTheme.label("VS", 210, UiTheme.YELLOW, UiTheme.TITLE)
	versus.add_theme_constant_override("outline_size", 36)
	versus.add_theme_color_override("font_outline_color", UiTheme.NIGHT)
	_place(versus, Rect2(screen.x / 2.0 - 220, screen.y / 2.0 - 140, 440, 260))
	UiTheme.slam(versus, SLIDE, 4.0)
	get_tree().create_timer(SLIDE + 0.12).timeout.connect(func() -> void: UiSound.play(&"slam"))
	if _note != "":
		var note: Label = UiTheme.label(_note.to_upper(), 34)
		_place(note, Rect2(screen.x / 2.0 - 300, screen.y - 66, 600, 48))
		UiTheme.enter([note], Vector2(0, 60), SLIDE)


func _add_side(i: int, screen: Vector2) -> void:
	var id: StringName = MatchSetup.fighters[i]
	var way: float = -1.0 if i == 0 else 1.0
	var picture: TextureRect = Portraits.rect(id, Portraits.BUST, i == 1)
	var tall: float = screen.y * 0.86 * Portraits.BUST_ZOOM[id]
	picture.size = Vector2(tall * picture.texture.get_width() / picture.texture.get_height(), tall)
	picture.position = Vector2(screen.x * (0.24 if i == 0 else 0.76) - picture.size.x / 2.0, screen.y - tall + 12)
	picture.position.x = clampf(picture.position.x, 0.0, screen.x - picture.size.x)
	_split.add_child(picture)
	UiTheme.enter([picture], Vector2(way * 700.0, 0), 0.05)
	var title: Label = UiTheme.label(Fighters.get_def(id).title.to_upper(), 104)
	title.add_theme_constant_override("outline_size", 22)
	title.add_theme_color_override("font_outline_color", UiTheme.NIGHT)
	_place(title, Rect2(screen.x * (0.0 if i == 0 else 0.5) + 30, screen.y - 190, screen.x / 2.0 - 60, 120),
			HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
	var who: Label = UiTheme.label(_names[i].to_upper(), 40, Color.WHITE)
	who.add_theme_constant_override("outline_size", 12)
	who.add_theme_color_override("font_outline_color", UiTheme.NIGHT)
	_place(who, Rect2(screen.x * (0.0 if i == 0 else 0.5) + 36, 22, screen.x / 2.0 - 72, 50),
			HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
	UiTheme.enter([title, who], Vector2(way * 500.0, 0), 0.12)


func _place(label: Label, at: Rect2, side: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	label.horizontal_alignment = side
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = side != HORIZONTAL_ALIGNMENT_CENTER
	label.position = at.position
	label.size = at.size
	_split.add_child(label)


func _show(part: float) -> void:
	_part = part
	_split.queue_redraw()
	if current == null:
		_split.modulate.a = part


## Two halves meet on a slanted line in the middle.
func _paint() -> void:
	var size: Vector2 = _split.size
	var lean: float = size.y * 0.16
	var middle: float = size.x / 2.0
	for i: int in 2:
		var away: float = (1.0 - _part) * (middle + lean) * (-1.0 if i == 0 else 1.0)
		var outer: float = -lean if i == 0 else size.x + lean
		var color: Color = Portraits.COLORS[MatchSetup.fighters[i]]
		if i == 1 and MatchSetup.fighters[0] == MatchSetup.fighters[1]:
			color = UiTheme.BLUE
		var corners: PackedVector2Array = [Vector2(outer + away, 0), Vector2(middle + lean + away, 0),
				Vector2(middle - lean + away, size.y), Vector2(outer + away, size.y)]
		_split.draw_polygon(corners, PackedColorArray([color, color, color.darkened(0.65), color.darkened(0.65)]))
		# Speed lines
		for k: int in 9:
			var y: float = size.y * (0.06 + k * 0.105)
			var x: float = lerpf(outer, middle, 0.1 + 0.08 * (k * 5 % 7)) + away
			_split.draw_line(Vector2(x, y), Vector2(x + 190.0, y), Color(1, 1, 1, 0.1), 5.0)
	if _part > 0.98:
		_split.draw_line(Vector2(middle + lean, 0), Vector2(middle - lean, size.y), UiTheme.NIGHT, 20.0)
		_split.draw_line(Vector2(middle + lean, 0), Vector2(middle - lean, size.y), Color.WHITE, 8.0)
