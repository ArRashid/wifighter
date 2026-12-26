class_name Logo
extends Control
## The logo: a fist that sends out Wi-Fi waves. Made by tools/build_logo.py.

const PICTURE: Texture2D = preload("res://assets/brand/logo.png")
## Part of the picture that is not empty.
const PART: Rect2 = Rect2(40, 20, 1140, 766)
const WORDS: String = "CONNECT KARO. PHIR THOKO."

## Never wider than this.
var wide: float = 560.0


func _init() -> void:
	custom_minimum_size = Vector2(300, 170)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var across: float = minf(minf(size.x, wide), size.y / (PART.size.y / PART.size.x + 0.08))
	var high: float = across * PART.size.y / PART.size.x
	var at: Vector2 = Vector2((size.x - across) / 2.0, (size.y - high - across * 0.08) / 2.0)
	draw_texture_rect_region(PICTURE, Rect2(at, Vector2(across, high)), PART)
	UiTheme.draw_comic(self, WORDS, Vector2(size.x / 2.0, at.y + high + across * 0.055), int(across * 0.062), Color.WHITE, UiTheme.heading())
