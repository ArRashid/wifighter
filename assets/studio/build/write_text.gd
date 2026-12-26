extends SceneTree
## Draws all words of the studio into text.png: red holds the letters, green a soft glow around them,
## blue the parts of the channel's sign that are painted in the second colour.
## godot --path <project> --script <this file> -- <Khand-Bold.ttf> <text.png>

const SIZE: int = 1024
const HEADLINES: Array[String] = [
	"MAHA-SANGRAM LIVE", "DESH JAANNA CHAHTA HAI: KAUN JEETEGA?", "STUDIO MEIN HAATHAPAI!", "SABSE BADI KHABAR!",
	"DEBATE BANI DANGAL", "KHEL KHATAM!", "ANTIM ROUND", "TRP AASMAAN PAR!",
]
const NAMES: Array[String] = ["NETA JI", "GENERAL SAAB (RETD)", "PROFESSOR GYAANI", "AUNTY NO. 1", "FILM STAR", "WHATSAPP UNIVERSITY"]
const SIGNS: Array[String] = ["LIVE", "BREAKING", "CHUP!", "KAL TAK"]


## The sign of KAL TAK, own drawing: round lower-case letters, each "a" is a clock, and two arrows
## that run ahead to tomorrow.
class Sign extends Control:
	const THICK: float = 34.0
	const TOP: float = 14.0
	const FOOT: float = 154.0
	const ROUND: float = 52.0

	func _draw() -> void:
		var x: float = 68.0
		x = _k(x) + 26.0
		x = _a(x, -0.6, 2.2) + 26.0
		x = _l(x) + 78.0
		x = _t(x) + 24.0
		x = _a(x, 0.35, 1.75) + 26.0
		x = _k(x) + 40.0
		for k: int in 2:
			_line([Vector2(x + k * 54.0, 58), Vector2(x + 40.0 + k * 54.0, 102), Vector2(x + k * 54.0, 146)], Color.BLUE, 26.0)

	func _line(places: PackedVector2Array, color: Color = Color.RED, thick: float = THICK) -> void:
		draw_polyline(places, color, thick, true)
		for at: Vector2 in places:
			draw_circle(at, thick * 0.5, color, true, -1.0, true)

	func _k(x: float) -> float:
		var left: float = x + THICK * 0.5
		_line([Vector2(left, TOP + 17), Vector2(left, FOOT - 17)])
		_line([Vector2(left + 66, 68), Vector2(left + 14, 106), Vector2(left + 70, FOOT - 17)])
		return left + 70 + THICK * 0.5

	func _l(x: float) -> float:
		var left: float = x + THICK * 0.5
		_line([Vector2(left, TOP + 17), Vector2(left, FOOT - 17)])
		return left + THICK * 0.5

	func _t(x: float) -> float:
		var left: float = x + 40.0
		_line([Vector2(left, TOP + 24), Vector2(left, FOOT - 34), Vector2(left + 17, FOOT - 17), Vector2(left + 34, FOOT - 17)])
		_line([Vector2(left - 24, 66), Vector2(left + 34, 66)])
		return left + 34 + THICK * 0.5

	func _a(x: float, hour: float, minute: float) -> float:
		var middle: Vector2 = Vector2(x + ROUND, FOOT - ROUND)
		draw_arc(middle, ROUND - 13.0, 0.0, TAU, 64, Color.RED, 26.0, true)
		var stem: float = middle.x + ROUND + 2.0
		_line([Vector2(stem, FOOT - ROUND * 2.0 + 15.0), Vector2(stem, FOOT - 15.0)], Color.RED, 30.0)
		# Hands of the clock.
		_line([middle, middle + Vector2.UP.rotated(hour) * 15.0], Color.BLUE, 9.0)
		_line([middle, middle + Vector2.UP.rotated(minute) * 21.0], Color.BLUE, 7.0)
		return stem + 15.0


var _font: FontFile = FontFile.new()


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_font.load_dynamic_font(args[0])
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var paper: ColorRect = ColorRect.new()
	paper.color = Color.BLACK
	paper.size = Vector2(SIZE, SIZE)
	view.add_child(paper)
	view.add_child(Sign.new())
	_write(view, "कल की ख़बर, आज का शोर", Rect2(0, 170, 1024, 82), 62)
	for k: int in HEADLINES.size():
		_write(view, HEADLINES[k], Rect2(0, 256 + k * 64, 1024, 64), 50)
	for k: int in NAMES.size():
		_write(view, NAMES[k], Rect2(k % 2 * 512, 768 + k / 2 * 64, 512, 64), 48)
	for k: int in SIGNS.size():
		_write(view, SIGNS[k], Rect2(k * 256, 960, 256, 64), 50)
	for k: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var letters: Image = view.get_texture().get_image()
	letters.convert(Image.FORMAT_RGB8)
	var soft: Image = letters.duplicate() as Image
	soft.resize(SIZE / 8, SIZE / 8, Image.INTERPOLATE_LANCZOS)
	soft.resize(SIZE, SIZE, Image.INTERPOLATE_CUBIC)
	for y: int in SIZE:
		for x: int in SIZE:
			var ink: Color = letters.get_pixel(x, y)
			var around: Color = soft.get_pixel(x, y)
			var second: bool = y < 166 # Only the sign is drawn in red and blue, all words are white.
			letters.set_pixel(x, y, Color(ink.r, maxf(around.r, around.b if second else 0.0), ink.b if second else 0.0))
	letters.save_png(args[1])
	quit()


## As large as fits into the frame.
func _write(view: SubViewport, text: String, frame: Rect2, size: int) -> void:
	while _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > frame.size.x - 24.0:
		size -= 1
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.position = frame.position
	label.size = frame.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_contents = false
	view.add_child(label)
	label.position = Vector2(frame.position.x, frame.position.y + (frame.size.y - label.size.y) / 2.0)
