class_name Portraits
extends RefCounted
## Pictures of the fighters for the screens and what is written about them there.
## Made by tools/make_portraits.gd.

const FACE: StringName = &"face"
const BUST: StringName = &"bust"
const FULL: StringName = &"full"
const WIN: StringName = &"win"
const COLORS: Dictionary[StringName, Color] = {Fighters.MODI: Color("ff7a1a"), Fighters.GANDHI: Color("3fb6a8")}
const STYLES: Dictionary[StringName, String] = {
	Fighters.MODI: "Power. Slow, but every hit counts.",
	Fighters.GANDHI: "Counter. Waits, catches, punishes.",
}
## The lathi stands above his head, so the picture has to be larger for the same face.
const BUST_ZOOM: Dictionary[StringName, float] = {Fighters.MODI: 1.0, Fighters.GANDHI: 1.06}
## Out of 5, for the choice of a fighter.
const RATINGS: Dictionary[StringName, Dictionary] = {
	Fighters.MODI: {"Power": 5, "Speed": 2, "Reach": 3},
	Fighters.GANDHI: {"Power": 3, "Speed": 4, "Reach": 5},
}


## A picture drawn by hand has to be kept, or it is gone before the screen is painted.
static var _kept: Dictionary[String, Texture2D] = {}


static func of(fighter: StringName, kind: StringName) -> Texture2D:
	var path: String = "res://assets/ui/%s_%s.webp" % [fighter, kind]
	if not _kept.has(path):
		_kept[path] = load(path)
	return _kept[path]


## All pictures look to the right; whoever stands on the right is mirrored.
static func rect(fighter: StringName, kind: StringName, mirrored: bool = false) -> TextureRect:
	var made: TextureRect = TextureRect.new()
	made.texture = of(fighter, kind)
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.flip_h = mirrored
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made
