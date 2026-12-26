class_name UiTheme
extends RefCounted
## Colours, letters and building blocks of all screens. Colours come from the logo:
## red = the main thing to press, yellow = chosen, blue = information.

const NIGHT: Color = Color("0a0d1c")
const PANEL: Color = Color("141a35")
const LINE: Color = Color("33407a")
const RED: Color = Color("e11d2e")
const YELLOW: Color = Color("ffd21f")
const BLUE: Color = Color("38bdf8")
const ORANGE: Color = Color("ff7a1a")
const SOFT: Color = Color("b9c3e6")
const TITLE: Font = preload("res://assets/fonts/BlackOpsOne-Regular.ttf")
## Only for shouts in the fight.
const COMIC: Font = preload("res://assets/fonts/Bangers-Regular.ttf")
const TEXT: Font = preload("res://assets/fonts/Rajdhani-Bold.ttf")
const TEKO: Font = preload("res://assets/fonts/Teko.ttf")
const TOUCH_HEIGHT: float = 64.0
const SLANT: float = 0.18

## Buttons and headings: narrow and heavy, made once from the variable font.
static var _heading: FontVariation


static func heading() -> Font:
	if _heading == null:
		_heading = FontVariation.new()
		_heading.base_font = TEKO
		_heading.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 640}
		# Teko sits high in its line.
		_heading.baseline_offset = 0.07
	return _heading


static func button(text: String, action: Callable, main: bool = false) -> GameButton:
	var made: GameButton = GameButton.new()
	made.text = text
	made.main = main
	if action.is_valid():
		made.pressed.connect(action)
	return made


static func label(text: String, size: int, color: Color = Color.WHITE, font: Font = null) -> Label:
	var made: Label = Label.new()
	made.text = text
	made.add_theme_font_override("font", font if font != null else heading())
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", color)
	return made


## Running text, breaks into lines.
static func text(words: String, size: int = 22, color: Color = SOFT) -> Label:
	var made: Label = label(words, size, color, TEXT)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x = 100
	return made


static func box(color: Color, slant: float = SLANT, edge: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var made: StyleBoxFlat = StyleBoxFlat.new()
	made.bg_color = color
	made.skew = Vector2(slant, 0.0)
	made.set_corner_radius_all(4)
	if edge.a > 0.0:
		made.set_border_width_all(2)
		made.border_color = edge
	made.content_margin_left = 26
	made.content_margin_right = 26
	made.content_margin_top = 4
	made.content_margin_bottom = 4
	return made


## A dark plate with a coloured line on top; everything that belongs together lies on one.
static func panel(accent: Color = RED, margin: float = 22.0) -> PanelContainer:
	var made: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = box(Color(PANEL, 0.94), 0.0)
	style.border_width_top = 4
	style.border_color = accent
	style.set_content_margin_all(margin)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 14
	made.add_theme_stylebox_override("panel", style)
	return made


static func row(gap: int = 14) -> HBoxContainer:
	var made: HBoxContainer = HBoxContainer.new()
	made.add_theme_constant_override("separation", gap)
	return made


static func column(gap: int = 12) -> VBoxContainer:
	var made: VBoxContainer = VBoxContainer.new()
	made.add_theme_constant_override("separation", gap)
	return made


static func space() -> Control:
	var gap: Control = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


# --- Movement ---------------------------------------------------------------

## Slides in from an offset, one after the other. Taps already work meanwhile.
static func enter(items: Array, from: Vector2, delay: float = 0.0, gap: float = 0.045) -> void:
	for k: int in items.size():
		var item: Control = items[k]
		item.offset_transform_enabled = true
		item.offset_transform_visual_only = true
		item.offset_transform_position = from
		item.modulate.a = 0.0
		var tween: Tween = item.create_tween().set_parallel()
		var wait: float = delay + k * gap
		tween.tween_property(item, "offset_transform_position", Vector2.ZERO, 0.32).set_delay(wait) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(item, "modulate:a", 1.0, 0.16).set_delay(wait)


## Slams down from big to normal size, for titles and results.
static func slam(item: Control, delay: float = 0.0, from: float = 2.2) -> void:
	item.offset_transform_enabled = true
	item.offset_transform_visual_only = true
	item.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	item.offset_transform_scale = Vector2.ONE * from
	item.modulate.a = 0.0
	var tween: Tween = item.create_tween().set_parallel()
	tween.tween_property(item, "offset_transform_scale", Vector2.ONE, 0.3).set_delay(delay) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(item, "modulate:a", 1.0, 0.1).set_delay(delay)


# --- Drawing ----------------------------------------------------------------

## A bar with slanted ends. The slant leans to the right for positive values.
static func slab(canvas: CanvasItem, rect: Rect2, color: Color, slant: float = SLANT, second: Color = Color.TRANSPARENT) -> void:
	if rect.size.x <= 0.0:
		return
	var lean: float = rect.size.y * slant
	var below: Color = second if second.a > 0.0 else color
	canvas.draw_polygon(
		PackedVector2Array([rect.position + Vector2(lean, 0), Vector2(rect.end.x + lean, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([color, color, below, below]))


## The sign of defence, everywhere in the game.
static func draw_shield(canvas: CanvasItem, at: Vector2, size: float, color: Color) -> void:
	var shape: PackedVector2Array = []
	for corner: Vector2 in [Vector2(0, -1), Vector2(0.4, -0.8), Vector2(0.85, -0.72), Vector2(0.82, 0.05), Vector2(0.55, 0.6), Vector2(0, 1.05)]:
		shape.append(at + corner * size)
	for corner: Vector2 in [Vector2(-0.55, 0.6), Vector2(-0.82, 0.05), Vector2(-0.85, -0.72), Vector2(-0.4, -0.8)]:
		shape.append(at + corner * size)
	canvas.draw_colored_polygon(shape, color)
	canvas.draw_line(at + Vector2(0, -0.62) * size, at + Vector2(0, 0.62) * size, Color(NIGHT, 0.55), size * 0.14)
	canvas.draw_line(at + Vector2(-0.5, -0.12) * size, at + Vector2(0.5, -0.12) * size, Color(NIGHT, 0.55), size * 0.14)


static func draw_star(canvas: CanvasItem, at: Vector2, size: float, color: Color) -> void:
	var shape: PackedVector2Array = []
	for k: int in 10:
		shape.append(at + Vector2.UP.rotated(TAU * k / 10.0) * (size if k % 2 == 0 else size * 0.46))
	canvas.draw_colored_polygon(shape, color)


## Text with a thick dark edge, centred on `at`.
static func draw_comic(canvas: CanvasItem, text: String, at: Vector2, size: int, color: Color,
		font: Font = COMIC) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var from: Vector2 = at + Vector2(-width / 2.0, size * 0.34)
	canvas.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(4, size / 5), Toon.INK)
	canvas.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
