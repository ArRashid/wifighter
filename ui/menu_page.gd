class_name MenuPage
extends Control
## Base of the pages of the menu.

var menu: Menu
## How far the fighters stand to the right, see MenuStage.
var aside: float = 1.0
## How far down the camera looks, to lift the fighters above buttons at the bottom.
var low: float = 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func back() -> void:
	pass


func focus_first() -> void:
	pass


## What darkens the studio, so that letters can be read.
func shade() -> Texture2D:
	return fade(Vector2(0, 0), Vector2(0.72, 0), [Color(UiTheme.NIGHT, 0.97), Color(UiTheme.NIGHT, 0.82), Color(UiTheme.NIGHT, 0.0)])


static func fade(from: Vector2, to: Vector2, colors: Array[Color]) -> GradientTexture2D:
	var made: GradientTexture2D = GradientTexture2D.new()
	made.width = 256
	made.height = 256
	made.fill_from = from
	made.fill_to = to
	made.gradient = Gradient.new()
	var steps: PackedFloat32Array = []
	for k: int in colors.size():
		steps.append(k / float(colors.size() - 1))
	made.gradient.offsets = steps
	made.gradient.colors = PackedColorArray(colors)
	return made
