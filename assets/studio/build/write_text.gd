extends SceneTree
## Draws all words of the studio into text.png: red holds the letters, green a soft glow around them.
## godot --path <project> --script <this file> -- <Khand-Bold.ttf> <text.png>

const SIZE: int = 1024
const HEADLINES: Array[String] = [
	"MAHA-SANGRAM LIVE", "DESH JAANNA CHAHTA HAI: KAUN JEETEGA?", "STUDIO MEIN HAATHAPAI!", "SABSE BADI KHABAR!",
	"DEBATE BANI DANGAL", "KHEL KHATAM!", "ANTIM ROUND", "TRP AASMAAN PAR!",
]
const NAMES: Array[String] = ["NETA JI", "GENERAL SAAB (RETD)", "PROFESSOR GYAANI", "AUNTY NO. 1", "FILM STAR", "WHATSAPP UNIVERSITY"]
const SIGNS: Array[String] = ["LIVE", "BREAKING", "CHUP!", "TAK-TAK"]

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
	_write(view, "AAJ TAK-TAK", Rect2(0, -8, 1024, 170), 160)
	_write(view, "सबसे तेज़ शोर", Rect2(0, 166, 1024, 82), 62)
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
			letters.set_pixel(x, y, Color(letters.get_pixel(x, y).r, soft.get_pixel(x, y).r, 0.0))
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
