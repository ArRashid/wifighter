class_name Logo
extends Control
## The chosen logo: Wi-Fi waves over the "i", white and yellow word.

## Never wider than this.
var wide: float = 560.0


func _init() -> void:
	custom_minimum_size = Vector2(300, 170)
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var font: Font = UiTheme.TITLE
	var size_px: int = int(minf(minf(size.x, wide) / 5.3, size.y / 2.2))
	var first: float = font.get_string_size("Wi", HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var whole: float = first + font.get_string_size("Fighter", HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var start: Vector2 = Vector2((size.x - whole) / 2.0, size.y / 2.0 + size_px * 0.52)
	var top: Vector2 = Vector2(start.x + first * 0.86, start.y - size_px * 0.72)
	for edge: bool in [true, false]:
		for k: int in 3:
			draw_arc(top, size_px * (0.24 + 0.2 * k), -PI * 0.78, -PI * 0.22, 24, UiTheme.NIGHT if edge else UiTheme.BLUE,
					size_px * (0.17 if edge else 0.09), true)
	for part: Array in [["Wi", start], ["Fighter", start + Vector2(first, 0)]]:
		draw_string_outline(font, part[1], part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, int(size_px * 0.26), UiTheme.NIGHT)
	for part: Array in [["Wi", start, Color.WHITE], ["Fighter", start + Vector2(first, 0), UiTheme.YELLOW]]:
		draw_string(font, part[1] + Vector2(0, size_px * 0.035), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, (part[2] as Color).darkened(0.35))
		draw_string(font, part[1], part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, part[2])
	UiTheme.draw_comic(self, "CONNECT KARO. PHIR THOKO.", Vector2(size.x / 2.0, start.y + size_px * 0.4), int(size_px * 0.3), Color.WHITE, UiTheme.heading())
