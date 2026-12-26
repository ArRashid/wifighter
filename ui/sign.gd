class_name Sign
extends RefCounted
## Small pictures for buttons, drawn with lines so they stay sharp at any size.

enum { NONE, WIFI, FIST, CUP, TARGET, TWO, BADGE }


## `at` is the middle, `size` half of the height.
static func draw(canvas: CanvasItem, kind: int, at: Vector2, size: float, color: Color) -> void:
	var line: float = size * 0.24
	match kind:
		WIFI:
			for k: int in 3:
				canvas.draw_arc(at + Vector2(0, size * 0.75), size * (0.55 + 0.5 * k), -PI * 0.76, -PI * 0.24, 20, color, line, true)
			canvas.draw_circle(at + Vector2(0, size * 0.72), size * 0.2, color, true, -1.0, true)
		FIST:
			for k: int in 4:
				canvas.draw_rect(Rect2(at + Vector2((-0.86 + 0.44 * k) * size, (-0.7 if k in [1, 2] else -0.6) * size), Vector2(0.36, 0.72) * size), color)
			canvas.draw_rect(Rect2(at + Vector2(-0.86, 0.2) * size, Vector2(1.68, 0.4) * size), color)
			canvas.draw_rect(Rect2(at + Vector2(-0.6, 0.68) * size, Vector2(1.16, 0.3) * size), color)
		CUP:
			for side: float in [-1.0, 1.0]:
				canvas.draw_arc(at + Vector2(side * 0.62, -0.45) * size, size * 0.34, 0.0, TAU, 20, color, line * 0.7, true)
			canvas.draw_colored_polygon([at + Vector2(-0.66, -0.9) * size, at + Vector2(0.66, -0.9) * size, at + Vector2(0.5, 0.0) * size,
					at + Vector2(0.14, 0.32) * size, at + Vector2(-0.14, 0.32) * size, at + Vector2(-0.5, 0.0) * size], color)
			canvas.draw_rect(Rect2(at + Vector2(-0.12, 0.25) * size, Vector2(0.24, 0.45) * size), color)
			canvas.draw_rect(Rect2(at + Vector2(-0.5, 0.68) * size, Vector2(1.0, 0.26) * size), color)
		TARGET:
			for ring: float in [0.86, 0.46]:
				canvas.draw_arc(at, size * ring, 0.0, TAU, 28, color, line * 0.8, true)
			canvas.draw_circle(at, size * 0.16, color, true, -1.0, true)
		TWO:
			for side: float in [-0.52, 0.52]:
				canvas.draw_circle(at + Vector2(side, -0.45) * size, size * 0.32, color, true, -1.0, true)
				canvas.draw_colored_polygon([at + Vector2(side - 0.44, 0.85) * size, at + Vector2(side - 0.32, 0.1) * size,
						at + Vector2(side + 0.32, 0.1) * size, at + Vector2(side + 0.44, 0.85) * size], color)
		BADGE:
			UiTheme.draw_star(canvas, at, size, color)
