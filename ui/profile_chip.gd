class_name ProfileChip
extends GameButton
## Level and title in the corner of the menu; opens the profile.

func _init() -> void:
	super()
	Profile.load_once()
	custom_minimum_size = Vector2(286, 54)
	text = " "


func _draw() -> void:
	var rank: Array[int] = Profile.rank()
	UiTheme.draw_star(self, Vector2(36, 27), 21.0, UiTheme.YELLOW)
	var number: String = str(rank[0])
	var font: Font = UiTheme.heading()
	draw_string(font, Vector2(16, 36), number, HORIZONTAL_ALIGNMENT_CENTER, 40, 22, UiTheme.NIGHT)
	draw_string(font, Vector2(66, 30), Profile.title(rank[0]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 84, 27, Color.WHITE)
	UiTheme.slab(self, Rect2(64, 38, size.x - 88, 7), UiTheme.NIGHT)
	UiTheme.slab(self, Rect2(64, 38, maxf(8.0, (size.x - 88) * rank[1] / float(rank[2])), 7), UiTheme.BLUE)
	super()
