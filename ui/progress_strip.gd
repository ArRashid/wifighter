class_name ProgressStrip
extends Control
## Level, title and the bar of experience; after a fight also what was won.

## More new achievements than this are only counted.
const MOST: int = 2

var _gain: Dictionary
var _shown: float = 0.0
var _clock: float = 0.0


func _init(gain: Dictionary = {}) -> void:
	_gain = gain
	custom_minimum_size = Vector2(360, 62 + 32 * mini(MOST, (_gain.get("new", []) as Array).size()))
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_clock += delta
	_shown = move_toward(_shown, 1.0, delta * 1.4)
	queue_redraw()


func _draw() -> void:
	var rank: Array[int] = Profile.rank()
	var font: Font = UiTheme.heading()
	var left: String = "LEVEL %d" % rank[0]
	draw_string(font, Vector2(2, 28), left, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UiTheme.YELLOW)
	var from: float = font.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 16.0
	var risen: bool = _gain.get("xp", 0) > 0 and _gain["level"] > _gain["before"]
	draw_string(font, Vector2(from, 27), "LEVEL UP!" if risen else Profile.title(rank[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
	var right: String = "%d / %d XP" % [rank[1], rank[2]]
	if _gain.get("xp", 0) > 0:
		right = "+%d XP" % _gain["xp"]
	draw_string(font, Vector2(0, 27), right, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 2.0, 26, UiTheme.BLUE)
	UiTheme.slab(self, Rect2(0, 38, size.x - 4.0, 16), Color("0b0f22"))
	UiTheme.slab(self, Rect2(0, 38, (size.x - 4.0) * rank[1] / float(rank[2]) * ease(_shown, 0.4), 16), UiTheme.YELLOW, UiTheme.SLANT, UiTheme.ORANGE)
	var news: Array = _gain.get("new", [])
	for k: int in mini(MOST, news.size()):
		var y: float = 84.0 + 32.0 * k
		UiTheme.draw_star(self, Vector2(14, y - 9), 12.0 + 2.0 * sin(_clock * 5.0), UiTheme.YELLOW)
		draw_string(font, Vector2(34, y), ("%s  -  %s" % [news[k][0], news[k][1]]) if k < MOST - 1 or news.size() <= MOST else "and %d more achievements" % (news.size() - k), HORIZONTAL_ALIGNMENT_LEFT, size.x - 36.0, 25, Color.WHITE)
