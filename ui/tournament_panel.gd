class_name TournamentPanel
extends Dialog
## What is coming: the plan of the tournament, nothing to play yet.

func _init() -> void:
	super("Maha-Sangram", 760.0, UiTheme.YELLOW)
	var soon: Label = UiTheme.label("TOURNAMENT  -  COMING SOON", 32, UiTheme.BLUE)
	soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(soon)
	content.add_child(Bracket.new())
	var words: Label = UiTheme.text("Knock out one rival after the other until only one is left. Level up in Solo and Friend Battle until then.", 24)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(words)
	content.add_child(UiTheme.button("Okay", close, true))


## Four fighters, two winners, one cup.
class Bracket extends Control:
	const HIGH: float = 104.0

	func _init() -> void:
		custom_minimum_size.y = 230

	func _draw() -> void:
		var middle: Vector2 = size / 2.0
		for side: int in 2:
			var out: float = -1.0 if side == 0 else 1.0
			for k: int in 2:
				var id: StringName = Fighters.ALL[side * 2 + k]
				var at: Vector2 = middle + Vector2(out * 290.0, -58.0 + 116.0 * k)
				var box: Rect2 = Rect2(at - Vector2.ONE * HIGH / 2.0, Vector2.ONE * HIGH)
				var bend: Vector2 = Vector2(middle.x + out * 190.0, at.y)
				draw_polyline([at, bend, Vector2(bend.x, middle.y), middle + Vector2(out * 60.0, 0)], UiTheme.YELLOW, 4.0)
				draw_rect(box, Portraits.COLORS[id].darkened(0.3))
				draw_texture_rect(Portraits.of(id, Portraits.FACE), box, false)
				draw_rect(box, UiTheme.LINE, false, 3.0)
		draw_circle(middle, 64.0, UiTheme.NIGHT)
		Sign.draw(self, Sign.CUP, middle, 44.0, UiTheme.YELLOW)
